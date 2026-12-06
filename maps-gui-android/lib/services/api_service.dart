// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
import 'dart:async'; // TimeoutException, לשליפת גבהים מרובת-batches ברדיוס-ראייה רדיאלי
import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/grid_point.dart';
import '../models/los_session.dart'; // מודל נקודות ופרופיל קו ראייה
import '../models/city_result.dart'; // מודל תוצאת חיפוש עיר
import '../models/uas_notam_zone.dart'; // מודל אזור NOTAM לרחפנים
import '../models/radial_los_result.dart'; // מודל תוצאת רדיוס-ראייה רדיאלי
import '../models/radar_doppler_result.dart'; // מודל תוצאת תצפית מכ"ם דופלר
import '../models/flight_trail_point.dart'; // נקודת מסלול טיסה עם טלמטריה — להערכת מסלול מול מכ"ם-דופלר
import '../models/route_evaluation_result.dart'; // תוצאת הערכת מסלול טיסה מול מכ"ם-דופלר
import '../models/route_point.dart'; // נקודה ב"מסלול טיסה מותאם" — {lat, lng, altM אופציונלי}
import '../data/icao_glossary.dart'; // תרגום גס לעברית לטקסט NOTAM
import '../data/notam_categories.dart'; // סיווג NOTAM ל-7 קטגוריות
import 'mpm_bridge.dart'; // FR-D-306: גבהים מקומיים (SRTM) דרך שכבת ה-Python

/// טוקן ביטול לחישוב רדיוס-ראייה רדיאלי — נבדק בין כל batch בזמן שליפת הגבהים,
/// מאפשר למשתמש לעצור חישוב ארוך אמצע-הדרך (מקביל ל-cancelled ב-_radial_jobs בצד Desktop).
class RadialLosCancelToken {
  bool _cancelled = false;
  void cancel() => _cancelled = true;
  bool get isCancelled => _cancelled;
}

/// חריגה ייעודית ל-429 (מכסת בקשות Open-Meteo) — מפילה את כל החישוב, לא רק batch בודד,
/// באותו אופן בדיוק כמו /elevation ו-/temp_grid בצד Desktop.
class _RadialRateLimitException implements Exception {
  _RadialRateLimitException(this.message);
  final String message;
}

/// נקודת דגימה בודדת בתוך אלגוריתם ה-ratchet — מקביל למילון שמחזיר _horizon_ratchet בפייתון.
class _RatchetPoint {
  _RatchetPoint(this.distM, this.elevation, this.losH, this.visible);
  final double distM, elevation, losH;
  final bool visible;
}

/// נקודת-מסלול טיסה + מרחקה מהמשקיף + מיקומה המקורי במסלול — שימוש פנימי בלבד ב-fetchRouteEvaluation
/// (סינון-מוקדם, resample, ומיון-מחדש כרונולוגי בסוף).
class _AnnotatedTrailPoint {
  _AnnotatedTrailPoint(this.tp, this.distM, this.origIdx);
  final FlightTrailPoint tp;
  final double distM;
  final int origIdx;
}

/// קרן דגימת-גובה בודדת (משקיף->נקודת-מסלול), נבנתה ע"י _buildRayMeta — שימוש פנימי בלבד ב-fetchRouteEvaluation.
class _RayMeta {
  _RayMeta(this.a, this.nSamples, this.rayPoints, this.rayDistsM);
  final _AnnotatedTrailPoint a;
  final int nSamples;
  final List<LatLng> rayPoints;
  final List<double> rayDistsM;
}

class ApiService {
  static const String _elevBase = 'https://api.open-meteo.com/v1/elevation';

  /// FR-D-306: גבהים מקבצי SRTM שבמכשיר (דרך שכבת ה-Python). משבצת חסרה יורדת ב-job ברקע (פעם אחת, ‏~7MB),
  /// ואז מבקשים שוב. מחזיר null לנקודה שאין לה גובה מקומי (חור בנתונים) — הקורא משלים מ-Open-Meteo כמו קודם.
  /// אם הגשר לא זמין (למשל בבדיקות יחידה) — כל הנקודות null, וההתנהגות כמו קודם (Open-Meteo בלבד).
  static Future<List<double?>> localElevations(List<LatLng> pts) async {
    final none = List<double?>.filled(pts.length, null); // ברירת מחדל
    if (pts.isEmpty) return none; // אין מה לשלוף
    final body = {'points': [for (final q in pts) [q.latitude, q.longitude]]}; // הבקשה
    try {
      var d = await MpmBridge.call('radar_elevations', body); // מקומי בלבד — מהיר
      if (d['ok'] == false) return none; // שגיאה — כמו קודם
      final miss = ((d['missing_tiles'] as List?) ?? const []).cast<String>(); // משבצות להורדה
      if (miss.isNotEmpty) { // צריך להוריד — ברקע, כדי לא להקפיא את הממשק
        final j = await MpmBridge.call('radar_dem_fetch', {'tiles': miss}); // התחלת ההורדה
        final id = j['job_id']; // מזהה ה-job
        if (id != null) {
          for (var i = 0; i < 600; i++) { // עד ‏~5 דקות
            await Future.delayed(const Duration(milliseconds: 500)); // המתנה
            final st = await MpmBridge.call('radar_job_status', {'job_id': id}); // מצב
            if (st['status'] != 'running') break; // הסתיים
          }
        }
        d = await MpmBridge.call('radar_elevations', body); // שוב — עכשיו מהמשבצות שירדו
        if (d['ok'] == false) return none; // שגיאה — כמו קודם
      }
      final e = (d['elevations'] as List?) ?? const []; // הגבהים
      return List<double?>.generate(pts.length, (i) => i < e.length && e[i] != null ? (e[i] as num).toDouble() : null); // רשימה מקבילה
    } catch (_) {
      return none; // הגשר לא זמין — Open-Meteo בלבד, כמו קודם
    }
  }

  /// FR-D-306: גבהים לרשימת נקודות — קודם מקומי, ואת מה שחסר מ-Open-Meteo (בנתחים של 50, כמו קודם). זורק על כשל שליפה.
  static Future<List<double?>> _elevationsMerged(List<LatLng> pts, {Duration timeout = const Duration(seconds: 30), String errorLabel = 'שגיאת API גבהים'}) async {
    final out = await localElevations(pts); // מקומי
    final idx = [for (var i = 0; i < pts.length; i++) if (out[i] == null) i]; // מה שחסר
    for (int off = 0; off < idx.length; off += 50) { // Open-Meteo — רק לחסרים
      final sub = idx.sublist(off, min(off + 50, idx.length)); // הנתח
      final uri = Uri.parse('$_elevBase?latitude=${sub.map((i) => pts[i].latitude.toStringAsFixed(6)).join(',')}'
          '&longitude=${sub.map((i) => pts[i].longitude.toStringAsFixed(6)).join(',')}'); // הבקשה
      final data = await _getJson(uri, timeout: timeout, errorLabel: errorLabel) as Map<String, dynamic>; // התשובה
      final e = (data['elevation'] as List?) ?? const []; // הגבהים
      for (var k = 0; k < sub.length; k++) { out[sub[k]] = k < e.length && e[k] != null ? (e[k] as num).toDouble() : null; } // מיזוג
    }
    return out; // הכול
  }
  static const String _forecastBase = 'https://api.open-meteo.com/v1/forecast';
  static const String _geocodeBase = 'https://nominatim.openstreetmap.org/search';

  /// GET משותף: מבצע בקשה, בודק status==200, ומפענח JSON. מאחד 7 מקומות בקובץ הזה
  /// שחזרו על אותה שרשרת Uri.parse→http.get→בדיקת status→json.decode. כמה מקומות עם
  /// התנהגות שונה בכשל (למשל נפילה חזרה לספק הבא בלי לזרוק, או המשך ללולאה) נשארו
  /// עצמאיים בכוונה — הכפלה קטנה עדיפה על פני helper שמנסה לכסות כל מקרה קצה.
  static Future<dynamic> _getJson(
    Uri uri, {
    Map<String, String>? headers,
    required Duration timeout,
    required String errorLabel,
  }) async {
    final response = await http.get(uri, headers: headers).timeout(timeout);
    if (response.statusCode != 200) throw Exception('$errorLabel ${response.statusCode}');
    return json.decode(response.body);
  }

  // ── חיפוש עיר (geocoding) — Nominatim/OSM, חינמי וללא מפתח ────────────────
  static Future<CityResult> geocodeCity(String name) async {
    // polygon_geojson=1 — מבקש את גבולות העיר בפועל (Polygon/MultiPolygon), לא רק תיבה מלבנית;
    // לא כל תוצאה כוללת זאת (תלוי בכיסוי OSM), ולכן CityResult נופל חזרה למלבן אם אין geojson
    final uri = Uri.parse(
      '$_geocodeBase?q=${Uri.encodeComponent(name)}&format=json&limit=1&addressdetails=0&polygon_geojson=1',
    );
    // Nominatim דורש User-Agent מזהה לפי מדיניות השימוש שלו
    final results = await _getJson(
      uri,
      headers: {'User-Agent': 'maps-gui-android/1.0'},
      timeout: const Duration(seconds: 15),
      errorLabel: 'שגיאת חיפוש עיר',
    ) as List;
    if (results.isEmpty) throw Exception('עיר "$name" לא נמצאה');
    return CityResult.fromNominatimJson(results.first as Map<String, dynamic>);
  }

  static Future<List<GridPoint>> fetchElevationGrid({
    required double swLat, required double swLon,
    required double neLat, required double neLon,
  }) async {
    const baseKm  = 5.0;
    const maxPts  = 100;
    final midLat  = (swLat + neLat) / 2;
    final cosLat  = cos(midLat * pi / 180);
    final latKm   = (neLat - swLat) * 111.0;
    final lngKm   = (neLon - swLon) * 111.0 * cosLat;
    double stepKm = baseKm;
    int nLat = max(2, (latKm / stepKm).ceil());
    int nLon = max(2, (lngKm / stepKm).ceil());
    if (nLat * nLon > maxPts) {
      stepKm *= sqrt((nLat * nLon) / maxPts);
      nLat = max(2, (latKm / stepKm).ceil());
      nLon = max(2, (lngKm / stepKm).ceil());
    }
    final List<double> lats = [];
    final List<double> lons = [];
    for (int i = 0; i < nLat; i++) {
      for (int j = 0; j < nLon; j++) {
        lats.add(swLat + (neLat - swLat) * i / (nLat - 1));
        lons.add(swLon + (neLon - swLon) * j / (nLon - 1));
      }
    }
    final elevs = await _elevationsMerged([for (var i = 0; i < lats.length; i++) LatLng(lats[i], lons[i])],
        timeout: const Duration(seconds: 40), errorLabel: 'Elevation API error'); // FR-D-306: קודם מקומי (SRTM), החסרים מ-Open-Meteo
    final List<GridPoint> results = [];
    for (int k = 0; k < lats.length; k++) {
      if (elevs[k] != null) results.add(GridPoint(lat: lats[k], lon: lons[k], value: elevs[k]!)); // נקודה בלי גובה — מדלגים (כמו תשובה חסרה)
    }
    return results;
  }

  static Future<List<GridPoint>> fetchTemperatureGrid({
    required double swLat, required double swLon,
    required double neLat, required double neLon,
  }) async {
    const baseKm   = 5.0;
    const maxPts   = 30;
    final midLat   = (swLat + neLat) / 2;
    final cosLat   = cos(midLat * pi / 180);
    final latKm    = (neLat - swLat) * 111.0;
    final lngKm    = (neLon - swLon) * 111.0 * cosLat;
    double stepKm  = baseKm;
    int nLat = max(2, (latKm / stepKm).ceil());
    int nLon = max(2, (lngKm / stepKm).ceil());
    if (nLat * nLon > maxPts) {
      stepKm *= sqrt((nLat * nLon) / maxPts);
      nLat = max(2, (latKm / stepKm).ceil());
      nLon = max(2, (lngKm / stepKm).ceil());
    }
    final List<double> lats = [];
    final List<double> lons = [];
    for (int i = 0; i < nLat; i++) {
      for (int j = 0; j < nLon; j++) {
        lats.add(swLat + (neLat - swLat) * i / (nLat - 1));
        lons.add(swLon + (neLon - swLon) * j / (nLon - 1));
      }
    }
    const chunkSize = 20;
    final List<GridPoint> results = [];
    for (int offset = 0; offset < lats.length; offset += chunkSize) {
      if (offset > 0) await Future.delayed(const Duration(milliseconds: 200));
      final end = (offset + chunkSize).clamp(0, lats.length);
      final chunkLats = lats.sublist(offset, end);
      final chunkLons = lons.sublist(offset, end);
      final uri = Uri.parse(
        '$_forecastBase?latitude=${chunkLats.join(',')}&longitude=${chunkLons.join(',')}'
        '&current=temperature_2m&timezone=UTC',
      );
      final body = await _getJson(uri, timeout: const Duration(seconds: 40), errorLabel: 'Forecast API error');
      if (body is List) {
        for (int k = 0; k < chunkLats.length; k++) {
          final temp = (body[k]['current']['temperature_2m'] as num).toDouble();
          results.add(GridPoint(lat: chunkLats[k], lon: chunkLons[k], value: temp));
        }
      } else {
        final temp = (body['current']['temperature_2m'] as num).toDouble();
        results.add(GridPoint(lat: chunkLats[0], lon: chunkLons[0], value: temp));
      }
    }
    return results;
  }

  // ── Flight tracking ─────────────────────────────────────
  // Primary: local FlightServer (desktop, same WiFi).
  // Fallback: FlightRadar24 unofficial API with Gold token.
  static String flightServerHost = ''; // set via settings, e.g. "192.168.1.100"
  static const _fr24Token = 'qJOskJ9NjhsiGXTIuSTCr6Zy5DOd0_jYqOipmTuSEqs';
  static const _fr24Headers = {
    'Cookie': '_frPl=$_fr24Token',
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
    'Accept': 'application/json',
    'Referer': 'https://www.flightradar24.com/',
  };

  // trail/aircraftIcao נוספו (23-24/08/2026) — לצד path/current/callsign/info הקיימים, לא במקומם —
  // לשימוש בהערכת מסלול טיסה מול מכ"ם-דופלר (ר' fetchRouteEvaluation), שדורשת גובה/מהירות/כיוון
  // אמיתיים לכל נקודה וסוג כלי-הטיס (לאמידת RCS), לא רק את הקואורדינטות ש-path כבר סיפק.
  static Future<({List<LatLng> path, LatLng? current, String callsign, String info,
      List<FlightTrailPoint> trail, String? aircraftIcao})> fetchFlightTrack(String input) async {
    final callsign = input.trim().toUpperCase();

    // 1. Try local FlightServer (desktop, same WiFi)
    if (flightServerHost.isNotEmpty) {
      try {
        final uri = Uri.parse('http://$flightServerHost:5004/flight_route?flight=$callsign');
        final resp = await http.get(uri).timeout(const Duration(seconds: 12));
        if (resp.statusCode == 200) {
          return _parseFlightServerResponse(resp.body, callsign);
        }
      } catch (_) {}
    }

    // 2. OpenSky Network — חינמי, ללא Cloudflare
    try {
      return await _fetchOpenSky(callsign);
    } catch (_) {}

    // 3. FlightRadar24 Gold API — fallback אחרון
    return _fetchFR24(callsign);
  }

  static Future<({List<LatLng> path, LatLng? current, String callsign, String info,
      List<FlightTrailPoint> trail, String? aircraftIcao})> _fetchOpenSky(String callsign) async {
    // שליפת טיסות פעילות לפי callsign
    final statesUri = Uri.parse(
      'https://opensky-network.org/api/states/all?callsign=${Uri.encodeComponent(callsign)}',
    );
    final statesData = await _getJson(statesUri, timeout: const Duration(seconds: 15), errorLabel: 'OpenSky states שגיאה') as Map<String, dynamic>;
    final states = statesData['states'] as List?;
    if (states == null || states.isEmpty) throw Exception('טיסה "$callsign" לא נמצאה ב-OpenSky');

    // מציאת הטיסה המתאימה — callsign מגיע עם רווחים ב-OpenSky
    // נמצא ותוקן (24/08/2026): OpenSky לא מסנן בפועל לפי פרמטר ה-callsign בבקשה (מאומת ישירות מול
    // ה-API — מחזיר את *כל* הטיסות הפעילות בעולם, אלפים, בלי קשר לפרמטר) — כל הסינון קורה כאן,
    // בצד הלקוח. תנאי ה-"callsign.contains(cs)" היה מסוכן כש-cs ריק/קצר-מדי (כלי-טיס רבים לא
    // משדרים callsign בכלל — כ-2.4% מהרשומות בבדיקה חיה): "CHZ256".contains("") הוא true תמיד,
    // כך שכלי-הטיס האקראי *הראשון* ברשימה בלי callsign נבחר בטעות במקום הטיסה המבוקשת בפועל —
    // בדיוק התקלה שדווחה ("CHZ256 מדובאי לישראל הוצג בצרפת", אומת: entry עם callsign ריק נמצא
    // באינדקס 99 ברשימה, לפני ההתאמה האמיתית באינדקס 5822). תוקן: מדלג לגמרי על callsign קצר-מדי.
    List? match;
    for (final state in states) {
      final cs = (state[1] as String?)?.trim().toUpperCase() ?? '';
      if (cs.length < 3) continue; // אין callsign משודר (או קצר חשוד) — לעולם לא התאמה אמיתית
      if (cs == callsign || cs.contains(callsign) || callsign.contains(cs)) {
        match = state as List;
        break;
      }
    }
    if (match == null) throw Exception('טיסה "$callsign" לא נמצאה ב-OpenSky');

    final icao24  = match[0] as String;
    final curLon  = (match[5] as num?)?.toDouble();
    final curLat  = (match[6] as num?)?.toDouble();
    final current = (curLat != null && curLon != null) ? LatLng(curLat, curLon) : null;

    // שליפת מסלול לפי transponder ICAO24
    List<LatLng> trail = [];
    List<FlightTrailPoint> fullTrail = [];  // גרסה עשירה (גובה/כיוון) — OpenSky לא מספק מהירות/סוג-מטוס פר-נקודה בכלל
    try {
      // time=0 מחזיר את הטיסה הנוכחית/אחרונה
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      for (final t in [0, now - 3600, now - 7200]) {
        final trackUri = Uri.parse('https://opensky-network.org/api/tracks/all?icao24=$icao24&time=$t');
        final trackResp = await http.get(trackUri).timeout(const Duration(seconds: 12));
        if (trackResp.statusCode == 200) {
          final trackData = json.decode(trackResp.body) as Map<String, dynamic>;
          final path = trackData['path'] as List? ?? [];
          final pts = path
              .where((p) => p[1] != null && p[2] != null)
              .map((p) => LatLng((p[1] as num).toDouble(), (p[2] as num).toDouble()))
              .toList();
          if (pts.length > trail.length) {
            trail = pts;
            // פורמט תיעודי של OpenSky: [time, lat, lon, baro_altitude(מטר), true_track(מעלות), on_ground] —
            // אין מהירות פר-נקודה בכלל (רק בוקטור-מצב הכללי, לא לאורך המסלול), נשאר null
            fullTrail = path.where((p) => p[1] != null && p[2] != null).map((p) {
              final altM = (p.length > 3 && p[3] != null) ? (p[3] as num).toDouble() : null;
              final hd = (p.length > 4 && p[4] != null) ? (p[4] as num).toDouble() : null;
              return FlightTrailPoint(
                lat: (p[1] as num).toDouble(), lng: (p[2] as num).toDouble(),
                altFt: altM != null ? altM / 0.3048 : null, hdDeg: hd,
                tsEpoch: p[0] != null ? (p[0] as num).toDouble() : null, // OpenSky: העמודה הראשונה היא זמן הנקודה (epoch)
              );
            }).toList();
          }
        }
        if (trail.length >= 2) break;
      }
    } catch (_) {}

    if (trail.isEmpty && current != null) trail = [current];
    if (trail.isEmpty) throw Exception('אין נתוני מסלול לטיסה $callsign מ-OpenSky');

    return (path: trail, current: current ?? trail.last, callsign: callsign, info: '${trail.length} נקודות מסלול',
        trail: fullTrail, aircraftIcao: null);  // OpenSky לא חושף סוג כלי-טיס בכלל — RCS ייפול לברירת המחדל
  }

  static ({List<LatLng> path, LatLng? current, String callsign, String info,
      List<FlightTrailPoint> trail, String? aircraftIcao}) _parseFlightServerResponse(
      String body, String callsign) {
    final d = json.decode(body) as Map<String, dynamic>;
    if (d.containsKey('error')) throw Exception(d['error']);
    final rawTrail = (d['trail'] as List? ?? [])
        .where((p) => p['lat'] != null && (p['lng'] ?? p['lon']) != null);
    final trail = rawTrail
        .map((p) => LatLng((p['lat'] as num).toDouble(), ((p['lng'] ?? p['lon']) as num).toDouble()))
        .toList();
    // גרסה עשירה — flight_server.py (Desktop) כבר מנרמל alt(רגל)/spd(קשר)/hd(מעלות, עשוי להיות null) לכל נקודה
    final fullTrail = rawTrail.map((p) => FlightTrailPoint(
      lat: (p['lat'] as num).toDouble(), lng: ((p['lng'] ?? p['lon']) as num).toDouble(),
      altFt: (p['alt'] as num?)?.toDouble(), spdKt: (p['spd'] as num?)?.toDouble(), hdDeg: (p['hd'] as num?)?.toDouble(),
      tsEpoch: (p['ts'] as num?)?.toDouble(), // זמן הנקודה מ-FR24/flight_server (epoch) — לכלי בדיקת מעקב המכ"ם
    )).toList();
    final lat = d['lat'] as num?;
    final lng = d['lng'] as num?;
    final current = (lat != null && lng != null) ? LatLng(lat.toDouble(), lng.toDouble()) : null;
    final cs = d['callsign'] as String? ?? callsign;
    final orig = d['origin_iata'] as String? ?? '';
    final dest = d['dest_iata'] as String? ?? '';
    final aircraft = d['aircraft'] as String? ?? '';
    final aircraftIcao = d['aircraft_icao'] as String?;  // קוד ICAO קצר (או null) — לאמידת RCS אוטומטית
    final info = [if (orig.isNotEmpty && dest.isNotEmpty) '$orig → $dest', if (aircraft.isNotEmpty) aircraft].join(' · ');
    if (trail.isEmpty && current == null) throw Exception('אין נתוני מסלול לטיסה $callsign');
    return (path: trail.isNotEmpty ? trail : [current!], current: current ?? trail.last, callsign: cs, info: info,
        trail: fullTrail, aircraftIcao: aircraftIcao);
  }

  static Future<({List<LatLng> path, LatLng? current, String callsign, String info,
      List<FlightTrailPoint> trail, String? aircraftIcao})> _fetchFR24(String callsign) async {
    // Search for the flight
    final feedUri = Uri.parse(
      'https://data.flightradar24.com/zones/fcgi/feed.js'
      '?callsign=$callsign&faa=1&satellite=1&mlat=1&flarm=1&adsb=1&gnd=0&air=1&vehicles=0&estimated=0&maxage=14400',
    );
    final feed = await _getJson(feedUri, headers: _fr24Headers, timeout: const Duration(seconds: 15), errorLabel: 'FR24 שגיאה') as Map<String, dynamic>;
    String? flightId;
    double? curLat, curLon;

    for (final entry in feed.entries) {
      if (entry.key == 'version' || entry.key == 'full_count' || entry.key == 'stats') continue;
      final v = entry.value as List?;
      if (v == null || v.length < 17) continue;
      final cs = (v[16] as String?)?.trim() ?? '';
      if (cs.toUpperCase().contains(callsign)) {
        flightId = entry.key;
        curLat = (v[1] as num?)?.toDouble();
        curLon = (v[2] as num?)?.toDouble();
        break;
      }
    }

    if (flightId == null) throw Exception('טיסה "$callsign" לא נמצאה בשמים כרגע');

    // Get trail
    final detUri = Uri.parse('https://data.flightradar24.com/clickhandler/?flight=$flightId');
    final detResp = await http.get(detUri, headers: _fr24Headers).timeout(const Duration(seconds: 15));
    if (detResp.statusCode != 200) {
      if (curLat != null && curLon != null) {
        final p = LatLng(curLat, curLon);
        return (path: [p], current: p, callsign: callsign, info: '', trail: const <FlightTrailPoint>[], aircraftIcao: null);
      }
      throw Exception('FR24 clickhandler שגיאה');
    }

    final det = json.decode(detResp.body) as Map<String, dynamic>;
    final rawTrail = (det['trail'] as List? ?? [])
        .where((p) => p['lat'] != null && p['lng'] != null);
    final trail = rawTrail
        .map((p) => LatLng((p['lat'] as num).toDouble(), (p['lng'] as num).toDouble()))
        .toList();
    // clickhandler מחזיר trail עם alt(רגל)/spd(קשר)/hd(מעלות) פר-נקודה — אותו פורמט בדיוק כמו flight_server.py (Desktop)
    final fullTrail = rawTrail.map((p) => FlightTrailPoint(
      lat: (p['lat'] as num).toDouble(), lng: (p['lng'] as num).toDouble(),
      altFt: (p['alt'] as num?)?.toDouble(), spdKt: (p['spd'] as num?)?.toDouble(), hdDeg: (p['hd'] as num?)?.toDouble(),
      tsEpoch: (p['ts'] as num?)?.toDouble(), // זמן הנקודה מ-FR24/flight_server (epoch) — לכלי בדיקת מעקב המכ"ם
    )).toList();

    final orig = (det['airport'] as Map?)?['origin']?['code']?['iata'] as String? ?? '';
    final dest = (det['airport'] as Map?)?['destination']?['code']?['iata'] as String? ?? '';
    final aircraft = (det['aircraft'] as Map?)?['model']?['text'] as String? ?? '';
    final aircraftIcao = (det['aircraft'] as Map?)?['model']?['code'] as String?;  // קוד ICAO קצר, למשל "B77W"
    final info = [if (orig.isNotEmpty && dest.isNotEmpty) '$orig → $dest', if (aircraft.isNotEmpty) aircraft].join(' · ');
    final current = (curLat != null && curLon != null) ? LatLng(curLat!, curLon!) : (trail.isNotEmpty ? trail.last : null);

    if (trail.isEmpty && current == null) throw Exception('אין נתוני מסלול');
    return (path: trail.isNotEmpty ? trail : [current!], current: current, callsign: callsign, info: info,
        trail: fullTrail, aircraftIcao: aircraftIcao);
  }

  // ── קו ראייה (LOS) — חישוב on-device ללא שרת מקומי ────────────────────────
  // מחשב קו ראייה ישירות: שולף גבהים מ-open-meteo ומריץ את האלגוריתם על המכשיר
  static Future<({List<LosPoint> points, double totalKm, double? firstBlockKm, bool allVisible})>
      fetchLos({
    required double lat1, required double lon1, // קואורדינטות נקודת התצפית
    required double lat2, required double lon2, // קואורדינטות נקודת היעד
    double obsH = 11.0, // גובה עין התצפית מעל הקרקע במטרים — FR-D-288: פרמטר (ברירת המחדל זהה לקבוע הקודם, האלגוריתם ללא שינוי)
    double tgtH = 0.0, // FR-D-290: גובה הבחינה של היעד (מ') — 0 = כמו קודם
    bool tgtMsl = false, // FR-D-290: true = tgtH מעל פני הים; false = מעל הקרקע
    double marginDeg = 0.0, // FR-D-290: מרווח רכס (°) — 0 = כמו קודם
  }) async {
    const R     = 6371000.0; // רדיוס כדור הארץ במטרים
    const k     = 0.13;      // מקדם שבירה אטמוספרי סטנדרטי
    const stepM = 5000.0;    // מרחק בין נקודות דגימה (5 ק"מ)
    const maxM  = 500000.0;  // מרחק מקסימלי נתמך (500 ק"מ)

    // חישוב מרחק כולל; חיתוך למקסימום
    final totalM = min(_haversineM(lat1, lon1, lat2, lon2), maxM);
    final n      = min(max(2, (totalM / stepM).ceil()), 100); // עד 100 נקודות דגימה

    // יצירת נקודות לאורך קשת גדולה (Great Circle)
    final coords = List.generate(n, (i) {
      final frac = n > 1 ? i / (n - 1.0) : 0.0; // שבר מהמוצא אל היעד
      return _interpolateGC(lat1, lon1, lat2, lon2, frac);
    });

    // FR-D-306: גבהים — קודם מקבצי SRTM שבמכשיר, ורק מה שחסר מ-Open-Meteo (בנתחים של 50, כמו קודם)
    final merged = await _elevationsMerged([for (final c in coords) LatLng(c[0], c[1])]); // מקומי + השלמה
    if (merged.length < n) throw Exception('נתוני גובה חסרים'); // תשובה קצרה מהצפוי
    if (merged.first == null || merged[n - 1] == null) { // FR-D-324 (R-09): בלי גובה בצופה או ביעד אין חישוב בכלל
      throw Exception('חסר גובה קרקע בנקודת הצופה או היעד, ולכן קו הראייה לא ידוע'); // FR-D-324: אותו נוסח כמו ב-Desktop
    }
    final missing = [for (final e in merged) e == null]; // FR-D-324 (D-M7): אילו דגימות בלי גובה ("לא ידוע")
    final elevs = <double>[]; // FR-D-324: גבהים לציור; דגימה חסרה מקבלת את הגובה הידוע הקודם (לציור בלבד, לא לחישוב)
    for (final e in merged) {
      elevs.add(e ?? elevs.last); // FR-D-324: הראשונה ידועה תמיד (נבדק למעלה), ולכן elevs.last קיים
    }
    var gapSeen = false; // FR-D-324: האם כבר עברנו דגימה חסרה — מכאן והלאה "גלוי" הופך ל"לא ידוע"

    // ── אלגוריתם קו ראייה עם תיקון עקמומיות ──
    final marginSlope = tan(marginDeg.clamp(0.0, 10.0) * pi / 180); // FR-D-290: מרווח רכס כשיפוע (0 = כמו קודם)
    final hObs     = elevs[0] + obsH;          // גובה עין התצפית מעל פני הים
    var maxAngle   = double.negativeInfinity;   // זווית LOS מקסימלית שנראתה עד כה
    double? firstBlockM;                        // מרחק החסימה הראשונה במטרים
    final result   = <LosPoint>[];

    var unknownCount = 0; // FR-D-324: כמה דגימות "לא ידוע"
    for (int i = 0; i < n; i++) {
      final elev = elevs[i];
      final d    = totalM * (n > 1 ? i / (n - 1.0) : 0.0); // מרחק מנקודת המוצא
      bool visible;
      double losH;
      if (missing[i]) { // FR-D-324 (D-M7): דגימה בלי גובה — לא משנה את האופק, ומסומנת "לא ידוע"
        gapSeen = true; // FR-D-324: כל מה שאחריה לא ודאי
        unknownCount++; // FR-D-324: ספירה
        result.add(LosPoint(lat: coords[i][0], lon: coords[i][1], distKm: d / 1000, elevation: elev, // FR-D-324: גובה לציור בלבד
            losH: hObs + (maxAngle.isFinite ? maxAngle : 0.0) * d, visible: false, unknown: true)); // FR-D-324: לא גלוי ולא חסום
        continue; // FR-D-324: הדגימה הבאה
      }
      if (d == 0) {
        visible = true; losH = hObs;            // נקודת מוצא תמיד גלויה
      } else {
        final drop  = d * d / (2 * R) * (1 - k); // ירידה בשל עקמומיות כדור הארץ + שבירה
        final corr  = elev - drop;               // גובה השטח המתוקן
        final angle = (corr - hObs) / d;         // זווית הנקודה הנוכחית
        final off   = i == n - 1 ? (tgtMsl ? tgtH - elev : tgtH) : 0.0; // FR-D-290: היסט היעד מעל הקרקע (רק בנקודה האחרונה)
        if (marginSlope == 0.0 && off == 0.0) { // ההתנהגות הקודמת — ללא שינוי
          visible   = angle >= maxAngle;          // גלוי אם לא חסום ע"י שטח קדום
          if (visible) maxAngle = angle;          // עדכן זווית מקסימלית
        } else { // FR-D-290: יעד מוגבה / מרווח רכס — כמו _horizon_ratchet בשרת
          final test = (corr + off - hObs) / d;   // זווית היעד הנבדק (כולל ההיסט)
          visible   = test >= maxAngle + marginSlope; // חייב לעבור את האופק + המרווח
          if (tgtMsl && i == n - 1 && off < 0) visible = false; // היעד מתחת לקרקע — לא גלוי
          if (angle > maxAngle) maxAngle = angle;  // האופק — לפי הקרקע הגולמית
        }
        losH = hObs + maxAngle * d;              // גובה קו הראייה בנקודה זו
      }
      final unknown = visible && gapSeen; // FR-D-324 (D-M7): גלוי לפי השטח הידוע, אבל חסר שטח לפניו — "לא ידוע"
      if (unknown) unknownCount++; // FR-D-324: ספירה
      if (!visible && firstBlockM == null) firstBlockM = d; // תעד חסימה ראשונה (FR-D-324: רק חסימה ידועה)
      result.add(LosPoint(
        lat:       coords[i][0], lon:       coords[i][1],
        distKm:    d / 1000,     elevation: elev,
        losH:      losH,         visible:   visible && !unknown, // FR-D-324: "לא ידוע" אינו גלוי
        unknown:   unknown,      // FR-D-324
      ));
    }

    return (
      points:       result,
      totalKm:      totalM / 1000,
      firstBlockKm: firstBlockM != null ? firstBlockM / 1000 : null, // null = גלוי לגמרי
      allVisible:   firstBlockM == null && unknownCount == 0, // FR-D-324: "הכול גלוי" רק כשאין גם "לא ידוע"
    );
  }

  // ── רדיוס-ראייה רדיאלי (Viewshed מכומת) — כלי נפרד מ-LOS, פוליגון גבול-ראייה יחיד ──
  // מקביל ל-/los_radial/* בצד Desktop (weather_server.py) — כאן כולו on-device, בלי job/polling
  // בצד שרת (אין שרת בכלל ב-Android), במקום זאת progress callback + טוקן ביטול תוך כדי async.
  static const double _radialRangeKmMin = 0.5, _radialRangeKmMax = 300.0; // טווח מרחק מותר, ק"מ
  static const double _radialAngleStepMin = 3.0, _radialAngleStepMax = 45.0; // צעד זווית מותר, מעלות
  static const double _radialRidgeMarginMin = 0.0, _radialRidgeMarginMax = 10.0; // מרווח רכס מותר, מעלות
  static const double _radialVCenterMin = -45.0, _radialVCenterMax = 45.0; // מרכז אלומה אנכי מותר, מעלות
  static const double _radialVWidthMin = 1.0, _radialVWidthMax = 90.0; // רוחב אלומה אנכי מותר, מעלות
  static const int _radialBaseBudget = 720; // תקציב נקודות ל"רזולוציה גבוהה בטווח קצר"
  static const double _radialTargetSpacingKm = 2.0; // מרווח יעד בין דגימות לאורך קרן, גובר בטווח ארוך
  static const int _radialSamplesMin = 8, _radialSamplesMax = 150; // רצפת/תקרת דגימות לקרן בודדת
  static const int _radialMaxTotalPoints = 4000; // תקרת נקודות כוללת — גובלת את זמן הריצה המרבי
  static const int _radialBatchSize = 30; // נקודות לכל בקשת batch — כמו טמפרטורה/גבהים בצד Desktop
  static const Duration _radialBatchPause = Duration(milliseconds: 500); // השהיה בין batches — מונע חסימת Open-Meteo

  static double _clampD(double v, double lo, double hi) => v < lo ? lo : (v > hi ? hi : v);

  /// ליבת אלגוריתם "מנוע האופק" — זהה ל-_horizon_ratchet בצד Desktop (weather_server.py),
  /// כולל שני התיקונים שנמצאו בבדיקה חיה: (1) bareAngle (בלי hOffset) בונה את קו האופק,
  /// testAngle (עם hOffset) נבדק מולו — אחרת gt_h גדול על כל נקודה "מזהם" את עצמו ומחסים
  /// שטח ישר לגמרי בהדרגה; (2) הבדיקה הזו לא עוצרת אף פעם באמצע — הקורא (fetchRadialLos)
  /// אחראי למצוא את הנקודה הגלויה הרחוקה ביותר, לא רק לעצור בכישלון הראשון.
  static List<_RatchetPoint> _horizonRatchet(
    List<double> distsM, List<double> elevs, double hObs, List<double> hOffsets, {
    double marginSlope = 0.0,
    double? minAngleSlope,
    double? maxAngleSlope,
  }) {
    const R = 6371000.0; // רדיוס כדור הארץ, במטרים
    const k = 0.13; // מקדם שבירה אטמוספרי
    double maxAngle = double.negativeInfinity; // אופק הקרקע הגולמי בלבד (לא כולל hOffset)
    final out = <_RatchetPoint>[];
    for (int i = 0; i < distsM.length; i++) {
      final d = distsM[i];
      final elev = elevs[i];
      final drop = d * d / (2 * R) * (1 - k); // ירידת קו הראייה בגלל עקמומיות+רפרקציה
      if (d == 0) {
        out.add(_RatchetPoint(d, elev, hObs, true)); // נקודת המוצא עצמה — תמיד גלויה
      } else {
        final bareAngle = (elev - drop - hObs) / d; // זווית הקרקע הגולמית — בונה את קו האופק
        final testAngle = (elev + hOffsets[i] - drop - hObs) / d; // זווית הנקודה הנבדקת בפועל
        bool visible = testAngle >= maxAngle + marginSlope; // חייב "לנצח" את קו האופק + מרווח הביטחון
        if (minAngleSlope != null && testAngle < minAngleSlope) visible = false; // מתחת לשדה-הראייה האנכי המותר
        if (maxAngleSlope != null && testAngle > maxAngleSlope) visible = false; // מעל שדה-הראייה האנכי המותר
        if (bareAngle > maxAngle) maxAngle = bareAngle; // עדכון קו האופק — תמיד לפי הקרקע הגולמית
        final losH = hObs + maxAngle * d; // גובה קו הראייה בנקודה הזו, לצורך תצוגה עתידית
        out.add(_RatchetPoint(d, elev, losH, visible));
      }
    }
    return out;
  }

  /// שליפת גבהים ל-batch נתון — עד 3 ניסיונות על timeout, לא זורק על כשל רגיל (מחזיר null
  /// לכל הנקודות, לא מפיל את כל החישוב), אבל זורק מיידית על 429 (מפיל את כל החישוב, כמו Desktop).
  static Future<List<double?>> _fetchRadialElevChunk(List<LatLng> points) async {
    // FR-D-306: קודם מקבצי SRTM שבמכשיר; רק הנקודות שנשארו בלי גובה נשלחות ל-Open-Meteo (באותו מנגנון כמו קודם)
    final out = await localElevations(points); // מקומי
    final idx = [for (var i = 0; i < points.length; i++) if (out[i] == null) i]; // מה שחסר
    if (idx.isEmpty) return out; // הכול מקומי — בלי רשת ובלי מכסה
    final remote = await _fetchRemoteElevChunk([for (final i in idx) points[i]]); // Open-Meteo לחסרים
    for (var k = 0; k < idx.length; k++) { out[idx[k]] = remote[k]; } // מיזוג
    return out; // הכול
  }

  /// שליפה מ-Open-Meteo בלבד (היה _fetchRadialElevChunk לפני FR-D-306) — עד 3 ניסיונות על timeout, זורק על 429.
  static Future<List<double?>> _fetchRemoteElevChunk(List<LatLng> points) async {
    final uri = Uri.parse(
      '$_elevBase?latitude=${points.map((p) => p.latitude.toStringAsFixed(6)).join(',')}'
      '&longitude=${points.map((p) => p.longitude.toStringAsFixed(6)).join(',')}',
    );
    for (int attempt = 0; attempt < 3; attempt++) {
      try {
        final response = await http.get(uri).timeout(const Duration(seconds: 30));
        if (response.statusCode == 429) {
          throw _RadialRateLimitException('מכסת בקשות Open-Meteo הגיעה למגבלה');
        }
        if (response.statusCode != 200) {
          return List<double?>.filled(points.length, null); // שגיאת שרת אחרת — לא retry, לא מפיל הכל
        }
        final data = json.decode(response.body) as Map<String, dynamic>;
        final elevs = (data['elevation'] as List).map((e) => (e as num).toDouble()).toList();
        return List<double?>.generate(points.length, (i) => i < elevs.length ? elevs[i] : null);
      } on _RadialRateLimitException {
        rethrow; // 429 — מועבר הלאה מיד, לא retry, מפיל את כל fetchRadialLos
      } on TimeoutException {
        if (attempt < 2) {
          await Future.delayed(Duration(milliseconds: 500 * (attempt + 1))); // 0.5/1 שנ' — כמו Desktop
        } else {
          return List<double?>.filled(points.length, null); // נכשל אחרי 3 ניסיונות — לא מפיל הכל
        }
      } catch (_) {
        return List<double?>.filled(points.length, null); // כשל לא-timeout (רשת/פענוח) — לא retry, לא מפיל הכל
      }
    }
    return List<double?>.filled(points.length, null);
  }

  /// מחשב רדיוס-ראייה רדיאלי מלאה — כל האזימוטים (או מגזר חלקי) ממשקיף אחד. onProgress נקרא
  /// אחרי כל batch (לתצוגת התקדמות), cancelToken נבדק בין כל batch (לעצירה אמצע-הדרך). מחזיר
  /// null אם בוטל, זורק חריגה על כשל (429/שגיאת גובה משקיף), אחרת מחזיר תוצאה מלאה.
  static Future<RadialLosResult?> fetchRadialLos({
    required LatLng observer,
    required double rangeKm,
    required double minRangeKm,
    required double angleStepDeg,
    required double startBearingDeg,
    required double endBearingDeg,
    required double obsH,
    required double tgtH,
    required double ridgeMarginDeg,
    required double verticalCenterDeg,
    required double verticalWidthDeg,
    void Function(int done, int total)? onProgress,
    RadialLosCancelToken? cancelToken,
    bool tgtMsl = false, // FR-D-290: true = tgtH מעל פני הים (גובה קבוע); false = מעל הקרקע, כמו קודם
  }) async {
    // הצמדת פרמטרים לטווח מותר, לא דחייה — כמו /los_radial/start בצד Desktop
    rangeKm = _clampD(rangeKm, _radialRangeKmMin, _radialRangeKmMax);
    minRangeKm = _clampD(minRangeKm, 0.0, rangeKm);
    angleStepDeg = _clampD(angleStepDeg, _radialAngleStepMin, _radialAngleStepMax);
    ridgeMarginDeg = _clampD(ridgeMarginDeg, _radialRidgeMarginMin, _radialRidgeMarginMax);
    verticalCenterDeg = _clampD(verticalCenterDeg, _radialVCenterMin, _radialVCenterMax);
    verticalWidthDeg = _clampD(verticalWidthDeg, _radialVWidthMin, _radialVWidthMax);

    final rangeM = rangeKm * 1000.0;
    final minRangeM = minRangeKm * 1000.0;
    const distCalc = Distance(); // ברירת מחדל Vincenty (אליפסואידלי) — מדויק יותר מהמודל הכדורי בצד Desktop, ההבדל זניח כאן

    // שלב 1: גובה המשקיף עצמו — בנפרד, לפני הכל, נכשל-מהר אם לא זמין
    final obsElevs = await _fetchRadialElevChunk([observer]);
    if (obsElevs.isEmpty || obsElevs[0] == null) {
      throw Exception('לא ניתן לשלוף את גובה המשקיף');
    }
    final observerElev = obsElevs[0]!;
    final hObs = observerElev + obsH; // גובה עין המשקיף בפועל

    // שלב 2: בניית כיווני הסריקה — תמיכה במגזר חלקי + "עטיפה" מעל 360°/0°
    var span = (endBearingDeg - startBearingDeg) % 360;
    if (span == 0) span = 360; // start==end פירושו "הכל" (מעגל מלא), לא מגזר ברוחב אפס
    final nBearings = max(1, (span / angleStepDeg).round());
    final effectiveStepDeg = span / nBearings; // שלב אפקטיבי — מחלק את המגזר בדיוק
    final bearings = List<double>.generate(nBearings, (i) => (startBearingDeg + i * effectiveStepDeg) % 360);

    // שלב 3: צפיפות דגימה — מרבי בין "תקציב לפי כיוונים" (טווח קצר) ל"מרווח יעד קבוע" (טווח ארוך)
    final budgetBased = min(20, max(_radialSamplesMin, _radialBaseBudget ~/ nBearings));
    final spacingBased = (rangeKm / _radialTargetSpacingKm).round() + 1; // FR-D-323 (R-08): כל הקרן מ-0, כי גם השטח באזור העיוור בונה את האופק
    int samplesPerRay = max(_radialSamplesMin, min(_radialSamplesMax, max(budgetBased, spacingBased)));
    if (nBearings * samplesPerRay > _radialMaxTotalPoints) {
      samplesPerRay = max(_radialSamplesMin, _radialMaxTotalPoints ~/ nBearings); // שילוב קיצוני — מצמצם
    }

    // שלב 4: בניית כל נקודות הדגימה מראש (כל כיוון × כל מרחק דגימה לאורכו) — רשימה שטוחה אחת
    final allPoints = <LatLng>[];
    final allDists = <double>[];
    for (final bearing in bearings) {
      for (int j = 0; j < samplesPerRay; j++) {
        final frac = samplesPerRay > 1 ? j / (samplesPerRay - 1) : 0.0; // החלק היחסי לאורך הקרן
        final dist = frac * rangeM; // FR-D-323 (R-08): מ-0 (היה מ-minRangeM), כדי שרכס באזור העיוור ייכנס לאופק. הטווח המינימלי מוחל בשלב 6
        allPoints.add(dist <= 0 ? observer : distCalc.offset(observer, dist, bearing));
        allDists.add(dist);
      }
    }

    // שלב 5: שליפת גבהים ב-batches, עם השהיה ביניהם — עדכון התקדמות ובדיקת ביטול אחרי כל batch
    final totalBatches = (allPoints.length / _radialBatchSize).ceil();
    final elevations = List<double?>.filled(allPoints.length, null); // None = נקודה שלא נשלף עבורה גובה
    for (int batchIdx = 0; batchIdx < totalBatches; batchIdx++) {
      if (cancelToken?.isCancelled ?? false) return null; // בדיקת ביטול בין כל batch
      if (batchIdx > 0) await Future.delayed(_radialBatchPause); // השהיה בין batches — לא לפני הראשון
      final start = batchIdx * _radialBatchSize;
      final end = min(start + _radialBatchSize, allPoints.length);
      final batchElevs = await _fetchRadialElevChunk(allPoints.sublist(start, end));
      for (int k = 0; k < batchElevs.length; k++) {
        elevations[start + k] = batchElevs[k]; // כשל חלקי משאיר null — לא מפיל את כל החישוב
      }
      onProgress?.call(batchIdx + 1, totalBatches);
    }

    // שלב 6: פירוק בחזרה לפי קרן, הרצת ה-ratchet לכל קרן בנפרד (מקומית — בלי עוד קריאות רשת)
    final marginSlope = tan(ridgeMarginDeg * pi / 180);
    final vHalf = verticalWidthDeg / 2.0;
    final minAngleSlope = tan((verticalCenterDeg - vHalf) * pi / 180);
    final maxAngleSlope = tan((verticalCenterDeg + vHalf) * pi / 180);
    final rays = <RadialLosRay>[];
    int clearCount = 0, failedRays = 0;
    for (int rayIdx = 0; rayIdx < nBearings; rayIdx++) {
      final start = rayIdx * samplesPerRay;
      final rayPoints = allPoints.sublist(start, start + samplesPerRay);
      final rayDists = allDists.sublist(start, start + samplesPerRay);
      final rayElevs = elevations.sublist(start, start + samplesPerRay);
      final survivingIdx = <int>[for (int i = 0; i < rayElevs.length; i++) if (rayElevs[i] != null) i]; // מסנן נקודות בלי גובה, שומר סדר
      final samplesOk = survivingIdx.length;
      final gapIdx = rayElevs.indexWhere((e) => e == null); // FR-D-324 (R-09): הדגימה החסרה הראשונה (-1 = אין)
      final gapM = gapIdx < 0 ? null : rayDists[gapIdx]; // FR-D-324: המרחק שלה
      if (samplesOk < 2) { // אין מספיק נתונים בכלל לאורך הקרן הזו
        rays.add(RadialLosRay(bearingDeg: bearings[rayIdx], clearDistKm: 0.0, point: observer,
            blocked: false, unknown: true, ok: false, samplesOk: samplesOk)); // FR-D-324 (D-M7): "לא ידוע" ולא "חסום" (היה blocked: true)
        failedRays++;
        continue;
      }
      final dists = survivingIdx.map((i) => rayDists[i]).toList();
      final elevsOnly = survivingIdx.map((i) => rayElevs[i]!).toList();
      final hOffsets = tgtMsl // FR-D-290: MSL — היסט בכל נקודה = גובה היעד פחות הקרקע שם; AGL — בדיוק כמו קודם
          ? [for (final e in elevsOnly) tgtH - e]
          : List<double>.filled(survivingIdx.length, tgtH); // tgtH מוחל על כל נקודה, לא רק האחרונה
      final ratchet = _horizonRatchet(dists, elevsOnly, hObs, hOffsets,
          marginSlope: marginSlope, minAngleSlope: minAngleSlope, maxAngleSlope: maxAngleSlope);
      bool vis(int i) => ratchet[i].visible && !(tgtMsl && elevsOnly[i] > tgtH); // FR-D-290: הקרקע גבוהה מהיעד (MSL) — לא גלוי
      // קודקוד הקרן = הנקודה הגלויה **הרחוקה ביותר**, לא בהכרח רציפה מהקצה הקרוב (תיקון שנמצא בבדיקה חיה)
      double clearDistM = 0.0;
      LatLng clearPoint = observer;
      for (int i = 0; i < ratchet.length; i++) {
        if (ratchet[i].distM < minRangeM - 1e-6) continue; // FR-D-323 (R-08): בתוך אזור העיוור — בנה את האופק, אבל לא נחשב כגלוי
        if (gapM != null && ratchet[i].distM > gapM) continue; // FR-D-324 (D-M7): אחרי החור בנתונים — הנראות לא ודאית
        if (vis(i)) {
          clearDistM = ratchet[i].distM;
          clearPoint = rayPoints[survivingIdx[i]];
        }
      }
      final blocked = !vis(ratchet.length - 1); // "פנוי לגמרי" רק אם הנקודה הרחוקה ביותר בקרן עצמה גלויה (FR-D-324: חסימה לפי שטח ידוע נשארת חסימה)
      final unknown = gapM != null && !blocked; // FR-D-324: גלוי לפי השטח הידוע, אבל חסר גובה בדרך — "לא ידוע"
      if (!blocked && !unknown) clearCount++; // FR-D-324: "פנויה" רק בוודאות
      rays.add(RadialLosRay(bearingDeg: bearings[rayIdx], clearDistKm: clearDistM / 1000,
          point: clearPoint, blocked: blocked, unknown: unknown, // FR-D-324
          ok: samplesOk == samplesPerRay, samplesOk: samplesOk));
      if (samplesOk != samplesPerRay) failedRays++;
    }

    return RadialLosResult(
      observer: observer, observerElev: observerElev, observerH: hObs,
      obsH: obsH, tgtH: tgtH, ridgeMarginDeg: ridgeMarginDeg,
      verticalCenterDeg: verticalCenterDeg, verticalWidthDeg: verticalWidthDeg,
      rangeKm: rangeKm, minRangeKm: minRangeKm, angleStepDeg: effectiveStepDeg,
      startBearingDeg: startBearingDeg, endBearingDeg: endBearingDeg, spanDeg: span,
      nBearings: nBearings, samplesPerRay: samplesPerRay,
      clearCount: clearCount, failedRays: failedRays, rays: rays,
    );
  }

  // ── תצפית מכ"ם דופלר (רעיוני/חינוכי) — כלי שלישי, נפרד. אותו רעיון כמו רדיוס-הראייה ──
  // (משקיף, כל האזימוטים, פוליגון גבול יחיד) עם 3 שכבות פיזיקה חדשות: משוואת מכ"ם (טווח
  // גילוי), דופלר (מהירויות עיוורות/MDV, תלוי-אזימוט), ותפוצה (lobing, תלוי-נקודה) —
  // בדיוק כמו /radar_doppler/* בצד Desktop (weather_server.py). RadialLosCancelToken
  // (למעלה) משמש גם כאן — אין בו שום דבר ספציפי לרדיוס-ראייה, אין טעם בטוקן נפרד.
  // גבולות clamp בלבד — ערכי ברירת המחדל עצמם חיים ב-map_state.dart (שדות המצב), כמו רדיוס-הראייה
  static const double _radarPowerKwMin = 0.1, _radarPowerKwMax = 5000.0;
  static const double _radarGainDbiMin = 0.0, _radarGainDbiMax = 50.0;
  static const double _radarFreqMhzMin = 100.0, _radarFreqMhzMax = 20000.0;
  static const double _radarSensitivityDbmMin = -140.0, _radarSensitivityDbmMax = -60.0;
  static const double _radarSystemLossesDb = 6.0; // קבוע, לא נחשף כשדה
  static const double _radarRcsM2Min = 0.001, _radarRcsM2Max = 1000.0;

  static const double _radarPrfHzMin = 50.0, _radarPrfHzMax = 20000.0;
  static const double _radarMdvKtMin = 0.0, _radarMdvKtMax = 200.0;
  static const double _radarTargetSpeedKtMin = 0.0, _radarTargetSpeedKtMax = 1500.0;
  static const double _ktToMs = 0.514444;

  static const Map<String, double> _radarReflectivity = {'land': 0.5, 'sea': 0.9};
  static const String _radarReflectivityDefault = 'land';

  static const List<String> _radarAntennaTypes = ['generic', 'phased_array'];
  static const String _radarAntennaTypeDefault = 'generic';
  static const double _radarMaxScanMin = 5.0, _radarMaxScanMax = 180.0;

  static const double _speedOfLight = 299792458.0;

  /// טווח גילוי מקסימלי לפי משוואת המכ"ם הסטנדרטית — זהה בדיוק ל-_radar_max_range_m בפייתון.
  static double _radarMaxRangeM(double powerKw, double gainDbi, double freqMhz, double rcsM2, double sensitivityDbm,
      {double lossesDb = _radarSystemLossesDb}) {
    final pt = powerKw * 1000.0;
    final g = pow(10, gainDbi / 10.0);
    final wavelengthM = _speedOfLight / (freqMhz * 1e6);
    final pMin = pow(10, (sensitivityDbm - 30) / 10.0);
    final l = pow(10, lossesDb / 10.0);
    final numerator = pt * (g * g) * (wavelengthM * wavelengthM) * rcsM2;
    final denominator = pow(4 * pi, 3) * pMin * l;
    if (numerator <= 0 || denominator <= 0) return 0.0;
    return pow(numerator / denominator, 0.25).toDouble();
  }

  /// גורם עוצמת "ריבוד" (multipath lobing) — זהה בדיוק ל-_lobing_factor בפייתון.
  static double _lobingFactor(double elevationAngleDeg, double hAntennaM, double wavelengthM, double reflectivity) {
    final thetaRad = elevationAngleDeg * pi / 180;
    final deltaPhi = (4 * pi * hAntennaM * sin(thetaRad)) / wavelengthM;
    final real = 1 + reflectivity * cos(deltaPhi);
    final imag = reflectivity * sin(deltaPhi);
    return sqrt(real * real + imag * imag);
  }

  /// True אם מהירות רדיאלית נתונה תתגלה ע"י מכ"ם דופלר — זהה בדיוק ל-_doppler_detectable בפייתון (radar_physics.py).
  /// מסנן הדופלר חוסם |v|<MDV סביב אפס, ותגובתו מחזורית לפי ה-PRF — לכן אותו חור (±MDV) חוזר סביב כל מהירות
  /// עיוורת n·λ·PRF/2. תוקן 26/11/2026 (החלטת הבעלים, MAPS-GUI_SRS.md FR-D-280): קודם רוחב החור היה 5% מהמהירות
  /// העיוורת וגדל עם n, כך שמ-n≥10 כל מהירות סומנה עיוורת.
  static bool _dopplerDetectable(double radialSpeedMs, double mdvMs, double wavelengthM, double prfHz) {
    if (radialSpeedMs < mdvMs) return false; // בתוך החור סביב אפס — רקע נייח
    final vBlindUnit = wavelengthM * prfHz / 2.0; // מהירות עיוורת בסיסית (n=1)
    if (vBlindUnit <= 0) return true; // מקרה קצה — אין מהירויות עיוורות
    final n = (radialSpeedMs / vBlindUnit).round(); // הכפולה הקרובה ביותר
    if (n >= 1 && (radialSpeedMs - n * vBlindUnit).abs() < mdvMs) return false; // בתוך אותו חור (±MDV) סביב המהירות העיוורת
    return true; // מתגלה
  }

  /// טווח לא-חד-משמעי מקסימלי — זהה בדיוק ל-_max_unambiguous_range_m בפייתון.
  static double _maxUnambiguousRangeM(double prfHz) => _speedOfLight / (2.0 * prfHz);

  /// הפרש הזוויות הקצר ביותר בין שתי מעלות (0-180) — זהה בדיוק ל-_angular_diff_deg בפייתון.
  static double _angularDiffDeg(double a, double b) {
    final d = (a - b).abs() % 360;
    return min(d, 360 - d);
  }

  /// גורם הפסד-סריקה למכ"ם מערך-מופעים — זהה בדיוק ל-_scan_loss_factor בפייתון.
  static double _scanLossFactor(double bearingDeg, double boresightDeg, double maxScanDeg) {
    final scanAngle = _angularDiffDeg(bearingDeg, boresightDeg);
    if (scanAngle > maxScanDeg) return 0.0;
    return sqrt(cos(scanAngle * pi / 180));
  }

  /// מחשב תצפית מכ"ם דופלר מלאה — אותו מבנה בדיוק כמו fetchRadialLos (שלבים 1-5 זהים:
  /// גובה משקיף, בניית כיוונים, צפיפות דגימה, בניית נקודות, שליפת גבהים ב-batches),
  /// ושלב 6 שונה: לכל קרן — חסימת שטח (ratchet) + טווח מכ"ם/ריבוד (תלוי-נקודה) +
  /// דופלר+הפסד-סריקה (תלוי-אזימוט בלבד, קבוע לאורך כל קרן).
  static Future<RadarDopplerResult?> fetchRadarDoppler({
    required LatLng observer,
    required double rangeKm,
    required double minRangeKm,
    required double angleStepDeg,
    required double startBearingDeg,
    required double endBearingDeg,
    required double hAntenna,
    required double ridgeMarginDeg,
    required double verticalCenterDeg,
    required double verticalWidthDeg,
    required double powerKw,
    required double gainDbi,
    required double freqMhz,
    required double rcsM2,
    required double sensitivityDbm,
    required double prfHz,
    required double mdvKt,
    required double targetSpeedKt,
    required double targetHeadingDeg,
    required bool lobingEnabled,
    required String reflectivityKey,
    required String antennaType,
    required double boresightDeg,
    required double maxScanDeg,
    double tgtH = 0.0, // FR-D-304 (אנדרואיד): גובה היעד (מ') — 0 מעל הקרקע = מטרה על הקרקע, בדיוק כמו קודם
    bool tgtMsl = false, // FR-D-304: true = מעל פני הים
    void Function(int done, int total)? onProgress,
    RadialLosCancelToken? cancelToken,
  }) async {
    tgtH = _clampD(tgtH, -500.0, 30000.0); // FR-D-304: צמידה לטווח, כמו בשרת
    rangeKm = _clampD(rangeKm, _radialRangeKmMin, _radialRangeKmMax); // גבולות גיאומטריים גנריים משותפים עם רדיוס-הראייה
    minRangeKm = _clampD(minRangeKm, 0.0, rangeKm);
    angleStepDeg = _clampD(angleStepDeg, _radialAngleStepMin, _radialAngleStepMax);
    ridgeMarginDeg = _clampD(ridgeMarginDeg, _radialRidgeMarginMin, _radialRidgeMarginMax);
    verticalCenterDeg = _clampD(verticalCenterDeg, _radialVCenterMin, _radialVCenterMax);
    verticalWidthDeg = _clampD(verticalWidthDeg, _radialVWidthMin, _radialVWidthMax);
    powerKw = _clampD(powerKw, _radarPowerKwMin, _radarPowerKwMax);
    gainDbi = _clampD(gainDbi, _radarGainDbiMin, _radarGainDbiMax);
    freqMhz = _clampD(freqMhz, _radarFreqMhzMin, _radarFreqMhzMax);
    rcsM2 = _clampD(rcsM2, _radarRcsM2Min, _radarRcsM2Max);
    sensitivityDbm = _clampD(sensitivityDbm, _radarSensitivityDbmMin, _radarSensitivityDbmMax);
    prfHz = _clampD(prfHz, _radarPrfHzMin, _radarPrfHzMax);
    mdvKt = _clampD(mdvKt, _radarMdvKtMin, _radarMdvKtMax);
    targetSpeedKt = _clampD(targetSpeedKt, _radarTargetSpeedKtMin, _radarTargetSpeedKtMax);
    targetHeadingDeg = targetHeadingDeg % 360;
    if (!_radarAntennaTypes.contains(antennaType)) antennaType = _radarAntennaTypeDefault;
    boresightDeg = boresightDeg % 360;
    maxScanDeg = _clampD(maxScanDeg, _radarMaxScanMin, _radarMaxScanMax);
    if (!_radarReflectivity.containsKey(reflectivityKey)) reflectivityKey = _radarReflectivityDefault;

    final rangeM = rangeKm * 1000.0;
    final minRangeM = minRangeKm * 1000.0;
    const distCalc = Distance();

    // שלב 1: גובה המשקיף/אנטנה — בנפרד, נכשל-מהר אם לא זמין
    final obsElevs = await _fetchRadialElevChunk([observer]);
    if (obsElevs.isEmpty || obsElevs[0] == null) {
      throw Exception('לא ניתן לשלוף את גובה המשקיף');
    }
    final observerElev = obsElevs[0]!;
    final hObs = observerElev + hAntenna;

    // שלב 2: פיזיקת מכ"ם/דופלר שלא תלויה בגיאומטריה הספציפית — פעם אחת
    final wavelengthM = _speedOfLight / (freqMhz * 1e6);
    final radarCleanRangeM = _radarMaxRangeM(powerKw, gainDbi, freqMhz, rcsM2, sensitivityDbm);
    final unambigRangeM = _maxUnambiguousRangeM(prfHz);
    final radarCeilingM = min(radarCleanRangeM, unambigRangeM);
    final mdvMs = mdvKt * _ktToMs;
    final targetSpeedMs = targetSpeedKt * _ktToMs;
    final reflectivity = _radarReflectivity[reflectivityKey] ?? _radarReflectivity[_radarReflectivityDefault]!;

    // שלב 3: בניית כיווני הסריקה — תמיכה במגזר חלקי + "עטיפה" מעל 360°/0°
    var span = (endBearingDeg - startBearingDeg) % 360;
    if (span == 0) span = 360;
    final nBearings = max(1, (span / angleStepDeg).round());
    final effectiveStepDeg = span / nBearings;
    final bearings = List<double>.generate(nBearings, (i) => (startBearingDeg + i * effectiveStepDeg) % 360);

    // שלב 4: צפיפות דגימה — אותה נוסחה בדיוק כמו רדיוס-ראייה (קבועים גנריים משותפים)
    final budgetBased = min(20, max(_radialSamplesMin, _radialBaseBudget ~/ nBearings));
    final spacingBased = (rangeKm / _radialTargetSpacingKm).round() + 1; // FR-D-323 (R-08): כל הקרן מ-0, כמו ברדיוס הראייה
    int samplesPerRay = max(_radialSamplesMin, min(_radialSamplesMax, max(budgetBased, spacingBased)));
    if (nBearings * samplesPerRay > _radialMaxTotalPoints) {
      samplesPerRay = max(_radialSamplesMin, _radialMaxTotalPoints ~/ nBearings);
    }

    // שלב 5: בניית נקודות הדגימה + שליפת גבהים ב-batches — זהה לרדיוס-ראייה
    final allPoints = <LatLng>[];
    final allDists = <double>[];
    for (final bearing in bearings) {
      for (int j = 0; j < samplesPerRay; j++) {
        final frac = samplesPerRay > 1 ? j / (samplesPerRay - 1) : 0.0; // החלק היחסי לאורך הקרן
        final dist = frac * rangeM; // FR-D-323 (R-08): מ-0, כדי ששטח באזור העיוור ייכנס לאופק. הטווח המינימלי מוחל בשלב 6
        allPoints.add(dist <= 0 ? observer : distCalc.offset(observer, dist, bearing));
        allDists.add(dist);
      }
    }
    final totalBatches = (allPoints.length / _radialBatchSize).ceil();
    final elevations = List<double?>.filled(allPoints.length, null);
    for (int batchIdx = 0; batchIdx < totalBatches; batchIdx++) {
      if (cancelToken?.isCancelled ?? false) return null;
      if (batchIdx > 0) await Future.delayed(_radialBatchPause);
      final start = batchIdx * _radialBatchSize;
      final end = min(start + _radialBatchSize, allPoints.length);
      final batchElevs = await _fetchRadialElevChunk(allPoints.sublist(start, end));
      for (int k = 0; k < batchElevs.length; k++) {
        elevations[start + k] = batchElevs[k];
      }
      onProgress?.call(batchIdx + 1, totalBatches);
    }

    // שלב 6: פירוק לפי קרן — חסימת שטח (ratchet) + טווח מכ"ם/ריבוד/סריקה (תלוי-נקודה) + דופלר (תלוי-אזימוט)
    final marginSlope = tan(ridgeMarginDeg * pi / 180);
    final vHalf = verticalWidthDeg / 2.0;
    final minAngleSlope = tan((verticalCenterDeg - vHalf) * pi / 180);
    final maxAngleSlope = tan((verticalCenterDeg + vHalf) * pi / 180);
    final rays = <RadarDopplerRay>[];
    int clearCount = 0, dopplerBlockedRays = 0, failedRays = 0;
    for (int rayIdx = 0; rayIdx < nBearings; rayIdx++) {
      final bearing = bearings[rayIdx];
      // מהירות רדיאלית משוערת של המטרה באזימוט הזה — תלויה רק בכיוון (קבועה לאורך כל הקרן)
      final radialSpeedMs = (targetSpeedMs * cos((targetHeadingDeg - bearing) * pi / 180)).abs();
      final dopplerOk = _dopplerDetectable(radialSpeedMs, mdvMs, wavelengthM, prfHz);
      // הפסד-סריקה של מערך-מופעים — קבוע לאורך כל הקרן, כמו הדופלר; 1.0 עבור אנטנה גנרית
      final rayScanLoss = antennaType == 'phased_array' ? _scanLossFactor(bearing, boresightDeg, maxScanDeg) : 1.0;

      final start = rayIdx * samplesPerRay;
      final rayPoints = allPoints.sublist(start, start + samplesPerRay);
      final rayDists = allDists.sublist(start, start + samplesPerRay);
      final rayElevs = elevations.sublist(start, start + samplesPerRay);
      final survivingIdx = <int>[for (int i = 0; i < rayElevs.length; i++) if (rayElevs[i] != null) i];
      final samplesOk = survivingIdx.length;
      final gapIdx = rayElevs.indexWhere((e) => e == null); // FR-D-324 (R-09): הדגימה החסרה הראשונה (-1 = אין)
      final gapM = gapIdx < 0 ? null : rayDists[gapIdx]; // FR-D-324: המרחק שלה
      if (samplesOk < 2) {
        rays.add(RadarDopplerRay(bearingDeg: bearing, radarDistKm: 0.0, point: observer,
            dopplerOk: dopplerOk, blocked: false, unknown: true, ok: false, samplesOk: samplesOk)); // FR-D-324 (D-M7): "לא ידוע" ולא "חסום"
        failedRays++;
        continue;
      }
      final dists = survivingIdx.map((i) => rayDists[i]).toList();
      final elevsOnly = survivingIdx.map((i) => rayElevs[i]!).toList();
      final hOffsets = tgtMsl // FR-D-304: MSL — היסט בכל נקודה = גובה היעד פחות הקרקע שם; AGL — tgtH בכל נקודה (0 = על הקרקע, כמו קודם)
          ? [for (final e in elevsOnly) tgtH - e]
          : List<double>.filled(survivingIdx.length, tgtH);
      final ratchet = _horizonRatchet(dists, elevsOnly, hObs, hOffsets,
          marginSlope: marginSlope, minAngleSlope: minAngleSlope, maxAngleSlope: maxAngleSlope);
      final legacy = !tgtMsl && tgtH == 0.0; // FR-D-304: מטרה על הקרקע — החישוב הקודם בדיוק (מרחק קרקעי, זווית אל הקרקע)

      // הנקודה הרחוקה ביותר שעדיין בטווח המכ"ם ולא חסומה שטח — נבדקות כל הנקודות, לא נעצר בכישלון הראשון
      double radarDistM = 0.0;
      double radarDistAny = 0.0; // FR-D-324 (R-09): קצה הגילוי אילו מתעלמים מהחור בנתונים — להבחנה בין "חסום" ל"לא ידוע"
      LatLng radarPoint = observer;
      for (int i = 0; i < ratchet.length; i++) {
        if (!ratchet[i].visible) continue;
        if (tgtMsl && elevsOnly[i] > tgtH) continue; // FR-D-304: הקרקע מעל היעד — "בתוך ההר", לא גלוי
        final d = dists[i];
        if (d < minRangeM - 1e-6) continue; // FR-D-323 (R-08): בתוך אזור העיוור — בנה את האופק, אבל המכ"ם לא מגלה כאן
        final afterGap = gapM != null && d > gapM; // FR-D-324 (D-M7): אחרי החור בנתונים — הגילוי כאן לא ודאי
        final dz = legacy ? elevsOnly[i] - hObs : elevsOnly[i] + hOffsets[i] - d * d / (2 * 6371000.0) * (1 - 0.13) - hObs; // FR-D-304: הפרש הגובה אל היעד (עם עקמומיות+שבירה)
        final rng = legacy ? d : sqrt(d * d + dz * dz); // FR-D-304: טווח אלכסוני ליעד בגובה; מרחק קרקעי למטרה על הקרקע
        double ceiling;
        if (lobingEnabled) {
          final elevAngleDeg = d > 0 ? atan2(dz, d) * 180 / pi : 90.0; // FR-D-304: זווית העילוי אל היעד
          ceiling = radarCeilingM * _lobingFactor(elevAngleDeg, hAntenna, wavelengthM, reflectivity);
        } else {
          ceiling = radarCeilingM;
        }
        ceiling *= rayScanLoss;
        if (rng <= ceiling) { // FR-D-304: טווח אלכסוני (או מרחק קרקעי, כמו קודם)
          radarDistAny = d; // FR-D-324: נספר גם אחרי החור
          if (!afterGap) { // FR-D-324: קצה הגילוי הוודאי — רק לפני החור
            radarDistM = d;
            radarPoint = rayPoints[survivingIdx[i]];
          }
        }
      }

      final unknown = gapM != null && radarDistAny >= dists.last - 1e-6; // FR-D-324: בלי החור הגילוי היה מגיע לסוף — "לא ידוע"
      final blocked = !unknown && radarDistM < dists.last - 1e-6; // FR-D-324: "חסום" רק כשלא "לא ידוע"
      if (dopplerOk) {
        if (!blocked && !unknown) clearCount++; // FR-D-324: "פנויה" רק בוודאות
      } else {
        dopplerBlockedRays++;
      }
      rays.add(RadarDopplerRay(bearingDeg: bearing, radarDistKm: radarDistM / 1000, point: radarPoint,
          dopplerOk: dopplerOk, blocked: blocked, unknown: unknown, // FR-D-324
          ok: samplesOk == samplesPerRay, samplesOk: samplesOk));
      if (samplesOk != samplesPerRay) failedRays++;
    }

    return RadarDopplerResult(
      observer: observer, observerElev: observerElev, observerH: hObs,
      hAntenna: hAntenna, ridgeMarginDeg: ridgeMarginDeg,
      rangeKm: rangeKm, minRangeKm: minRangeKm, angleStepDeg: effectiveStepDeg,
      verticalCenterDeg: verticalCenterDeg, verticalWidthDeg: verticalWidthDeg,
      startBearingDeg: startBearingDeg, endBearingDeg: endBearingDeg, spanDeg: span,
      nBearings: nBearings, samplesPerRay: samplesPerRay,
      powerKw: powerKw, gainDbi: gainDbi, freqMhz: freqMhz, rcsM2: rcsM2, sensitivityDbm: sensitivityDbm,
      radarCleanRangeKm: radarCleanRangeM / 1000, unambigRangeKm: unambigRangeM / 1000,
      prfHz: prfHz, mdvKt: mdvKt, targetSpeedKt: targetSpeedKt, targetHeadingDeg: targetHeadingDeg,
      lobingEnabled: lobingEnabled, reflectivityKey: reflectivityKey,
      antennaType: antennaType, boresightDeg: boresightDeg, maxScanDeg: maxScanDeg,
      clearCount: clearCount, dopplerBlockedRays: dopplerBlockedRays, failedRays: failedRays, rays: rays,
    );
  }

  /// חתך-צד (פרופיל שטח) לקרן בודדת מתוך תוצאת מכ"ם-דופלר — נקרא בלחיצה על חישור בממשק.
  /// מקביל בדיוק ל-GET /radar_doppler/profile בצד Desktop: מקבל את כל אותם פרמטרים כמו
  /// fetchRadarDoppler ועוד bearingDeg יחיד במקום מגזר שלם, ומחזיר את כל נקודות הדגימה
  /// (לא רק את קודקוד הסיכום) — כדי לצייר אותן ב-_LosProfilePainter הקיים, בלי שינוי.
  /// לא רץ כ-job/batches — קרן בודדת, מהיר כמו fetchLos; נצמד ל-100 דגימות (לא 150) כדי
  /// להישאר בבקשת Open-Meteo אחת פשוטה, בדיוק כמו הפישוט המקביל בצד Desktop.
  static Future<RadarRayProfile> fetchRadarRayProfile({
    required LatLng observer,
    required double bearingDeg,
    required double rangeKm,
    required double minRangeKm,
    required double hAntenna,
    required double ridgeMarginDeg,
    required double verticalCenterDeg,
    required double verticalWidthDeg,
    required double powerKw,
    required double gainDbi,
    required double freqMhz,
    required double rcsM2,
    required double sensitivityDbm,
    required double prfHz,
    required double mdvKt,
    required double targetSpeedKt,
    required double targetHeadingDeg,
    required bool lobingEnabled,
    required String reflectivityKey,
    required String antennaType,
    required double boresightDeg,
    required double maxScanDeg,
  }) async {
    rangeKm = _clampD(rangeKm, _radialRangeKmMin, _radialRangeKmMax);
    minRangeKm = _clampD(minRangeKm, 0.0, rangeKm);
    const distCalc = Distance();
    final rangeM = rangeKm * 1000.0;
    final minRangeM = minRangeKm * 1000.0;

    // שלב 1: גובה המשקיף — בנפרד, נכשל-מהר (כמו fetchRadarDoppler)
    final obsElevs = await _fetchRadialElevChunk([observer]);
    if (obsElevs.isEmpty || obsElevs[0] == null) {
      throw Exception('לא ניתן לשלוף את גובה המשקיף');
    }
    final hObs = obsElevs[0]! + hAntenna;

    // שלב 2: פיזיקה שלא תלויה בנקודת דגימה ספציפית — זהה בדיוק ל-fetchRadarDoppler
    final wavelengthM = _speedOfLight / (freqMhz * 1e6);
    final radarCleanRangeM = _radarMaxRangeM(powerKw, gainDbi, freqMhz, rcsM2, sensitivityDbm);
    final unambigRangeM = _maxUnambiguousRangeM(prfHz);
    final radarCeilingM = min(radarCleanRangeM, unambigRangeM);
    final mdvMs = mdvKt * _ktToMs;
    final targetSpeedMs = targetSpeedKt * _ktToMs;
    final reflectivity = _radarReflectivity[reflectivityKey] ?? _radarReflectivity[_radarReflectivityDefault]!;
    final radialSpeedMs = (targetSpeedMs * cos((targetHeadingDeg - bearingDeg) * pi / 180)).abs();
    final dopplerOk = _dopplerDetectable(radialSpeedMs, mdvMs, wavelengthM, prfHz);
    final rayScanLoss = antennaType == 'phased_array' ? _scanLossFactor(bearingDeg, boresightDeg, maxScanDeg) : 1.0;

    // שלב 3: נקודות הדגימה לאורך הקרן הזו בלבד — נצמד ל-100 (לא 150), בקשה אחת פשוטה
    final spacingBased = (rangeKm / _radialTargetSpacingKm).round() + 1; // FR-D-323 (R-08): כל הקרן מ-0, כמו בסריקה המלאה
    final samples = max(_radialSamplesMin, min(100, max(20, spacingBased)));
    final rayPoints = <LatLng>[];
    final rayDists = <double>[];
    for (int j = 0; j < samples; j++) {
      final frac = samples > 1 ? j / (samples - 1) : 0.0; // החלק היחסי לאורך הקרן
      final dist = frac * rangeM; // FR-D-323 (R-08): מ-0, כדי שהשטח באזור העיוור ייכנס לאופק ולגרף
      rayPoints.add(dist <= 0 ? observer : distCalc.offset(observer, dist, bearingDeg));
      rayDists.add(dist);
    }
    final elevations = await _fetchRadialElevChunk(rayPoints);

    final survivingIdx = <int>[for (int i = 0; i < elevations.length; i++) if (elevations[i] != null) i];
    if (survivingIdx.length < 2) throw Exception('נתוני גובה חסרים לאורך הקרן');
    final dists = survivingIdx.map((i) => rayDists[i]).toList();
    final elevsOnly = survivingIdx.map((i) => elevations[i]!).toList();

    // שלב 4: ratchet + טווח מכ"ם/ריבוד — זהה בדיוק ללולאת fetchRadarDoppler, לקרן אחת בלבד
    final marginSlope = tan(ridgeMarginDeg * pi / 180);
    final vHalf = verticalWidthDeg / 2.0;
    final minAngleSlope = tan((verticalCenterDeg - vHalf) * pi / 180);
    final maxAngleSlope = tan((verticalCenterDeg + vHalf) * pi / 180);
    final hOffsets = List<double>.filled(survivingIdx.length, 0.0);
    final ratchet = _horizonRatchet(dists, elevsOnly, hObs, hOffsets,
        marginSlope: marginSlope, minAngleSlope: minAngleSlope, maxAngleSlope: maxAngleSlope);

    double radarDistM = 0.0;
    for (int i = 0; i < ratchet.length; i++) {
      if (!ratchet[i].visible) continue;
      final d = dists[i];
      if (d < minRangeM - 1e-6) continue; // FR-D-323 (R-08): בתוך אזור העיוור — לא מועמד לקצה הגילוי
      double ceiling;
      if (lobingEnabled) {
        final elevAngleDeg = d > 0 ? atan2(elevsOnly[i] - hObs, d) * 180 / pi : 90.0;
        ceiling = radarCeilingM * _lobingFactor(elevAngleDeg, hAntenna, wavelengthM, reflectivity);
      } else {
        ceiling = radarCeilingM;
      }
      ceiling *= rayScanLoss;
      if (d <= ceiling) radarDistM = d;
    }
    final blocked = radarDistM < dists.last - 1e-6;

    final points = <LosPoint>[
      for (int i = 0; i < ratchet.length; i++)
        LosPoint(
          lat: rayPoints[survivingIdx[i]].latitude, lon: rayPoints[survivingIdx[i]].longitude,
          distKm: ratchet[i].distM / 1000, elevation: ratchet[i].elevation,
          losH: ratchet[i].losH, visible: ratchet[i].visible,
        ),
    ];
    final firstBlockIdx = ratchet.indexWhere((r) => !r.visible && r.distM >= minRangeM - 1e-6); // FR-D-323 (R-08): רק מחוץ לאזור העיוור, כמו ב-Desktop
    return RadarRayProfile(
      bearingDeg: bearingDeg, points: points, totalKm: dists.last / 1000,
      firstBlockKm: firstBlockIdx == -1 ? null : ratchet[firstBlockIdx].distM / 1000,
      radarDistKm: radarDistM / 1000, blocked: blocked, dopplerOk: dopplerOk,
    );
  }

  // מרחק Haversine בין שתי נקודות גיאוגרפיות במטרים
  static double _haversineM(double lat1, double lon1, double lat2, double lon2) {
    const R   = 6371000.0;
    final phi1 = lat1 * pi / 180, phi2 = lat2 * pi / 180;
    final dphi = (lat2 - lat1) * pi / 180, dlam = (lon2 - lon1) * pi / 180;
    final a = sin(dphi/2)*sin(dphi/2) + cos(phi1)*cos(phi2)*sin(dlam/2)*sin(dlam/2);
    return R * 2 * atan2(sqrt(a), sqrt(1-a));
  }

  // אינטרפולציה על קשת גדולה — מחזיר [lat, lon] בשבר frac מהמסלול
  static List<double> _interpolateGC(double lat1, double lon1, double lat2, double lon2, double frac) {
    final f1 = lat1 * pi / 180, l1 = lon1 * pi / 180;
    final f2 = lat2 * pi / 180, l2 = lon2 * pi / 180;
    final d  = 2 * asin(sqrt(pow(sin((f2-f1)/2), 2) + cos(f1)*cos(f2)*pow(sin((l2-l1)/2), 2)));
    if (d < 1e-10) return [lat1, lon1]; // נקודות כמעט זהות — החזר מוצא
    final A  = sin((1 - frac) * d) / sin(d); // משקל נקודת המוצא
    final B  = sin(frac * d)       / sin(d); // משקל נקודת היעד
    final x  = A*cos(f1)*cos(l1) + B*cos(f2)*cos(l2);
    final y  = A*cos(f1)*sin(l1) + B*cos(f2)*sin(l2);
    final z  = A*sin(f1)         + B*sin(f2);
    return [atan2(z, sqrt(x*x + y*y)) * 180 / pi, atan2(y, x) * 180 / pi]; // [lat, lon]
  }

  /// אזימוט (0=צפון, בכיוון השעון, מעלות) מנקודה 1 לנקודה 2 — נוסחת "initial bearing" כדורית
  /// סטנדרטית, זהה בדיוק ל-_bearing_deg ב-weather_server.py (Desktop). חסרה עד כה בקובץ הזה —
  /// יש רק Distance().offset (ההפך: כיוון+מרחק -> יעד), נדרשת כאן לחישוב אזימוט משקיף->נקודת-מסלול.
  static double _bearingDeg(double lat1, double lon1, double lat2, double lon2) {
    final phi1 = lat1 * pi / 180, phi2 = lat2 * pi / 180;
    final dLam = (lon2 - lon1) * pi / 180;
    final x = sin(dLam) * cos(phi2);
    final y = cos(phi1) * sin(phi2) - sin(phi1) * cos(phi2) * cos(dLam);
    return (atan2(x, y) * 180 / pi) % 360;
  }

  // ── פענוח קואורדינטות חופשי ל"מסלול טיסה מותאם" — זהה בהתנהגותו ל-_parseCustomRouteLine
  // ב-MAP.py (Desktop, JS), שני מימושים עצמאיים לאותה לוגיקה בדיוק (עקבי עם שאר הפרויקט —
  // אין שיתוף קוד בין הפלטפורמות). תומך ב-3 פורמטים + גובה אופציונלי בסוף השורה.

  // מפצל שורה לטוקנים לפי פסיקים/רווחים — מחליף פסיקים ברווחים ואז מפצל, מסנן טוקנים ריקים
  static List<String> _splitCoordTokens(String line) {
    return line.replaceAll(',', ' ').split(' ').where((t) => t.isNotEmpty).toList();
  }

  // מפרק טוקן דחוס עם אות-כיוון מובילה (למשל "N3127.551" או "E3359.569") לערך עשרוני —
  // תומך בשתי צורות: (א) דחוס DDMM.mmm/DDDMM.mmm (4-5 ספרות שלמות, כמו "N3127.551")
  // ו-(ב) מעלות עשרוניות ישירות (1-3 ספרות שלמות, כמו "N35.19" = 35.19°) — ההבחנה לפי
  // מספר הספרות השלמות בלבד. נמצא ותוקן (25/08/2026): נתוני אמת מהמשתמש השתמשו בצורה (ב).
  static double? _parseHemisphereToken(String tok, String hemiChars) {
    if (tok.isEmpty || !hemiChars.contains(tok[0])) return null; // האות המובילה לא מתאימה
    final body = tok.substring(1); // כל מה שאחרי אות-הכיוון
    if (body.isEmpty || double.tryParse(body) == null) return null; // חייב להיות מספר תקין
    final dotIdx = body.indexOf('.');
    final intPart = dotIdx == -1 ? body : body.substring(0, dotIdx);
    final fracPart = dotIdx == -1 ? '' : body.substring(dotIdx);
    double val;
    if (intPart.length == 4 || intPart.length == 5) {
      // דחוס: 2 הספרות האחרונות הן תמיד דקות, השאר מעלות
      final degLen = intPart.length - 2;
      final deg = double.parse(intPart.substring(0, degLen));
      final min = double.parse(intPart.substring(degLen) + fracPart);
      val = deg + min / 60;
    } else if (intPart.length >= 1 && intPart.length <= 3) {
      // מעלות עשרוניות ישירות — בלי מבנה DDMM בכלל
      val = double.parse(intPart + fracPart);
    } else {
      return null; // אורך לא-תקין (0 או 6+ ספרות שלמות) — לא פורמט מוכר
    }
    final c = tok[0];
    final negative = c == 'S' || c == 's' || c == 'W' || c == 'w';
    return negative ? -val : val;
  }

  // ניסיון פורמט (1): שני טוקנים דחוסים עם אות-כיוון, בכל סדר + עד טוקן מספרי נוסף אחד = גובה
  static RoutePoint? _tryParseDdmLine(List<String> tokens) {
    double? lat, lon;
    final extra = <double>[];
    for (final t in tokens) {
      final asLat = _parseHemisphereToken(t, 'NSns');
      final asLon = _parseHemisphereToken(t, 'EWew');
      if (asLat != null) {
        lat = asLat;
      } else if (asLon != null) {
        lon = asLon;
      } else if (t.isNotEmpty && double.tryParse(t) != null) {
        extra.add(double.parse(t));
      } else {
        return null; // טוקן לא מזוהה — הפורמט הזה לא מתאים לשורה כולה
      }
    }
    if (lat == null || lon == null || extra.length > 1) return null;
    if (lat.abs() > 90 || lon.abs() > 180) return null; // ערך חסר-פיזיקה — כנראה טעות הקלדה
    return RoutePoint(lat: lat, lng: lon, altM: extra.isNotEmpty ? extra[0] : null);
  }

  // regex יחיד לפורמט (2): מעלות/דקות/שניות עם סמלים (למשל 31°11'24"N 34°48'36"E) —
  // מחרוזת raw משולשת (r'''...''') כי התבנית מכילה גם ' וגם " ממש (סמלי דקות/שניות)
  static final RegExp _dmsRe = RegExp(
    r'''([0-9]{1,3})[°ºo][ ]*([0-9]{1,2})['′][ ]*([0-9]{1,2}(?:[.][0-9]+)?)["″]?[ ]*([NSEWnsew])''',
  );

  static RoutePoint? _tryParseDmsLine(String line) {
    final matches = _dmsRe.allMatches(line).toList();
    if (matches.length != 2) return null; // בדיוק זוג אחד (קו-רוחב+קו-אורך) נדרש
    double? lat, lon;
    for (final m in matches) {
      final deg = double.parse(m.group(1)!);
      final min = double.parse(m.group(2)!);
      final sec = double.parse(m.group(3)!);
      final val = deg + min / 60 + sec / 3600;
      final h = m.group(4)!;
      if (h == 'N' || h == 'n' || h == 'S' || h == 's') {
        lat = (h == 'S' || h == 's') ? -val : val;
      } else {
        lon = (h == 'W' || h == 'w') ? -val : val;
      }
    }
    if (lat == null || lon == null) return null;
    if (lat.abs() > 90 || lon.abs() > 180) return null;
    // בדיקת מספר-גובה שנותר בשורה אחרי הסרת שני ביטויי ה-DMS
    final rest = line.replaceAll(_dmsRe, ' ');
    final restTokens = _splitCoordTokens(rest);
    final alt = (restTokens.length == 1 && double.tryParse(restTokens[0]) != null)
        ? double.parse(restTokens[0])
        : null;
    return RoutePoint(lat: lat, lng: lon, altM: alt);
  }

  // ניסיון פורמט (3): זוג/שלישיית מספרים עשרוניים פשוטים. זיהוי אוטומטי של קו-האורך אם ערך
  // אחד חורג מטווח קו-רוחב (±90) והשני בתוכו; אחרת (עמום) ברירת המחדל: קו-רוחב ואז קו-אורך —
  // עקבי עם שאר האפליקציה (LAT/LON בפאנל המיקום, pinCoordinate וכו').
  static RoutePoint? _tryParseDecimalLine(List<String> tokens) {
    if (tokens.length != 2 && tokens.length != 3) return null;
    for (final t in tokens) {
      if (t.isEmpty || double.tryParse(t) == null) return null;
    }
    final a = double.parse(tokens[0]);
    final b = double.parse(tokens[1]);
    final alt = tokens.length == 3 ? double.parse(tokens[2]) : null;
    if (a.abs() > 90 && b.abs() <= 90) return RoutePoint(lat: b, lng: a, altM: alt);
    if (b.abs() > 90 && a.abs() <= 90) return RoutePoint(lat: a, lng: b, altM: alt);
    // עמום (שני הערכים בטווח ±90) — נמצא ותוקן (28/09/2026): אומת מול נתוני-אמת גיאוגרפיים
    // אמיתיים (אזור אילת/עקבה) שברירת המחדל הנכונה היא **קו-אורך קודם, קו-רוחב אחריו** —
    // הראשון בשורה הוא lng, השני lat (הפוך ממה שהוחלט קודם בשיחה לפי תשובה מילולית).
    if (a.abs() <= 90 && b.abs() <= 90) return RoutePoint(lat: b, lng: a, altM: alt);
    return null; // שני הערכים מעל 90 — אף אחד מהם לא יכול להיות קו-רוחב תקין
  }

  // מנסה את שלושת הפורמטים על שורה נתונה (בלי טיפול בתווית מובילה) — עזר משותף בין
  // הניסיון הרגיל לבין הניסיון השני שמדלג על טוקן ראשון שאינו קואורדינטה (ר' parseCoordLine).
  static RoutePoint? _tryAllCoordFormats(String line) {
    final tokens = _splitCoordTokens(line);
    final ddm = _tryParseDdmLine(tokens);
    if (ddm != null) return ddm;
    final dms = _tryParseDmsLine(line);
    if (dms != null) return dms;
    return _tryParseDecimalLine(tokens);
  }

  static RoutePoint? parseCoordLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return null;
    final direct = _tryAllCoordFormats(trimmed);
    if (direct != null) return direct;
    // נכשל — ייתכן שהטוקן הראשון הוא תווית/שם-נקודה (למשל "C" לפני הקואורדינטה עצמה,
    // כמו בקבצי תכנון-מסלול צבאיים) ולא חלק מהקואורדינטה. מדלגים עליו ומנסים שוב;
    // התווית עצמה לא נשמרת (לפי בחירת המשתמש) — משמשת רק לזיהוי/דילוג.
    final firstSpaceIdx = trimmed.indexOf(' ');
    if (firstSpaceIdx > 0) {
      final rest = trimmed.substring(firstSpaceIdx + 1).trim();
      if (rest.isNotEmpty) return _tryAllCoordFormats(rest);
    }
    return null;
  }

  /// מיפוי גס (חינוכי בלבד, לא נתון הנדסי מדויק) מקידומת קוד ICAO של כלי-הטיס ל-RCS משוער, מ"ר —
  /// זהה בדיוק ל-_rcsForAircraftType ב-MAP.py (Desktop, JS). FR24/OpenSky לא מספקים RCS ישירות
  /// (זה לא שדה שמשודר ע"י מטוסים בכלל) — רק סוג כלי-הטיס, אז מסווגים גס לפי גודל פיזי כללי.
  static double rcsForAircraftType(String? icaoCode) {
    const dflt = 30.0; // ברירת מחדל לסוג לא-מזוהה — "מטוס נוסעים ממוצע" (צר-גוף)
    if (icaoCode == null || icaoCode.isEmpty) return dflt;
    final code = icaoCode.toUpperCase();
    bool has(List<String> prefixes) => prefixes.any(code.startsWith);
    if (has(['B74', 'A38'])) return 150.0; // ג'מבו/ענק (747, A380)
    if (has(['B77', 'B78', 'A33', 'A34', 'A35', 'MD1', 'DC1'])) return 80.0; // רחב-גוף
    if (has(['B73', 'B75', 'B76', 'A31', 'A32', 'MD8', 'MD9'])) return 30.0; // צר-גוף
    if (has(['CRJ', 'E17', 'E19', 'E29', 'SU9', 'AT4', 'AT7', 'DH8', 'F70'])) return 8.0; // אזורי
    if (has(['C1', 'C2', 'C5', 'PA', 'SR2', 'BE', 'DA4'])) return 1.5; // קל-פרטי
    return dflt;
  }

  static const double _routeEvalTargetSpacingKm = 2.0; // מרווח יעד בין נקודות-הערכה עוקבות (בטווח בלבד)
  static const int _routeEvalMaxPoints = 100; // תקרת מספר נקודות-הערכה
  static const int _routeEvalMaxTotalPoints = 4000; // תקרת נקודות-גובה כוללת — כמו _radialMaxTotalPoints
  static const double _routeEvalOutOfRangeMargin = 1.1; // נקודה מעבר לזה * rangeKm מהמשקיף = out_of_range בלי בדיקה
  static const double _routeEvalStepM = 5000.0; // מרווח דגימת-גובה קבוע לאורך כל קרן, כמו fetchLos

  /// מעריך זיהוי מכ"ם-דופלר לכל נקודה (מדוגמת) לאורך מסלול טיסה אמיתי — on-device לגמרי, בלי
  /// שרת. מקביל בדיוק ל-_radar_route_eval_worker ב-weather_server.py (Desktop): בשונה מ-
  /// fetchRadarDoppler (סורק מגזר תיאורטי עם מטרה סינתטית אחידה), כאן לכל נקודת-מסלול יש קרן
  /// נפרדת מהמשקיף (בסגנון fetchLos — יעד יחיד בקצה הרחוק, לא סריקת-אזימוט-קבוע), עם המהירות/
  /// כיוון/גובה האמיתיים שלה. rcsM2 כבר נגזר מראש ע"י הקורא (ר' rcsForAircraftType).
  static Future<RouteEvaluationResult?> fetchRouteEvaluation({
    required LatLng observer,
    required double rangeKm,
    required double minRangeKm,
    required double hAntenna,
    required double ridgeMarginDeg,
    required double powerKw,
    required double gainDbi,
    required double freqMhz,
    required double rcsM2,
    required double sensitivityDbm,
    required double prfHz,
    required double mdvKt,
    required bool lobingEnabled,
    required String reflectivityKey,
    required String antennaType,
    required double boresightDeg,
    required double maxScanDeg,
    required List<FlightTrailPoint> trail,
    required String aircraftLabel,
    double? altOverrideM, // FR-D-304 שלב 2 (אנדרואיד): בדיקת המסלול בגובה שנבחר (מ') — null = גובה המסלול עצמו, כמו קודם
    bool altMsl = true, // FR-D-304: ייחוס הדריסה — true = מעל פני הים, false = מעל הקרקע בכל נקודה
    void Function(int done, int total)? onProgress,
    RadialLosCancelToken? cancelToken,
  }) async {
    if (altOverrideM != null) altOverrideM = _clampD(altOverrideM, -500.0, 30000.0); // FR-D-304: צמידה, כמו בשרת
    rangeKm = _clampD(rangeKm, _radialRangeKmMin, _radialRangeKmMax);
    minRangeKm = _clampD(minRangeKm, 0.0, rangeKm);
    ridgeMarginDeg = _clampD(ridgeMarginDeg, _radialRidgeMarginMin, _radialRidgeMarginMax);
    powerKw = _clampD(powerKw, _radarPowerKwMin, _radarPowerKwMax);
    gainDbi = _clampD(gainDbi, _radarGainDbiMin, _radarGainDbiMax);
    freqMhz = _clampD(freqMhz, _radarFreqMhzMin, _radarFreqMhzMax);
    rcsM2 = _clampD(rcsM2, _radarRcsM2Min, _radarRcsM2Max);
    sensitivityDbm = _clampD(sensitivityDbm, _radarSensitivityDbmMin, _radarSensitivityDbmMax);
    prfHz = _clampD(prfHz, _radarPrfHzMin, _radarPrfHzMax);
    mdvKt = _clampD(mdvKt, _radarMdvKtMin, _radarMdvKtMax);
    if (!_radarAntennaTypes.contains(antennaType)) antennaType = _radarAntennaTypeDefault;
    boresightDeg = boresightDeg % 360;
    maxScanDeg = _clampD(maxScanDeg, _radarMaxScanMin, _radarMaxScanMax);
    if (!_radarReflectivity.containsKey(reflectivityKey)) reflectivityKey = _radarReflectivityDefault;

    // שלב 1: גובה המשקיף — בנפרד, נכשל-מהר אם לא זמין (כמו fetchRadarDoppler)
    final obsElevs = await _fetchRadialElevChunk([observer]);
    if (obsElevs.isEmpty || obsElevs[0] == null) {
      throw Exception('לא ניתן לשלוף את גובה המשקיף');
    }
    final observerElev = obsElevs[0]!;
    final hObs = observerElev + hAntenna;

    // שלב 2: פיזיקה שלא תלויה בנקודה ספציפית — זהה בדיוק ל-fetchRadarDoppler
    final wavelengthM = _speedOfLight / (freqMhz * 1e6);
    final radarCleanRangeM = _radarMaxRangeM(powerKw, gainDbi, freqMhz, rcsM2, sensitivityDbm);
    final unambigRangeM = _maxUnambiguousRangeM(prfHz);
    final radarCeilingM = min(radarCleanRangeM, unambigRangeM);
    final mdvMs = mdvKt * _ktToMs;
    final reflectivity = _radarReflectivity[reflectivityKey] ?? _radarReflectivity[_radarReflectivityDefault]!;
    final marginSlope = tan(ridgeMarginDeg * pi / 180);

    // שלב 3: סינון-מוקדם (out_of_range) + resample חמדני לפי מרחק-לאורך-המסלול (בטווח בלבד)
    final rangeM = rangeKm * 1000.0;
    final outMarginM = rangeM * _routeEvalOutOfRangeMargin;
    final annotated = [
      for (int i = 0; i < trail.length; i++)
        _AnnotatedTrailPoint(trail[i], _haversineM(observer.latitude, observer.longitude, trail[i].lat, trail[i].lng), i),
    ];
    final outOfRange = annotated.where((a) => a.distM > outMarginM).toList();
    final inRange = annotated.where((a) => a.distM <= outMarginM).toList();

    double totalTrackM = 0.0;
    for (int i = 0; i < inRange.length - 1; i++) {
      totalTrackM += _haversineM(inRange[i].tp.lat, inRange[i].tp.lng, inRange[i + 1].tp.lat, inRange[i + 1].tp.lng);
    }
    // מרווח בפועל — לא פחות מהיעד, אך גדל אוטומטית אם המסלול ארוך מדי לתקרת _routeEvalMaxPoints
    final spacingM = max(_routeEvalTargetSpacingKm * 1000.0, totalTrackM / max(1, _routeEvalMaxPoints - 1));

    final evalPoints = <_AnnotatedTrailPoint>[];
    _AnnotatedTrailPoint? last;
    for (final a in inRange) {
      if (last == null || _haversineM(last.tp.lat, last.tp.lng, a.tp.lat, a.tp.lng) >= spacingM) {
        evalPoints.add(a);
        last = a;
      }
    }
    if (inRange.isNotEmpty && (evalPoints.isEmpty || !identical(evalPoints.last, inRange.last))) {
      evalPoints.add(inRange.last); // תמיד כולל את הנקודה האחרונה בטווח, גם אם קרובה לקודמתה
    }

    // שלב 4: בניית קרן דגימת-גובה לכל נקודת-הערכה (משקיף->נקודה, בסגנון fetchLos — _interpolateGC)
    var raysMeta = [
      for (final a in evalPoints) _buildRayMeta(observer, a),
    ];
    // דילול אחיד אם החישוב הכולל חורג מהתקציב — מצמצם מספר נקודות-הערכה, לא צפיפות-קרן בודדת
    final totalNeeded = raysMeta.fold<int>(0, (sum, r) => sum + r.nSamples);
    if (totalNeeded > _routeEvalMaxTotalPoints && raysMeta.length > 2) {
      final keepN = max(2, (raysMeta.length * _routeEvalMaxTotalPoints / totalNeeded).toInt());
      final idxs = <int>{
        for (int i = 0; i < keepN; i++) (i * (raysMeta.length - 1) / max(1, keepN - 1)).round(),
      }.toList()..sort();
      raysMeta = [for (final i in idxs) raysMeta[i]];
    }

    // שלב 5: ריכוז כל נקודות-הדגימה מכל הקרניים לרשימה שטוחה אחת, batching/pause/cancel — כמו fetchRadarDoppler
    final allPoints = <LatLng>[];
    final rayOffsets = <(int, int)>[]; // (start, nSamples) לכל קרן
    for (final r in raysMeta) {
      rayOffsets.add((allPoints.length, r.nSamples));
      allPoints.addAll(r.rayPoints);
    }
    final totalBatches = allPoints.isEmpty ? 0 : (allPoints.length / _radialBatchSize).ceil();
    final elevations = List<double?>.filled(allPoints.length, null);
    for (int batchIdx = 0; batchIdx < totalBatches; batchIdx++) {
      if (cancelToken?.isCancelled ?? false) return null;
      if (batchIdx > 0) await Future.delayed(_radialBatchPause);
      final start = batchIdx * _radialBatchSize;
      final end = min(start + _radialBatchSize, allPoints.length);
      final batchElevs = await _fetchRadialElevChunk(allPoints.sublist(start, end));
      for (int k = 0; k < batchElevs.length; k++) {
        elevations[start + k] = batchElevs[k];
      }
      onProgress?.call(batchIdx + 1, totalBatches);
    }

    // שלב 6: הערכה פר-נקודה — ratchet במצב יעד-יחיד (h_offset רק בנקודה האחרונה, כמו fetchLos) +
    // טווח מכ"ם/ריבוד לפי הגובה האמיתי + דופלר לפי המהירות/כיוון האמיתיים
    FlightTrailPoint? prevTp;
    int detected = 0, dopplerBlind = 0, blockedCnt = 0, outOfRangeCnt = 0;
    int unknownCnt = 0; // FR-D-324 (R-09): נקודות "לא ידוע"
    final results = <RouteEvalPoint>[];
    for (int ri = 0; ri < raysMeta.length; ri++) {
      final r = raysMeta[ri];
      final (start, n) = rayOffsets[ri];
      final tp = r.a.tp;
      final distM = r.a.distM;
      final rayElevs = elevations.sublist(start, start + n);
      if (rayElevs.last == null) { // אין גובה בנקודת המטוס עצמה — אי אפשר לחשב h_offset נכון
        results.add(RouteEvalPoint(lat: tp.lat, lng: tp.lng, altFt: tp.altFt, spdKt: tp.spdKt,
            distKm: distM / 1000, status: 'unknown', reason: 'no_elevation_data')); // FR-D-324 (D-M7): "לא ידוע" (היה 'blocked')
        unknownCnt++; // FR-D-324: נספר בנפרד, לא כחסום
        prevTp = tp;
        continue;
      }
      final survivingIdx = <int>[for (int i = 0; i < rayElevs.length; i++) if (rayElevs[i] != null) i];
      final terrainGap = survivingIdx.length < rayElevs.length; // FR-D-324: חסר גובה לנקודת ביניים — שטח לא ידוע בדרך
      final dists = survivingIdx.map((i) => r.rayDistsM[i]).toList();
      final elevsOnly = survivingIdx.map((i) => rayElevs[i]!).toList();
      final targetTerrainElev = elevsOnly.last; // גובה קרקע בנקודת המטוס עצמה (אושר לא-null למעלה)
      final altM = altOverrideM == null ? (tp.altFt ?? 0) * 0.3048 // גובה MSL אמיתי של המטוס — רגל -> מטר (כמו קודם)
          : (altMsl ? altOverrideM : targetTerrainElev + altOverrideM); // FR-D-304: הגובה שנבחר — MSL קבוע או מעל הקרקע
      final hOffsets = [for (int i = 0; i < survivingIdx.length - 1; i++) 0.0, altM - targetTerrainElev];
      final ratchet = _horizonRatchet(dists, elevsOnly, hObs, hOffsets, marginSlope: marginSlope);
      final visible = ratchet.last.visible && !(altOverrideM != null && altM < targetTerrainElev); // רק נקודת המטוס עצמה קובעת; FR-D-304: בדריסה — יעד מתחת לקרקע לא גלוי

      final bearingToPoint = _bearingDeg(observer.latitude, observer.longitude, tp.lat, tp.lng);
      double? headingDeg = tp.hdDeg;
      if (headingDeg == null && prevTp != null) { // fallback: כיוון-תנועה מהנקודה הקודמת (resampled)
        headingDeg = _bearingDeg(prevTp.lat, prevTp.lng, tp.lat, tp.lng);
      }
      bool dopplerOk;
      if (headingDeg == null) {
        dopplerOk = true; // אין שום מידע לחשב ממנו כיוון — לא "מענישים" את הנקודה על חוסר-נתון
      } else {
        final speedMs = (tp.spdKt ?? 0) * _ktToMs;
        final radialSpeedMs = (speedMs * cos((headingDeg - bearingToPoint) * pi / 180)).abs();
        dopplerOk = _dopplerDetectable(radialSpeedMs, mdvMs, wavelengthM, prfHz);
      }
      final rayScanLoss = antennaType == 'phased_array' ? _scanLossFactor(bearingToPoint, boresightDeg, maxScanDeg) : 1.0;

      double ceiling;
      if (lobingEnabled) {
        final elevAngleDeg = distM > 0 ? atan2(altM - hObs, distM) * 180 / pi : 90.0;
        ceiling = radarCeilingM * _lobingFactor(elevAngleDeg, hAntenna, wavelengthM, reflectivity);
      } else {
        ceiling = radarCeilingM;
      }
      ceiling *= rayScanLoss;

      String status, reason;
      if (!visible) {
        status = 'blocked'; reason = 'terrain';
      } else if ((altOverrideM == null ? distM : sqrt(distM * distM + pow(altM - distM * distM / (2 * 6371000.0) * (1 - 0.13) - hObs, 2))) > ceiling) { // FR-D-304: בדריסה — טווח אלכסוני, כמו בשרת
        status = 'blocked'; reason = 'radar_range';
      } else if (!dopplerOk) {
        status = 'doppler_blind'; reason = 'doppler';
      } else {
        status = 'detected'; reason = 'ok';
      }
      if (terrainGap && (status == 'detected' || status == 'doppler_blind')) { // FR-D-324 (D-M7): לא נחסם מסיבה ידועה, אבל חסר שטח בדרך
        status = 'unknown'; reason = 'no_elevation_data'; // FR-D-324: "לא ידוע" במקום "מזוהה"
      }
      switch (status) {
        case 'detected': detected++; break;
        case 'doppler_blind': dopplerBlind++; break;
        case 'unknown': unknownCnt++; break; // FR-D-324: ספירה נפרדת
        default: blockedCnt++;
      }
      results.add(RouteEvalPoint(lat: tp.lat, lng: tp.lng, altFt: tp.altFt, spdKt: tp.spdKt,
          distKm: distM / 1000, status: status, reason: reason));
      prevTp = tp;
    }

    for (final a in outOfRange) { // נוספים בסוף — ימוינו יחד עם results לפי orig_idx מיד אחר-כך
      results.add(RouteEvalPoint(lat: a.tp.lat, lng: a.tp.lng, altFt: a.tp.altFt, spdKt: a.tp.spdKt,
          distKm: a.distM / 1000, status: 'out_of_range', reason: 'out_of_range'));
      outOfRangeCnt++;
    }
    // משחזר סדר כרונולוגי מקורי — נדרש כי results נבנה משני מקורות (evalPoints ואז outOfRange) בנפרד.
    // orig_idx לא נשמר ישירות ב-RouteEvalPoint (המודל לא זקוק לו אחרי המיון), אז ממיינים דרך אינדקס-עזר.
    final origIdxByResult = <int>[
      for (final r in raysMeta) r.a.origIdx,
      for (final a in outOfRange) a.origIdx,
    ];
    final order = List<int>.generate(results.length, (i) => i)..sort((x, y) => origIdxByResult[x].compareTo(origIdxByResult[y]));
    final sortedResults = [for (final i in order) results[i]];

    return RouteEvaluationResult(
      observer: observer, observerElev: observerElev, observerH: hObs, rangeKm: rangeKm,
      points: sortedResults, detectedCount: detected, dopplerBlindCount: dopplerBlind,
      blockedCount: blockedCnt, outOfRangeCount: outOfRangeCnt,
      unknownCount: unknownCnt, // FR-D-324
      pointsEvaluated: evalPoints.length, pointsTotal: trail.length,
      rcsUsed: rcsM2, aircraftLabel: aircraftLabel,
    );
  }

  static _RayMeta _buildRayMeta(LatLng observer, _AnnotatedTrailPoint a) {
    final tp = a.tp;
    final distM = a.distM;
    final nSamples = max(2, min(100, (distM / _routeEvalStepM).toInt() + 1));
    final rayPoints = <LatLng>[];
    final rayDistsM = <double>[];
    for (int j = 0; j < nSamples; j++) {
      final frac = nSamples > 1 ? j / (nSamples - 1) : 0.0;
      final ll = _interpolateGC(observer.latitude, observer.longitude, tp.lat, tp.lng, frac);
      rayPoints.add(LatLng(ll[0], ll[1]));
      rayDistsM.add(frac * distM);
    }
    return _RayMeta(a, nSamples, rayPoints, rayDistsM);
  }

  static Future<Map<String, dynamic>> fetchPointWeather({
    required double lat, required double lon,
  }) async {
    final uri = Uri.parse(
      '$_forecastBase?latitude=$lat&longitude=$lon'
      '&current=temperature_2m,relative_humidity_2m,wind_speed_10m,weather_code&timezone=auto',
    );
    final data = await _getJson(uri, timeout: const Duration(seconds: 20), errorLabel: 'Weather API error') as Map<String, dynamic>;
    final current = data['current'] as Map<String, dynamic>;
    return {
      'temp': current['temperature_2m'],
      'humidity': current['relative_humidity_2m'],
      'wind': current['wind_speed_10m'],
      'code': current['weather_code'],
    };
  }

  // ── שכבת "אזורי פעילות רחפנים (NOTAM)" — מקביל ל-notam_drones.py בגרסת הדסקטופ ──
  // brin.iaa.gov.il הוא אתר ציבורי (רשות שדות התעופה) שנגיש ישירות מהמכשיר —
  // בשונה מ-FlightServer, אין כאן תלות ברשת ה-WiFi המקומית של הדסקטופ.
  // חשוב — סמנטיקה: "UAS/UAV ACT WILL TAKE PLACE... CLSD FM GND UP TO Xft" מתארת
  // פעילות רחפנים *מאושרת של מפעיל אחר* שסוגרת את המרחב לתעבורה אחרת — זה *לא*
  // "מותר לך לטוס כאן". השכבה היא כלי הימנעות/מודעות בלבד.
  static const _notamUrl = 'https://brin.iaa.gov.il/aeroinfo/AeroInfo.aspx?msgType=Notam';

  // קואורדינטת DMS דחוסה — נתמכים שני סדרי-טוקנים אמיתיים שנצפו ב-NOTAM: "ספרות-ואז-אות-כיוון"
  // (315907.32N0345601.24E, הנפוץ) ו"אות-כיוון-ואז-ספרות" (N314945E0345822, נצפה בפוליגונים
  // כמו LATRUN/OR-AKIVA — לפני התיקון הזה הם נפלו ל"טקסט בלבד" כי הפורמט לא זוהה כלל).
  // שניות עשרוניות (`.32`) נתמכות בשני הפורמטים — נצפו ב-NOTAM-ים אחרים (מנופי בנייה).
  static const _coordPattern =
      r'(?:\d{2}\d{2}\d{2}(?:\.\d+)?[NS]\d{3}\d{2}\d{2}(?:\.\d+)?[EW]'
      r'|[NS]\d{2}\d{2}\d{2}(?:\.\d+)?[EW]\d{3}\d{2}\d{2}(?:\.\d+)?)';
  static final _coordRe = RegExp(_coordPattern); // לאיתור כל הקואורדינטות בטקסט חופשי (לפוליגונים) — allMatches
  // פירוק בפועל לפי הפורמט הספציפי שהתקבל — נבדק ב-_coordToLatLng אחרי שהתאמה נמצאה
  static final _coordSuffixRe = RegExp(r'^(\d{2})(\d{2})(\d{2}(?:\.\d+)?)([NS])(\d{3})(\d{2})(\d{2}(?:\.\d+)?)([EW])$');
  static final _coordPrefixRe = RegExp(r'^([NS])(\d{2})(\d{2})(\d{2}(?:\.\d+)?)([EW])(\d{3})(\d{2})(\d{2}(?:\.\d+)?)$');
  // תבנית אזור מעגלי, למשל "0.3NM RADIUS CENTERED ON PSN 314643N0350539E" — נתמכות 3 יחידות
  // מרחק אמיתיות שנצפו ב-NOTAM (NM/KM/M, ר' _unitToMeters למטה); הקואורדינטה יכולה להיות
  // בכל אחד משני הפורמטים הנתמכים (ר' _coordPattern למעלה). (?:\S+\s+){0,4}? מאפשר עד 4
  // מילים בין RADIUS ל-CENTERED (למשל "RADIUS SEMI-CIRCLE TO EAST CENTERED", נצפה בפועל).
  static final _radiusRe = RegExp(
    r'(\d+(?:\.\d+)?)\s*(NM|KM|M)\s+RADIUS\s+(?:\S+\s+){0,4}?CENTERED\s+ON\s+PSN\s+(' + _coordPattern + r')',
    caseSensitive: false,
  );
  static const _unitToMeters = {'NM': 1852.0, 'KM': 1000.0, 'M': 1.0}; // גורם המרה לכל יחידת רדיוס נתמכת
  // משפט הגובה — מ"FM" (התחלה: GND או גובה) עד "UP TO ..." ועד לנקודה הבאה
  static final _altSentenceRe = RegExp(r'FM\s+(?:GND|[\d,]+\s*FT)\s+UP\s+TO[^.]*', caseSensitive: false);
  static final _notamIdRe = RegExp(r'class="NotamID">\s*([^<\n]+?)\s*</td>');   // תא הטבלה עם מספר ה-NOTAM
  static final _locationRe = RegExp(r'class="Location">\s*([^<\n]+?)\s*</td>'); // תא הטבלה עם קוד ה-ICAO
  static final _msgTextRe = RegExp(r'class="MsgText">\s*([^<]*?)\s*</td>');     // שורת טקסט אחת מתוך כמה

  /// ממיר קואורדינטת DMS דחוסה (בכל אחד משני הפורמטים הנתמכים) לנקודת LatLng עשרונית,
  /// או null אם אף פורמט לא תואם. מנסה קודם את הפורמט הנפוץ (ספרות ואז אות-כיוון), ואם
  /// לא תואם — את הפורמט ההפוך (אות-כיוון ואז ספרות), שנצפה בפועל בכמה NOTAM-ים של פוליגונים.
  static LatLng? _coordToLatLng(String coord) {
    var m = _coordSuffixRe.firstMatch(coord); // פורמט 1: 315907N0345601E (הנפוץ)
    String latD, latM, latS, ns, lonD, lonM, lonS, ew;
    if (m != null) {
      latD = m.group(1)!; latM = m.group(2)!; latS = m.group(3)!; ns = m.group(4)!;
      lonD = m.group(5)!; lonM = m.group(6)!; lonS = m.group(7)!; ew = m.group(8)!;
    } else {
      m = _coordPrefixRe.firstMatch(coord); // פורמט 2: N315907E0345601 (הפוך)
      if (m == null) return null; // אף אחד משני הפורמטים לא תואם — הקורא מסנן null בעצמו
      ns = m.group(1)!; latD = m.group(2)!; latM = m.group(3)!; latS = m.group(4)!;
      ew = m.group(5)!; lonD = m.group(6)!; lonM = m.group(7)!; lonS = m.group(8)!;
    }
    // double.parse תומך גם בשניות עשרוניות (למשל "07.32"), לא רק int
    var lat = double.parse(latD) + double.parse(latM) / 60 + double.parse(latS) / 3600; // מעלות + דקות/60 + שניות/3600
    var lon = double.parse(lonD) + double.parse(lonM) / 60 + double.parse(lonS) / 3600;
    if (ns == 'S') lat = -lat; // דרום = ערך שלילי
    if (ew == 'W') lon = -lon; // מערב = ערך שלילי
    return LatLng(lat, lon);
  }

  /// מזהה מעגל ("X NM RADIUS CENTERED ON PSN ...") או פוליגון (3+ קואורדינטות בטקסט).
  /// מחזיר null אם לא נמצאה גיאומטריה ניתנת לזיהוי — הרשומה תידלג במקום להיכשל.
  static ({UasNotamGeometryType type, LatLng? center, double? radiusM, List<LatLng> points})? _extractGeometry(
      String text) {
    final radiusMatch = _radiusRe.firstMatch(text); // קודם בודקים מעגל — יותר ספציפי מפוליגון
    if (radiusMatch != null) {
      final center = _coordToLatLng(radiusMatch.group(3)!); // קבוצה 3 = הקואורדינטה (1=מספר, 2=יחידה)
      if (center != null) {
        final unit = radiusMatch.group(2)!.toUpperCase();
        return (
          type: UasNotamGeometryType.circle,
          center: center,
          radiusM: double.parse(radiusMatch.group(1)!) * _unitToMeters[unit]!, // המרה ליחידה שנתפסה בפועל
          points: const <LatLng>[],
        );
      }
    }
    final coords = _coordRe
        .allMatches(text)
        .map((m) => _coordToLatLng(m.group(0)!))
        .whereType<LatLng>()
        .toList();
    if (coords.length >= 3) {
      return (type: UasNotamGeometryType.polygon, center: null, radiusM: null, points: coords);
    }
    return null; // אין מספיק מידע גיאומטרי בטקסט
  }

  static String _extractAltitudeText(String text) {
    final m = _altSentenceRe.firstMatch(text);
    return m?.group(0)?.trim() ?? '';
  }

  /// מפצל את ה-HTML לבלוקים לפי divMainInfo_ (רשומת NOTAM אחת לכל בלוק) ומחלץ
  /// מכל בלוק: מזהה NOTAM, מיקום ICAO, וטקסט ההודעה המלא (מחובר מכל שורות ה-MsgText).
  static List<({String id, String icao, String text})> _parseNotamBlocks(String html) {
    final starts = RegExp(r'<div id="divMainInfo_').allMatches(html).map((m) => m.start).toList();
    final notams = <({String id, String icao, String text})>[];
    for (int i = 0; i < starts.length; i++) {
      final end = i + 1 < starts.length ? starts[i + 1] : html.length;
      final block = html.substring(starts[i], end);
      final idMatch = _notamIdRe.firstMatch(block);
      final locMatch = _locationRe.firstMatch(block);
      if (idMatch == null || locMatch == null) continue; // בלוק שלא בפורמט הצפוי — מדלגים
      final msgParts = _msgTextRe
          .allMatches(block)
          .map((m) => m.group(1)!.trim())
          .where((p) => p.isNotEmpty);
      final fullText = msgParts.join(' '); // חיבור כל שורות הטקסט לרצף אחד — כולל קואורדינטות שנחתכו על פני כמה שורות
      notams.add((id: idMatch.group(1)!.trim(), icao: locMatch.group(1)!.trim(), text: fullText));
    }
    return notams;
  }

  // FR-D-322: כמה פריטי NOTAM בטעינה האחרונה לא התאימו לאף קטגוריה ולכן לא הוצגו.
  // שדה סטטי כדי לא לשנות את חתימת fetchUasNotamZones; נקרא מ-MapState אחרי הטעינה
  static int lastNotamUnclassified = 0;

  static Future<List<UasNotamZone>> fetchUasNotamZones() async {
    lastNotamUnclassified = 0; // FR-D-322: איפוס המונה לפני כל טעינה חדשה
    final resp = await http
        .get(Uri.parse(_notamUrl), headers: {'User-Agent': 'Mozilla/5.0'}) // UA דפדפן — נדרש כדי לעבור את הגנת ה-WAF של האתר
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) throw Exception('שגיאת שרת NOTAM ${resp.statusCode}');

    final notams = _parseNotamBlocks(resp.body);
    final zones = <UasNotamZone>[];
    for (final n in notams) {
      final categories = classifyNotam(n.text); // התאמה ל-0 או יותר מ-7 הקטגוריות (ר' data/notam_categories.dart)
      if (categories.isEmpty) {
        lastNotamUnclassified++; // FR-D-322: סופרים פריט שלא סווג, כדי לדווח עליו למשתמש
        continue; // לא תואם אף קטגוריה רלוונטית — לא נכלל בשכבה
      }
      final geo = _extractGeometry(n.text);
      if (geo == null) continue; // רשומה רלוונטית, אבל בלי גיאומטריה ניתנת לחילוץ מהטקסט
      final altText = _extractAltitudeText(n.text);
      zones.add(UasNotamZone(
        id: n.id,
        icao: n.icao,
        text: n.text,
        altitudeText: altText,
        categories: categories, // רשימת id-ים — שימוש בסינון/צביעה לפי קטגוריה בצד הלקוח
        hebrewGloss: renderHebrewGloss(n.text), // תרגום גס — תמיד לצד המקור האנגלי, לא במקומו
        altitudeGloss: renderHebrewGloss(altText),
        geometryType: geo.type,
        center: geo.center,
        radiusM: geo.radiusM,
        points: geo.points,
      ));
    }
    return zones;
  }
}
