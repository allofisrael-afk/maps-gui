// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
import 'dart:async';
import 'dart:convert'; // jsonEncode/jsonDecode ל"עמדות שמורות" (אחסון מקומי, ר' saveStation/loadStations)
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart'; // נדרש עבור Color בפלטת צבעי LOS
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/grid_point.dart';
import '../models/los_session.dart'; // מודל סשן קו ראייה
import '../models/radial_los_result.dart'; // מודל תוצאת רדיוס-ראייה רדיאלי
import '../models/radar_doppler_result.dart'; // מודל תוצאת תצפית מכ"ם דופלר
import '../models/flight_trail_point.dart'; // נקודת מסלול טיסה עם טלמטריה — להערכת מסלול מול מכ"ם-דופלר
import '../models/route_evaluation_result.dart'; // תוצאת הערכת מסלול טיסה מול מכ"ם-דופלר
import '../models/route_point.dart'; // נקודה ב"מסלול טיסה מותאם" — {lat, lng, altM אופציונלי}
import '../models/uas_notam_zone.dart'; // מודל אזור NOTAM לרחפנים
import '../services/api_service.dart'; // גם geocodeCity() -> CityResult, בשימוש מוסק (inferred) ללא ייבוא ישיר
import '../utils/heat_image.dart';

// Flight state
class FlightData {
  final List<LatLng> path;
  final LatLng? current;
  final String callsign;
  final String info;
  // trail/aircraftIcao נוספו (24/08/2026) — טלמטריה מלאה (גובה/מהירות/כיוון) לכל נקודה + סוג
  // כלי-הטיס, לצד path/current הקיימים — לשימוש בהערכת מסלול טיסה מול מכ"ם-דופלר בלבד
  final List<FlightTrailPoint> trail;
  final String? aircraftIcao;
  const FlightData({
    required this.path, required this.current, required this.callsign, this.info = '',
    this.trail = const [], this.aircraftIcao,
  });
}

enum DisplayMode { heat, grid, dots }
enum LayerType { none, elevation, temperature }

// ערך יחיד במחסנית ה-Undo/Redo — ר' MapState.pushUndo/performUndo/performRedo
class _UndoEntry {
  final String label;
  final Function() restore; // מבצע את השחזור, ומחזיר Function() הפוך (לכיוון הנגדי)
  _UndoEntry(this.label, this.restore);
}

class MapState extends ChangeNotifier {
  MapState() { _loadHistory(); }

  // ── מנוע Undo/Redo גנרי — פורט של אותו מנגנון בדיוק מ-MAP.py (Desktop), ר' MAPS-GUI_SRS.md §3.20 ──
  // כל ערך במחסנית הוא label+restore; restore() מבצע את השחזור בפועל ומחזיר closure הפוך
  // (אותו רעיון סימטרי בדיוק כמו _makeValueRestore ב-JS) — לכן אין הבחנה בין "פונקציית undo"
  // ל"פונקציית redo", אותו מנגנון משרת את שניהם.
  final List<_UndoEntry> _undoStack = [];
  final List<_UndoEntry> _redoStack = [];
  static const int _undoMax = 50;
  bool _isRestoringUndo = false; // מונע משחזור פעולה עצמה להירשם כפעולה חדשה (היה גורם ללולאה אינסופית)

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  bool get isRestoringUndo => _isRestoringUndo; // נצרך ע"י ווידג'טים (למשל FocusNode בפאנלים) שצריכים למנוע רישום כפול
  String? get undoLabel => _undoStack.isEmpty ? null : _undoStack.last.label;
  String? get redoLabel => _redoStack.isEmpty ? null : _redoStack.last.label;

  void pushUndo(String label, Function() restoreFn) {
    if (_isRestoringUndo) return; // שחזור בעיצומו — לא נרשם כפעולה חדשה
    _undoStack.add(_UndoEntry(label, restoreFn));
    if (_undoStack.length > _undoMax) _undoStack.removeAt(0);
    _redoStack.clear(); // פעולה חדשה מבטלת את כל היסטוריית ה-Redo הישנה — תואם התנהגות סטנדרטית
    notifyListeners();
  }

  void performUndo() {
    if (_undoStack.isEmpty || _isRestoringUndo) return;
    final entry = _undoStack.removeLast();
    _isRestoringUndo = true;
    Function() forward;
    try {
      forward = entry.restore() as Function();
    } finally {
      _isRestoringUndo = false;
    }
    _redoStack.add(_UndoEntry(entry.label, forward));
    notifyListeners();
  }

  void performRedo() {
    if (_redoStack.isEmpty || _isRestoringUndo) return;
    final entry = _redoStack.removeLast();
    _isRestoringUndo = true;
    Function() backward;
    try {
      backward = entry.restore() as Function();
    } finally {
      _isRestoringUndo = false;
    }
    _undoStack.add(_UndoEntry(entry.label, backward));
    notifyListeners();
  }

  // גרסה גנרית ל"הצבה" מלאה (למשל לחיצה על המפה שממקמת/מחליפה משקיף) —
  // אם אין ערך קודם (null) קוראת ל-clearFn (מחזירה למצב "אין עדיין הצבה")
  Function() makePlacementRestore<T>(
      void Function(T) placeFn, void Function() clearFn, T? Function() getFn, T? targetOrNull) {
    return () {
      final current = getFn();
      if (targetOrNull != null) {
        placeFn(targetOrNull);
      } else {
        clearFn();
      }
      return makePlacementRestore<T>(placeFn, clearFn, getFn, current);
    };
  }

  // גרסה גנרית ל"תיבת-סימון לוגית" — בוליאני שנקבע ע"י פונקציית toggle קיימת, לא setter ישיר
  Function() makeSimpleToggleRestore(void Function() toggleFn, bool Function() getFn, bool targetBool) {
    return () {
      final current = getFn();
      if (current != targetBool) toggleFn();
      return makeSimpleToggleRestore(toggleFn, getFn, current);
    };
  }

  static const int _maxHistoryItems = 10; // תואם למגבלת ההיסטוריה בגרסת הדסקטופ

  List<String> citySearchHistory = [];
  List<String> flightHistory = [];

  // טעינת היסטוריית חיפושים שנשמרה מהפעלות קודמות (SharedPreferences — מקביל ל-QSettings בדסקטופ)
  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    citySearchHistory = prefs.getStringList('city_search_history') ?? [];
    flightHistory = prefs.getStringList('flight_history') ?? [];
    notifyListeners();
  }

  Future<void> _pushHistory(String key, List<String> list, String value) async {
    list.remove(value);
    list.insert(0, value);
    if (list.length > _maxHistoryItems) list.removeRange(_maxHistoryItems, list.length);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(key, list);
  }

  LatLng? selectionStart;
  LatLng? selectionEnd;

  List<GridPoint> elevPoints = [];
  Uint8List? elevHeatBytes;
  DisplayMode elevMode = DisplayMode.heat;
  bool elevLoading = false;
  String? elevError;

  List<GridPoint> tempPoints = [];
  Uint8List? tempHeatBytes;
  DisplayMode tempMode = DisplayMode.heat;
  bool tempLoading = false;
  String? tempError;

  LayerType activeLayer = LayerType.none;

  // Pinned markers
  List<LatLng> pinnedPoints = [];
  LatLng? lastPinnedPoint;

  void pinCoordinate(double lat, double lon) {
    final p = LatLng(lat, lon);
    pinnedPoints = [...pinnedPoints, p];
    lastPinnedPoint = p;
    notifyListeners();
  }

  void clearPinnedPoints() {
    pinnedPoints = [];
    lastPinnedPoint = null;
    notifyListeners();
  }

  void consumeLastPinned() { lastPinnedPoint = null; }

  // Device location
  bool locationLoading = false;
  String? locationError;
  // המיקום העצמי (GPS) האחרון שאותר בהצלחה — בניגוד ל-lastPinnedPoint (שנצרך/מתאפס
  // מיד ע"י map_screen.dart לצורך קפיצת מצלמה), זה נשאר זמין כדי שכלים שמופעלים
  // מאוחר יותר (כמו מכ"ם-דופלר) יוכלו להשתמש בו כמשקיף אוטומטית. מתאפס רק באיפוס מפה מלא.
  LatLng? lastSelfLocation;

  // מחזיר את הקואורדינטה שנמצאה (או null בכישלון) — כדי שהקורא (למשל שדות LAT/LON
  // בפאנל המיקום) יוכל להציג אותה ישירות, בלי תלות בטריגר lastPinnedPoint המשותף
  // (שגם דקירה ידנית מפעילה, ונצרך/מתאפס בנפרד ע"י map_screen.dart לצורך קפיצת מצלמה).
  Future<LatLng?> goToMyLocation() async {
    locationLoading = true; locationError = null; notifyListeners();
    LatLng? result; // הערך שיוחזר לקורא — נשאר null אם קרתה שגיאה
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) throw Exception('שירות המיקום כבוי במכשיר');
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) throw Exception('הרשאת מיקום נדחתה');
      }
      if (perm == LocationPermission.deniedForever) throw Exception('הרשאת מיקום חסומה — אפשר בהגדרות');
      final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high));
      pinCoordinate(pos.latitude, pos.longitude); // מוסיף סיכה על המפה ומפעיל קפיצת מצלמה, כרגיל
      result = LatLng(pos.latitude, pos.longitude); // נשמר להחזרה — עותק עצמאי, לא מושפע מצריכת lastPinnedPoint
      lastSelfLocation = result; // נשמר לשימוש מאוחר יותר ע"י כלים כמו מכ"ם-דופלר
    } catch (e) {
      locationError = e.toString().replaceFirst('Exception: ', '');
    }
    locationLoading = false; notifyListeners();
    return result;
  }

  // Flight
  FlightData? flightData;
  bool flightLoading = false;
  String? flightError;
  LatLng? flightFocusPoint; // טריגר לקפיצת מפה — מתאפס לאחר צריכה

  Future<void> loadFlight(String callsign) async {
    flightLoading = true; flightError = null; notifyListeners();
    try {
      final result = await ApiService.fetchFlightTrack(callsign);
      flightData = FlightData(path: result.path, current: result.current, callsign: result.callsign, info: result.info,
          trail: result.trail, aircraftIcao: result.aircraftIcao);
      flightFocusPoint = result.current ?? (result.path.isNotEmpty ? result.path.last : null);
      clearRouteEval();  // מסלול טיסה חדש נטען — הערכת המסלול הקודמת (אם הייתה) כבר לא רלוונטית
      unawaited(_pushHistory('flight_history', flightHistory, result.callsign));
      // נקודה בודדת = נמצא בפיד הרדאר אך אין מסלול זמין; מציגים מיקום + הסבר
      if (result.path.length == 1) flightError = 'מיקום נוכחי בלבד — אין מסלול זמין לטיסה $callsign';
    } catch (e) {
      flightError = e.toString().replaceFirst('Exception: ', '');
      flightData = null;
    }
    flightLoading = false; notifyListeners();
  }

  void consumeFlightFocus() { flightFocusPoint = null; }
  void clearFlight() { flightData = null; flightError = null; flightFocusPoint = null; notifyListeners(); }

  // ── חיפוש עיר ────────────────────────────────────────────────────────────
  bool citySearchLoading = false;
  String? citySearchError;
  LatLngBounds? cityBounds;   // תיבה מלבנית — לקפיצת מצלמה, ול-fallback אם אין גבול אמיתי
  List<List<LatLng>> cityBoundaryRings = []; // גבול העיר בפועל (OSM) — ריק אם לא זמין
  LatLng? cityFocusPoint;     // טריגר חד-פעמי לקפיצת מפה, מתאפס לאחר צריכה

  Future<void> searchCity(String name) async {
    if (name.trim().isEmpty) return;
    citySearchLoading = true; citySearchError = null; notifyListeners();
    try {
      final result = await ApiService.geocodeCity(name.trim());
      cityBounds = result.bounds;
      cityBoundaryRings = result.boundaryRings;
      cityFocusPoint = result.center;
      unawaited(_pushHistory('city_search_history', citySearchHistory, name.trim()));
    } catch (e) {
      citySearchError = e.toString().replaceFirst('Exception: ', '');
    }
    citySearchLoading = false; notifyListeners();
  }

  void consumeCityFocus() { cityFocusPoint = null; }
  void clearCitySearch() { cityBounds = null; cityBoundaryRings = []; citySearchError = null; notifyListeners(); }

  Map<String, dynamic>? weatherData;
  LatLng? weatherPoint;
  bool weatherLoading = false;

  String tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  String tileAttribution = '© OpenStreetMap contributors';

  void setTileLayer({required String url, required String attribution}) {
    tileUrl = url; tileAttribution = attribution; notifyListeners();
  }

  void startSelection(LatLng point) { selectionStart = point; selectionEnd = null; notifyListeners(); }
  void updateSelection(LatLng point) { selectionEnd = point; notifyListeners(); }
  void clearSelection() { selectionStart = null; selectionEnd = null; notifyListeners(); }

  void resetForNewSelection() {
    selectionStart = null; selectionEnd = null;
    elevPoints = []; elevHeatBytes = null; elevError = null;
    tempPoints = []; tempHeatBytes = null; tempError = null;
    activeLayer = LayerType.none;
    notifyListeners();
  }

  LatLngBounds? get selectionBounds {
    if (selectionStart == null || selectionEnd == null) return null;
    return LatLngBounds(
      LatLng(selectionStart!.latitude < selectionEnd!.latitude ? selectionStart!.latitude : selectionEnd!.latitude,
             selectionStart!.longitude < selectionEnd!.longitude ? selectionStart!.longitude : selectionEnd!.longitude),
      LatLng(selectionStart!.latitude > selectionEnd!.latitude ? selectionStart!.latitude : selectionEnd!.latitude,
             selectionStart!.longitude > selectionEnd!.longitude ? selectionStart!.longitude : selectionEnd!.longitude),
    );
  }

  Future<void> loadElevation() async {
    final bounds = selectionBounds;
    if (bounds == null) return;
    if (elevPoints.isNotEmpty) {
      activeLayer = LayerType.elevation;
      notifyListeners();
      return;
    }
    elevLoading = true; elevError = null; notifyListeners();
    try {
      elevPoints = await ApiService.fetchElevationGrid(
        swLat: bounds.south, swLon: bounds.west, neLat: bounds.north, neLon: bounds.east,
      );
      elevHeatBytes = await renderHeatImage(elevPoints);
      activeLayer = LayerType.elevation;
    } catch (e) { elevError = e.toString(); }
    finally { elevLoading = false; notifyListeners(); }
  }

  void setElevMode(DisplayMode mode) { elevMode = mode; notifyListeners(); }
  void clearElevation() { elevPoints = []; elevHeatBytes = null; elevError = null; if (activeLayer == LayerType.elevation) activeLayer = LayerType.none; notifyListeners(); }

  Future<void> loadTemperature() async {
    final bounds = selectionBounds;
    if (bounds == null) return;
    if (tempPoints.isNotEmpty) {
      activeLayer = LayerType.temperature;
      notifyListeners();
      return;
    }
    tempLoading = true; tempError = null; notifyListeners();
    try {
      tempPoints = await ApiService.fetchTemperatureGrid(
        swLat: bounds.south, swLon: bounds.west, neLat: bounds.north, neLon: bounds.east,
      );
      tempHeatBytes = await renderHeatImage(tempPoints);
      activeLayer = LayerType.temperature;
    } catch (e) { tempError = e.toString(); }
    finally { tempLoading = false; notifyListeners(); }
  }

  void setTempMode(DisplayMode mode) { tempMode = mode; notifyListeners(); }
  void clearTemperature() { tempPoints = []; tempHeatBytes = null; tempError = null; if (activeLayer == LayerType.temperature) activeLayer = LayerType.none; notifyListeners(); }

  // ── בחירת נקודות חום ידנית ─────────────────────────────────────────────────
  // שכבת חום נפרדת מהטמפרטורה מבוססת-האזור: המשתמש מוסיף נקודות בלחיצה על המפה,
  // ללא קריאת שרת כלל — רינדור ויזואלי בלבד (מקביל ל-heatmapData/Leaflet.heat בדסקטופ)
  bool manualHeatMode = false;
  List<LatLng> manualHeatPoints = [];
  Uint8List? manualHeatImageBytes;
  LatLngBounds? manualHeatBounds;

  void toggleManualHeatMode() {
    manualHeatMode = !manualHeatMode; // כיבוי לא מוחק נקודות קיימות — מקביל ל-toggleLosMode
    notifyListeners();
  }

  Future<void> addManualHeatPoint(LatLng p) async {
    manualHeatPoints = [...manualHeatPoints, p];
    final res = await renderScatterHeatImage(manualHeatPoints);
    manualHeatImageBytes = res.bytes;
    manualHeatBounds = res.bounds;
    notifyListeners();
  }

  void clearManualHeatPoints() {
    manualHeatPoints = [];
    manualHeatImageBytes = null;
    manualHeatBounds = null;
    notifyListeners();
  }

  // נקודת גובה שנבחרה בלחיצה
  GridPoint? tappedElevPoint;
  LatLng?   tappedElevLatLng;

  void tapElevation(LatLng point) {
    if (elevPoints.isEmpty) return;
    GridPoint? nearest;
    double minDist = double.infinity;
    for (final p in elevPoints) {
      final d = (p.lat - point.latitude) * (p.lat - point.latitude) +
                (p.lon - point.longitude) * (p.lon - point.longitude);
      if (d < minDist) { minDist = d; nearest = p; }
    }
    tappedElevPoint  = nearest;
    tappedElevLatLng = point;
    notifyListeners();
  }

  void closeElevTap() { tappedElevPoint = null; tappedElevLatLng = null; notifyListeners(); }

  Future<void> fetchWeather(LatLng point) async {
    weatherLoading = true; weatherData = null; weatherPoint = point; notifyListeners();
    try { weatherData = await ApiService.fetchPointWeather(lat: point.latitude, lon: point.longitude); }
    catch (_) { weatherData = null; }
    finally { weatherLoading = false; notifyListeners(); }
  }

  void closeWeather() { weatherData = null; weatherPoint = null; notifyListeners(); }

  // ── כלי מדידה ──
  bool rulerMode = false;
  List<LatLng> rulerPoints = [];
  double rulerTotalMeters = 0.0;

  void toggleRuler() {
    rulerMode = !rulerMode;
    if (!rulerMode) { rulerPoints = []; rulerTotalMeters = 0; }
    notifyListeners();
  }

  void addRulerPoint(LatLng p) {
    if (rulerPoints.isNotEmpty) {
      rulerTotalMeters += _haversine(rulerPoints.last, p);
    }
    rulerPoints = [...rulerPoints, p];
    notifyListeners();
  }

  void clearRuler() {
    rulerPoints = []; rulerTotalMeters = 0; rulerMode = false; notifyListeners();
  }

  static double _haversine(LatLng p1, LatLng p2) {
    const R = 6371000.0;
    final phi1 = p1.latitude  * pi / 180;
    final phi2 = p2.latitude  * pi / 180;
    final dphi = (p2.latitude  - p1.latitude)  * pi / 180;
    final dlam = (p2.longitude - p1.longitude) * pi / 180;
    final a = sin(dphi/2)*sin(dphi/2) + cos(phi1)*cos(phi2)*sin(dlam/2)*sin(dlam/2);
    return R * 2 * atan2(sqrt(a), sqrt(1-a));
  }

  // ── כלי קווי ראייה (LOS) ────────────────────────────────────────────────────

  // פלטת צבעים: כל סשן LOS חדש מקבל צבע אחר כדי להבחין בין הקווים
  static const List<Color> _losPalette = [
    Color(0xFF4488FF), // כחול
    Color(0xFFFFAA00), // כתום
    Color(0xFFCC44FF), // סגול
    Color(0xFF00CCCC), // טורקיז
    Color(0xFFFF4488), // ורוד
    Color(0xFF88FF44), // ירוק-צהוב
  ];

  bool losMode = false;          // האם מצב LOS פעיל ומחכה ללחיצות המשתמש
  List<LosSession> losSessions = []; // כל הסשנים הפעילים עם פרופיל מחושב
  LatLng? losCurObs;             // נקודת תצפית זמנית לפני בחירת נקודת יעד
  bool losLoading = false;       // האם יש בקשת LOS פעילה בעיבוד ברקע
  String? losError;              // הודעת שגיאה מהבקשה האחרונה
  double losObsH = 11.0;         // FR-D-288: גובה הצופה (מ' מעל הקרקע) — 11 כמו קודם; מכ"ם פעיל ומחובר קובע = גובה האנטנה
  // FR-D-290: גובה בחינה, יחידות, ייחוס, מרווח רכס וגזרה לקו הראייה (ברירות המחדל = ההתנהגות הקודמת)
  double losTgtH = 0.0;          // גובה הבחינה של היעד (ביחידה שנבחרה)
  String losTgtUnit = 'm';       // 'm' / 'ft' / 'kft' (אלפי רגל)
  String losTgtRef = 'agl';      // 'agl' (מעל הקרקע) / 'msl' (מעל פני הים)
  double losMarginDeg = 0.0;     // מרווח רכס (°)
  double losSecStart = 0.0, losSecEnd = 360.0; // גזרה (0–360 = בלי הגבלה)

  /// FR-D-290: המרה למטרים — מטר / רגל / א"ר (אלפי רגל).
  static double heightM(double v, String unit) => unit == 'kft' ? v * 304.8 : (unit == 'ft' ? v * 0.3048 : v);

  /// FR-D-290: תיאור גובה בחינה, למשל "32 א"ר (9754 מ') מעל פני הים".
  static String heightText(double v, String unit, String ref) {
    const names = {'m': " מ'", 'ft': ' רגל', 'kft': ' א"ר'}; // שמות היחידות
    final vs = v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v'; // בלי ".0"
    return '$vs${names[unit] ?? ''}${unit != 'm' ? ' (${heightM(v, unit).round()} מ\')' : ''}${ref == 'msl' ? ' מעל פני הים' : ' מעל הקרקע'}';
  }

  /// FR-D-290: האם אזימוט בתוך גזרה (גם כשהיא עוברת דרך הצפון); רוחב 0 = מעגל מלא.
  static bool inSector(double brg, double start, double end) {
    final span = ((end - start) % 360 + 360) % 360; if (span == 0) return true; // מעגל מלא
    return ((brg - start) % 360 + 360) % 360 <= span; // בתוך הגזרה
  }

  // הפעל או כבה את מצב LOS
  void toggleLosMode() {
    losMode = !losMode;          // הפוך בין מצב פעיל לכבוי
    if (!losMode) losCurObs = null; // בעת כיבוי: נקה נקודת תצפית ממתינה
    notifyListeners();
  }

  // שמור נקודת תצפית (לחיצה ראשונה) — הכלי ממתין לנקודת יעד
  void setLosObserver(LatLng p) {
    losCurObs = p;               // שמור נקודת התצפית עד לבחירת היעד
    notifyListeners();
  }

  // חשב קו ראייה (לחיצה שנייה) — שלח בקשה לשרת ושמור תוצאה
  /// radar (FR-D-288): מגבלות המכ"ם הפעיל (מ-RadarTrackController.losSnapshot) — אם קיים, נכתבת לסשן שורת מגבלות
  Future<void> runLos(LatLng tgt, {Map<String, dynamic>? radar}) async {
    final obs = losCurObs;
    if (obs == null) return;     // חובה שיהיה מוצא — אחרת בטל
    losCurObs = null;            // אפס מיד כדי שהכלי יהיה מוכן לסשן הבא
    final sIdx = losSessions.length + 1; // מספר סידורי: הסשן הבא ברצף
    final color = _losPalette[(sIdx - 1) % _losPalette.length]; // בחר צבע מהפלטה
    losLoading = true; losError = null; notifyListeners();
    final tgtM = heightM(losTgtH, losTgtUnit); // FR-D-290: גובה הבחינה במטרים
    try {
      final r = await ApiService.fetchLos( // שליחת בקשת LOS לשרת
        lat1: obs.latitude,  lon1: obs.longitude,
        lat2: tgt.latitude,  lon2: tgt.longitude,
        obsH: losObsH, // FR-D-288: גובה הצופה (11 כברירת מחדל — אותה התנהגות כמו קודם)
        tgtH: tgtM, tgtMsl: losTgtRef == 'msl', marginDeg: losMarginDeg, // FR-D-290: גובה בחינה, ייחוס ומרווח רכס
      );
      final tgtAbs = r.points.isEmpty ? 0.0 : (losTgtRef == 'msl' ? tgtM : r.points.last.elevation + tgtM); // FR-D-290: גובה היעד מעל פני הים
      final tail = ' | גובה בחינה ${heightText(losTgtH, losTgtUnit, losTgtRef)}${losMarginDeg != 0 ? ' · מרווח רכס ${losMarginDeg.toStringAsFixed(1)}°' : ''}'; // FR-D-290
      final session = LosSession(
        obs: obs, tgt: tgt, points: r.points, color: color,
        idx: sIdx, totalKm: r.totalKm,
        firstBlockKm: r.firstBlockKm, allVisible: r.allVisible,
        radarLimits: r.points.isEmpty ? null : losLimitsText(radar, obs, tgt, r.totalKm, r.points.first.losH, tgtAbs, losSecStart, losSecEnd, tail), // FR-D-288/290
      );
      losSessions = [...losSessions, session]; // הוסף סשן חדש לרשימה הפעילה
    } catch (e) {
      losError = e.toString().replaceFirst('Exception: ', ''); // שגיאת שרת — הצג למשתמש
    } finally {
      losLoading = false; notifyListeners(); // מובטח תמיד לאפס — גם במקרה חריג לא-צפוי
    }
  }

  /// FR-D-288: שורת מגבלות המכ"ם לצמד קו-ראייה — בסקטור? בטווח? מעל הטווח המינימלי? בשדה האנכי? (זהה לדסקטופ:
  /// _rsLosLimitsText). obsAbs/tgtAbs — גבהים מעל פני הים; עקמומיות עם אותו מקדם שבירה כמו המנוע (0.13)
  static String? losLimitsText(Map<String, dynamic>? r, LatLng obs, LatLng tgt, double km, double obsAbs, double tgtAbs,
      [double secStart = 0, double secEnd = 360, String tail = '']) { // FR-D-290: גזרה + גובה בחינה/מרווח רכס
    final parts = <String>[]; // החלקים
    const dc = Distance(); final brg = (dc.bearing(obs, tgt) + 360) % 360; // כיוון ליעד
    final hasSec = ((secEnd - secStart) % 360 + 360) % 360 != 0; // הוגדרה גזרה (לא 360°)
    if (hasSec) { // FR-D-290: גזרת המכ"ם שהמשתמש הגדיר — גם בלי מכ"ם פעיל
      parts.add(inSector(brg, secStart, secEnd) ? 'בגזרה ✔' : 'מחוץ לגזרה ✖ (${brg.toStringAsFixed(0)}°)');
    }
    if (r == null) return (hasSec || tail.isNotEmpty) ? '📐 ${parts.isEmpty ? 'ללא מכ"ם' : parts.join(' · ')}$tail' : null; // ידני
    if (!hasSec && r['antenna'] == 'phased_array') { // מערך מופע בלי גזרה — סקטור לפי כיוון הפנים
      final off = (((brg - (r['boresight'] as double) + 540) % 360) - 180).abs(); // סטייה מכיוון הפנים
      parts.add(off <= (r['maxScan'] as double) ? 'בסקטור ✔' : 'מחוץ לסקטור ✖ (${off.toStringAsFixed(0)}°)');
    }
    parts.add(km <= (r['range'] as double) ? 'בטווח ✔' : 'מעבר לטווח ✖ (${km.toStringAsFixed(2)} > ${r['range']} ק"מ)'); // טווח
    if (km < (r['minRange'] as double)) parts.add('בתוך הטווח המינימלי ✖'); // אזור מת
    final dM = km * 1000, drop = dM * dM / (2 * 6371000) * (1 - 0.13); // עקמומיות פחות שבירה
    final el = atan2((tgtAbs - obsAbs) - drop, max(dM, 1.0)) * 180 / pi; // זווית העילוי ליעד
    final vc = r['vc'] as double, vw = r['vw'] as double; // שדה אנכי
    parts.add(el >= vc - vw / 2 && el <= vc + vw / 2 ? 'עילוי ${el.toStringAsFixed(1)}° בשדה ✔' : 'עילוי ${el.toStringAsFixed(1)}° מחוץ לשדה האנכי ✖');
    return '📡 ${r['label']}: ${parts.join(' · ')}$tail'; // השורה (+ גובה הבחינה ומרווח הרכס, FR-D-290)
  }

  // מחק סשן LOS בודד לפי מספר סידורי
  void removeLosSession(int idx) {
    losSessions = losSessions.where((s) => s.idx != idx).toList(); // סנן את הסשן הנבחר
    notifyListeners();
  }

  // סגור הודעת שגיאה בלבד — ללא מחיקת סשנים או כיבוי מצב LOS
  void clearLosError() { losError = null; notifyListeners(); }

  // נקה את כל קווי הראייה וחזור למצב ברירת מחדל
  void clearLosMap() {
    losSessions = [];    // מחק את כל הסשנים הפעילים
    losCurObs   = null;  // אפס נקודת תצפית ממתינה
    losMode     = false; // כבה מצב LOS
    losError    = null;  // נקה הודעת שגיאה
    notifyListeners();
  }

  // ── רדיוס-ראייה רדיאלי (Viewshed מכומת) — כלי נפרד מ-LOS, פוליגון גבול-ראייה יחיד ──
  // מקביל ל-RadialLosControl בצד Desktop (MAP.py) — כאן כולו on-device, בלי job בצד שרת
  // (אין שרת מקומי ב-Android בכלל, כמו LOS הרגיל). ר' ApiService.fetchRadialLos לאלגוריתם.
  bool radialLosMode = false;          // האם מצב הצבת תצפית לרדיוס-ראייה פעיל
  LatLng? radialLosObs;                // נקודת התצפית הנוכחית — null אם לא הוצבה עדיין
  // שדות הפרמטרים — ברירות מחדל זהות ל-Desktop (RadialLosControl)
  double radialRangeKm = 5.0;
  double radialMinRangeKm = 0.0; // FR-D-318 (R-07): ברירת מחדל 0. היה 5.0, זהה לטווח, ולכן הרצועה הנבדקת הייתה ברוחב אפס
  double radialAngleStepDeg = 10.0;
  double radialStartBearingDeg = 315.0; // מגזר 90° סביב צפון כברירת מחדל — לא מעגל מלא חופף (שתי ידיות נפרדות)
  double radialEndBearingDeg = 45.0;
  double radialObsH = 11.0;
  double radialTgtH = 0.0;
  double radialRidgeMarginDeg = 0.0;
  double radialVCenterDeg = 0.0;       // מרכז שדה-הראייה האנכי (0=אופקי) — "מכ"ם תצפית" רעיוני, לא כלי אמיתי
  double radialVWidthDeg = 4.0;        // רוחב שדה-הראייה האנכי הכולל (±2° מהמרכז)
  String radialTgtUnit = 'm';          // FR-D-290: יחידות גובה הבחינה — 'm' / 'ft' / 'kft'
  String radialTgtRef = 'agl';         // FR-D-290: ייחוס — 'agl' (כמו קודם) / 'msl'
  String? radialLosError;
  RadialLosResult? radialLosResult;    // FR-D-309: תוצאת החישוב הנבחר — הסיכום והידיות (כל החישובים המוצגים מצוירים במפה)
  final List<DopplerRun> radialRuns = []; // FR-D-309: חישובי רדיוס הראייה — כמה במקביל, כמו בדסקטופ
  int _radialSeq = 0; // FR-D-309: מספר רץ לשם החישוב
  DopplerRun? radialSel; // FR-D-309: החישוב הנבחר
  bool get radialLosLoading => radialRuns.any((r) => r.running); // FR-D-309: יש חישוב שרץ

  // הפעל/כבה מצב רדיוס-ראייה — לא מחשב שום דבר, רק מכין את המפה ללחיצה הבאה
  void toggleRadialLosMode() {
    radialLosMode = !radialLosMode;
    if (!radialLosMode) clearRadialLosResult(); // כיבוי הכלי מנקה גם משקיף/תוצאה קודמים — לא נשאר "יתום" על המפה
    notifyListeners();
  }

  // עדכון כללי לאחד משדות הפרמטרים הרדיאליים מתוך פאנל ה-UI (עריכת שדה מספר ידנית) —
  // מתודה גנרית אחת במקום 10 setters כמעט-זהים; notifyListeners מוגן ולא ניתן לקריאה ישירה מבחוץ
  void updateRadialLosParam(void Function() mutate) {
    mutate();
    notifyListeners();
  }

  /// FR-D-288: מונה החלות מבחוץ (מכ"ם פעיל) — פאנל רדיוס הראייה מסנכרן את כל שדות הטקסט שלו כשהוא משתנה
  int radialParamsEpoch = 0;

  /// FR-D-288: החלת שדות על רדיוס הראייה מבחוץ (מהמכ"ם הפעיל) — כמו updateRadialLosParam, ובנוסף מקדם את המונה
  void applyRadialParams(void Function() mutate) {
    mutate(); // השינוי
    radialParamsEpoch++; // סימן לפאנל
    notifyListeners(); // ציור מחדש
  }

  // הצבת/הזזת נקודת המשקיף (לחיצה על המפה) — לא מפעילה חישוב, רק תצוגה מקדימה (מטופלת ב-UI לפי השדות)
  void setRadialLosObserver(LatLng p) {
    final prevObs = radialLosObs; // מיקום קודם (או null) — נשמר להיסטוריית Undo לפני הניקוי
    radialLosError = null;      // FR-D-309: הצבת משקיף חדש לא מבטלת חישובים שרצים ולא מוחקת תוצאות
    radialLosObs = p;
    notifyListeners();
    if (!_isRestoringUndo) {
      pushUndo('רדיוס ראייה: מיקום משקיף', makePlacementRestore<LatLng>(
          setRadialLosObserver, clearRadialLosResult, () => radialLosObs, prevObs));
    }
  }

  // גרירת ידית אזימוט-התחלה על המפה — קובעת גם זווית (רק לידית הזו) וגם טווח (משותף לשתי הידיות)
  void updateRadialLosStartFromDrag(LatLng draggedPoint) {
    if (radialLosObs == null) return;
    const distCalc = Distance();
    radialStartBearingDeg = distCalc.bearing(radialLosObs!, draggedPoint);
    radialRangeKm = distCalc.distance(radialLosObs!, draggedPoint) / 1000; // מרחק משותף — מעדכן את שני הצדדים
    notifyListeners();
  }

  // גרירת ידית אזימוט-סיום על המפה — אותו עיקרון בדיוק כמו ידית ההתחלה
  void updateRadialLosEndFromDrag(LatLng draggedPoint) {
    if (radialLosObs == null) return;
    const distCalc = Distance();
    radialEndBearingDeg = distCalc.bearing(radialLosObs!, draggedPoint);
    radialRangeKm = distCalc.distance(radialLosObs!, draggedPoint) / 1000;
    notifyListeners();
  }

  // מפעיל את החישוב האמיתי — נקרא רק בלחיצה מפורשת על "הפעל חישוב", לא אוטומטית בהצבת משקיף/גרירה.
  // FR-D-309: בלי חסימה בזמן חישוב — כל לחיצה מוסיפה חישוב לרשימה, והקודמים ממשיכים לרוץ
  Future<void> runRadialLos() async {
    if (radialLosObs == null) return; // אין משקיף
    radialLosError = null; // ניקוי הודעה קודמת
    final obs = radialLosObs!; // המשקיף ברגע ההרצה
    final h = '${_fmtNum(radialTgtH)}${_unitLbl[radialTgtUnit] ?? ''} ${radialTgtRef == 'msl' ? 'MSL' : 'AGL'}'; // גובה הבחינה לשם החישוב
    final run = DopplerRun(n: ++_radialSeq, kind: 'radial', // חישוב חדש
        label: '#$_radialSeq · ${_hhmm()} · ${_fmtNum(radialRangeKm)} ק"מ · ${_fmtNum(radialStartBearingDeg)}°–${_fmtNum(radialEndBearingDeg)}° · $h'); // שם עם הגובה, כמו בדסקטופ
    radialRuns.add(run); notifyListeners(); // לרשימה
    try {
      final result = await ApiService.fetchRadialLos(
        observer: obs,
        rangeKm: radialRangeKm, minRangeKm: radialMinRangeKm, angleStepDeg: radialAngleStepDeg,
        startBearingDeg: radialStartBearingDeg, endBearingDeg: radialEndBearingDeg,
        obsH: radialObsH, tgtH: heightM(radialTgtH, radialTgtUnit), ridgeMarginDeg: radialRidgeMarginDeg, // FR-D-290: גובה הבחינה במטרים
        verticalCenterDeg: radialVCenterDeg, verticalWidthDeg: radialVWidthDeg,
        tgtMsl: radialTgtRef == 'msl', // FR-D-290: ייחוס הגובה
        onProgress: (done, total) { run.done = done; run.total = total; notifyListeners(); }, // FR-D-309: התקדמות בשורה של החישוב
        cancelToken: run.token,
      );
      if (run.token.isCancelled || !radialRuns.contains(run)) { run.status = 'cancelled'; notifyListeners(); return; } // בוטל/הוסר — לא מציג תוצאה
      run.radial = result; run.status = 'done'; // התוצאה
      selectRadialRun(run); // הנבחר — הסיכום והידיות עוברים אליו
      if (!_isRestoringUndo) pushUndo('רדיוס ראייה: הפעלת חישוב', _radialRunUndo(run, true)); // Undo מסתיר רק את החישוב הזה
    } catch (e) {
      run.status = 'error'; run.error = e.toString().replaceFirst('Exception: ', ''); // FR-D-309: השגיאה בשורה של החישוב
    }
    notifyListeners(); // ציור
  }

  Function() _radialRunUndo(DopplerRun run, bool present) => () { // FR-D-309: Undo/Redo — מסתיר/מחזיר חישוב אחד
    run.undone = present; // present=true → מסתירים
    if (present && radialSel == run) { radialSel = null; radialLosResult = null; } // לא נבחר יותר
    notifyListeners(); // ציור
    return _radialRunUndo(run, !present); // הכיוון ההפוך
  };

  void selectRadialRun(DopplerRun run) { radialSel = run; radialLosResult = run.radial; notifyListeners(); } // FR-D-309: בחירת חישוב — הסיכום והידיות

  void cancelRadialRun(DopplerRun run) { run.token.cancel(); if (run.running) run.status = 'cancelled'; notifyListeners(); } // FR-D-309: ביטול אחד — האחרים ממשיכים

  void removeRadialRun(DopplerRun run) { // FR-D-309: הסרה מהרשימה ומהמפה
    run.token.cancel(); radialRuns.remove(run); // ביטול והסרה
    if (radialSel == run) { // הוסר הנבחר
      radialSel = null; radialLosResult = null; // ניקוי
      final next = radialRuns.where((r) => r.status == 'done' && !r.undone).toList(); // האחרון שהסתיים
      if (next.isNotEmpty) selectRadialRun(next.last); // נבחר במקומו
    }
    notifyListeners(); // ציור
  }

  // FR-D-309: עוצר את כל החישובים שעוד רצים (בלי למחוק תוצאות)
  void cancelRadialLos() {
    for (final r in radialRuns) { if (r.running) { r.token.cancel(); r.status = 'cancelled'; } } // רק מה שרץ
    notifyListeners();
  }

  // ניקוי מלא — נקרא מ-resetMap וגם בהצבת משקיף חדש/כיבוי הכלי (לא נערמות תוצאות ישנות)
  void clearRadialLosResult() {
    for (final r in radialRuns) { r.token.cancel(); } // FR-D-309: ניקוי מלא — כל החישובים
    radialRuns.clear(); radialSel = null; // הרשימה
    radialLosObs = null;
    radialLosResult = null;
    radialLosError = null;
    notifyListeners();
  }

  // ── תצפית מכ"ם דופלר (רעיוני/חינוכי) — כלי שלישי, נפרד. מקביל ל-RadarDopplerControl בצד ──
  // Desktop, כאן כולו on-device (בלי שרת), אותו מבנה בדיוק כמו רדיוס-הראייה למעלה.
  bool radarMode = false;
  LatLng? radarObs;
  // גיאומטריה — ברירות מחדל זהות ל-Desktop (RadarDopplerControl)
  double radarRangeKm = 50.0;             // שונה מרדיוס-הראייה (5) — מכ"ם טיפוסי סורק רחוק יותר
  double radarMinRangeKm = 1.0;
  double radarAngleStepDeg = 10.0;
  double radarStartBearingDeg = 315.0;
  double radarEndBearingDeg = 45.0;
  double radarHAntenna = 15.0;
  double radarRidgeMarginDeg = 0.0;
  double radarVCenterDeg = 0.0;
  double radarVWidthDeg = 10.0;           // רחב יותר מרדיוס-הראייה (4°) — טיפוסי יותר לאנטנת חיפוש
  // משוואת מכ"ם
  double radarPowerKw = 100.0;
  double radarGainDbi = 30.0;
  double radarFreqMhz = 3000.0;           // ברירת מחדל S-band
  double radarSensitivityDbm = -100.0;
  double radarRcsM2 = 2.0;                // ברירת מחדל "מטוס קל"
  // דופלר
  double radarPrfHz = 1000.0;
  double radarMdvKt = 20.0;
  double radarTargetSpeedKt = 250.0;
  double radarTargetHeadingDeg = 0.0;
  // תפוצה
  bool radarLobingEnabled = false;
  String radarReflectivity = 'land';
  // סוג אנטנה
  String radarAntennaType = 'generic';    // 'generic' | 'phased_array'
  double radarBoresightDeg = 0.0;
  double radarMaxScanDeg = 60.0;
  // מצב ריצה/תוצאה
  String? radarError;
  RadarDopplerResult? radarResult; // FR-D-304 (אנדרואיד): התוצאה של חישוב הסריקה הנבחר ברשימה (לפרופיל, לידיות ולשורת הסיכום)
  // FR-D-304 (אנדרואיד): כמה חישובים במקביל — סריקות (גובה לכל חישוב) והערכות מסלול, כל אחד בשורה ובשכבה משלו
  final List<DopplerRun> dopplerRuns = []; // הרשימה
  int _dopplerSeq = 0; // מספר רץ לשמות
  DopplerRun? dopplerSel; // החישוב הנבחר (הסיכום, הפרופיל, הלחיצה על קרן/קטע)
  String radarTgtHeightsText = ''; // FR-D-304: גבהי בחינה — אחד או כמה מופרדים בפסיק; ריק = 0 (מטרה על הקרקע)
  String radarTgtUnit = 'm'; // FR-D-304: יחידות — 'm' / 'ft' / 'kft'
  String radarTgtRef = 'agl'; // FR-D-304: ייחוס — 'agl' / 'msl'
  String radarHdgSrc = 'field'; // FR-D-304: מקור כיוון המטרה — 'field' / 'custom' (מסלול מתוכנן) / 'fr24'
  String routeEvalSrc = 'fr24'; // FR-D-304 שלב 2: מסלול להערכה — 'fr24' / 'custom'
  bool get radarLoading => dopplerRuns.any((r) => r.kind == 'scan' && r.running); // FR-D-304: יש סריקה שרצה (תאימות לקוד קיים)

  void toggleRadarMode() {
    radarMode = !radarMode;
    // כיבוי/צמצום הפאנל בלבד — לא מוחק את התוצאה מהמפה (משקיף/פוליגון/חישורים/חתך-צד פתוח).
    // רק עוצר job שעדיין רץ ברקע, אם יש. תוצאה חדשה נמחקת רק בהצבת משקיף חדש בפועל
    // (setRadarObserver) או באיפוס מפה מלא — לא בכיבוי הפאנל עצמו. אותו תיקון בדיוק כמו
    // ב-Desktop (toggleRadarDoppler ב-MAP.py, ר' MAPS-GUI_SRS.md FR-D-194).
    if (!radarMode) {
      cancelRadarDoppler();
    } else if (radarObs == null && lastSelfLocation != null) {
      // אם כבר אותרה קודם מיקום עצמי (GPS) ועדיין אין משקיף — משתמש בה ישירות
      // כמשקיף, בלי לחייב הצבעה חוזרת על המפה (ר' דיווח משתמש: "בחרתי מיקום עצמי...
      // בחרתי מכ"ם דופלר... המתין לבחירת מיקום עמדה חדש").
      setRadarObserver(lastSelfLocation!);
    }
    notifyListeners();
  }

  void updateRadarParam(void Function() mutate) {
    mutate();
    notifyListeners();
  }

  /// FR-D-286: מונה טעינות פרופיל — פאנל הדופלר משווה אותו ומסנכרן את כל שדות הטקסט שלו כשהוא משתנה
  int radarParamsEpoch = 0;

  /// FR-D-286: החלת פרופיל שלם על פרמטרי המכ"ם (מבחוץ, מבקר בדיקת המעקב) — כמו updateRadarParam, ובנוסף מקדם
  /// את המונה כדי שפאנל הדופלר ירענן את כל השדות (ולא רק טווח/אזימוטים כמו בגרירה)
  void applyRadarParams(void Function() mutate) {
    mutate(); // השינוי
    radarParamsEpoch++; // סימן לפאנל: כל השדות השתנו
    notifyListeners(); // ציור מחדש
  }

  void setRadarObserver(LatLng p) {
    final prevObs = radarObs; // מיקום קודם (או null) — נשמר להיסטוריית Undo לפני הניקוי
    radarError = null; // FR-D-304: הצבת צופה חדש לא מבטלת חישובים שרצים ולא מוחקת תוצאות (כמה חישובים במקביל)
    radarObs = p;
    notifyListeners();
    if (!_isRestoringUndo) {
      pushUndo('מכ"ם דופלר: מיקום משקיף', makePlacementRestore<LatLng>(
          setRadarObserver, clearRadarDopplerResult, () => radarObs, prevObs));
    }
  }

  void updateRadarStartFromDrag(LatLng draggedPoint) {
    if (radarObs == null) return;
    const distCalc = Distance();
    radarStartBearingDeg = distCalc.bearing(radarObs!, draggedPoint);
    radarRangeKm = distCalc.distance(radarObs!, draggedPoint) / 1000;
    notifyListeners();
  }

  void updateRadarEndFromDrag(LatLng draggedPoint) {
    if (radarObs == null) return;
    const distCalc = Distance();
    radarEndBearingDeg = distCalc.bearing(radarObs!, draggedPoint);
    radarRangeKm = distCalc.distance(radarObs!, draggedPoint) / 1000;
    notifyListeners();
  }

  static const _unitM = {'m': 1.0, 'ft': 0.3048, 'kft': 304.8}; // FR-D-304: המרה למטרים
  static const _unitLbl = {'m': " מ'", 'ft': ' רגל', 'kft': ' א"ר'}; // FR-D-304: שם היחידה

  /// FR-D-304: גבהי היעד מהשדה — [(מטרים, MSL?, תיאור)]; ריק = [0 מעל הקרקע]; ערך שגוי = null (הודעה ב-radarError)
  List<({double m, bool msl, String txt})>? radarTargetHeights() {
    final raw = radarTgtHeightsText.trim(); // הטקסט
    final parts = raw.isEmpty ? ['0'] : raw.split(RegExp(r'[\s,;]+')).where((x) => x.isNotEmpty).toList(); // הערכים
    final out = <({double m, bool msl, String txt})>[]; // התוצאה
    for (final x in parts) { // כל ערך
      final v = double.tryParse(x); // מספר
      if (v == null) { radarError = 'גובה בחינה לא תקין: "$x". כתוב מספר אחד או כמה מופרדים בפסיק, למשל 32, 12, 10'; return null; } // שגיאה
      out.add((m: v * (_unitM[radarTgtUnit] ?? 1.0), msl: radarTgtRef == 'msl', txt: '${_fmtNum(v)}${_unitLbl[radarTgtUnit] ?? ''} ${radarTgtRef == 'msl' ? 'MSL' : 'AGL'}')); // מטרים + תיאור
    }
    if (out.length > 10) { radarError = 'עד 10 גבהים בהרצה אחת'; return null; } // תקרה
    return out; // הגבהים
  }

  static String _fmtNum(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString(); // 32 ולא 32.0

  /// FR-D-304: כיוון המטרה מהשדה, או הכיוון הכללי (התחלה→סיום) של המסלול המתוכנן / טיסת FR24 — נכתב לשדה. null + הודעה אם אין.
  ({double deg, String src})? radarHeadingFromSource() {
    if (radarHdgSrc == 'field') return (deg: radarTargetHeadingDeg, src: ''); // כמו קודם
    final pts = radarHdgSrc == 'custom' ? [for (final q in customRoutePoints) LatLng(q.lat, q.lng)] // המסלול המתוכנן
        : [for (final q in (flightData?.trail ?? const <FlightTrailPoint>[])) LatLng(q.lat, q.lng)]; // טיסת FR24
    if (pts.length < 2) { radarError = radarHdgSrc == 'custom' ? 'צייר קודם מסלול (לפחות 2 נקודות) בכלי "מסלול טיסה מותאם"' : 'חפש קודם טיסה (FR24)'; return null; } // אין מסלול
    const dc = Distance(); // חישובי מרחק וכיוון
    double len = 0; for (var i = 1; i < pts.length; i++) { len += dc.distance(pts[i - 1], pts[i]); } // אורך
    if (dc.distance(pts.first, pts.last) < 0.1 * len) { radarError = 'המסלול כמעט סגור (ההתחלה והסיום קרובים) — אין לו כיוון כללי. בחר כיוון קבוע, או בדוק את המסלול עצמו בכל גובה ("הערך מסלול").'; return null; } // מעגלי
    final deg = ((dc.bearing(pts.first, pts.last) % 360) + 360) % 360; // הכיוון הכללי
    radarTargetHeadingDeg = deg.roundToDouble(); radarParamsEpoch++; // נכתב לשדה (הפאנל מסתנכרן לפי המונה)
    return (deg: radarTargetHeadingDeg, src: radarHdgSrc == 'custom' ? ' (מסלול מתוכנן)' : ' (FR24)'); // הכיוון ומקורו
  }

  String _hhmm() { final d = DateTime.now(); return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}'; } // שעה לשם החישוב

  Future<void> runRadarDoppler() async {
    if (radarObs == null) return; // FR-D-304: בלי חסימה בזמן חישוב — כל "הפעל חישוב" מוסיף חישובים לרשימה
    radarError = null; // ניקוי הודעה קודמת
    final hs = radarTargetHeights(); // גבהי היעד
    final hdg = hs == null ? null : radarHeadingFromSource(); // כיוון המטרה
    if (hs == null || hdg == null) { notifyListeners(); return; } // הודעה כבר ב-radarError
    final obs = radarObs!; // הצופה ברגע ההרצה
    for (final h in hs) { // חישוב לכל גובה — במקביל
      final run = DopplerRun(n: ++_dopplerSeq, kind: 'scan',
          label: '#$_dopplerSeq · ${_hhmm()} · סריקה ${_fmtNum(radarRangeKm)} ק"מ · ${_fmtNum(radarStartBearingDeg)}°–${_fmtNum(radarEndBearingDeg)}° · ${h.txt} · כיוון ${hdg.deg.round()}°${hdg.src}'); // שם עם הגובה והכיוון
      dopplerRuns.add(run); // לרשימה
      _runDopplerScan(run, obs, h.m, h.msl); // ברקע (Future לא ממתין)
    }
    notifyListeners(); // ציור הרשימה
  }

  Future<void> _runDopplerScan(DopplerRun run, LatLng obs, double tgtH, bool tgtMsl) async { // FR-D-304: חישוב סריקה אחד
    try {
      final result = await ApiService.fetchRadarDoppler(
        observer: obs,
        rangeKm: radarRangeKm, minRangeKm: radarMinRangeKm, angleStepDeg: radarAngleStepDeg,
        startBearingDeg: radarStartBearingDeg, endBearingDeg: radarEndBearingDeg,
        hAntenna: radarHAntenna, ridgeMarginDeg: radarRidgeMarginDeg,
        verticalCenterDeg: radarVCenterDeg, verticalWidthDeg: radarVWidthDeg,
        powerKw: radarPowerKw, gainDbi: radarGainDbi, freqMhz: radarFreqMhz,
        rcsM2: radarRcsM2, sensitivityDbm: radarSensitivityDbm,
        prfHz: radarPrfHz, mdvKt: radarMdvKt, targetSpeedKt: radarTargetSpeedKt,
        targetHeadingDeg: radarTargetHeadingDeg,
        lobingEnabled: radarLobingEnabled, reflectivityKey: radarReflectivity,
        antennaType: radarAntennaType, boresightDeg: radarBoresightDeg, maxScanDeg: radarMaxScanDeg,
        tgtH: tgtH, tgtMsl: tgtMsl, // FR-D-304: גובה היעד
        onProgress: (done, total) { run.done = done; run.total = total; notifyListeners(); }, // התקדמות בשורה
        cancelToken: run.token,
      );
      if (run.token.isCancelled || !dopplerRuns.contains(run)) { run.status = 'cancelled'; notifyListeners(); return; } // בוטל/הוסר
      run.scan = result; run.status = result == null ? 'cancelled' : 'done'; // התוצאה
      if (result != null) {
        selectDopplerRun(run); // הנבחר — הסיכום והפרופיל עוברים אליו
        if (!_isRestoringUndo) pushUndo('מכ"ם דופלר: הפעלת חישוב', _dopplerRunUndo(run, true)); // Undo מסתיר רק את החישוב הזה
      }
    } catch (e) {
      run.status = 'error'; run.error = e.toString().replaceFirst('Exception: ', ''); // השגיאה בשורה
    }
    notifyListeners(); // ציור
  }

  Function() _dopplerRunUndo(DopplerRun run, bool present) => () { // FR-D-304: Undo/Redo — מסתיר/מחזיר חישוב אחד
    run.undone = present; // present=true → מסתירים
    if (present && dopplerSel == run) { dopplerSel = null; radarResult = null; routeEvalResult = null; } // לא נבחר יותר
    notifyListeners(); // ציור
    return _dopplerRunUndo(run, !present); // הכיוון ההפוך
  };

  void selectDopplerRun(DopplerRun run) { // FR-D-304: בחירת חישוב — הסיכום, הפרופיל והלחיצה על קרן/קטע
    dopplerSel = run; // הנבחר
    if (run.scan != null) radarResult = run.scan; // סריקה
    if (run.route != null) routeEvalResult = run.route; // הערכת מסלול
    notifyListeners(); // ציור
  }

  void cancelDopplerRun(DopplerRun run) { // FR-D-304: ביטול חישוב אחד — האחרים ממשיכים
    run.token.cancel(); // עצירה
    if (run.running) run.status = 'cancelled'; // מצב
    notifyListeners(); // ציור
  }

  void removeDopplerRun(DopplerRun run) { // FR-D-304: הסרה מהרשימה ומהמפה
    run.token.cancel(); dopplerRuns.remove(run); // ביטול והסרה
    if (dopplerSel == run) { // הוסר הנבחר
      dopplerSel = null; radarResult = null; routeEvalResult = null; // ניקוי
      final next = dopplerRuns.where((r) => r.status == 'done' && !r.undone).toList(); // האחרון שהסתיים
      if (next.isNotEmpty) selectDopplerRun(next.last); // נבחר במקומו
    }
    notifyListeners(); // ציור
  }

  void cancelRadarDoppler() { // סגירת הפאנל — עוצר את כל החישובים שעוד רצים (FR-D-304: בלי למחוק תוצאות)
    for (final r in dopplerRuns) { if (r.running) { r.token.cancel(); r.status = 'cancelled'; } } // רק מה שרץ
    notifyListeners();
  }

  void clearRadarDopplerResult() {
    for (final r in dopplerRuns) { r.token.cancel(); } // FR-D-304: ניקוי מלא — כל החישובים
    dopplerRuns.clear(); dopplerSel = null; // הרשימה
    radarObs = null;
    radarResult = null;
    radarError = null;
    clearRadarProfile(); // תוצאה שלמה חדשה/נמחקת מייתרת גם חתך-צד פתוח לקרן ישנה
    clearRouteEval(); // וגם הערכת מסלול טיסה קודמת — קשורה למשקיף שנמחק, לא רלוונטית יותר
    notifyListeners();
  }

  // ── הערכת מסלול טיסה אמיתי (FR24/OpenSky) מול תצורת מכ"ם-דופלר — on-device, ר' ApiService.fetchRouteEvaluation ──
  // מקביל ל-runRadarDoppler/cancelRadarDoppler/clearRadarDopplerResult למעלה, אך עם state נפרד
  // (לא radarLoading/_radarCancelToken המשותפים) — כאן אין job-registry משותף כמו ב-Desktop (JS)
  // שהצריך _radarJobKind להבחין בין סוגי חישוב; כל Future עצמאי, פשוט יותר לשמור state נפרד.
  String? routeEvalError;
  RouteEvaluationResult? routeEvalResult; // FR-D-304: של הערכת המסלול הנבחרת ברשימה
  bool get routeEvalLoading => dopplerRuns.any((r) => r.kind == 'route' && r.running); // FR-D-304: יש הערכה שרצה (תאימות)

  /// FR-D-304 שלב 2: מסלול מתוכנן → נקודות כל ק"מ (לולאה סגורה, כמו שהכלי מצייר), כיוון כל קטע, מהירות המטרה מהשדה
  List<FlightTrailPoint> _densifyCustomRoute() {
    const dc = Distance(); // מרחקים וכיוונים
    final v = [for (final q in customRoutePoints) (ll: LatLng(q.lat, q.lng), alt: q.altM ?? 300.0)]; // הקודקודים (גובה ברירת מחדל 300 מ')
    v.add(v.first); // סגירת הלולאה
    double len = 0; for (var i = 1; i < v.length; i++) { len += dc.distance(v[i - 1].ll, v[i].ll); } // אורך
    final step = max(1000.0, len / 3000), out = <FlightTrailPoint>[]; // מרווח (לפחות ק"מ, עד ‏~3,000 נקודות)
    for (var s = 1; s < v.length; s++) { // כל קטע
      final a = v[s - 1], b = v[s], d = dc.distance(a.ll, b.ll), n = max(1, (d / step).ceil()); // קצוות, אורך, מספר נקודות
      final hd = ((dc.bearing(a.ll, b.ll) % 360) + 360) % 360; // הכיוון האמיתי של הקטע
      for (var k = 0; k < n; k++) { final f = k / n; // נקודות לאורך הקטע
        out.add(FlightTrailPoint(lat: a.ll.latitude + f * (b.ll.latitude - a.ll.latitude), lng: a.ll.longitude + f * (b.ll.longitude - a.ll.longitude),
            altFt: (a.alt + f * (b.alt - a.alt)) / 0.3048, spdKt: radarTargetSpeedKt, hdDeg: hd)); } // רגל וקשר — כמו FR24
    }
    out.add(FlightTrailPoint(lat: v.last.ll.latitude, lng: v.last.ll.longitude, altFt: v.last.alt / 0.3048, spdKt: radarTargetSpeedKt, hdDeg: out.isNotEmpty ? out.last.hdDeg : 0)); // האחרונה
    return out; // המסלול המצופף
  }

  Future<void> evaluateFlightRoute() async {
    if (radarObs == null) return; // FR-D-304: בלי חסימה — כל לחיצה מוסיפה הערכות לרשימה
    routeEvalError = null; // ניקוי
    final custom = routeEvalSrc == 'custom'; // מקור המסלול
    if (custom && customRoutePoints.length < 2) { routeEvalError = 'צייר קודם מסלול (לפחות 2 נקודות) בכלי "מסלול טיסה מותאם"'; notifyListeners(); return; } // אין מסלול מתוכנן
    final trail = custom ? _densifyCustomRoute() : (flightData?.trail ?? const <FlightTrailPoint>[]); // המסלול
    if (trail.isEmpty) { routeEvalError = 'חפש קודם טיסה (FR24)'; notifyListeners(); return; } // אין טיסה
    // RCS: טיסת FR24 — לפי סוג כלי הטיס (ApiService.rcsForAircraftType); מסלול מתוכנן — מהשדה (אין סוג מטוס)
    final rcsUsed = custom ? radarRcsM2 : ApiService.rcsForAircraftType(flightData?.aircraftIcao);
    final raw = radarTgtHeightsText.trim(); // גבהי הבחינה
    final hs = (raw.isEmpty || raw == '0') ? <({double m, bool msl, String txt})?>[null] : radarTargetHeights(); // ריק/0 = גובה המסלול עצמו
    if (hs == null) { routeEvalError = radarError; radarError = null; notifyListeners(); return; } // ערך שגוי
    final name = custom ? 'מסלול מתוכנן' : 'מסלול ${flightData?.callsign ?? flightData?.aircraftIcao ?? 'טיסה'}'; // שם המסלול
    final obs = radarObs!; // הצופה
    for (final h in hs) { // הערכה לכל גובה — במקביל
      final run = DopplerRun(n: ++_dopplerSeq, kind: 'route', routeSrc: routeEvalSrc, label: '#$_dopplerSeq · ${_hhmm()} · $name · ${h?.txt ?? 'גובה המסלול'}'); // שם עם הגובה
      dopplerRuns.add(run); // לרשימה
      _runRouteEval(run, obs, trail, rcsUsed, custom ? 'RCS מהשדה' : (flightData?.aircraftIcao ?? flightData?.callsign ?? ''), h?.m, h?.msl ?? true); // ברקע
    }
    notifyListeners(); // ציור
  }

  Future<void> _runRouteEval(DopplerRun run, LatLng obs, List<FlightTrailPoint> trail, double rcsUsed, String label, double? altM, bool altMsl) async { // FR-D-304: הערכה אחת
    try {
      final result = await ApiService.fetchRouteEvaluation(
        observer: obs,
        rangeKm: radarRangeKm, minRangeKm: radarMinRangeKm,
        hAntenna: radarHAntenna, ridgeMarginDeg: radarRidgeMarginDeg,
        powerKw: radarPowerKw, gainDbi: radarGainDbi, freqMhz: radarFreqMhz,
        rcsM2: rcsUsed, sensitivityDbm: radarSensitivityDbm,
        prfHz: radarPrfHz, mdvKt: radarMdvKt,
        lobingEnabled: radarLobingEnabled, reflectivityKey: radarReflectivity,
        antennaType: radarAntennaType, boresightDeg: radarBoresightDeg, maxScanDeg: radarMaxScanDeg,
        trail: trail, aircraftLabel: label,
        altOverrideM: altM, altMsl: altMsl, // FR-D-304: דריסת הגובה (null = גובה המסלול)
        onProgress: (done, total) { run.done = done; run.total = total; notifyListeners(); }, // התקדמות בשורה
        cancelToken: run.token,
      );
      if (run.token.isCancelled || !dopplerRuns.contains(run)) { run.status = 'cancelled'; notifyListeners(); return; } // בוטל/הוסר
      run.route = result; run.status = result == null ? 'cancelled' : 'done'; // התוצאה
      if (result != null) selectDopplerRun(run); // הנבחרת
    } catch (e) {
      run.status = 'error'; run.error = e.toString().replaceFirst('Exception: ', ''); // השגיאה בשורה
    }
    notifyListeners(); // ציור
  }

  void cancelRouteEval() { // ביטול כל הערכות המסלול שרצות (תאימות)
    for (final r in dopplerRuns) { if (r.kind == 'route' && r.running) { r.token.cancel(); r.status = 'cancelled'; } } // FR-D-304
    notifyListeners();
  }

  void clearRouteEval() { // מסלול FR24 חדש/נוקה — הערכות ה-FR24 שלו לא רלוונטיות יותר (FR-D-304: הערכות המסלול המתוכנן נשארות)
    for (final r in dopplerRuns.where((r) => r.kind == 'route' && r.routeSrc == 'fr24').toList()) { removeDopplerRun(r); } // הסרה
    routeEvalError = null;
  }

  // ── חתך-צד לקרן בודדת — נשלף על-פי דרישה בלחיצה על חישור, לא נשמר מראש לכל הקרניים ──
  bool radarProfileLoading = false;
  String? radarProfileError;
  RadarRayProfile? radarProfileResult;

  Future<void> showRadarRayProfile(RadarDopplerRay ray) async {
    if (radarObs == null) return;
    radarProfileLoading = true; radarProfileError = null;
    notifyListeners();
    try {
      // שולף מחדש את כל הפרמטרים הנוכחיים (לא את אלה שהניבו את התוצאה המוצגת, אם המשתמש
      // שינה שדה בינתיים) — אותה הנחה סמויה כמו ב-runRadarDoppler, ר' MAP.py הצד המקביל
      radarProfileResult = await ApiService.fetchRadarRayProfile(
        observer: radarObs!, bearingDeg: ray.bearingDeg,
        rangeKm: radarRangeKm, minRangeKm: radarMinRangeKm,
        hAntenna: radarHAntenna, ridgeMarginDeg: radarRidgeMarginDeg,
        verticalCenterDeg: radarVCenterDeg, verticalWidthDeg: radarVWidthDeg,
        powerKw: radarPowerKw, gainDbi: radarGainDbi, freqMhz: radarFreqMhz,
        rcsM2: radarRcsM2, sensitivityDbm: radarSensitivityDbm,
        prfHz: radarPrfHz, mdvKt: radarMdvKt, targetSpeedKt: radarTargetSpeedKt,
        targetHeadingDeg: radarTargetHeadingDeg,
        lobingEnabled: radarLobingEnabled, reflectivityKey: radarReflectivity,
        antennaType: radarAntennaType, boresightDeg: radarBoresightDeg, maxScanDeg: radarMaxScanDeg,
      );
    } catch (e) {
      radarProfileError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      radarProfileLoading = false; notifyListeners();
    }
  }

  void clearRadarProfile() {
    radarProfileResult = null;
    radarProfileError = null;
    radarProfileLoading = false;
  }

  // ── "עמדות שמורות" — מיקום+פרמטרים תחת שם, לרדיוס-הראייה ולמכ"ם-דופלר בלבד ──
  // מקביל ל-/stations/* בצד Desktop, אך מאוחסן מקומית (SharedPreferences) — אין שרת ב-Android.
  // LOS לא כלול: הזרימה שם מבוססת-קליק בלבד (בלי מיקום/פרמטרים קבועים לשמור, גבהים קבועים בקוד).
  static const int _maxStationsPerTool = 20; // תואם לתקרה בצד Desktop

  // טריגר חד-פעמי לקפיצת מצלמה בטעינת עמדה שמורה — בלי זה, המצלמה נשארת במיקום הנוכחי
  // וסמן המשקיף החדש (שיכול להיות במיקום גיאוגרפי רחוק לגמרי) נשאר בלתי-נראה מחוץ למסך,
  // בדיוק כמו cityFocusPoint/flightFocusPoint הקיימים למעלה (אותו דפוס "consume" בדיוק).
  LatLng? radarFocusPoint;
  LatLng? radialLosFocusPoint;
  void consumeRadarFocus() { radarFocusPoint = null; }
  void consumeRadialLosFocus() { radialLosFocusPoint = null; }

  Future<List<Map<String, dynamic>>> loadStations(String toolKey) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('${toolKey}_stations') ?? [];
    return raw.map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
  }

  Future<void> saveStation(String toolKey, String name, Map<String, dynamic> params) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '${toolKey}_stations';
    final list = (prefs.getStringList(key) ?? []).map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
    list.removeWhere((s) => s['name'] == name); // מחליף עמדה קודמת באותו שם, לא יוצר כפילות
    // _schema_version: מזהה-גרסת-פורמט (F-018) — רשומות ישנות בלי השדה נטענות כ-v1 מראש (קוד-הטעינה קורא רק את 'params',
    // לא נוגע בשדה הזה), כדי לאפשר מיגרציה-עתידית מבוקרת אם מבנה-ה-params ישתנה
    list.add({'name': name, 'params': params, '_schema_version': 1});
    if (list.length > _maxStationsPerTool) list.removeAt(0); // חרג מהתקרה — מוחק את הישנה ביותר
    await prefs.setStringList(key, list.map((s) => jsonEncode(s)).toList());
  }

  Future<void> deleteStation(String toolKey, String name) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '${toolKey}_stations';
    final list = (prefs.getStringList(key) ?? []).map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
    list.removeWhere((s) => s['name'] == name);
    await prefs.setStringList(key, list.map((s) => jsonEncode(s)).toList());
  }

  // ── שכבת "אזורי פעילות טיסה (NOTAM)" — 7 קטגוריות, בהשראת מסך השכבות של DronesIL ──
  // חשוב: אזורים שבהם *מישהו אחר* קיבל אישור/פעילות מוכרזת — שכבת הימנעות/מודעות,
  // לא "מותר לך לטוס כאן". ר' ApiService.fetchUasNotamZones להסבר המקור ו-
  // data/notam_categories.dart לרשימת הקטגוריות. NOTAM בודד עשוי להתאים ליותר מקטגוריה אחת.
  List<UasNotamZone> uasNotamZones = []; // המידע הגולמי מהשרת — נטען פעם אחת, משותף לכל 7 הקטגוריות
  bool uasNotamLoaded  = false;          // האם הטעינה החד-פעמית כבר הצליחה
  bool uasNotamLoading = false;          // בקשת רשת פעילה ברקע
  String? uasNotamError;                 // הודעת השגיאה מהניסיון האחרון, אם נכשל
  int uasNotamUnclassified = 0;          // FR-D-322: כמה פריטי NOTAM לא סווגו לאף קטגוריה ולכן לא מוצגים
  Set<String> activeNotamCategories = {}; // אילו id-ים של קטגוריות מסומנים כרגע (תיבות סימון בפאנל)
  bool notamFitPending = false; // טריגר חד-פעמי — "יש קטגוריה חדשה שהופעלה, יש להתאים תצוגת מפה" — נצרך ע"י map_screen.dart

  Future<void> toggleNotamCategory(String catId) async {
    if (!uasNotamLoaded) {
      // סימון ראשון אי-פעם — מפעיל טעינה מהשרת, משותפת לכל 7 הקטגוריות
      uasNotamLoading = true; uasNotamError = null; notifyListeners();
      try {
        uasNotamZones = await ApiService.fetchUasNotamZones();
        uasNotamUnclassified = ApiService.lastNotamUnclassified; // FR-D-322: שומרים את מונה הלא-מסווגים מהטעינה
        uasNotamLoaded = true;
        activeNotamCategories.add(catId); // הקטגוריה שסומנה ברגע שהפעילה את הטעינה
        notamFitPending = true; // אזורים חדשים על המפה — יש להתאים את התצוגה אליהם
        if (!_isRestoringUndo) {  // בטעינה ראשונה הקטגוריה תמיד עברה מ-false ל-true
          pushUndo('קטגוריית NOTAM: $catId', makeSimpleToggleRestore(
              () => toggleNotamCategory(catId), () => activeNotamCategories.contains(catId), false));
        }
      } catch (e) {
        uasNotamError = e.toString().replaceFirst('Exception: ', '');
      }
      uasNotamLoading = false; notifyListeners();
      return;
    }
    // כבר נטען בעבר — toggle סינכרוני בלבד, בלי בקשת רשת נוספת
    final prevCatActive = activeNotamCategories.contains(catId); // מצב קודם — לפני ה-toggle, לצורך Undo
    if (activeNotamCategories.contains(catId)) {
      activeNotamCategories.remove(catId); // כיבוי — לא מתאים תצוגה מחדש, כדי לא "לקפוץ" עם המצלמה בלי צורך
    } else {
      activeNotamCategories.add(catId);
      notamFitPending = true; // הופעלה קטגוריה חדשה — אזורים קטנים (מאות מטרים) לא ייראו כפוליגון בזום ארצי בלי התאמה
    }
    notifyListeners();
    if (!_isRestoringUndo) {
      pushUndo('קטגוריית NOTAM: $catId', makeSimpleToggleRestore(
          () => toggleNotamCategory(catId), () => activeNotamCategories.contains(catId), prevCatActive));
    }
  }

  void consumeNotamFit() { notamFitPending = false; }

  void clearUasNotamCache() {
    // מנקה גם את המטמון (לא רק את הבחירה) — לשימוש בכפתור "רענן" מפורש בפאנל
    uasNotamZones = [];
    uasNotamLoaded = false;
    activeNotamCategories.clear();
    uasNotamError = null;
    uasNotamUnclassified = 0; // FR-D-322: מאפסים גם את מונה הלא-מסווגים יחד עם המטמון
    notifyListeners();
  }

  // ── שכבת "אזורי תיאום כטב"ם" ──
  // חשוב: אלה אזורים שניתן *לבקש* לפעול בהם, לא "מותר לטוס" — כל אזור דורש אישור
  // יחידת הנת"א מראש. נתונים סטטיים (kUasCoordinationZones) — אין fetch/loading/error.
  bool uasCoordActive = false;

  void toggleUasCoordZonesLayer() {
    final prevActive = uasCoordActive; // מצב קודם — לפני ה-toggle, לצורך Undo
    uasCoordActive = !uasCoordActive;
    notifyListeners();
    if (!_isRestoringUndo) {
      pushUndo('שכבת אזורי-תיאום כטב"ם', makeSimpleToggleRestore(
          toggleUasCoordZonesLayer, () => uasCoordActive, prevActive));
    }
  }

  // ── שכבת "גבולות CTR שדות תעופה" ──
  // גבול מרחב פיקוח קבוע (CTR) כפי שמפורסם רשמית ב-AIP — נתונים סטטיים (kAirportCtrZones),
  // בשונה משכבת "אזורי פיקוח שדות תעופה" (NOTAM) שמציגה רק אזכורים אד-הוק בטקסט הודעות.
  bool airportCtrActive = false;

  void toggleAirportCtrLayer() {
    final prevActive = airportCtrActive; // מצב קודם — לפני ה-toggle, לצורך Undo
    airportCtrActive = !airportCtrActive;
    notifyListeners();
    if (!_isRestoringUndo) {
      pushUndo('שכבת גבולות CTR', makeSimpleToggleRestore(
          toggleAirportCtrLayer, () => airportCtrActive, prevActive));
    }
  }

  // ── כלי "מסלול טיסה מותאם" — המשתמש מזין רשימת נקודות (הקלדה/הדבקה/קליק על המפה) ומקבל
  // מסלול סגור מצויר על המפה. בשונה מ-LOS/רדיוס-ראייה/מכ"ם-דופלר — אין כאן שום חישוב פיזיקלי,
  // אין תלות בשרת/API בכלל (חיבור-נקודות גרפי טהור). שמירה/טעינה משתמשות ב-saveStation/
  // loadStations/deleteStation הגנריים הקיימים (toolKey='custom_route'), כמו "הגדרות שמורות".
  bool customRouteMode = false; // האם מצב הוספת נקודות למסלול פעיל (קליק על המפה מוסיף נקודה)
  List<RoutePoint> customRoutePoints = []; // נקודות המסלול לפי סדר — מצויר כקו סגור (חוזר לראשונה)

  void toggleCustomRouteMode() {
    customRouteMode = !customRouteMode;
    notifyListeners();
    // כיבוי המצב בלבד — לא מוחק את המסלול המצויר, עקבי עם כל שאר הכלים (LOS/רדיוס-ראייה/
    // מכ"ם-דופלר): רק clearCustomRoute המפורש או resetMap מוחקים בפועל
  }

  void addCustomRoutePoint(double lat, double lng, {double? alt}) {
    customRoutePoints = [...customRoutePoints, RoutePoint(lat: lat, lng: lng, altM: alt)];
    notifyListeners();
  }

  void removeLastCustomRoutePoint() {
    if (customRoutePoints.isEmpty) return;
    customRoutePoints = customRoutePoints.sublist(0, customRoutePoints.length - 1);
    notifyListeners();
  }

  void removeCustomRoutePointAt(int index) {
    final next = [...customRoutePoints]..removeAt(index);
    customRoutePoints = next;
    notifyListeners();
  }

  void updateCustomRoutePointAlt(int index, double? alt) {
    final p = customRoutePoints[index];
    final next = [...customRoutePoints];
    next[index] = RoutePoint(lat: p.lat, lng: p.lng, altM: alt); // immutable — מחליף את הנקודה כולה
    customRoutePoints = next;
    notifyListeners();
  }

  void clearCustomRoute() {
    customRoutePoints = [];
    notifyListeners();
  }

  void setCustomRoutePoints(List<RoutePoint> points) {
    customRoutePoints = points; // נקרא מטעינת מסלול שמור — מחליף את כל הרשימה בבת אחת
    notifyListeners();
  }

  // טריגר חד-פעמי למיקוד המפה על כל נקודות המסלול — נדרש רק אחרי הוספה מרובה (מטקסט) או טעינת
  // מסלול שמור, לא אחרי כל קליק בודד (שם המשתמש כבר מסתכל על האזור). בלי זה, נקודות שהוזנו
  // כטקסט באזור רחוק מהתצוגה הנוכחית "נעלמות" בשקט (נמצא בבדיקה חיה של המשתמש ב-Desktop).
  bool customRouteFitPending = false;
  void requestCustomRouteFit() { customRouteFitPending = true; notifyListeners(); }
  void consumeCustomRouteFit() { customRouteFitPending = false; }

  // ── איפוס מפה מלא ─────────────────────────────────────────────────────────
  // מקביל ל-resetMapState() בגרסת הדסקטופ — מנקה את כל השכבות/הכלים/הסימונים
  // הפעילים ומחזיר את המצלמה למרכז ברירת המחדל. לא נוגע בהיסטוריית החיפוש
  // השמורה (citySearchHistory/flightHistory) — זו העדפת משתמש, לא מצב מפה.
  LatLng? resetFocusPoint; // טריגר חד-פעמי לקפיצת מצלמה בעת איפוס — נצרך ונמחק ע"י map_screen.dart
  void consumeResetFocus() { resetFocusPoint = null; } // מסמן שהקפיצה כבר בוצעה, מונע קפיצה חוזרת ברינדור הבא

  void resetMap() {
    selectionStart = null; selectionEnd = null; // ביטול בחירת אזור פעילה (גבהים/טמפרטורה)
    elevPoints = []; elevHeatBytes = null; elevError = null; // ניקוי שכבת גבהים שנטענה
    tempPoints = []; tempHeatBytes = null; tempError = null; // ניקוי שכבת טמפרטורה שנטענה
    activeLayer = LayerType.none; // אין יותר שכבת גבהים/טמפרטורה מוצגת
    manualHeatMode = false; // כיבוי מצב בחירת נקודות חום ידנית
    manualHeatPoints = []; manualHeatImageBytes = null; manualHeatBounds = null; // ניקוי נקודות החום הידניות שסומנו
    tappedElevPoint = null; tappedElevLatLng = null; // סגירת כרטיס גובה פתוח, אם קיים
    weatherData = null; weatherPoint = null; // סגירת כרטיס מזג אוויר פתוח, אם קיים
    rulerMode = false; rulerPoints = []; rulerTotalMeters = 0; // כיבוי כלי המדידה וניקוי הנקודות שסומנו
    losMode = false; losSessions = []; losCurObs = null; losError = null; // כיבוי מצב LOS וניקוי כל סשני קו הראייה
    activeNotamCategories = {}; // ביטול סימון קטגוריות NOTAM — המטמון (uasNotamZones) נשאר כדי שלא יידרש fetch חוזר בהפעלה הבאה
    uasCoordActive = false; // כיבוי שכבת אזורי התיאום
    airportCtrActive = false; // כיבוי שכבת גבולות ה-CTR
    radialLosMode = false; radialLosObs = null; radialLosResult = null; // איפוס מצב/משקיף/תוצאה רדיוס-ראייה
    for (final r in radialRuns) { r.token.cancel(); } radialRuns.clear(); radialSel = null; radialLosError = null; // FR-D-309: כל החישובים
    for (final r in dopplerRuns) { r.token.cancel(); } // ביטול כל חישובי הדופלר שרצים (FR-D-304: כמה במקביל)
    dopplerRuns.clear(); dopplerSel = null; routeEvalResult = null; // FR-D-304: ניקוי הרשימה
    radarMode = false; radarObs = null; radarResult = null; // איפוס מצב/משקיף/תוצאה מכ"ם דופלר
    radarError = null; // (radarLoading נגזר מהרשימה — FR-D-304)
    flightData = null; flightError = null; flightFocusPoint = null; // ניקוי מסלול טיסה מוצג, אם קיים
    pinnedPoints = []; lastPinnedPoint = null; lastSelfLocation = null; // מחיקת כל הסיכות שנוספו ידנית/ע"י GPS
    customRouteMode = false; customRoutePoints = []; customRouteFitPending = false; // איפוס מלא של מסלול הטיסה המותאם
    cityBounds = null; cityBoundaryRings = []; citySearchError = null; cityFocusPoint = null; // ניקוי תוצאת חיפוש עיר מוצגת
    resetFocusPoint = const LatLng(31.5, 34.9); // אותה נקודת פתיחה כמו initialCenter ב-map_screen.dart — מחזיר את המצלמה למרכז
    notifyListeners(); // עדכון כל ה-widgets שמאזינים ל-state בבת אחת
  }
}


/// FR-D-304 (אנדרואיד): חישוב דופלר אחד ברשימה — סריקה בגובה מסוים, או הערכת מסלול בגובה מסוים
class DopplerRun {
  DopplerRun({required this.n, required this.kind, required this.label, this.routeSrc = ''}); // יצירה
  final int n; // מספר רץ
  final String kind; // 'scan' / 'route' / 'radial' (FR-D-309)
  final String label; // שם (כולל הגובה)
  final String routeSrc; // 'fr24' / 'custom' (רק להערכת מסלול)
  final RadialLosCancelToken token = RadialLosCancelToken(); // ביטול של החישוב הזה בלבד
  String status = 'running'; // 'running' / 'done' / 'error' / 'cancelled'
  String? error; // הודעת שגיאה
  int done = 0, total = 0; // התקדמות
  bool show = true; // מוצג במפה
  bool undone = false; // הוסתר ב-Undo
  RadarDopplerResult? scan; // תוצאת סריקה
  RouteEvaluationResult? route; // תוצאת הערכת מסלול
  RadialLosResult? radial; // FR-D-309: תוצאת רדיוס ראייה (kind == 'radial')
  bool get running => status == 'running'; // עדיין רץ
  bool get visible => show && !undone && status == 'done'; // מצויר במפה
}
