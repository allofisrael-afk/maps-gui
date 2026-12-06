// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
import 'dart:math';
import 'dart:ui' as ui; // נדרש עבור ui.Path בציירן הגרף (Path של flutter_map מסתיר את Canvas Path)
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../models/grid_point.dart';
import '../models/los_session.dart'; // מודל סשן קו ראייה לפרופיל ולמפה
import '../models/uas_notam_zone.dart'; // מודל אזור NOTAM
import '../models/uas_coordination_zone.dart'; // מודל אזור תיאום כטב"ם
import '../data/uas_coordination_zones.dart'; // נתוני אזורי התיאום הסטטיים
import '../models/airport_ctr_zone.dart'; // מודל גבול CTR קבוע של שדה תעופה
import '../data/airport_ctr_zones.dart'; // נתוני גבולות ה-CTR הסטטיים, ממקור AIP רשמי
import '../data/notam_categories.dart'; // 7 קטגוריות סיווג NOTAM
import '../models/route_evaluation_result.dart'; // תוצאת הערכת מסלול טיסה מול מכ"ם-דופלר
import '../models/route_point.dart'; // נקודה ב"מסלול טיסה מותאם"
import '../services/api_service.dart'; // ApiService.parseCoordLine — פענוח קואורדינטות חופשי
import '../state/map_state.dart';
import '../version.dart';
import '../widgets/controls_panel.dart';
import '../widgets/ballistics_panel.dart'; // כלי מסלול בליסטי (MPM) — Stage 3 (FR-D-237), דרך Chaquopy
import '../state/radar_track_controller.dart'; // כלי בדיקת מעקב המכ"ם (שלב ג', FR-D-283)
import '../widgets/radar_track_layers.dart'; // שכבות המפה והגרפים של הכלי
import '../widgets/area_fire_panel.dart'; // A6: שכבות "מאזור לאזור"
import '../state/area_fire_controller.dart'; // A6: הבקר (ציור בהקשות)
import '../widgets/radar_track_panel.dart'; // הפאנל של הכלי
import '../widgets/scroll_pane.dart'; // FR-D-313: אזור גלילה עם פס גלוי
import 'user_guide_screen.dart'; // מדריך ההפעלה המוטמע — נפתח בהפעלה הראשונה

// FR-D-319 (R-13): SimpleAttributionWidget מציב את הטקסט בשורה (Row) בלי גבול רוחב, ולכן שורה ארוכה נחתכה בקצה המסך במצב לאורך.
// הפונקציה שוברת את הטקסט לשורות קצרות (עד maxChars תווים) במעברי רווח, כך שכל הייחוס נשאר גלוי בתוך אותו רכיב.
String wrapAttribution(String text, {int maxChars = 38}) { // שבירת טקסט לשורות לפי רווחים
  final lines = <String>[]; // השורות שנבנו
  var line = ''; // השורה הנוכחית
  for (final word in text.split(' ')) { // מילה אחר מילה
    if (line.isNotEmpty && line.length + 1 + word.length > maxChars) { // המילה לא נכנסת בשורה הנוכחית
      lines.add(line); // סוגרים את השורה
      line = word; // והמילה פותחת שורה חדשה
    } else { // יש מקום
      line = line.isEmpty ? word : '$line $word'; // מוסיפים את המילה לשורה
    }
  }
  if (line.isNotEmpty) lines.add(line); // השורה האחרונה
  return lines.join('\n'); // שורות מופרדות במעבר שורה
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _mapController = MapController();
  final _mapKey = GlobalKey();
  bool _selectMode = false;
  bool _isDragging = false;
  int? _draggingHandleIdx;
  // מזהה לחיצה על חישור בתוצאת מכ"ם-דופלר — hitValue הוא אינדקס הקרן ב-radarResult.rays,
  // הדרך המובנית של flutter_map לזהות לחיצה על Polyline ספציפי (PolylineLayer.hitNotifier)
  final _radarHitNotifier = ValueNotifier<LayerHitResult<int>?>(null);
  // מזהה לחיצה על קטע בהערכת מסלול טיסה — hitValue הוא אינדקס הנקודה ב-routeEvalResult.points
  final _routeEvalHitNotifier = ValueNotifier<LayerHitResult<int>?>(null);
  // כלי בדיקת מעקב המכ"ם (שלב ג'): לחיצה על קטע/קו LOS (hitValue = אינדקס הנקודה) ועל תא במפת החום (אינדקס המועמד)
  final _rtTrackHit = ValueNotifier<LayerHitResult<int>?>(null);
  final _rtPlaceHit = ValueNotifier<LayerHitResult<int>?>(null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mapController.mapEventStream.listen((_) {
        if (mounted) setState(() {});
      });
      showUserGuideOnFirstRun(context); // הפעלה ראשונה אחרי ההתקנה: מדריך ההפעלה נפתח פעם אחת
    });
    _radarHitNotifier.addListener(_onRadarRayHit);
    _routeEvalHitNotifier.addListener(_onRouteEvalHit);
    _rtTrackHit.addListener(_onRtTrackHit); // לחיצה על המסלול הצבוע / קו LOS
    _rtPlaceHit.addListener(_onRtPlaceHit); // לחיצה על תא במפת החום
  }

  @override
  void dispose() {
    _radarHitNotifier.removeListener(_onRadarRayHit);
    _radarHitNotifier.dispose();
    _routeEvalHitNotifier.removeListener(_onRouteEvalHit);
    _routeEvalHitNotifier.dispose();
    _rtTrackHit.removeListener(_onRtTrackHit); _rtTrackHit.dispose(); // ניקוי
    _rtPlaceHit.removeListener(_onRtPlaceHit); _rtPlaceHit.dispose(); // ניקוי
    super.dispose();
  }

  void _onRadarRayHit() {
    final hit = _radarHitNotifier.value;
    if (hit == null || hit.hitValues.isEmpty || !mounted) return;
    final state = context.read<MapState>();
    final rays = state.radarResult?.rays;
    final idx = hit.hitValues.first;
    if (rays == null || idx < 0 || idx >= rays.length) return;
    state.showRadarRayProfile(rays[idx]);
  }

  // ── כלי בדיקת מעקב המכ"ם (שלב ג') ──
  void _onRtTrackHit() {
    final hit = _rtTrackHit.value; // הלחיצה
    if (hit == null || hit.hitValues.isEmpty || !mounted) return; // לא שלנו
    final c = context.read<RadarTrackController>(); // הבקר
    final pts = (c.result?['points'] as List?)?.cast<Map>(); // הנקודות
    final idx = hit.hitValues.first; // האינדקס
    if (pts == null || idx < 0 || idx >= pts.length) return; // מחוץ לטווח
    final p = pts[idx].cast<String, dynamic>(); // הנקודה
    c.showProfile(p); // פרופיל שטח לנקודה (job ב-Python)
    showModalBottomSheet(context: context, builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: Padding(
      padding: const EdgeInsets.all(14),
      child: Consumer<RadarTrackController>(builder: (_, rc, __) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (p['track_state'] != null) Text(rtStateText[p['track_state']] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)), // מצב מעקב
        Text(RadarTrackController.reasonText[p['reason']] ?? '${p['status']}', style: const TextStyle(fontWeight: FontWeight.bold)), // סיבה
        Text('זמן: ${p['t']} שנ\' | גובה: ${(p['alt'] as num).round()} מ\''), // זמן וגובה
        Text('טווח אלכסוני: ${p['slant_km']} ק"מ | עילוי: ${p['elev_deg']}°'), // גיאומטריה
        Text('מהירות רדיאלית: ${p['radial_ms']} מ\'/ש\' (מתוך ${p['speed_ms']})'), // דופלר
        if (p['ang_rate_dps'] != null) Text('קצב זוויתי: ${p['ang_rate_dps']}°/שנ\''), // מעקב
        if (p['ceiling_km'] != null) Text('תקרת מכ"ם בכיוון: ${p['ceiling_km']} ק"מ'), // תקרה
        if (p['rcs_m2'] != null) Text('זווית הסתכלות: ${p['aspect_deg']}° | RCS: ${p['rcs_m2']} מ"ר'), // RCS
        if (p['rain_db'] != null) Text('הנחתת גשם (הלוך-חזור): ${p['rain_db']} dB'), // גשם
        const SizedBox(height: 8),
        Text(rc.profileTitle, style: const TextStyle(fontSize: 12)), // כותרת הפרופיל
        if (rc.profile != null) SizedBox(width: double.infinity, height: 100, child: CustomPaint(painter: RtProfilePainter(rc.profile!))), // הפרופיל
      ])),
    )));
  }

  /// FR-D-308: חלון מכ"ם מוצב — פרטים + הפעל / זום / מחק, כמו החלון בדסקטופ.
  void _showSiteSheet(Map<String, dynamic> s) {
    final c = context.read<RadarTrackController>(); // הבקר
    final p = (s['params'] as Map?) ?? const {}, name = '${s['name']}'; // הפרמטרים והשם
    final lat = (p['lat'] as num?)?.toDouble(), lon = (p['lon'] as num?)?.toDouble(); // מיקום
    final st = (p['start_bearing_deg'] as num?)?.toDouble(), en = (p['end_bearing_deg'] as num?)?.toDouble(); // הגזרה
    final sec = st != null && en != null && rsSectorSpan(st, en) != 0 ? '${st.round()}°–${en.round()}°' : '360°'; // טקסט הגזרה
    showModalBottomSheet(context: context, builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)), // שם
        Text('סוג: ${c.siteTypeName(s)}'), // סוג
        if (lat != null && lon != null) Text('מיקום: ${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)}'), // מיקום
        Text('טווח ${p['range_km'] ?? '?'} ק"מ · גזרה $sec · אנטנה ${p['h_antenna'] ?? '?'} מטר'), // טווח, גזרה וגובה אנטנה
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, children: [ // כפתורים
          if (name != c.activeSite) FilledButton.tonal(onPressed: () { Navigator.pop(ctx); c.activateSite(name); }, child: const Text('▶ הפעל')), // הפיכה למכ"ם הפעיל
          if (lat != null && lon != null) OutlinedButton(onPressed: () { Navigator.pop(ctx); // מרכוז המפה על המכ"ם
            _mapController.move(LatLng(lat, lon), max(_mapController.camera.zoom, 10)); }, child: const Text('🔍 זום')),
          OutlinedButton(onPressed: () { Navigator.pop(ctx); _confirmDeleteSite(name); }, child: const Text('🗑 מחק')), // מחיקה, באישור
        ]),
      ]),
    )));
  }

  /// FR-D-308: מחיקת מכ"ם מוצב לפי שם, באישור (משותף לחלון במפה ולרשימת הניהול).
  Future<void> _confirmDeleteSite(String name) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
      content: Text('למחוק את "$name"?'), // השאלה
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ביטול')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('מחק'))],
    )));
    if (ok == true && mounted) await context.read<RadarTrackController>().deleteSite(name); // מחיקה
  }

  void _onRtPlaceHit() {
    final hit = _rtPlaceHit.value; // הלחיצה
    if (hit == null || hit.hitValues.isEmpty || !mounted) return; // לא שלנו
    final c = context.read<RadarTrackController>(); // הבקר
    final cands = (c.placement?['candidates'] as List?)?.cast<Map>(); // המועמדים
    final idx = hit.hitValues.first; // האינדקס
    if (cands == null || idx < 0 || idx >= cands.length) return; // מחוץ לטווח
    final m = cands[idx]; // המועמד
    final cov = c.placement!['metric'] == 'coverage'; // סוג הציון
    showModalBottomSheet(context: context, builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${cov ? 'כיסוי' : 'זמן התרעה'}: ${m['score']}${cov ? '%' : ' שנ\''}', style: const TextStyle(fontWeight: FontWeight.bold)), // הציון
        Text('כיסוי פיזיקלי: ${m['coverage_pct']}% | גובה קרקע: ${m['ground_m']} מ\''), // פרטים
        const SizedBox(height: 8),
        FilledButton(onPressed: () { Navigator.pop(ctx); c.placeRadarAt(LatLng((m['lat'] as num).toDouble(), (m['lon'] as num).toDouble())); },
            child: const Text('📍 הצב מכ"ם כאן ובדוק')), // הצבה — הבדיקה רצה מחדש אוטומטית
      ]),
    )));
  }

  void _onRouteEvalHit() {
    final hit = _routeEvalHitNotifier.value;
    if (hit == null || hit.hitValues.isEmpty || !mounted) return;
    final state = context.read<MapState>();
    final pts = state.routeEvalResult?.points;
    final idx = hit.hitValues.first;
    if (pts == null || idx < 0 || idx >= pts.length) return;
    _showRouteEvalPointDetails(pts[idx]);
  }

  LatLng? _screenToLatLng(Offset local) {
    try {
      return _mapController.camera.pointToLatLng(Point(local.dx, local.dy));
    } catch (_) { return null; }
  }

  LatLng? _globalToLatLng(Offset globalPos) {
    final rb = _mapKey.currentContext?.findRenderObject() as RenderBox?;
    if (rb == null) return null;
    return _screenToLatLng(rb.globalToLocal(globalPos));
  }

  Future<bool> _confirmNewSelection(MapState state) async {
    if (state.elevPoints.isEmpty && state.tempPoints.isEmpty) return true;
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('בחירה חדשה', textDirection: TextDirection.rtl),
        content: const Text('נתונים טעונים לאזור הנוכחי.\nלאפס ולבחור אזור חדש?', textDirection: TextDirection.rtl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ביטול')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('אפס')),
        ],
      ),
    );
    return result ?? false;
  }

  // דיאלוג אישור לפני איפוס מפה מלא — פעולה הרסנית (מוחקת את כל השכבות/הכלים הפעילים),
  // אז דורשת אישור מפורש בדיוק כמו _confirmNewSelection למעלה.
  Future<bool> _confirmReset(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('איפוס מפה', textDirection: TextDirection.rtl),
        content: const Text('כל השכבות, הסימונים והכלים הפעילים יימחקו.\nלהמשיך?', textDirection: TextDirection.rtl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ביטול')), // ביטול — לא עושה כלום
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('אפס')), // אישור — ממשיך לאיפוס בפועל
        ],
      ),
    );
    return result ?? false; // סגירת הדיאלוג בלי בחירה (למשל לחיצה מחוץ לו) נחשבת ביטול
  }

  void _dragHandle(int handleIdx, Offset globalPos, MapState state) {
    final pt = _globalToLatLng(globalPos);
    if (pt == null) return;
    final bounds = state.selectionBounds;
    if (bounds == null) return;
    double n = bounds.north, s = bounds.south, e = bounds.east, w = bounds.west;
    switch (handleIdx) {
      case 0: s = pt.latitude;  w = pt.longitude; // SW
      case 1: s = pt.latitude;  e = pt.longitude; // SE
      case 2: n = pt.latitude;  e = pt.longitude; // NE
      case 3: n = pt.latitude;  w = pt.longitude; // NW
    }
    state.startSelection(LatLng(s, w));
    state.updateSelection(LatLng(n, e));
  }

  Widget _buildHandlesOverlay(MapState state, ColorScheme cs) {
    final bounds = state.selectionBounds;
    if (bounds == null) return const SizedBox.shrink();
    final corners = [
      LatLng(bounds.south, bounds.west), // SW — 0
      LatLng(bounds.south, bounds.east), // SE — 1
      LatLng(bounds.north, bounds.east), // NE — 2
      LatLng(bounds.north, bounds.west), // NW — 3
    ];
    return Positioned.fill(
      child: Stack(
        children: List.generate(4, (i) {
          final pt = _mapController.camera.latLngToScreenPoint(corners[i]);
          const cornerNames = ['דרום-מערב', 'דרום-מזרח', 'צפון-מזרח', 'צפון-מערב'];
          return Positioned(
            left: pt.x.toDouble() - 22, // F-026: שטח-מגע 44x44 (היה 20x20) — המלבן הויזואלי (20x20) נשאר במרכז דרך Center+SizedBox
            top:  pt.y.toDouble() - 22,
            width: 44, height: 44,
            child: Semantics(
              label: 'ידית גרירה - פינת אזור בחירה ${cornerNames[i]}', // F-027
              child: GestureDetector(
                onPanStart:  (_)  => setState(() => _draggingHandleIdx = i),
                onPanUpdate: (d)  { if (_draggingHandleIdx == i) _dragHandle(i, d.globalPosition, state); },
                onPanEnd:    (_)  => setState(() => _draggingHandleIdx = null),
                onPanCancel: ()   => setState(() => _draggingHandleIdx = null),
                child: Center(
                  child: SizedBox(
                    width: 20, height: 20,
                    child: Container(
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ידיות גרירה לזווית/טווח של רדיוס-הראייה הרדיאלי — אותה טכניקה בדיוק כמו _buildHandlesOverlay
  // (GestureDetector + מיקום ע"י latLngToScreenPoint), אבל כל ידית מייצגת אזימוט+טווח, לא פינת מלבן.
  // אחרי חישוב מוצלח, הידיות עוברות לקצוות התוצאה האמיתית (לא לתצוגה המקדימה הישנה).
  Widget _buildRadialLosHandlesOverlay(MapState state) {
    final obs = state.radialLosObs;
    if (obs == null) return const SizedBox.shrink();
    const distCalc = Distance();
    final result = state.radialLosResult;
    final LatLng startPt, endPt;
    if (result != null && result.rays.isNotEmpty && result.observer == obs) { // FR-D-309: רק תוצאה של המשקיף הנוכחי
      startPt = result.rays.first.point;
      endPt = result.rays.last.point;
    } else {
      final rangeM = state.radialRangeKm * 1000;
      startPt = distCalc.offset(obs, rangeM, state.radialStartBearingDeg);
      endPt = distCalc.offset(obs, rangeM, state.radialEndBearingDeg);
    }

    Widget buildHandle(LatLng pt, void Function(LatLng) onDrag, String label) {
      final screenPt = _mapController.camera.latLngToScreenPoint(pt);
      return Positioned(
        left: screenPt.x.toDouble() - 22, top: screenPt.y.toDouble() - 22, // F-026: שטח-מגע 44x44 (היה 16x16)
        width: 44, height: 44,
        child: Semantics(
          label: label, // F-027
          child: GestureDetector(
            onPanUpdate: (d) {
              final latLng = _globalToLatLng(d.globalPosition);
              if (latLng != null) onDrag(latLng); // מעדכן אזימוט (עצמאי לידית) + טווח (משותף לשתיהן) ב-MapState
            },
            child: Center(
              child: SizedBox(
                width: 16, height: 16,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9E2AF), shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF333333), width: 2),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Positioned.fill(
      child: Stack(children: [
        buildHandle(startPt, state.updateRadialLosStartFromDrag, 'ידית גרירה - אזימוט/טווח התחלה'),
        buildHandle(endPt, state.updateRadialLosEndFromDrag, 'ידית גרירה - אזימוט/טווח סיום'),
      ]),
    );
  }

  // ידיות גרירה לזווית/טווח של תצפית מכ"ם דופלר — אותה טכניקה בדיוק כמו _buildRadialLosHandlesOverlay,
  // צבע ציאן ייחודי (לא צהוב) כדי להבדיל חזותית משתי הכלים כשמשתמשים בהם לסירוגין
  Widget _buildRadarDopplerHandlesOverlay(MapState state) {
    final obs = state.radarObs;
    if (obs == null) return const SizedBox.shrink();
    const distCalc = Distance();
    final result = state.radarResult;
    final LatLng startPt, endPt;
    if (result != null && result.rays.isNotEmpty) {
      startPt = result.rays.first.point;
      endPt = result.rays.last.point;
    } else {
      final rangeM = state.radarRangeKm * 1000;
      startPt = distCalc.offset(obs, rangeM, state.radarStartBearingDeg);
      endPt = distCalc.offset(obs, rangeM, state.radarEndBearingDeg);
    }

    Widget buildHandle(LatLng pt, void Function(LatLng) onDrag, String label) {
      final screenPt = _mapController.camera.latLngToScreenPoint(pt);
      return Positioned(
        left: screenPt.x.toDouble() - 22, top: screenPt.y.toDouble() - 22, // F-026: שטח-מגע 44x44 (היה 16x16)
        width: 44, height: 44,
        child: Semantics(
          label: label, // F-027
          child: GestureDetector(
            onPanUpdate: (d) {
              final latLng = _globalToLatLng(d.globalPosition);
              if (latLng != null) onDrag(latLng);
            },
            child: Center(
              child: SizedBox(
                width: 16, height: 16,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF22D3EE), shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF333333), width: 2),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Positioned.fill(
      child: Stack(children: [
        buildHandle(startPt, state.updateRadarStartFromDrag, 'ידית גרירה - אזימוט/טווח התחלה'),
        buildHandle(endPt, state.updateRadarEndFromDrag, 'ידית גרירה - אזימוט/טווח סיום'),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MapState>();
    final cs = Theme.of(context).colorScheme;

    if (state.lastPinnedPoint != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _mapController.move(state.lastPinnedPoint!, 12);
        state.consumeLastPinned();
      });
    }

    if (state.flightFocusPoint != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final fd = state.flightData;
        if (fd != null && fd.path.length >= 2) {
          // יש מסלול — fit bounds לכיסוי מלא
          _mapController.fitCamera(CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(fd.path),
            padding: const EdgeInsets.all(40),
          ));
        } else {
          // נקודה בודדת — zoom 8 על המיקום הנוכחי
          _mapController.move(state.flightFocusPoint!, 8);
        }
        state.consumeFlightFocus();
      });
    }

    if (state.cityFocusPoint != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _mapController.move(state.cityFocusPoint!, 12);
        state.consumeCityFocus();
      });
    }

    if (state.radarFocusPoint != null) {
      // קפיצת מצלמה לעמדה שמורה שנטענה — בלי זה הסמן החדש עלול להישאר מחוץ לתצוגה הנוכחית
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _mapController.move(state.radarFocusPoint!, _mapController.camera.zoom);
        state.consumeRadarFocus();
      });
    }

    if (state.radialLosFocusPoint != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _mapController.move(state.radialLosFocusPoint!, _mapController.camera.zoom);
        state.consumeRadialLosFocus();
      });
    }

    if (state.customRouteFitPending) {
      // ממקד על כל נקודות "מסלול טיסה מותאם" — נקרא רק אחרי הוספה מרובה מטקסט/טעינת מסלול שמור
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final pts = state.customRoutePoints.map((p) => LatLng(p.lat, p.lng)).toList();
        if (pts.length >= 2) {
          _mapController.fitCamera(CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(pts),
            padding: const EdgeInsets.all(40),
          ));
        } else if (pts.length == 1) {
          _mapController.move(pts.first, 10);
        }
        state.consumeCustomRouteFit();
      });
    }

    if (state.resetFocusPoint != null) {
      // איפוס מפה בוצע — מחזיר את המצלמה למרכז ברירת המחדל, באותו דפוס כמו שאר טריגרי הקפיצה
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _mapController.move(state.resetFocusPoint!, 7); // אותו zoom כמו initialZoom בפתיחת האפליקציה
        state.consumeResetFocus(); // מסמן שהקפיצה בוצעה, מונע קפיצה חוזרת ברינדור הבא
      });
    }

    if (state.notamFitPending) {
      // בלי זה, אזורי NOTAM קטנים (500 מ'-כמה ק"מ) נראים כנקודה זעירה מתחת לסמן ולא
      // כפוליגון/מעגל בזום ארצי רגיל — מתאים את התצוגה לגבולות כל האזורים המוצגים כרגע
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final bounds = _notamVisibleBounds(state);
        if (bounds != null) {
          _mapController.fitCamera(CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.all(40),
            maxZoom: 14, // מונע התקרבות מוגזמת כשמוצג רק אזור בודד קטן מאוד
          ));
        }
        state.consumeNotamFit();
      });
    }

    return Scaffold(
      resizeToAvoidBottomInset: true,
      bottomNavigationBar: BottomAppBar(
        padding: EdgeInsets.zero,
        height: 60,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavBtn(icon: Icons.layers_outlined, label: 'שכבות', onTap: () => _openSheet(context, const LayersPanel(), scrollControlled: true)),
              _NavBtn(icon: Icons.my_location_outlined, label: 'מיקום', onTap: () => _openSheet(context, const LocationPanel(), scrollControlled: true)),
              _NavBtn(icon: Icons.flight_outlined, label: 'טיסות', onTap: () => _openSheet(context, const FlightPanel(), scrollControlled: true)),
            ],
          ),
        ),
      ),
      body: Stack(
        children: [
          // ── מפה מסך מלא ──
          FlutterMap(
            key: _mapKey,
            mapController: _mapController,
            options: MapOptions(
              initialCenter: const LatLng(31.5, 34.9),
              initialZoom: 7,
              onTap: _selectMode ? null : (_, point) => _onMapTap(state, point),
              interactionOptions: InteractionOptions(
                flags: (_selectMode || _draggingHandleIdx != null)
                    ? InteractiveFlag.none
                    : InteractiveFlag.all,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: state.tileUrl,
                subdomains: const ['a', 'b', 'c'],
                userAgentPackageName: 'com.mapsapp.maps_gui_android',
              ),
              if (state.selectionStart != null && state.selectionEnd != null)
                PolygonLayer(polygons: [
                  Polygon(
                    points: _rectPoints(state.selectionStart!, state.selectionEnd!),
                    color: cs.primary.withAlpha(40),
                    borderColor: cs.primary,
                    borderStrokeWidth: 2,
                  ),
                ]),
              if (state.activeLayer == LayerType.elevation) _buildElevLayer(state),
              if (state.activeLayer == LayerType.temperature) _buildTempLayer(state),
              if (state.manualHeatImageBytes != null && state.manualHeatBounds != null)
                OverlayImageLayer(overlayImages: [
                  OverlayImage(
                    bounds: state.manualHeatBounds!,
                    opacity: 0.8,
                    imageProvider: MemoryImage(state.manualHeatImageBytes!),
                  ),
                ]),
              // גבול עיר: אם יש טבעות גבול אמיתיות מ-OSM (polygon_geojson) מציירים אותן מודגשות;
              // אחרת נופלים חזרה לתיבה המלבנית (bounds) — עדיין עדיף על כלום
              if (state.cityBoundaryRings.isNotEmpty)
                PolygonLayer(polygons: [
                  for (final ring in state.cityBoundaryRings)
                    Polygon(
                      points: ring,
                      color: cs.tertiary.withAlpha(40),
                      borderColor: cs.tertiary,
                      borderStrokeWidth: 3.5,
                    ),
                ])
              else if (state.cityBounds != null)
                PolygonLayer(polygons: [
                  Polygon(
                    points: [
                      LatLng(state.cityBounds!.south, state.cityBounds!.west),
                      LatLng(state.cityBounds!.south, state.cityBounds!.east),
                      LatLng(state.cityBounds!.north, state.cityBounds!.east),
                      LatLng(state.cityBounds!.north, state.cityBounds!.west),
                    ],
                    color: cs.tertiary.withAlpha(25),
                    borderColor: cs.tertiary,
                    borderStrokeWidth: 3.5,
                  ),
                ]),
              // ── שכבת "אזורי פעילות רחפנים (NOTAM)" — צורות + סמני פרטים לחיצים ──
              if (state.activeNotamCategories.isNotEmpty) ..._buildUasNotamLayers(state),
              // ── שכבת "אזורי תיאום כטב"ם" — נתונים סטטיים, לא תלויים ב-state ──
              if (state.uasCoordActive) ..._buildUasCoordZonesLayers(),
              // ── שכבת "גבולות CTR שדות תעופה" — נתונים סטטיים ממקור AIP רשמי ──
              if (state.airportCtrActive) ..._buildAirportCtrZonesLayers(),
              if (state.flightData != null) ...[
                // הקו הכחול הרגיל מוסתר (לא נמחק) כשהערכת מסלול מוצגת — מוחלף בקטעים צבעוניים,
                // בדיוק כמו flightPolyline מוסתר ב-MAP.py (Desktop) בזמן שהערכה פעילה
                if (state.flightData!.path.length >= 2 && !state.dopplerRuns.any((r) => r.kind == 'route' && r.routeSrc == 'fr24' && r.visible)) // FR-D-304: מוסתר רק כשמוצגת הערכה של טיסת ה-FR24
                  PolylineLayer(polylines: [
                    Polyline(
                      points: state.flightData!.path,
                      color: const Color(0xFF89b4fa),
                      strokeWidth: 3,
                    ),
                  ]),

                if (state.flightData!.current != null)
                  MarkerLayer(markers: [
                    Marker(
                      point: state.flightData!.current!,
                      width: 32, height: 32,
                      child: const Icon(Icons.flight, color: Color(0xFFa6e3a1), size: 28),
                    ),
                  ]),
              ],
              if (state.pinnedPoints.isNotEmpty)
                MarkerLayer(
                  markers: state.pinnedPoints.map((p) => Marker(
                    point: p,
                    width: 30, height: 30,
                    child: const Icon(Icons.place, color: Color(0xFFf38ba8), size: 28),
                  )).toList(),
                ),
              // סמן על נקודת הלחיצה למזג אוויר — היה חסר: הכרטיס נפתח בלי שום סימון חזותי על המפה עצמה
              if (state.weatherPoint != null)
                MarkerLayer(markers: [
                  Marker(
                    point: state.weatherPoint!, // נקודת הלחיצה ששלפה את מזג האוויר
                    width: 30, height: 30, // אותו גודל כמו שאר הסמנים במפה, לעקביות
                    child: const Icon(Icons.location_on, color: Color(0xFFf9e2af), size: 28), // צהוב — מבדיל מהסיכות הידניות (ורוד) ומהגובה
                  ),
                ]),
              if (state.rulerPoints.length >= 2)
                PolylineLayer(polylines: [
                  Polyline(
                    points: state.rulerPoints,
                    color: const Color(0xFFa6e3a1),
                    strokeWidth: 2.5,
                    pattern: StrokePattern.dashed(segments: const [10, 6]),
                  ),
                ]),
              if (state.rulerPoints.isNotEmpty)
                MarkerLayer(markers: state.rulerPoints.map((p) => Marker(
                  point: p, width: 14, height: 14,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFa6e3a1),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                )).toList()),
              // ── FR-D-308: המכ"מים המוצבים — גזרות כיסוי וסמנים עם שם; לחיצה פותחת חלון פעולות ──
              ...buildRadarSitesLayers(context.watch<RadarTrackController>(), _showSiteSheet),
              // ── שכבות קו ראייה: קטעי פוליגון ירוק/אדום וסמני תצפית/יעד ──
              ..._buildLosLayers(state), // כל הסשנים הפעילים
              // ── שכבות רדיוס-ראייה רדיאלי — תצוגה מקדימה או תוצאה מחושבת ──
              ..._buildRadialLosLayers(state),
              // ── שכבות תצפית מכ"ם דופלר — תצוגה מקדימה או תוצאה מחושבת (תלת-צבעונית) ──
              ..._buildRadarDopplerLayers(state),
              for (final r in state.dopplerRuns.where((r) => r.kind == 'route' && r.visible && r.route != null)) ..._buildRouteEvalLayers(r.route!, r == state.dopplerSel), // FR-D-304: כל הערכות המסלול המוצגות (כולל מסלול מתוכנן); לחיצה — רק על הנבחרת
              // ── שכבת "מסלול טיסה מותאם" — קו סגור + סמנים ממוספרים לפי הנקודות שהוזנו ──
              ..._buildCustomRouteLayers(state),
              // ── כלי בדיקת מעקב המכ"ם (שלב ג'): מפת חום, מסלול בליסטי/רקטה, מסלול צבוע ומניפת LOS ──
              ...buildRadarTrackLayers(context.watch<RadarTrackController>(), _rtTrackHit, _rtPlaceHit,
                  (p) => context.read<RadarTrackController>().placeRadarAt(p)),
              // ── A6: ירי מאזור לאזור — אזורים, ציור פעיל, מפות חום, מסלולים ירוק/אדום ──
              ...buildAreaFireLayers(context.watch<AreaFireController>()),
              // ── סמן תצפית זמני: מוצג לאחר לחיצה ראשונה בטרם בחירת יעד ──
              if (state.losCurObs != null)
                CircleLayer(circles: [
                  CircleMarker(
                    point: state.losCurObs!,   // מיקום נקודת התצפית הממתינה
                    radius: 9,
                    color: const Color(0xFF4488FF).withAlpha(200), // כחול מלוא-שקוף
                    borderColor: Colors.white,
                    borderStrokeWidth: 2,
                  ),
                ]),
              SimpleAttributionWidget( // ייחוס גלוי תמיד — מדיניות אריחי OSM אוסרת הסתרה מאחורי כפתור (היה RichAttributionWidget מקופל)
                source: Text('${wrapAttribution(state.tileAttribution)}\nData: Open-Meteo.com · SRTM courtesy of USGS', style: const TextStyle(fontSize: 10)), // קרדיט שכבת הרקע + Open-Meteo (CC BY 4.0) + גבהים מקומיים SRTM (USGS). FR-D-319: בשורות קצרות, כדי שלא ייחתך במסך לאורך
              ),
            ],
          ),

          // ── AppBar צף ──
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 12,
            right: 12,
            child: Material(
              color: cs.surfaceContainerHigh.withAlpha(235), // רקע כהה-רך במקום שחור כמעט-מלא — עקבי עם שאר הכרטיסים הצפים (למשל _WeatherCard)
              borderRadius: BorderRadius.circular(14),
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4), // ריפוד אופקי מצומצם — מפנה מקום ל-5 הכפתורים בלי לדחוק את הכותרת
                child: Row(
                  children: [
                    // כפתור בחירת אזור
                    IconButton(
                      visualDensity: VisualDensity.compact, // כפתור צפוף יותר — 5 כפתורים + כותרת בשורה אחת בלי גלישה
                      constraints: const BoxConstraints(), // מבטל את שטח המגע המינימלי הרחב של IconButton (48x48) לטובת צפיפות
                      padding: const EdgeInsets.all(12), // F-026: שטח-מגע ~45x45 (≥WCAG 2.5.5 44x44) בלי לשנות את גודל האייקון
                      iconSize: 21, // אייקון מעט קטן יותר מברירת המחדל (24), תואם לצפיפות הכפתורים
                      tooltip: _selectMode ? 'בטל בחירה' : 'בחר אזור על המפה',
                      icon: Icon(
                        _selectMode ? Icons.cancel_outlined : Icons.crop_free,
                        color: _selectMode ? cs.error : cs.onSurface,
                      ),
                      onPressed: () async {
                        if (!_selectMode) {
                          // שמור הפניה ל-ScaffoldMessenger לפני ה-await כדי לא להשתמש ב-context אחריו
                          final messenger = ScaffoldMessenger.of(context);
                          final ok = await _confirmNewSelection(state);
                          if (!ok || !mounted) return; // המשתמש ביטל, או Widget הוסר
                          state.resetForNewSelection();
                          // הצג הסבר קצר בכניסה למצב בחירה — SnackBar נעלם אוטומטית
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('גרור או הקש שתי נקודות לבחירת אזור, ואז טען שכבה מהתפריט'),
                              duration: Duration(seconds: 4),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                        setState(() { _selectMode = !_selectMode; _isDragging = false; });
                      },
                    ),
                    Expanded(
                      child: Text(
                        _selectMode
                            ? (state.selectionStart == null
                                ? 'הקש או גרור לבחירה'
                                : state.selectionEnd == null
                                    ? 'הקש נקודה שנייה'
                                    : 'אזור נבחר ✓')
                            : 'מפה אינטראקטיבית',
                        textAlign: TextAlign.center,
                        maxLines: 1, // שורה אחת קבועה — לא גולש לשורה שנייה שדוחקת את הכפתורים
                        overflow: TextOverflow.ellipsis, // גזירה עם "..." אם עדיין לא נכנס ברוחב הפנוי
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5, // הוקטן מ-14 — היה גולש לשורה שנייה עם 5 הכפתורים
                          color: _selectMode ? cs.primary : cs.onSurface,
                        ),
                      ),
                    ),
                    // כפתור מדידת מרחק
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(12), // F-026: שטח-מגע ≥44x44
                      iconSize: 21,
                      tooltip: state.rulerMode ? 'סיים מדידה' : 'מדד מרחק',
                      icon: Icon(
                        Icons.straighten,
                        color: state.rulerMode ? cs.primary : cs.onSurface,
                      ),
                      onPressed: state.toggleRuler, // הפעל/כבה כלי מדידה
                    ),
                    // כפתור קו ראייה (LOS) — עין פעילה/לא פעילה
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(12), // F-026: שטח-מגע ≥44x44
                      iconSize: 21,
                      tooltip: state.losMode ? 'בטל קו ראייה' : 'קו ראייה',
                      icon: Icon(
                        state.losMode ? Icons.visibility : Icons.visibility_outlined, // עין מלאה=פעיל
                        color: state.losMode ? cs.primary : cs.onSurface,
                      ),
                      onPressed: state.toggleLosMode, // הפעל/כבה מצב LOS
                    ),
                    // כפתור בחירת נקודות חום ידנית — מקביל ל"בחר נקודות" בדסקטופ
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(12), // F-026: שטח-מגע ≥44x44
                      iconSize: 21,
                      tooltip: state.manualHeatMode ? 'סיים חום ידני' : 'חום ידני',
                      icon: Icon(
                        state.manualHeatMode ? Icons.local_fire_department : Icons.local_fire_department_outlined,
                        color: state.manualHeatMode ? cs.primary : cs.onSurface,
                      ),
                      onPressed: () {
                        final entering = !state.manualHeatMode;
                        state.toggleManualHeatMode();
                        if (entering) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('הקש על המפה להוספת נקודות חום'),
                              duration: Duration(seconds: 4),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                    ),
                    // כפתור איפוס מפה — מנקה את כל השכבות/הכלים/הסימונים ומחזיר למרכז ברירת המחדל
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(12), // F-026: שטח-מגע ≥44x44
                      iconSize: 21,
                      tooltip: 'איפוס מפה',
                      icon: Icon(Icons.restart_alt, color: cs.onSurface), // אייקון "התחל מחדש" סטנדרטי, מזוהה מיד
                      onPressed: () async {
                        final ok = await _confirmReset(context); // פעולה הרסנית — דורשת אישור מפורש קודם
                        if (!ok || !mounted) return; // המשתמש ביטל, או ה-widget הוסר בזמן ההמתנה לדיאלוג
                        state.resetMap(); // ניקוי כל מצב המפה (MapState)
                        setState(() { _selectMode = false; _isDragging = false; _draggingHandleIdx = null; }); // איפוס גם מצב הבחירה המקומי, שלא חי ב-MapState
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── מחוון טעינה (גבהים, טמפ', LOS, חיפוש עיר או NOTAM רחפנים) ──
          if (state.elevLoading || state.tempLoading || state.losLoading || state.citySearchLoading || state.uasNotamLoading)
            Positioned(
              top: MediaQuery.of(context).padding.top + 124, // FR-D-288: מתחת לבורר המכ"ם הגלובלי (היה 100 קבוע)
              left: 0,
              right: 0,
              child: const Center(child: _LoadingChip()),
            ),

          // ── תג גרסה — פינה שמאלית-עליונה, מתחת ל-AppBar הצף (סימטרי לכפתורי Undo/Redo בפינה הימנית) ──
          // מקור: lib/version.dart, מסונכרן ידנית מול VERSION בשורש הפרויקט (Desktop) — לא נקרא בזמן ריצה
          // מקובץ חיצוני כי אין גישה לעץ המקור אחרי אריזה ל-APK.
          Positioned(
            top: MediaQuery.of(context).padding.top + 56,
            left: 12,
            child: Material(
              color: cs.surfaceContainerHigh.withAlpha(200),
              borderRadius: BorderRadius.circular(10),
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text('V$kAppVersion', style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
              ),
            ),
          ),

          // ── כפתורי Undo/Redo — פינה ימנית-עליונה, מתחת ל-AppBar הצף (ר' MapState.performUndo/performRedo) ──
          Positioned(
            top: MediaQuery.of(context).padding.top + 56,
            right: 12,
            child: Material(
              color: cs.surfaceContainerHigh.withAlpha(235),
              borderRadius: BorderRadius.circular(10),
              elevation: 3,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(),
                    iconSize: 19,
                    padding: const EdgeInsets.all(13), // F-026: שטח-מגע ≥44x44 (היה 6, נותן 31x31)
                    tooltip: state.canUndo ? 'בטל: ${state.undoLabel}' : 'בטל פעולה',
                    icon: Icon(Icons.undo, color: state.canUndo ? cs.onSurface : cs.onSurfaceVariant.withAlpha(90)),
                    onPressed: state.canUndo ? state.performUndo : null,
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(),
                    iconSize: 19,
                    padding: const EdgeInsets.all(13), // F-026: שטח-מגע ≥44x44 (היה 6, נותן 31x31)
                    tooltip: state.canRedo ? 'בצע שוב: ${state.redoLabel}' : 'בצע שוב',
                    icon: Icon(Icons.redo, color: state.canRedo ? cs.onSurface : cs.onSurfaceVariant.withAlpha(90)),
                    onPressed: state.canRedo ? state.performRedo : null,
                  ),
                ],
              ),
            ),
          ),

          // ── שכבת גרירה לבחירת אזור ──
          if (_selectMode)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) {
                  final pt = _screenToLatLng(d.localPosition);
                  if (pt == null) return;
                  if (state.selectionStart == null || state.selectionEnd != null) {
                    state.startSelection(pt);
                  } else {
                    state.updateSelection(pt);
                    setState(() => _selectMode = false);
                  }
                },
                onPanStart: (d) {
                  final pt = _screenToLatLng(d.localPosition);
                  if (pt == null) return;
                  state.startSelection(pt);
                  setState(() => _isDragging = true);
                },
                onPanUpdate: (d) {
                  if (!_isDragging) return;
                  final pt = _screenToLatLng(d.localPosition);
                  if (pt != null) state.updateSelection(pt);
                },
                onPanEnd: (_) {
                  if (!_isDragging) return;
                  setState(() { _isDragging = false; _selectMode = false; });
                },
                onPanCancel: () => setState(() { _isDragging = false; }),
                onLongPressStart: (d) {
                  final pt = _screenToLatLng(d.localPosition);
                  if (pt == null) return;
                  state.startSelection(pt);
                  setState(() => _isDragging = true);
                },
                onLongPressMoveUpdate: (d) {
                  if (!_isDragging) return;
                  final pt = _screenToLatLng(d.localPosition);
                  if (pt != null) state.updateSelection(pt);
                },
                onLongPressEnd: (_) {
                  if (!_isDragging) return;
                  setState(() { _isDragging = false; _selectMode = false; });
                },
                onLongPressCancel: () => setState(() { _isDragging = false; }),
              ),
            ),

          // ── הנחיה בחירת אזור ──
          if (_selectMode)
            Positioned(
              // + viewPadding.bottom — ר' עמודת הכרטיסים/המקראות למטה; זו הייתה חסרה כאן
              // (אותה מחלקת באג עם פס הניווט הפיזי שכבר תוקנה במקומות אחרים)
              bottom: 30 + MediaQuery.of(context).viewPadding.bottom,
              left: 20,
              right: 20,
              child: IgnorePointer(
                child: Material(
                  color: cs.inverseSurface.withAlpha(220),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Text(
                      state.selectionStart == null
                          ? 'גרור / לחץ-ארוך / הקש פעמיים לבחירה'
                          : state.selectionEnd == null
                              ? 'הקש שוב — נקודת סיום'
                              : 'אזור נבחר ✓  גרור פינה לעריכה',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onInverseSurface, fontSize: 13),
                    ),
                  ),
                ),
              ),
            ),

          // ── ידיות עריכת בחירה ──
          if (!_selectMode && state.selectionStart != null && state.selectionEnd != null)
            _buildHandlesOverlay(state, cs),

          // ── ידיות גרירה לרדיוס-ראייה רדיאלי (זווית+טווח) ──
          if (state.radialLosMode && state.radialLosObs != null)
            _buildRadialLosHandlesOverlay(state),

          // ── ידיות גרירה לתצפית מכ"ם דופלר (זווית+טווח) ──
          if (state.radarMode && state.radarObs != null)
            _buildRadarDopplerHandlesOverlay(state),

          // ── פאנל פרופיל קו ראייה (תחתית) ──
          if (state.losSessions.any((s) => s.points.isNotEmpty)) // הצג רק אם יש סשן מחושב
            _LosProfilePanel(state: state, cs: cs),

          // ── פאנל חתך-צד לקרן ממכ"ם-דופלר (תחתית) — אותו מיקום כמו פאנל קו-הראייה בכוונה;
          // אם שניהם רלוונטיים בו-זמנית (נדיר), זה שנוסף מאוחר יותר ב-Stack מכסה את השני,
          // לא מתנגש/נשבר חזותית — המשתמש יכול לסגור אותו ולחשוף את שמתחתיו ──
          if (state.radarProfileLoading || state.radarProfileError != null || state.radarProfileResult != null)
            _RadarProfilePanel(state: state, cs: cs),

          // ── הנחיה: הוראות לחיצה במצב LOS ──
          if (state.losMode && !_selectMode)
            Positioned(
              // + viewPadding.bottom — אותו תיקון פס ניווט כמו הנחיית בחירת האזור למעלה
              bottom: (state.losSessions.any((s) => s.points.isNotEmpty) ? 195 : 30) +
                  MediaQuery.of(context).viewPadding.bottom, // מעל הפאנל אם פתוח
              left: 20,
              right: 20,
              child: IgnorePointer(
                child: Material(
                  color: cs.inverseSurface.withAlpha(220),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Text(
                      context.watch<RadarTrackController>().sharedObs('los') != null && state.losCurObs == null
                          ? 'הקש על נקודת היעד (הצופה: המכ"ם הפעיל)' // FR-D-288: מכ"ם פעיל ומחובר
                          : state.losCurObs == null
                          ? 'הקש על נקודת התצפית' // הוראה ללחיצה ראשונה
                          : 'הקש על נקודת היעד',  // הוראה ללחיצה שנייה
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onInverseSurface, fontSize: 13),
                    ),
                  ),
                ),
              ),
            ),

          // ── שגיאת LOS ──
          // הטקסט עטוף ב-IgnorePointer כדי שמגעי המשתמש יעברו למפה מתחתיו
          // רק כפתור ה-X מקבל מגעים — כך לא נחסמות ידיות הגרירה של בחירת אזור
          if (state.losError != null)
            Positioned(
              top: 110,
              left: 20,
              right: 20,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // חלק הטקסט — IgnorePointer: מגעים עוברים למפה
                  Expanded(
                    child: IgnorePointer(
                      child: Material(
                        color: cs.errorContainer,
                        borderRadius: const BorderRadius.only(
                          topLeft:     Radius.circular(12),
                          bottomLeft:  Radius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                          child: Row(children: [
                            Icon(Icons.error_outline, size: 14, color: cs.onErrorContainer),
                            const SizedBox(width: 6),
                            Expanded(child: Text(state.losError!,
                                style: TextStyle(fontSize: 11, color: cs.onErrorContainer),
                                maxLines: 2, overflow: TextOverflow.ellipsis)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  // כפתור X — מקבל מגעים; סוגר רק את השגיאה ללא מחיקת סשנים
                  GestureDetector(
                    onTap: state.clearLosError, // מנקה losError בלבד
                    child: Material(
                      color: cs.errorContainer,
                      borderRadius: const BorderRadius.only(
                        topRight:    Radius.circular(12),
                        bottomRight: Radius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Icon(Icons.close, size: 14, color: cs.onErrorContainer),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // ── כפתורי/פאנלי רדיוס-ראייה רדיאלי + מכ"ם דופלר — עצמאיים, לא בתפריט העליון (שם כבר ──
          // 5 כפתורים בשורה אחת, ר' AppBar הצף). עמודה אחת (לא שני Positioned נפרדים עם קיזוזים
          // ידניים) כדי ששני הפאנלים לעולם לא יחפפו זה את זה, גם כששניהם פתוחים בו-זמנית.
          // חייבים לעטוף גם בגובה חסום+גלילה **ברמת העמודה המשולבת** (לא רק בתוך כל פאנל בנפרד) —
          // כשהמכ"ם-דופלר (22 שדות) וגם רדיוס-הראייה פתוחים יחד, הגובה המשולב חורג מהמסך במכשירים
          // רבים ומתנגש חזותית עם ווידג'טים אחרים למטה (סרגל קנה-המידה/כרטיס מזג האוויר) — נמצא
          // בבדיקה חיה של המשתמש (צילום מסך: מספרים חתוכים, טקסט זר מציץ מבין השדות).
          Positioned(
            top: MediaQuery.of(context).padding.top + 126, // FR-D-288: מתחת לבורר המכ"ם הגלובלי (היה 150 קבוע; זהה כשפס הסטטוס 24)
            right: 12,
            child: ConstrainedBox(
              // viewInsets.bottom = גובה המקלדת כשפתוחה (0 כשסגורה) — בלעדיו, גובה הפאנל המותר
              // לא מצטמצם כשהמקלדת נפתחת, והשדה שבו המשתמש הקליד נשאר מוסתר מתחתיה (נמצא בבדיקה
              // חיה: "התפריטים מוסתרים ע"י המקלדת, בעיקר הכלים החדשים"). עם ההפחתה כאן, ה-
              // SingleChildScrollView שמסביב מגלגל את השדה הפעיל לתוך השטח הנותר מעל המקלדת
              // (מנגנון סטנדרטי של Flutter — TextField מבקש scroll-into-view מה-Scrollable שמעליו).
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height - (MediaQuery.of(context).padding.top + 126) // FR-D-288: אותו top כמו למעלה
                    - MediaQuery.of(context).padding.bottom - 70
                    - MediaQuery.of(context).viewInsets.bottom,
              ),
              child: ScrollPane( // FR-D-313: פס גלילה גלוי וניתן לגרירה — רואים שיש עוד פרמטרים למטה
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _RadialLosPanel(state: state, cs: cs),
                    const SizedBox(height: 8),
                    _RadarDopplerPanel(state: state, cs: cs),
                    const SizedBox(height: 8),
                    _CustomRoutePanel(state: state, cs: cs),
                    const SizedBox(height: 8),
                    BallisticsPanel(cs: cs), // כלי מסלול בליסטי (MPM) — Stage 3 (FR-D-237)
                    const SizedBox(height: 8),
                    RadarTrackPanel(cs: cs), // כלי בדיקת מעקב המכ"ם — שלב ג' (FR-D-283)
                  ],
                ),
              ),
            ),
          ),

          // ── FR-D-288: בורר המכ"ם הגלובלי — תמיד גלוי, בין תג הגרסה לכפתורי Undo/Redo; אחרי עמודת הכלים כדי להיות מעליה ──
          Positioned(
            top: MediaQuery.of(context).padding.top + 56,
            left: 8, right: 8, // FR-D-312: כמעט כל הרוחב — השמות נראים. מכווץ — כפתור קטן במרכז (לא מכסה את תג הגרסה ואת Undo/Redo); פתוח — זמנית מעליהם
            child: Align(alignment: Alignment.topCenter, child: GlobalRadarBar(cs: cs, onZoom: (la, lo) => _mapController.move(LatLng(la, lo), max(_mapController.camera.zoom, 10)))), // FR-D-308: זום מרשימת הניהול
          ),

          // ── FR-D-288: פס המכ"ם בכלי קו הראייה (אין לכלי פאנל פרמטרים) — מיקום הצופה + "צופה נפרד" ──
          if (state.losMode)
            Positioned(
              top: MediaQuery.of(context).padding.top + 126,
              left: 12,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: Material(color: cs.surface.withAlpha(235), borderRadius: BorderRadius.circular(8), elevation: 3,
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Directionality(textDirection: TextDirection.rtl, child: Column(mainAxisSize: MainAxisSize.min, children: [
                          ActiveProfileBar(cs: cs, detach: 'los', notes: false), // המכ"ם הפעיל + "צופה נפרד"
                          LosParamsForm(cs: cs), // FR-D-290: גובה בחינה, מרווח רכס וגזרה
                        ])))),
              ),
            ),

          // ── מקראות שכבות רחפנים + הודעת כלל VLOS — עמודה אחת כדי שלא יתנגשו זו בזו ──
          // viewPadding.bottom = גובה פס הניווט הפיזי של אנדרואיד (לא רק BottomAppBar של האפליקציה) —
          // בלעדיו האלמנטים האלה נחסמים חלקית/לגמרי מאחורי פס הניווט במכשירים edge-to-edge (ר' _LosProfilePanel)
          // ── עמודת bottom-left: כרטיס מדידה + כרטיס גובה + מקראות שכבות + VLOS ──
          // כולם מורכבים בעמודה אחת (ולא כ-Positioned נפרדים עם קיזוזי bottom שונים)
          // כדי שלעולם לא יחפפו זה את זה — כשל שחזר על עצמו כמה פעמים עם קיזוזים ידניים
          Positioned(
            bottom: 14 + MediaQuery.of(context).viewPadding.bottom,
            left: 12,
            child: ConstrainedBox(
              // חסימת גובה + גלילה הפוכה (reverse) — כשכל הכרטיסים/מקראות פעילים בו-זמנית (סרגל
              // מדידה+גובה+שתי מקראות+VLOS+קנה-מידה), העמודה יכולה לחרוג מעל קצה המסך העליון
              // ולדחוק את הפריטים העליונים (המקראות) מחוץ לתצוגה — נמצא בבדיקה חיה של המשתמש
              // אחרי שסרגל קנה-המידה הועבר לכאן. reverse:true משאיר את הפריטים התחתונים (VLOS
              // וסרגל קנה-המידה, החשובים תמיד) גלויים כברירת מחדל; הכרטיסים הזמניים (מדידה/גובה)
              // ניתנים לגלילה אם אין מספיק מקום, במקום להיעלם בלי שום דרך לראות אותם.
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height
                    - MediaQuery.of(context).padding.top - 14 - MediaQuery.of(context).viewPadding.bottom - 90,
              ),
              child: SingleChildScrollView(
                reverse: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (state.rulerPoints.length >= 2) ...[
                      _RulerCard(state: state, cs: cs),
                      const SizedBox(height: 6),
                    ],
                    if (state.tappedElevPoint != null) ...[
                      _ElevationCard(state: state, cs: cs),
                      const SizedBox(height: 6),
                    ],
                    if (state.uasCoordActive) ...[
                      const _UasCoordLegend(),
                      const SizedBox(height: 6),
                    ],
                    if (state.activeNotamCategories.isNotEmpty) ...[
                      _UasNotamLegend(activeCategories: state.activeNotamCategories),
                      const SizedBox(height: 6),
                    ],
                    const _VlosInfoButton(),
                    // סרגל קנה-המידה הועבר לצד שמאל (מ-bottom-right) — בקצה ימין הוא היה עלול להיחסם
                    // ע"י פאנל רדיוס-הראייה/מכ"ם-דופלר כשהוא ארוך (הרבה שדות, כולל "עמדות שמורות")
                    const SizedBox(height: 6),
                    _ScaleBar(mapController: _mapController),
                  ],
                ),
              ),
            ),
          ),

          // ── עמודת bottom-right: כרטיס מזג אוויר בלבד (סרגל קנה-המידה עבר לעמודת bottom-left) ──
          if (state.weatherPoint != null)
            Positioned(
              bottom: 14 + MediaQuery.of(context).viewPadding.bottom,
              right: 12,
              child: _WeatherCard(state: state, cs: cs),
            ),
        ],
      ),
    );
  }

  // בונה את שכבות המפה עבור כל סשני LOS: קטעי קו (ירוק/אדום) וסמני נקודות
  List<Widget> _buildLosLayers(MapState state) {
    final layers = <Widget>[];
    for (final session in state.losSessions) {
      if (session.points.length < 2) continue; // נדרשות לפחות שתי נקודות לציור קו
      // ── בניית קטעי polyline לפי נראות ──
      final visSegs = <List<LatLng>>[]; // קטעים גלויים לציור בירוק
      final blkSegs = <List<LatLng>>[]; // קטעים חסומים לציור באדום
      final unkSegs = <List<LatLng>>[]; // FR-D-324 (R-09): קטעים "לא ידוע" (חסרים נתוני גובה) — בסגול-ורוד
      int st(LosPoint p) => p.unknown ? 2 : (p.visible ? 1 : 0); // FR-D-324: מצב משולש — 0 חסום, 1 גלוי, 2 לא ידוע
      void put(int s, List<LatLng> seg) => (s == 1 ? visSegs : (s == 2 ? unkSegs : blkSegs)).add(seg); // FR-D-324: מיון קטע לרשימה שלו
      var cur = [LatLng(session.points.first.lat, session.points.first.lon)]; // קטע נוכחי
      var curSt = st(session.points.first); // FR-D-324: מצב הקטע הנוכחי (היה curVis בוליאני)
      for (int i = 1; i < session.points.length; i++) {
        final p  = session.points[i];
        final pt = LatLng(p.lat, p.lon);
        if (st(p) == curSt) { // FR-D-324: השוואה לפי המצב המשולש
          cur.add(pt); // אותו סטטוס — המשך קטע
        } else {
          cur.add(pt); // סיים קטע קיים עם נקודת מעבר
          put(curSt, cur); // מיין לרשימה המתאימה (FR-D-324: כולל "לא ידוע")
          cur    = [pt]; // התחל קטע חדש
          curSt  = st(p); // FR-D-324: מצב הקטע החדש
        }
      }
      if (cur.length >= 2) { // הוסף קטע אחרון אם ארוך מספיק
        put(curSt, cur); // FR-D-324: לרשימה של המצב שלו
      }
      // ── ציור קטעים גלויים (ירוק) ──
      if (visSegs.isNotEmpty) {
        layers.add(PolylineLayer(polylines: visSegs.map((s) => Polyline(
          points: s, color: const Color(0xFF44CC44), strokeWidth: 3, // ירוק לנראות
        )).toList()));
      }
      // ── ציור קטעים חסומים (אדום) ──
      if (blkSegs.isNotEmpty) {
        layers.add(PolylineLayer(polylines: blkSegs.map((s) => Polyline(
          points: s, color: const Color(0xFFFF4444), strokeWidth: 3, // אדום לחסימה
        )).toList()));
      }
      // ── FR-D-324 (R-09, D-M7): ציור קטעים "לא ידוע" (סגול-ורוד, כמו ב-Desktop) ──
      if (unkSegs.isNotEmpty) {
        layers.add(PolylineLayer(polylines: unkSegs.map((s) => Polyline(
          points: s, color: kUnknownColor, strokeWidth: 3, // FR-D-324: צבע "לא ידוע" המשותף
        )).toList()));
      }
      // ── סמני תצפית (מלא) ויעד (חלול) בצבע הסשן ──
      layers.add(CircleLayer(circles: [
        CircleMarker(
          point: session.obs, radius: 9,
          color: session.color.withAlpha(220),  // סמן תצפית מלא בצבע הסשן
          borderColor: Colors.white, borderStrokeWidth: 2,
        ),
        CircleMarker(
          point: session.tgt, radius: 9,
          color: session.color.withAlpha(100),  // סמן יעד שקוף יותר
          borderColor: session.color, borderStrokeWidth: 2,
        ),
      ]));
    }
    return layers; // רשימת שכבות לכל הסשנים
  }

  // בונה את שכבות המפה לרדיוס-ראייה רדיאלי — תצוגה מקדימה (אין תוצאה עדיין, לפי השדות
  // הנוכחיים בלבד) או תוצאה מחושבת (פוליגון רקע + קו חישור ירוק/אדום לכל אזימוט, כמו Desktop)
  List<Widget> _buildRadialLosLayers(MapState state) {
    final layers = <Widget>[];
    final obs = state.radialLosObs;
    if (obs == null) return layers; // אין עדיין נקודת תצפית — אין מה לצייר
    const distCalc = Distance();
    final shown = state.radialRuns.where((r) => r.visible && r.radial != null).toList(); // FR-D-309: כל החישובים המוצגים

    if (!shown.any((r) => r.radial!.observer == obs)) { // FR-D-309: אין תוצאה מוצגת למשקיף הנוכחי
      // תצוגה מקדימה בלבד — שני קווים מקווקווים מהמשקיף, לפי השדות הנוכחיים, לא מחושבת
      final rangeM = state.radialRangeKm * 1000;
      final startPt = distCalc.offset(obs, rangeM, state.radialStartBearingDeg);
      final endPt = distCalc.offset(obs, rangeM, state.radialEndBearingDeg);
      layers.add(PolylineLayer(polylines: [
        Polyline(points: [obs, startPt], color: const Color(0xFFF9E2AF), strokeWidth: 1.5,
            pattern: StrokePattern.dashed(segments: [8, 6])), // לא const — הבנאי ניגש ל-segments.length, לא valid בהקשר const
        Polyline(points: [obs, endPt], color: const Color(0xFFF9E2AF), strokeWidth: 1.5,
            pattern: StrokePattern.dashed(segments: [8, 6])), // אותו תיקון — קו הסיום של המגזר
      ]));
    }
    for (final run in shown) { // FR-D-309: כל חישוב מוצג — פוליגון וחישורים משלו
      final result = run.radial!; // התוצאה של החישוב הזה
      // תוצאה מחושבת — פוליגון רקע צהוב מעומעם (הצבע העיקרי בחישורים) + קו חישור לכל אזימוט
      final polygonPoints = result.rays.map((r) => r.point).toList();
      if (result.spanDeg < 360) polygonPoints.insert(0, result.observer); // פרוסת-פיצה למגזר חלקי
      if (polygonPoints.length >= 3) {
        layers.add(PolygonLayer(polygons: [
          Polygon(points: polygonPoints, color: const Color(0xFFF9E2AF).withAlpha(30),
              borderColor: const Color(0xFFF9E2AF), borderStrokeWidth: run == state.radialSel ? 2.5 : 1.5), // FR-D-309: הנבחר בגבול עבה יותר
        ]));
      }
      final minRangeM = result.minRangeKm * 1000;
      final rangeM = result.rangeKm * 1000;
      final spokes = <Polyline>[];
      for (final ray in result.rays) {
        final nearPt = distCalc.offset(result.observer, minRangeM, ray.bearingDeg); // תחילת הדגימה — גבול אזור העיוור
        // ירוק — מתחילת הדגימה ועד הנקודה הגלויה האחרונה (תמיד מצויר, גם אם הכל גלוי)
        spokes.add(Polyline(points: [nearPt, ray.point], color: const Color(0xFF44CC44), strokeWidth: 3));
        if (ray.blocked) {
          // אדום — ממשיך מהנקודה הגלויה האחרונה עד סוף הטווח המבוקש, לא רק עד נקודת החסימה
          final farPt = distCalc.offset(result.observer, rangeM, ray.bearingDeg);
          spokes.add(Polyline(points: [ray.point, farPt], color: const Color(0xFFFF4444), strokeWidth: 3));
        } else if (ray.unknown) { // FR-D-324 (R-09, D-M7): חסרים נתוני גובה בדרך — "לא ידוע" עד סוף הטווח
          final farPt = distCalc.offset(result.observer, rangeM, ray.bearingDeg); // FR-D-324: סוף הטווח המבוקש
          spokes.add(Polyline(points: [ray.point, farPt], color: kUnknownColor, strokeWidth: 3)); // FR-D-324: סגול-ורוד, כמו ב-Desktop
        }
      }
      layers.add(PolylineLayer(polylines: spokes));
    }

    // סמן המשקיף עצמו — עיגול בצבע הייחודי לכלי הזה, לא חופף לאף שכבה אחרת
    layers.add(CircleLayer(circles: [
      CircleMarker(point: obs, radius: 9, color: const Color(0xFFF9E2AF),
          borderColor: const Color(0xFF333333), borderStrokeWidth: 2),
    ]));

    return layers;
  }

  // בונה את שכבות המפה לתצפית מכ"ם דופלר — אותו רעיון כמו רדיוס-הראייה, אך תוצאה
  // **תלת-צבעונית**: ירוק=מזוהה, כתום=כל הכיוון חסום דופלר (doppler_ok=false, גם אם
  // השטח/טווח המכ"ם היו מאפשרים גילוי), אדום=נחסם שטח או מעבר לטווח המכ"ם/סריקה.
  List<Widget> _buildRadarDopplerLayers(MapState state) {
    final layers = <Widget>[];
    final obs = state.radarObs;
    if (obs == null) return layers;
    const distCalc = Distance();
    final shown = state.dopplerRuns.where((r) => r.kind == 'scan' && r.visible && r.scan != null).toList(); // FR-D-304: כל הסריקות המוצגות

    if (shown.isEmpty) {
      // תצוגה מקדימה בלבד — שני קווים מקווקווים בציאן, לפי השדות הנוכחיים
      final rangeM = state.radarRangeKm * 1000;
      final startPt = distCalc.offset(obs, rangeM, state.radarStartBearingDeg);
      final endPt = distCalc.offset(obs, rangeM, state.radarEndBearingDeg);
      layers.add(PolylineLayer(polylines: [
        Polyline(points: [obs, startPt], color: const Color(0xFF22D3EE), strokeWidth: 1.5,
            pattern: StrokePattern.dashed(segments: [8, 6])),
        Polyline(points: [obs, endPt], color: const Color(0xFF22D3EE), strokeWidth: 1.5,
            pattern: StrokePattern.dashed(segments: [8, 6])),
      ]));
    }
    for (final run in shown) { // FR-D-304: כל חישוב בשכבה משלו; לחיצה על קרן — רק בנבחר
      final result = run.scan!; // התוצאה
      final polygonPoints = result.rays.map((r) => r.point).toList();
      if (result.spanDeg < 360) polygonPoints.insert(0, result.observer);
      if (polygonPoints.length >= 3) {
        layers.add(PolygonLayer(polygons: [
          Polygon(points: polygonPoints, color: const Color(0xFF22D3EE).withAlpha(26),
              borderColor: const Color(0xFF22D3EE), borderStrokeWidth: 1.5),
        ]));
      }
      final minRangeM = result.minRangeKm * 1000;
      final rangeM = result.rangeKm * 1000;
      final spokes = <Polyline<int>>[];
      for (int i = 0; i < result.rays.length; i++) {
        final ray = result.rays[i];
        final nearPt = distCalc.offset(result.observer, minRangeM, ray.bearingDeg);
        // ירוק אם הכיוון "נראה" לדופלר, כתום אם כל הכיוון עיוור לו (ר' doppler_ok)
        final nearColor = ray.dopplerOk ? const Color(0xFF44CC44) : const Color(0xFFFF9500);
        // hitValue: i — אינדקס הקרן, נצרך ע"י _radarHitNotifier בלחיצה (ר' _onRadarRayHit)
        spokes.add(Polyline(points: [nearPt, ray.point], color: nearColor, strokeWidth: 3, hitValue: i));
        if (ray.blocked) {
          // אדום — ממשיך מהנקודה הרחוקה ביותר בטווח המכ"ם עד סוף הטווח המבוקש
          final farPt = distCalc.offset(result.observer, rangeM, ray.bearingDeg);
          spokes.add(Polyline(points: [ray.point, farPt], color: const Color(0xFFFF4444), strokeWidth: 3, hitValue: i));
        } else if (ray.unknown) { // FR-D-324 (R-09, D-M7): חסרים נתוני גובה בדרך — "לא ידוע" עד סוף הטווח
          final farPt = distCalc.offset(result.observer, rangeM, ray.bearingDeg); // FR-D-324: סוף הטווח המבוקש
          spokes.add(Polyline(points: [ray.point, farPt], color: kUnknownColor, strokeWidth: 3, hitValue: i)); // FR-D-324: לחיצה פותחת חתך צד, כמו שאר הקטעים
        }
      }
      layers.add(run == state.dopplerSel ? PolylineLayer<int>(polylines: spokes, hitNotifier: _radarHitNotifier) : PolylineLayer<int>(polylines: spokes)); // FR-D-304: לחיצה רק על הנבחר
    }

    layers.add(CircleLayer(circles: [
      CircleMarker(point: obs, radius: 9, color: const Color(0xFF22D3EE),
          borderColor: const Color(0xFF333333), borderStrokeWidth: 2),
    ]));

    return layers;
  }

  // צבע ייחודי לכלי "מסלול טיסה מותאם" — לא בשימוש אצל אף כלי אחר (תכלת-ירקרק, שונה מכל
  // הצבעים הקיימים: כחול-מסלול-טיסה/ירוק-מכ"ם/כתום-דופלר/אדום-חסום/אפור-מחוץ-לטווח/ציאן-מכ"ם/מגנטה-CTR)
  static const Color _customRouteColor = Color(0xFF14B8A6);

  // מצייר את שכבת "מסלול טיסה מותאם" — קו סגור (חוזר לנקודה הראשונה) + סמן ממוספר לכל נקודה,
  // בדיוק כמו ב-Desktop (MAP.py::_redrawCustomRoute) — המספור מסייע לוודא ויזואלית שסדר/מיקום
  // הנקודות (במיוחד קו-רוחב/קו-אורך שהוזנו כטקסט חופשי) נכונים.
  List<Widget> _buildCustomRouteLayers(MapState state) {
    final pts = state.customRoutePoints;
    if (pts.isEmpty) return const [];
    final layers = <Widget>[];
    if (pts.length >= 2) {
      final closed = [...pts.map((p) => LatLng(p.lat, p.lng)), LatLng(pts.first.lat, pts.first.lng)];
      layers.add(PolylineLayer(polylines: [
        Polyline(points: closed, color: _customRouteColor, strokeWidth: 3),
      ]));
    }
    layers.add(MarkerLayer(markers: [
      for (int i = 0; i < pts.length; i++)
        Marker(
          point: LatLng(pts[i].lat, pts[i].lng),
          width: 20, height: 20,
          child: Container(
            decoration: BoxDecoration(
              color: _customRouteColor, shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            alignment: Alignment.center,
            child: Text('${i + 1}',
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
        ),
    ]));
    return layers;
  }

  // אותם 4 צבעי סטטוס בדיוק כמו _drawRouteEvaluation ב-MAP.py (Desktop) — לעקביות חזותית בין הפלטפורמות
  static const Map<String, Color> _routeEvalStatusColor = {
    'detected': Color(0xFF00CC44), 'doppler_blind': Color(0xFFFF9500),
    'blocked': Color(0xFFFF3300), 'out_of_range': Color(0xFF6C7086),
    'unknown': kUnknownColor, // FR-D-324 (R-09, D-M7): "לא ידוע" — חסרים נתוני גובה
  };
  static const Map<String, String> _routeEvalReasonText = {
    'ok': 'מזוהה', 'terrain': 'חסום ע"י שטח', 'radar_range': 'מעבר לטווח המכ"ם (משוואת מכ"ם/ריבוד)',
    'doppler': 'עיוור לדופלר', 'out_of_range': 'מחוץ לטווח המכ"ם כלל',
    'no_elevation_data': 'לא ידוע — חסרים נתוני גובה בנקודה או בדרך אליה', // FR-D-324: נוסח כמו ב-Desktop
  };

  // מצייר את הערכת מסלול הטיסה כסדרת קטעים צבעוניים (מחליף את הקו הכחול הרגיל, ר' build() למעלה) —
  // או סמן בודד אם יש רק נקודת-הערכה אחת (למשל טיסה חיה בלי היסטוריית מסלול). מקביל בדיוק ל-
  // _drawRouteEvaluation ב-MAP.py (Desktop): צבע כל קטע נקבע לפי סטטוס הנקודה בקצהו.
  List<Widget> _buildRouteEvalLayers(RouteEvaluationResult result, bool hit) { // FR-D-304: הערכה מסוימת; hit = לחיצה פעילה (רק לנבחרת)
    if (result.points.isEmpty) return [];
    final pts = result.points;
    if (pts.length == 1) {
      final p = pts.first;
      final color = _routeEvalStatusColor[p.status] ?? const Color(0xFF6C7086);
      return [
        MarkerLayer(markers: [
          Marker(
            point: LatLng(p.lat, p.lng), width: 26, height: 26,
            child: GestureDetector(
              onTap: () => _showRouteEvalPointDetails(p),
              child: Container(
                decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
              ),
            ),
          ),
        ]),
      ];
    }
    final segments = <Polyline<int>>[];
    for (int i = 1; i < pts.length; i++) {
      final p0 = pts[i - 1], p1 = pts[i];
      final color = _routeEvalStatusColor[p1.status] ?? const Color(0xFF6C7086);
      // hitValue: i — אינדקס הנקודה ב-pts (לא i-1), נצרך ע"י _routeEvalHitNotifier בלחיצה
      segments.add(Polyline(points: [LatLng(p0.lat, p0.lng), LatLng(p1.lat, p1.lng)], color: color, strokeWidth: 4, hitValue: i));
    }
    return [hit ? PolylineLayer<int>(polylines: segments, hitNotifier: _routeEvalHitNotifier) : PolylineLayer<int>(polylines: segments)]; // FR-D-304: לחיצה רק על הנבחרת
  }

  // גיליון פרטים בלחיצה על קטע/נקודה בהערכת מסלול — אותו דפוס showModalBottomSheet כמו
  // _showAirportCtrDetails/_showUasNotamDetails הקיימים, לעקביות עיצובית באפליקציה.
  void _showRouteEvalPointDetails(RouteEvalPoint p) {
    final color = _routeEvalStatusColor[p.status] ?? const Color(0xFF6C7086);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.of(ctx).padding.bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                Row(children: [
                  Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_routeEvalReasonText[p.reason] ?? p.status,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                ]),
                const SizedBox(height: 10),
                Text('מרחק מהמשקיף: ${p.distKm.toStringAsFixed(1)} ק"מ'),
                if (p.altFt != null) Padding(padding: const EdgeInsets.only(top: 4),
                    child: Text('גובה: ${p.altFt!.round()} ft')),
                if (p.spdKt != null) Padding(padding: const EdgeInsets.only(top: 4),
                    child: Text('מהירות: ${p.spdKt!.round()} kt')),
              ],
            ),
          ),
        );
      },
    );
  }

  // גבולות כל אזורי ה-NOTAM המוצגים כרגע (לפי הקטגוריות המסומנות) — לשימוש בהתאמת תצוגת המפה.
  // מעגלים מקורבים ע"י ניפוח נקודת המרכז ברדיוס (במעלות, גס מספיק למטרת fitBounds בלבד).
  LatLngBounds? _notamVisibleBounds(MapState state) {
    final visible = state.uasNotamZones.where((z) => z.categories.any(state.activeNotamCategories.contains));
    final points = <LatLng>[];
    for (final z in visible) {
      if (z.geometryType == UasNotamGeometryType.circle && z.center != null && z.radiusM != null) {
        final degDelta = z.radiusM! / 111000; // קירוב גס: 1 מעלה ≈ 111 ק"מ
        points.add(LatLng(z.center!.latitude - degDelta, z.center!.longitude - degDelta));
        points.add(LatLng(z.center!.latitude + degDelta, z.center!.longitude + degDelta));
      } else {
        points.addAll(z.points);
      }
    }
    if (points.isEmpty) return null;
    return LatLngBounds.fromPoints(points);
  }

  // אייקון ייחודי לכל קטגוריה — לזיהוי גם בלי להסתמך רק על צבע (נגישות + הבחנה ברורה יותר בין קטגוריות)
  static const Map<String, IconData> _notamCategoryIcons = {
    'prohibited': Icons.block,
    'restricted': Icons.warning_amber_rounded,
    'danger': Icons.dangerous,
    'uas': Icons.flight,
    'heliport_control': Icons.flight_land,
    'helicopter': Icons.flight_takeoff,
    'airport_control': Icons.local_airport,
  };

  // קטגוריה "ראשית" לצביעה/אייקון — הראשונה בסדר kNotamCategories ששייכת גם לאזור וגם מסומנת כרגע —
  // תמיד תואמת לאחת הקטגוריות שהמשתמש בפועל סימן, גם כשלאזור יש כמה קטגוריות (למשל UAS+PROHIBITED)
  NotamCategory _notamZonePrimaryCategory(UasNotamZone z, Set<String> active) {
    for (final cat in kNotamCategories) {
      if (z.categories.contains(cat.id) && active.contains(cat.id)) return cat;
    }
    return kNotamCategories.first; // לא אמור לקרות בפועל כי השכבה מסוננת מראש לפי active
  }

  // רדיוס מינימלי חזותי (במטרים, בזום הנוכחי) לעיגולי NOTAM/אזורי-תיאום קטנים — בלי זה,
  // אזור עם רדיוס אמיתי של כמה מאות מטרים (למשל NOTAM על מנוף בנייה, רדיוס 555מ') נראה
  // בזום ארצי כנקודה בלתי-נראית מתחת לסמן בלבד. DronesIL (האפליקציה הרשמית שהשראנו ממנה
  // את מסך השכבות) מציג שטח נראה לעין תמיד, לא רק בקנה מידה מדויק-לחלוטין.
  double _minVisibleRadiusM() {
    const minPixels = 18.0; // רדיוס מסך מינימלי רצוי — בערך גודל סמן הקטגוריה עצמו (30px קוטר)
    try {
      return minPixels * _ScaleBar._metersPerPixel(_mapController); // נוסחה משותפת עם סרגל קנה-המידה, כדי לא לשכפל אותה
    } catch (_) {
      return 0; // המצלמה עוד לא מוכנה (build ראשון) — לא כופים רדיוס מינימלי, עדיף גודל אמיתי מקריסה
    }
  }

  // מרכז כובד גס (ממוצע נקודות) — מספיק לצורך ניפוח חזותי, לא נדרשת דיוק גיאומטרי מלא.
  // מקביל ל-_polygonCentroid ב-MAP.py (גרסת הדסקטופ).
  LatLng _polygonCentroid(List<LatLng> points) {
    final lat = points.map((p) => p.latitude).reduce((a, b) => a + b) / points.length;
    final lon = points.map((p) => p.longitude).reduce((a, b) => a + b) / points.length;
    return LatLng(lat, lon);
  }

  // מנפח פוליגון קטן מדי (בפיקסלים, בזום הנוכחי) כלפי חוץ מסביב למרכז הכובד שלו, בלי לשנות
  // את צורתו היחסית — אותו עיקרון בדיוק כמו minR למעגלים (max(radiusM, minR) למעלה). בלעדיו,
  // פוליגון NOTAM/CTR קטן (כמה מאות מטרים) פשוט לא נראה בזום ארצי. מקביל ל-_scaleUpSmallPolygon
  // ב-MAP.py — כולל אותו קירוב מרחק שטוח (לא Haversine מלא, מספיק להחלטת "קטן מדי" בלבד).
  List<LatLng> _scaleUpSmallPolygon(List<LatLng> points, LatLng centroid, double minR) {
    double maxDistM = 0;
    for (final p in points) {
      final dLatM = (p.latitude - centroid.latitude) * 111000;
      final dLonM = (p.longitude - centroid.longitude) * 111000 * cos(centroid.latitude * pi / 180);
      final d = sqrt(dLatM * dLatM + dLonM * dLonM);
      if (d > maxDistM) maxDistM = d;
    }
    if (maxDistM == 0 || maxDistM >= minR) return points; // כבר גדול מספיק, או נקודות חופפות (לא אמור לקרות)
    final scale = minR / maxDistM;
    return points
        .map((p) => LatLng(
              centroid.latitude + (p.latitude - centroid.latitude) * scale,
              centroid.longitude + (p.longitude - centroid.longitude) * scale,
            ))
        .toList();
  }

  // בונה את שכבות המפה לאזורי NOTAM: צורות (מעגל/פוליגון) צבועות לפי קטגוריה + סמן לחיץ בכל אזור לפתיחת פרטים
  List<Widget> _buildUasNotamLayers(MapState state) {
    // מסונן לפי הקטגוריות המסומנות כרגע — NOTAM בודד מוצג אם לפחות אחת מהקטגוריות שלו מסומנת
    final visible = state.uasNotamZones
        .where((z) => z.categories.any(state.activeNotamCategories.contains))
        .toList();
    final minR = _minVisibleRadiusM(); // מחושב פעם אחת לכל בניית שכבה, לא לכל אזור בנפרד
    final circles = visible
        .where((z) => z.geometryType == UasNotamGeometryType.circle && z.center != null && z.radiusM != null)
        .map((z) {
          final color = Color(_notamZonePrimaryCategory(z, state.activeNotamCategories).color);
          return CircleMarker(
            point: z.center!,
            radius: max(z.radiusM!, minR), // הרדיוס האמיתי, אלא אם קטן מדי לראייה בזום הנוכחי
            useRadiusInMeter: true, // רדיוס אמיתי במטרים, לא פיקסלים — קנה מידה נכון בכל זום
            color: color.withAlpha(90), // מוגבר מ-55 — בולט יותר על רקע המפה
            borderColor: color,
            borderStrokeWidth: 3, // מוגבר מ-2
          );
        })
        .toList();
    final polygons = visible
        .where((z) => z.geometryType == UasNotamGeometryType.polygon && z.points.length >= 3)
        .map((z) {
          final color = Color(_notamZonePrimaryCategory(z, state.activeNotamCategories).color);
          final centroid = _polygonCentroid(z.points); // מרכז כובד — נקודת הייחוס לניפוח החזותי
          return Polygon(
            points: _scaleUpSmallPolygon(z.points, centroid, minR), // מנופח אם קטן מדי לזום הנוכחי
            color: color.withAlpha(90),
            borderColor: color,
            borderStrokeWidth: 3,
          );
        })
        .toList();
    // סמן קטן בכל אזור — הדרך הפשוטה והאמינה ביותר ב-flutter_map לתמוך בלחיצה לפרטים
    // (בניגוד ל-Polygon/CircleMarker שדורשים hit-testing ידני מורכב יותר)
    final markers = visible
        .map((z) {
          final cat = _notamZonePrimaryCategory(z, state.activeNotamCategories);
          final color = Color(cat.color);
          final icon = _notamCategoryIcons[cat.id] ?? Icons.warning_amber_rounded;
          return Marker(
            point: z.anchor,
            width: 30, height: 30,
            child: GestureDetector(
              onTap: () => _showUasNotamDetails(z),
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Icon(icon, size: 16, color: Colors.white), // אייקון שונה לכל קטגוריה — לא רק צבע
              ),
            ),
          );
        })
        .toList();
    return [
      if (circles.isNotEmpty) CircleLayer(circles: circles),
      if (polygons.isNotEmpty) PolygonLayer(polygons: polygons),
      if (markers.isNotEmpty) MarkerLayer(markers: markers),
    ];
  }

  // בניית שכבות "אזורי תיאום כטב"ם" — נתונים סטטיים (kUasCoordinationZones), לא תלוי ב-state
  List<Widget> _buildUasCoordZonesLayers() {
    const color = Color(0xFF6366F1); // אינדיגו — מובחן מכתום ה-NOTAM, מסמן "דורש תיאום" ולא "הימנעות"
    final minR = _minVisibleRadiusM(); // אותו רדיוס מינימלי חזותי כמו שכבת ה-NOTAM
    final circles = kUasCoordinationZones
        .where((z) => z.geometryType == UasNotamGeometryType.circle && z.center != null && z.radiusM != null)
        .map((z) => CircleMarker(
              point: z.center!,
              radius: max(z.radiusM!, minR),
              useRadiusInMeter: true,
              color: color.withAlpha(55),
              borderColor: color,
              borderStrokeWidth: 2,
            ))
        .toList();
    final polygons = kUasCoordinationZones
        .where((z) => z.geometryType == UasNotamGeometryType.polygon && z.points.length >= 3)
        .map((z) {
          final centroid = _polygonCentroid(z.points); // מרכז כובד — נקודת הייחוס לניפוח החזותי
          return Polygon(
            points: _scaleUpSmallPolygon(z.points, centroid, minR), // מנופח אם קטן מדי לזום הנוכחי
            color: color.withAlpha(55),
            borderColor: color,
            borderStrokeWidth: 2,
          );
        })
        .toList();
    final markers = kUasCoordinationZones
        .map((z) => Marker(
              point: z.anchor,
              width: 30, height: 30,
              child: GestureDetector(
                onTap: () => _showUasCoordDetails(z),
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.shield_outlined, size: 16, color: Colors.white),
                ),
              ),
            ))
        .toList();
    return [
      if (circles.isNotEmpty) CircleLayer(circles: circles),
      if (polygons.isNotEmpty) PolygonLayer(polygons: polygons),
      if (markers.isNotEmpty) MarkerLayer(markers: markers),
    ];
  }

  // כרטיס פרטים לאזור תיאום בודד — נפתח בלחיצה על הסמן האינדיגו
  void _showUasCoordDetails(UasCoordinationZone z) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            // useSafeArea בלבד לא תמיד מספיק להגנה על פס הניווט התחתון של אנדרואיד — הוספת padding.bottom מפורש
            padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.of(ctx).padding.bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                Row(children: [
                  const Icon(Icons.shield_outlined, color: Color(0xFF6366F1)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(z.name,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: cs.onSurface)),
                  ),
                ]),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withAlpha(35),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'תחילת פעילות בכל אזור דורשת אישור יחידת הנת"א. אין להיכנס לפעילות ללא תיאום מראש.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(height: 10),
                Text('גובה מרבי', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: cs.primary)),
                Text(z.altitudeLabel, style: TextStyle(fontSize: 13, color: cs.onSurface)),
                if (z.notes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('הערות', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: cs.primary)),
                  Text(z.notes, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // בניית שכבת "גבולות CTR שדות תעופה" — נתונים סטטיים (kAirportCtrZones), לא תלוי ב-state
  List<Widget> _buildAirportCtrZonesLayers() {
    const color = Color(0xFFF72585); // מג'נטה — מובחן גם מכתום ה-NOTAM וגם מאינדיגו אזורי התיאום
    final minR = _minVisibleRadiusM(); // אותו רדיוס מינימלי חזותי כמו שאר השכבות
    final polygons = kAirportCtrZones.map((z) {
      final centroid = _polygonCentroid(z.points); // מרכז כובד — נקודת הייחוס לניפוח החזותי
      return Polygon(
        points: _scaleUpSmallPolygon(z.points, centroid, minR), // מנופח אם קטן מדי לזום הנוכחי (לא צפוי בפועל בגבולות CTR)
        color: color.withAlpha(45), // שקוף יותר מהאחרות — שכבת רקע קבועה, לא התרעה נקודתית
        borderColor: color,
        borderStrokeWidth: 2,
      );
    }).toList();
    final markers = kAirportCtrZones
        .map((z) => Marker(
              point: z.anchor,
              width: 30, height: 30,
              child: GestureDetector(
                onTap: () => _showAirportCtrDetails(z),
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.flight_takeoff, size: 16, color: Colors.white),
                ),
              ),
            ))
        .toList();
    return [
      if (polygons.isNotEmpty) PolygonLayer(polygons: polygons),
      if (markers.isNotEmpty) MarkerLayer(markers: markers),
    ];
  }

  // כרטיס פרטים לגבול CTR בודד — נפתח בלחיצה על הסמן המג'נטה
  void _showAirportCtrDetails(AirportCtrZone z) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.of(ctx).padding.bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                Row(children: [
                  const Icon(Icons.flight_takeoff, color: Color(0xFFF72585)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(z.name,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: cs.onSurface)),
                  ),
                ]),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF72585).withAlpha(35),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'גבול המרחב המבוקר (CTR) הקבוע של השדה, ממקור AIP רשמי (סעיף AD 2.17) — לא נגזר מהודעות NOTAM.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(height: 10),
                Text('גובה', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: cs.primary)),
                Text(z.verticalLimits, style: TextStyle(fontSize: 13, color: cs.onSurface)),
                if (z.notes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('הערות', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: cs.primary)),
                  Text(z.notes, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // כרטיס פרטים לאזור NOTAM בודד — נפתח בלחיצה על הסמן הכתום
  void _showUasNotamDetails(UasNotamZone z) {
    // קטגוריה "ראשית" לצביעת האייקון — הראשונה בסדר kNotamCategories ששייכת לאזור (יכול להיות יותר מאחת בפועל)
    final primaryCat = kNotamCategories.firstWhere(
      (c) => z.categories.contains(c.id),
      orElse: () => kNotamCategories.first,
    );
    final color = Color(primaryCat.color);
    final categoryLabels = z.categories
        .map((id) => kNotamCategories.firstWhere((c) => c.id == id, orElse: () => primaryCat).label)
        .join(', ');
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            // useSafeArea בלבד לא תמיד מספיק להגנה על פס הניווט התחתון של אנדרואיד — הוספת padding.bottom מפורש
            padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.of(ctx).padding.bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ידית גרירה — inline כי _sheetHandle ב-controls_panel.dart פרטית לקובץ שלה (privacy לפי קובץ ב-Dart)
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                Row(children: [
                  Icon(Icons.warning_amber_rounded, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${z.id}  (${z.icao})',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: cs.onSurface)),
                  ),
                ]),
                const SizedBox(height: 6),
                Text('קטגוריות: $categoryLabels', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withAlpha(35),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'אזור פעילות/הגבלה מוכרזת — להימנעות, לא לטיסה חופשית',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                if (z.altitudeText.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('גובה', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: cs.primary)),
                  Text(z.altitudeText, style: TextStyle(fontSize: 13, color: cs.onSurface)),
                ],
                if (z.hebrewGloss.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6366F1).withAlpha(30),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('תרגום גס לעברית (לנוחות בלבד)',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: cs.primary)),
                        const SizedBox(height: 4),
                        Text(z.hebrewGloss, style: TextStyle(fontSize: 13, color: cs.onSurface)),
                        const SizedBox(height: 4),
                        Text(
                          'הטקסט האנגלי המקורי הוא הקובע — התרגום הוא כלי עזר בלבד ועלול להכיל טעויות או השמטות.',
                          style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text('פרטי ה-NOTAM', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: cs.primary)),
                Text(z.text, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openSheet(BuildContext context, Widget content, {bool scrollControlled = false}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: scrollControlled,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => content,
    );
  }

  void _onMapTap(MapState state, LatLng point) {
    // כלי בדיקת מעקב המכ"ם: לחיצה על קטע/תא שלו לא נחשבת לחיצה על המפה (אין stopPropagation ב-flutter_map — כמו הדופלר)
    if (_rtTrackHit.value != null || _rtPlaceHit.value != null) return;
    // בחירה מהמפה שממתינה בכלי (הצבת מכ"ם / מרכז שיוט) גוברת על כל מצב אחר — כמו _rtMapPickActive בדסקטופ
    if (context.read<RadarTrackController>().handleMapTap(point)) return;
    // A6: ציור אזור שיגור/מטרה ב"מאזור לאזור" — הקשה מוסיפה נקודה ולא נוגעת בכלים אחרים
    if (context.read<AreaFireController>().handleMapTap(point)) return;
    // מצב בחירת נקודות חום ידנית גובר על הכל — לחיצה מוסיפה נקודה בלבד (מקביל ל-heatmapPickerActive בדסקטופ)
    if (state.manualHeatMode) {
      state.addManualHeatPoint(point);
      return;
    }
    // מצב רדיוס-ראייה רדיאלי — לחיצה בודדת (לא זוג כמו LOS) ממקמת/מזיזה משקיף בלבד;
    // לא מפעילה חישוב (רק תצוגה מקדימה, מטופלת ב-_buildRadialLosLayers לפי השדות הנוכחיים)
    if (state.radialLosMode) {
      state.setRadialLosObserver(point); // FR-D-309: גם בזמן שחישוב רץ — הצבה חדשה לא מבטלת אותו
      return;
    }
    // מצב תצפית מכ"ם דופלר — אותה זרימה בדיוק כמו רדיוס-ראייה רדיאלי
    if (state.radarMode) { // FR-D-304: גם בזמן חישוב — אפשר להזיז את הצופה ולהריץ חישוב נוסף במקביל
      // בניגוד ל-Leaflet (Desktop), ל-flutter_map אין stopPropagation מובנה בין hitNotifier של
      // שכבה (PolylineLayer, ר' _radarHitNotifier/_onRadarRayHit למעלה) לבין onTap הכללי של המפה —
      // שניהם נורים באותה לחיצה בדיוק. בלי הבדיקה הזו, לחיצה על חישור הייתה גם פותחת חתך-צד
      // (_onRadarRayHit) וגם ממקמת משקיף חדש/מוחקת את התוצאה כולה (setRadarObserver) בו-זמנית —
      // בדיוק התקלה המקבילה שכבר תוקנה ב-Desktop עם L.DomEvent.stopPropagation.
      if (_radarHitNotifier.value != null || _routeEvalHitNotifier.value != null) return;
      state.setRadarObserver(point);
      return;
    }
    // מצב LOS גובר על כל שאר הפעולות — לחיצה מוסיפה תצפית או מריצה חישוב
    if (state.losMode) {
      if (state.losLoading) return;  // מנע פעולה בזמן חישוב — הגנה מפני מצב מקביל
      if (state.losCurObs == null) {
        final rt = context.read<RadarTrackController>(); // FR-D-288: מכ"ם פעיל ומחובר — הצופה הוא המכ"ם והלחיצה היא היעד
        final so = rt.sharedObs('los'); // מיקום המכ"ם (null = ידני / צופה נפרד / לא הוצב)
        if (so != null) { state.setLosObserver(so); state.runLos(point, radar: rt.losSnapshot()); return; } // צמד מיידי + מגבלות המכ"ם
        state.setLosObserver(point); // לחיצה ראשונה: שמור נקודת תצפית
      } else {
        state.runLos(point);         // לחיצה שנייה: חשב קו ראייה ליעד
      }
      return;
    }
    if (state.rulerMode) {
      state.addRulerPoint(point); // הוסף נקודה למדידת מרחק
      return;
    }
    // מצב "מסלול טיסה מותאם" — לחיצה מוסיפה נקודה בלי גובה (ניתן להזין גובה ידנית אח"כ בפאנל)
    if (state.customRouteMode) {
      state.addCustomRoutePoint(point.latitude, point.longitude);
      return;
    }
    if (state.activeLayer == LayerType.elevation && state.elevPoints.isNotEmpty) {
      state.tapElevation(point); // הצג גובה הנקודה שנלחצה
    } else {
      state.fetchWeather(point); // שלוף מזג אוויר לנקודה
    }
  }

  Widget _buildElevLayer(MapState state) {
    if (state.elevPoints.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    if (state.elevMode == DisplayMode.heat && state.elevHeatBytes != null) {
      final b = _gridBounds(state.elevPoints);
      return OverlayImageLayer(overlayImages: [
        OverlayImage(bounds: b, opacity: 0.75, imageProvider: MemoryImage(state.elevHeatBytes!))
      ]);
    }
    if (state.elevMode == DisplayMode.grid) return PolygonLayer(polygons: _buildCells(state.elevPoints));
    return CircleLayer(circles: _buildDots(state.elevPoints));
  }

  Widget _buildTempLayer(MapState state) {
    if (state.tempPoints.isEmpty) return const SizedBox.shrink();
    if (state.tempMode == DisplayMode.heat && state.tempHeatBytes != null) {
      final b = _gridBounds(state.tempPoints);
      return OverlayImageLayer(overlayImages: [
        OverlayImage(bounds: b, opacity: 0.75, imageProvider: MemoryImage(state.tempHeatBytes!))
      ]);
    }
    if (state.tempMode == DisplayMode.grid) return PolygonLayer(polygons: _buildCells(state.tempPoints));
    return CircleLayer(circles: _buildDots(state.tempPoints));
  }

  LatLngBounds _gridBounds(List<GridPoint> pts) {
    double minLat = pts.first.lat, maxLat = pts.first.lat;
    double minLon = pts.first.lon, maxLon = pts.first.lon;
    for (final p in pts) {
      if (p.lat < minLat) minLat = p.lat;
      if (p.lat > maxLat) maxLat = p.lat;
      if (p.lon < minLon) minLon = p.lon;
      if (p.lon > maxLon) maxLon = p.lon;
    }
    return LatLngBounds(LatLng(minLat, minLon), LatLng(maxLat, maxLon));
  }

  List<Polygon> _buildCells(List<GridPoint> pts) {
    final uLats = pts.map((p) => p.lat).toSet().toList()..sort();
    final uLons = pts.map((p) => p.lon).toSet().toList()..sort();
    if (uLats.length < 2 || uLons.length < 2) return [];
    final dLat = (uLats.last - uLats.first) / (uLats.length - 1) / 2;
    final dLon = (uLons.last - uLons.first) / (uLons.length - 1) / 2;
    double minV = pts.first.value, maxV = pts.first.value;
    for (final p in pts) {
      if (p.value < minV) minV = p.value;
      if (p.value > maxV) maxV = p.value;
    }
    final range = max(maxV - minV, 1e-6);
    return pts.map((p) {
      final t = (p.value - minV) / range;
      return Polygon(
        points: [
          LatLng(p.lat - dLat, p.lon - dLon), LatLng(p.lat - dLat, p.lon + dLon),
          LatLng(p.lat + dLat, p.lon + dLon), LatLng(p.lat + dLat, p.lon - dLon),
        ],
        color: _valueColor(t).withAlpha(180),
        borderStrokeWidth: 0, borderColor: Colors.transparent,
      );
    }).toList();
  }

  List<CircleMarker> _buildDots(List<GridPoint> pts) {
    double minV = pts.first.value, maxV = pts.first.value;
    for (final p in pts) {
      if (p.value < minV) minV = p.value;
      if (p.value > maxV) maxV = p.value;
    }
    final range = max(maxV - minV, 1e-6);
    return pts.map((p) => CircleMarker(
      point: LatLng(p.lat, p.lon),
      radius: 6,
      color: _valueColor((p.value - minV) / range).withAlpha(210),
      borderStrokeWidth: 0,
    )).toList();
  }

  Color _valueColor(double t) {
    t = t.clamp(0.0, 1.0);
    int r, g, b;
    if (t < 0.25)      { final s = t / 0.25;        r = 0;              g = (s * 255).round();       b = 255; }
    else if (t < 0.5)  { final s = (t - 0.25)/0.25; r = 0;              g = 255;                     b = (255*(1-s)).round(); }
    else if (t < 0.75) { final s = (t - 0.5) /0.25; r = (s*255).round(); g = 255;                    b = 0; }
    else               { final s = (t - 0.75)/0.25; r = 255;             g = (255*(1-s)).round();     b = 0; }
    return Color.fromARGB(255, r, g, b);
  }

  List<LatLng> _rectPoints(LatLng a, LatLng b) => [
    LatLng(a.latitude, a.longitude), LatLng(a.latitude, b.longitude),
    LatLng(b.latitude, b.longitude), LatLng(b.latitude, a.longitude),
  ];
}

// ── Elevation card ────────────────────────────────────────
class _ElevationCard extends StatelessWidget {
  const _ElevationCard({required this.state, required this.cs});
  final MapState state;
  final ColorScheme cs;
  @override
  // אין self-positioning — הורכב בתוך עמודת bottom-left משותפת עם שאר הכרטיסים/המקראות
  // (ר' ה-Stack הראשי) כדי שלעולם לא יחפפו זה את זה, במקום קיזוזי bottom נפרדים
  Widget build(BuildContext context) => Material(
    color: cs.surfaceContainerHigh,
    borderRadius: BorderRadius.circular(14),
    elevation: 4,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: SizedBox(
        width: 160,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Icon(Icons.terrain, size: 14, color: cs.primary),
              const SizedBox(width: 4),
              Text('גובה', style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary, fontSize: 13)),
              const Spacer(),
              Semantics(
                label: 'סגור פאנל גבהים', // F-027
                child: GestureDetector(
                  onTap: state.closeElevTap,
                  child: Padding(
                    padding: const EdgeInsets.all(15), // F-026: שטח-מגע ≥44x44 (היה 0, רק האייקון 15x15)
                    child: Icon(Icons.close, size: 15, color: cs.outline),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Text(
              '${state.tappedElevPoint!.value.toStringAsFixed(0)} מ\'',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: cs.onSurface),
            ),
            const SizedBox(height: 2),
            Text(
              '${state.tappedElevPoint!.lat.toStringAsFixed(4)}, ${state.tappedElevPoint!.lon.toStringAsFixed(4)}',
              style: TextStyle(fontSize: 10, color: cs.outline),
            ),
          ],
        ),
      ),
    ),
  );
}

// ── Loading chip ──────────────────────────────────────────
class _LoadingChip extends StatelessWidget {
  const _LoadingChip();
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: cs.primary)),
          const SizedBox(width: 10),
          Text('טוען נתונים...', style: TextStyle(color: cs.onSurface)),
        ]),
      ),
    );
  }
}

// ── Weather card ──────────────────────────────────────────
class _WeatherCard extends StatelessWidget {
  const _WeatherCard({required this.state, required this.cs});
  final MapState state;
  final ColorScheme cs;

  static const _wmo = <int, String>{
    0:'שמיים בהירים', 1:'בהיר', 2:'מעונן חלקית', 3:'מעונן',
    45:'ערפל', 51:'טחב', 61:'גשם קל', 63:'גשם', 65:'גשם כבד',
    71:'שלג קל', 73:'שלג', 80:'מקלחות', 95:'סופת רעמים',
  };

  // אין self-positioning — הורכב בתוך עמודת bottom-right משותפת עם ScaleBar (ר' ה-Stack
  // הראשי) כדי שלעולם לא יחפפו זה את זה, במקום קיזוזי bottom נפרדים שכן חפפו בפועל
  @override
  Widget build(BuildContext context) => Material(
    color: cs.surfaceContainerHigh,
    borderRadius: BorderRadius.circular(14),
    elevation: 4,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: SizedBox(
        width: 160,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Text('מזג אוויר', style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary, fontSize: 13)),
              const Spacer(),
              Semantics(
                label: 'סגור פאנל מזג אוויר', // F-027
                child: GestureDetector(
                  onTap: state.closeWeather,
                  child: Padding(
                    padding: const EdgeInsets.all(15), // F-026: שטח-מגע ≥44x44
                    child: Icon(Icons.close, size: 15, color: cs.outline),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            if (state.weatherLoading)
              const Center(child: CircularProgressIndicator(strokeWidth: 2))
            else if (state.weatherData == null)
              Text('שגיאה', style: TextStyle(color: cs.error, fontSize: 11))
            else
              Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _WRow(Icons.thermostat, '${state.weatherData!['temp']}°C', cs),
                    _WRow(Icons.water_drop, '${state.weatherData!['humidity']}%', cs),
                    _WRow(Icons.air, '${state.weatherData!['wind']} km/h', cs),
                    _WRow(Icons.wb_cloudy, _wmo[state.weatherData!['code'] as int] ?? 'לא ידוע', cs),
                    Text('Weather data by Open-Meteo.com', style: TextStyle(fontSize: 9, color: cs.outline)), // ייחוס חובה ל-Open-Meteo (CC BY 4.0) בכל הצגת הנתונים
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _WRow extends StatelessWidget {
  const _WRow(this.icon, this.text, this.cs);
  final IconData icon;
  final String text;
  final ColorScheme cs;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(children: [
      Icon(icon, size: 13, color: cs.primary),
      const SizedBox(width: 5),
      Text(text, style: TextStyle(fontSize: 12, color: cs.onSurface)),
    ]),
  );
}

// ── Ruler card ────────────────────────────────────────────
class _RulerCard extends StatelessWidget {
  const _RulerCard({required this.state, required this.cs});
  final MapState state;
  final ColorScheme cs;

  String _fmt(double meters) {
    final km  = meters / 1000;
    final nm  = meters / 1852;
    final kmStr = km >= 10  ? '${km.toStringAsFixed(1)} ק"מ'  : '${km.toStringAsFixed(2)} ק"מ';
    final nmStr = nm >= 10  ? '${nm.toStringAsFixed(1)} NM'   : '${nm.toStringAsFixed(2)} NM';
    return '$kmStr  /  $nmStr';
  }

  // אין self-positioning — הורכב בתוך עמודת bottom-left משותפת עם שאר הכרטיסים/המקראות
  // (ר' ה-Stack הראשי) כדי שלעולם לא יחפפו זה את זה, במקום קיזוזי bottom נפרדים
  @override
  Widget build(BuildContext context) => Material(
    color: cs.surfaceContainerHigh,
    borderRadius: BorderRadius.circular(14),
    elevation: 4,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Icon(Icons.straighten, size: 13, color: cs.primary),
            const SizedBox(width: 4),
            Text('מרחק', style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary, fontSize: 12)),
            const SizedBox(width: 12),
            Semantics(
              label: 'מחק קו מדידה', // F-027
              child: GestureDetector(
                onTap: state.clearRuler,
                child: Padding(
                  padding: const EdgeInsets.all(15), // F-026: שטח-מגע ≥44x44
                  child: Icon(Icons.close, size: 14, color: cs.outline),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 4),
          Text(_fmt(state.rulerTotalMeters),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: cs.onSurface)),
          Text('${state.rulerPoints.length} נקודות', style: TextStyle(fontSize: 10, color: cs.outline)),
        ],
      ),
    ),
  );
}

// ── Nav button ───────────────────────────────────────────
class _NavBtn extends StatelessWidget {
  const _NavBtn({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: cs.onSurfaceVariant, size: 22),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

// ── LOS Profile Panel ─────────────────────────────────────
// פאנל תחתי המציג גרפי פרופיל לכל סשני LOS הפעילים
class _LosProfilePanel extends StatelessWidget {
  const _LosProfilePanel({required this.state, required this.cs});
  final MapState state;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final sessions = state.losSessions.where((s) => s.points.isNotEmpty).toList(); // רק סשנים מחושבים
    if (sessions.isEmpty) return const SizedBox.shrink(); // אל תרנדר אם אין נתונים
    // viewPadding.bottom = גובה פס הניווט הפיזי של אנדרואיד (לא מושפע מ-Scaffold)
    // משמש להוספת ריפוד תחתון כדי שהפאנל לא יחפוף עם פס הניווט במכשירים edge-to-edge
    final navBarH = MediaQuery.of(context).viewPadding.bottom;
    return Positioned(
      bottom: 0, left: 0, right: 0, // הדבק לתחתית אזור הגוף
      child: Material(
        color: cs.surface.withAlpha(245), // רקע שקוף-למחצה
        elevation: 6,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── כותרת הפאנל ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Row(children: [
                Icon(Icons.visibility_outlined, size: 13, color: cs.primary), // אייקון כלי LOS
                const SizedBox(width: 5),
                Text('קווי ראייה',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: cs.primary)),
                const Spacer(),
                Semantics(
                  label: 'נקה את כל סשני קו-הראייה', // F-027
                  child: GestureDetector(
                    onTap: state.clearLosMap, // כפתור ניקוי כל הסשנים
                    child: Padding(
                      padding: const EdgeInsets.all(14), // F-026: שטח-מגע ≥44x44
                      child: Icon(Icons.close, size: 16, color: cs.outline),
                    ),
                  ),
                ),
              ]),
            ),
            const Divider(height: 1, thickness: 1), // מפריד בין כותרת לגרפים
            // ── גרפים גלילה אופקית ──
            SizedBox(
              height: 155, // גובה אזור הגרפים
              child: ListView.separated(
                scrollDirection: Axis.horizontal, // גלילה ימינה-שמאלה
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                itemCount: sessions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8), // רווח בין גרפים
                itemBuilder: (_, i) => _LosProfileCard(
                  session: sessions[i],
                  cs: cs,
                  onRemove: () => state.removeLosSession(sessions[i].idx), // מחיקת סשן בודד
                ),
              ),
            ),
            // ריפוד תחתון לפס הניווט — מונע חפיפה במכשירי edge-to-edge
            if (navBarH > 0) SizedBox(height: navBarH),
          ],
        ),
      ),
    );
  }
}

// כרטיס גרף פרופיל לסשן LOS בודד
class _LosProfileCard extends StatelessWidget {
  const _LosProfileCard({required this.session, required this.cs, required this.onRemove});
  final LosSession session;
  final ColorScheme cs;
  final VoidCallback onRemove; // callback למחיקת הסשן מהרשימה

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 220, // רוחב קבוע לכל כרטיס
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── שורת כותרת: צבע, מספר, מרחק, X ──
        Row(children: [
          Container(
            width: 9, height: 9,
            decoration: BoxDecoration(color: session.color, shape: BoxShape.circle), // נקודת צבע הסשן
          ),
          const SizedBox(width: 4),
          Text(
            'LOS ${session.idx}  ${session.totalKm.toStringAsFixed(1)} ק"מ', // שם וגובה מרחק
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: cs.onSurface),
          ),
          const Spacer(),
          Semantics(
            label: 'הסר סשן LOS ${session.idx}', // F-027
            child: GestureDetector(
              onTap: onRemove, // לחיצה על X מוחקת סשן בודד
              child: Padding(
                padding: const EdgeInsets.all(15), // F-026: שטח-מגע ≥44x44
                child: Icon(Icons.close, size: 13, color: cs.outline),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 2),
        // ── שורת מידע: תוצאת נראות ──
        Text(
          session.allVisible
              ? '✓ גלוי לגמרי' // כל הקו גלוי
              : session.firstBlockKm != null
                  ? '✗ חסימה ב-${session.firstBlockKm!.toStringAsFixed(1)} ק"מ' // מרחק חסימה ראשונה
                  : session.points.any((p) => p.unknown) // FR-D-324 (R-09): אין חסימה ידועה, אבל יש "לא ידוע"
                      ? '❓ לא ידוע — חסרים נתוני גובה' // FR-D-324: לא "חסום"
                      : '✗ חסום', // חסום מלכתחילה
          style: TextStyle(
            fontSize: 9,
            color: session.allVisible ? const Color(0xFF44CC44) // ירוק
                : (session.firstBlockKm == null && session.points.any((p) => p.unknown) ? kUnknownColor : const Color(0xFFFF4444)), // FR-D-324: סגול-ורוד ל"לא ידוע", אחרת אדום
          ),
        ),
        if (session.radarLimits != null) // FR-D-288/290: מגבלות המכ"ם (טווח, גזרה, גובה בחינה, מרווח רכס) — רק כשחושבו
          Tooltip(
            message: session.radarLimits!, // הטקסט המלא בלחיצה ארוכה
            child: Text(session.radarLimits!, maxLines: 2, overflow: TextOverflow.ellipsis, // עד 2 שורות כדי לא לדחוק את הגרף
                style: TextStyle(fontSize: 8.5, color: cs.onSurfaceVariant)), // טקסט משני
          ),
        const SizedBox(height: 3),
        // ── גרף פרופיל השטח ──
        Expanded(
          child: CustomPaint(
            painter: _LosProfilePainter(session: session, cs: cs), // ציירן הגרף
            size: Size.infinite,
          ),
        ),
      ],
    ),
  );
}

// ציירן גרף פרופיל LOS — שטח (ירוק-זית) + קו ראייה (ירוק/אדום)
class _LosProfilePainter extends CustomPainter {
  const _LosProfilePainter({required this.session, required this.cs, this.radarDistKm});
  final LosSession session;
  final ColorScheme cs;
  // אופציונלי — רק כשמצייר חתך-צד של קרן ממכ"ם-דופלר (null בשימוש הרגיל של קו-הראייה):
  // מסמן קו אנכי ציאן במרחק שבו המכ"ם/דופלר הפסיקו לזהות, גם אם זה *לפני* שהשטח עצמו חסם
  // (הקו הירוק בגרף ממשיך אחריו) — ר' _drawProfileSingle המקביל ב-Desktop (MAP.py).
  final double? radarDistKm;

  @override
  void paint(Canvas canvas, Size size) {
    if (session.points.isEmpty) return; // אין נקודות לצייר
    final pts     = session.points;
    final maxDist = pts.last.distKm;    // ציר X: ק"מ מלא לסוף
    if (maxDist <= 0) return;

    // ── חישוב טווח Y (גובה) עם ריפוד ──
    double minE = pts.first.elevation, maxE = pts.first.elevation;
    for (final p in pts) {
      if (p.elevation < minE) minE = p.elevation; // מינימום שטח
      if (p.elevation > maxE) maxE = p.elevation; // מקסימום שטח
      if (p.losH > maxE)      maxE = p.losH;      // גם גובה LOS בטווח
    }
    final pad  = (maxE - minE) * 0.12 + 5.0; // ריפוד 12% + 5 מ' קבוע
    final yMin = minE - pad;
    final yMax = maxE + pad;
    final yRng = yMax - yMin;

    // פונקציות המרה: ערכי נתונים ← → פיקסלים על הקנבס
    double toX(double km) => km / maxDist * size.width;                          // ציר מרחק
    double toY(double m)  => size.height - (m - yMin) / yRng * size.height;      // ציר גובה

    // ── קווי רשת אופקיים ──
    final gridPaint = Paint()
      ..color = cs.outline.withAlpha(35)
      ..strokeWidth = 0.5;
    for (int g = 1; g <= 3; g++) { // 3 קווי רשת פנימיים
      final y = size.height * g / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // ── פוליגון שטח (ירוק-זית, מלא) ──
    // משתמשים ב-ui.Path כדי להבדיל מ-Path של flutter_map
    final terrainPath = ui.Path()..moveTo(0, size.height); // פינה שמאל-תחתון
    for (final p in pts) {
      terrainPath.lineTo(toX(p.distKm), toY(p.elevation)); // קו לאורך פני השטח
    }
    terrainPath.lineTo(size.width, size.height); // ירידה לפינה ימין-תחתון
    terrainPath.close();
    canvas.drawPath(terrainPath, Paint()
      ..color = const Color(0xFF556B2F).withAlpha(185) // ירוק-כהה שקוף לשטח
      ..style  = PaintingStyle.fill);
    canvas.drawPath(terrainPath, Paint()
      ..color       = const Color(0xFF8B9B5A) // קו מתאר ירוק-זית
      ..strokeWidth = 1.0
      ..style       = PaintingStyle.stroke);

    // ── קו LOS: ירוק לחלקים גלויים, אדום לחסומים ──
    final visPaint = Paint()
      ..color       = const Color(0xFF44CC44) // ירוק לקטעים גלויים
      ..strokeWidth = 1.5
      ..style       = PaintingStyle.stroke;
    final blkPaint = Paint()
      ..color       = const Color(0xFFFF4444) // אדום לקטעים חסומים
      ..strokeWidth = 1.5
      ..style       = PaintingStyle.stroke;
    final unkPaint = Paint() // FR-D-324 (R-09): "לא ידוע" — חסרים נתוני גובה
      ..color       = kUnknownColor // FR-D-324: הצבע המשותף
      ..strokeWidth = 1.5 // FR-D-324: כמו שאר הקטעים
      ..style       = PaintingStyle.stroke; // FR-D-324: קו
    int st(LosPoint p) => p.unknown ? 2 : (p.visible ? 1 : 0); // FR-D-324: מצב משולש — 0 חסום, 1 גלוי, 2 לא ידוע
    Paint paintOf(int s) => s == 1 ? visPaint : (s == 2 ? unkPaint : blkPaint); // FR-D-324: צבע לפי מצב

    // עוברים על כל הנקודות ומצרפים לקטעים לפי סטטוס נראות
    if (pts.isEmpty) return; // אין נקודות — אין מה לצייר
    var segPath = ui.Path(); // ui.Path כדי להבדיל מ-Path של flutter_map
    int segSt = st(pts.first); // FR-D-324: מצב הקטע (היה segVis בוליאני)
    segPath.moveTo(toX(pts.first.distKm), toY(pts.first.losH)); // נקודת התחלה
    for (int i = 1; i < pts.length; i++) {
      final p  = pts[i];
      final x  = toX(p.distKm);
      final y  = toY(p.losH); // גובה קו הראייה (לא השטח)
      if (st(p) != segSt) { // FR-D-324: השוואה לפי המצב המשולש
        canvas.drawPath(segPath, paintOf(segSt)); // סיים קטע קיים (FR-D-324: כולל "לא ידוע")
        segPath = ui.Path()
          ..moveTo(toX(pts[i - 1].distKm), toY(pts[i - 1].losH)); // התחל קטע חדש מנקודת המעבר
        segPath.lineTo(x, y);
        segSt = st(p); // FR-D-324: עדכן מצב לקטע החדש
      } else {
        segPath.lineTo(x, y); // המשך קטע קיים
      }
    }
    canvas.drawPath(segPath, paintOf(segSt)); // קטע אחרון — תמיד קיים (FR-D-324: לפי מצבו)

    // קו אנכי מקווקו ציאן — רק בחתך-צד של מכ"ם-דופלר, וגם רק אם הוא *לפני* סוף הגרף
    // (אחרת אין מה להבחין — השטח כבר "סיפר את כל הסיפור" עד שם)
    if (radarDistKm != null && radarDistKm! < maxDist) {
      final x = toX(radarDistKm!);
      final dashPaint = Paint()
        ..color       = const Color(0xFF22D3EE)
        ..strokeWidth = 1.5
        ..style       = PaintingStyle.stroke;
      const dashLen = 4.0, gapLen = 3.0;
      var y = 0.0;
      while (y < size.height) {
        canvas.drawLine(Offset(x, y), Offset(x, min(y + dashLen, size.height)), dashPaint);
        y += dashLen + gapLen;
      }
    }
  }

  @override
  bool shouldRepaint(_LosProfilePainter old) =>
      old.session != session || old.radarDistKm != radarDistKm; // צייר מחדש גם אם רק הסימון האנכי השתנה
}

// ── פאנל חתך-צד לקרן בודדת ממכ"ם-דופלר — נפתח בלחיצה על חישור, אותו מיקום/מבנה כמו
// _LosProfilePanel אך כרטיס יחיד (לא רשימה גוללת) כי יש תמיד רק פרופיל אחד פתוח בכל רגע.
// משתמש חוזר מלא ב-_LosProfilePainter (session מלאכותי, לא מ-state.losSessions האמיתי).
class _RadarProfilePanel extends StatelessWidget {
  const _RadarProfilePanel({required this.state, required this.cs});
  final MapState state;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final navBarH = MediaQuery.of(context).viewPadding.bottom;
    return Positioned(
      bottom: 0, left: 0, right: 0,
      child: Material(
        color: cs.surface.withAlpha(245),
        elevation: 6,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Row(children: [
                Icon(Icons.track_changes, size: 13, color: const Color(0xFF22D3EE)), // אייקון מכ"ם-דופלר
                const SizedBox(width: 5),
                Text(
                  state.radarProfileResult != null
                      ? 'מכ"ם דופלר — חתך-צד לאזימוט ${state.radarProfileResult!.bearingDeg.round()}°'
                      : 'מכ"ם דופלר — חתך-צד',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF22D3EE)),
                ),
                const Spacer(),
                Semantics(
                  label: 'סגור פרופיל חתך-צד', // F-027
                  child: GestureDetector(
                    onTap: state.clearRadarProfile, // סגירה בלבד — לא נוגע בתוצאת הסריקה המלאה
                    child: Padding(
                      padding: const EdgeInsets.all(14), // F-026: שטח-מגע ≥44x44
                      child: Icon(Icons.close, size: 16, color: cs.outline),
                    ),
                  ),
                ),
              ]),
            ),
            const Divider(height: 1, thickness: 1),
            SizedBox(
              height: 155,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: _radarProfileBody(),
              ),
            ),
            if (navBarH > 0) SizedBox(height: navBarH),
          ],
        ),
      ),
    );
  }

  Widget _radarProfileBody() {
    if (state.radarProfileLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.radarProfileError != null) {
      return Center(
        child: Text(state.radarProfileError!, style: TextStyle(fontSize: 11, color: cs.error), textAlign: TextAlign.center),
      );
    }
    final profile = state.radarProfileResult;
    if (profile == null) return const SizedBox.shrink();
    // session מלאכותי — obs/tgt לא נצרכים ע"י _LosProfilePainter, רק points/color
    final session = LosSession(
      obs: LatLng(0, 0), tgt: LatLng(0, 0), points: profile.points, color: const Color(0xFF22D3EE),
      idx: 1, totalKm: profile.totalKm, firstBlockKm: profile.firstBlockKm, allVisible: profile.firstBlockKm == null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          (profile.firstBlockKm == null ? '✓ שטח פנוי לגמרי' : '✗ שטח חוסם ב-${profile.firstBlockKm!.toStringAsFixed(1)} ק"מ') +
              (profile.dopplerOk ? '' : '   〰️ חסום-דופלר') +
              (profile.blocked && profile.dopplerOk ? '   ⛔ מכ"ם עד ${profile.radarDistKm.toStringAsFixed(1)} ק"מ' : ''),
          style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 3),
        Expanded(
          child: CustomPaint(
            painter: _LosProfilePainter(session: session, cs: cs, radarDistKm: profile.radarDistKm),
            size: Size.infinite,
          ),
        ),
      ],
    );
  }
}

// ── מעטפת מקרא הניתנת לצמצום — משותפת לכל מקראות המפה (NOTAM/אזורי תיאום) ──
// ברירת מחדל מצומצמת (רק סמל קטן) כדי שהמקרא לא יחסום את תצוגת המפה — המשתמש בוחר
// מתי לפתוח אותה, בהתאם לבקשה שהמקרא לא יהיה כפוי-תצוגה.
class _CollapsibleLegend extends StatefulWidget {
  const _CollapsibleLegend({required this.icon, required this.title, required this.body});
  final String icon; // תו/אמוג'י המוצג בעיגול הקטן במצב מצומצם
  final String title; // כותרת המוצגת בשורה העליונה כשהמקרא פתוח
  final Widget body; // תוכן המקרא הספציפי (שורות הצבעים + הערת השוליים)

  @override
  State<_CollapsibleLegend> createState() => _CollapsibleLegendState();
}

class _CollapsibleLegendState extends State<_CollapsibleLegend> {
  bool _expanded = false; // האם המקרא פתוח כרגע — מצומצם כברירת מחדל בכל הופעה מחדש

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme; // ערכת הצבעים הנוכחית, לעיצוב עקבי עם שאר הכרטיסים הצפים

    if (!_expanded) {
      // מצב מצומצם — עיגול קטן בלבד, לא חוסם את המפה מתחתיו
      return Material(
        color: cs.surface.withAlpha(230), // רקע כמעט אטום, כמו שאר הכרטיסים הצפים על המפה
        shape: const CircleBorder(), // צורת עיגול לכפתור המצומצם
        elevation: 3, // צל קל שמרים את הכפתור מעל המפה
        child: Semantics(
          label: 'פתח מקרא: ${widget.title}', // F-027: שם-סמנטי לכפתור-אייקון בלי טקסט-גלוי
          child: InkWell(
            customBorder: const CircleBorder(), // אפקט הלחיצה עוקב אחרי צורת העיגול
            onTap: () => setState(() => _expanded = true), // לחיצה פותחת את המקרא המלא
            child: Padding(
              padding: const EdgeInsets.all(14), // F-026: שטח-מגע ≥44x44 (היה 6, נותן 28x28)
              child: Text(widget.icon, style: const TextStyle(fontSize: 16)), // הסמל הייעודי של המקרא הזה
            ),
          ),
        ),
      );
    }

    // מצב פתוח — הכרטיס המלא: כותרת + כפתור סגירה + התוכן שהועבר מבחוץ דרך widget.body
    return Directionality(
      textDirection: TextDirection.rtl, // כיווניות עברית לכל תוכן המקרא הפתוח
      child: Material(
        color: cs.surface.withAlpha(230), // אותו רקע כמו במצב מצומצם, לעקביות חזותית
        borderRadius: BorderRadius.circular(8), // פינות מעוגלות לכרטיס הפתוח
        elevation: 3, // צל תואם לשאר הכרטיסים הצפים
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), // ריפוד פנימי לכרטיס
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220), // רוחב מקסימלי כמו במקרא המקורי
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, // יישור התוכן לתחילת השורה (ימין ב-RTL)
              mainAxisSize: MainAxisSize.min, // הכרטיס נדחס לגובה התוכן בלבד
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween, // כותרת בצד אחד, כפתור סגירה בצד השני
                  children: [
                    Expanded(
                      child: Text(widget.title, // כותרת המקרא שהועברה מבחוץ
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: cs.onSurface)),
                    ),
                    Semantics(
                      label: 'סגור מקרא', // F-027: שם-סמנטי
                      child: InkWell(
                        onTap: () => setState(() => _expanded = false), // לחיצה מצמצמת חזרה לסמל הקטן
                        child: Padding(
                          padding: const EdgeInsets.all(15), // F-026: שטח-מגע ≥44x44 (היה 0, רק האייקון 14x14)
                          child: Icon(Icons.close, size: 14, color: cs.onSurfaceVariant), // אייקון סגירה קטן
                        ),
                      ),
                    ),
                  ],
                ),
                widget.body, // תוכן המקרא הספציפי (שורות צבעים + הערת שוליים) שהועבר מבחוץ
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// F-010: התראת-שקיפות משותפת לשלושת פאנלי "עמדות שמורות"/"מסלולים שמורים" — המידע נשמר
// ב-shared_preferences (XML רגיל, לא מוצפן). הוחלט (לא להצפין, רק להתריע) כי האפליקציה מופצת
// למספר מוגבל של אנשים בעבודה, לא הפצה פומבית. caption קבוע-תמיד, לא דיאלוג-חד-פעמי-ניתן-לסגירה —
// כך שהמשתמש לא "שוכח" את המגבלה אחרי שסוגר אותה פעם אחת.
Widget _unencryptedStorageNotice(ColorScheme cs) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: Row(children: [
      Icon(Icons.info_outline, size: 11, color: cs.onSurfaceVariant),
      const SizedBox(width: 3),
      Expanded(
        child: Text('המידע נשמר ללא הצפנה על המכשיר',
            style: TextStyle(fontSize: 8.5, color: cs.onSurfaceVariant)),
      ),
    ]),
  );
}

// ── כלי רדיוס-ראייה רדיאלי — כפתור אייקון-תחילה, ורק בבחירתו נפתח פאנל הפרמטרים + הבחירה על המפה ──
// מקביל ל-RadialLosControl בצד Desktop (MAP.py), אך כאן ה-toggle עצמו גם קובע את radialLosMode ב-state
// (אין הפרדה בין "מצומצם" ל"פעיל" כמו ב-_CollapsibleLegend — כאן המצב המצומצם=כבוי, הפתוח=radialLosMode)
class _RadialLosPanel extends StatefulWidget {
  const _RadialLosPanel({required this.state, required this.cs});
  final MapState state;       // מצב המפה המלא — קריאה/כתיבה ישירה לשדות הרדיאליים
  final ColorScheme cs;       // ערכת הצבעים הנוכחית, לעיצוב עקבי עם שאר הכרטיסים הצפים

  @override
  State<_RadialLosPanel> createState() => _RadialLosPanelState();
}

class _RadialLosPanelState extends State<_RadialLosPanel> {
  // בקר טקסט לכל שדה מספרי — נדרש כדי לאפשר עריכה חופשית (כולל מחיקה זמנית) בלי לאבד פוקוס בכל notifyListeners
  late final TextEditingController _rangeCtrl;
  late final TextEditingController _minRangeCtrl;
  late final TextEditingController _stepCtrl;
  late final TextEditingController _startCtrl;
  late final TextEditingController _endCtrl;
  late final TextEditingController _obsHCtrl;
  late final TextEditingController _tgtHCtrl;
  late final TextEditingController _marginCtrl;
  late final TextEditingController _vCenterCtrl;
  late final TextEditingController _vWidthCtrl;
  final _stationNameCtrl = TextEditingController(); // "עמדות שמורות" — היה חסר לגמרי בכלי הזה (נמצא בבדיקה חיה: "טעינת מיקום שמור לא מתפקדת")
  List<Map<String, dynamic>> _stations = [];
  String? _selectedStation;
  // "הגדרות שמורות" — כמו עמדות שמורות, אך בלי מיקום (lat/lon) בכלל — בקשת המשתמש: לשמור פרמטרים בלי לקבע מיקום
  final _settingsNameCtrl = TextEditingController();
  List<Map<String, dynamic>> _settingsPresets = [];
  String? _selectedSettingsPreset;

  // Undo/Redo לשדות מספריים — FocusNode אחד לכל שדה (נוצר עצלנית, לא בכל build), נלכד ערך
  // בכניסה לשדה (focus) ונרשם ל-Undo רק ביציאה ממנו (blur) עם ערך שונה — לא בכל הקשה
  final Map<TextEditingController, FocusNode> _fieldFocusNodes = {};
  final Map<TextEditingController, String> _fieldFocusValue = {};

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    // אתחול כל בקר מהערך הנוכחי ב-state (ברירות המחדל של MapState אם עדיין לא נערך)
    _rangeCtrl = TextEditingController(text: _fmt(s.radialRangeKm));
    _minRangeCtrl = TextEditingController(text: _fmt(s.radialMinRangeKm));
    _stepCtrl = TextEditingController(text: _fmt(s.radialAngleStepDeg));
    _startCtrl = TextEditingController(text: _fmt(s.radialStartBearingDeg));
    _endCtrl = TextEditingController(text: _fmt(s.radialEndBearingDeg));
    _obsHCtrl = TextEditingController(text: _fmt(s.radialObsH));
    _tgtHCtrl = TextEditingController(text: _fmt(s.radialTgtH));
    _marginCtrl = TextEditingController(text: _fmt(s.radialRidgeMarginDeg));
    _vCenterCtrl = TextEditingController(text: _fmt(s.radialVCenterDeg));
    _vWidthCtrl = TextEditingController(text: _fmt(s.radialVWidthDeg));
    _refreshStations();
    _refreshSettingsPresets(); // טוען גם את רשימת "הגדרות שמורות" (בלי מיקום) עם פתיחת הפאנל
    _seenRadialEpoch = s.radialParamsEpoch; // FR-D-288: המונה ברגע הפתיחה
  }

  int _seenRadialEpoch = 0; // FR-D-288: מונה ההחלות מהמכ"ם הפעיל שכבר סונכרן לשדות

  Future<void> _refreshStations() async {
    final list = await widget.state.loadStations('radial_los');
    if (!mounted) return;
    setState(() { _stations = list; _selectedStation = null; });
  }

  // 'radial_los_settings' — אותו אחסון בדיוק (SharedPreferences לפי toolKey), רק מפתח נפרד
  Future<void> _refreshSettingsPresets() async {
    final list = await widget.state.loadStations('radial_los_settings');
    if (!mounted) return;
    setState(() { _settingsPresets = list; _selectedSettingsPreset = null; });
  }

  // 10 הפרמטרים, ומיקום רק כש-includePosition — "הגדרות שמורות" קוראות עם false כדי לא לשמור lat/lon בכלל
  Map<String, dynamic> _paramsFromState({bool includePosition = true}) {
    final s = widget.state;
    final params = <String, dynamic>{
      'range_km': s.radialRangeKm, 'min_range_km': s.radialMinRangeKm, 'angle_step_deg': s.radialAngleStepDeg,
      'start_bearing_deg': s.radialStartBearingDeg, 'end_bearing_deg': s.radialEndBearingDeg,
      'obs_h': s.radialObsH, 'tgt_h': s.radialTgtH, 'ridge_margin_deg': s.radialRidgeMarginDeg,
      'vertical_center_deg': s.radialVCenterDeg, 'vertical_width_deg': s.radialVWidthDeg,
      'tgt_unit': s.radialTgtUnit, 'tgt_ref': s.radialTgtRef, // FR-D-290: יחידות וייחוס גובה הבחינה (כמו בדסקטופ)
    };
    if (includePosition) {
      params['lat'] = s.radialLosObs?.latitude;
      params['lon'] = s.radialLosObs?.longitude;
    }
    return params;
  }

  Future<void> _saveStation() async {
    final name = _stationNameCtrl.text.trim();
    if (name.isEmpty) return;
    await widget.state.saveStation('radial_los', name, _paramsFromState());
    _stationNameCtrl.clear();
    await _refreshStations();
  }

  // שמירת פריסט-הגדרות תחת 'radial_los_settings' — params בלי lat/lon בכלל (includePosition: false)
  Future<void> _saveSettingsPreset() async {
    final name = _settingsNameCtrl.text.trim();
    if (name.isEmpty) return;
    await widget.state.saveStation('radial_los_settings', name, _paramsFromState(includePosition: false));
    _settingsNameCtrl.clear();
    await _refreshSettingsPresets();
  }

  // מעדכן את כל שדות הטקסט בפאנל מה-state הנוכחי — משותף בין טעינת עמדה וטעינת פריסט-הגדרות
  void _syncAllControllers() {
    final s = widget.state;
    _rangeCtrl.text = _fmt(s.radialRangeKm);
    _minRangeCtrl.text = _fmt(s.radialMinRangeKm);
    _stepCtrl.text = _fmt(s.radialAngleStepDeg);
    _startCtrl.text = _fmt(s.radialStartBearingDeg);
    _endCtrl.text = _fmt(s.radialEndBearingDeg);
    _obsHCtrl.text = _fmt(s.radialObsH);
    _tgtHCtrl.text = _fmt(s.radialTgtH);
    _marginCtrl.text = _fmt(s.radialRidgeMarginDeg);
    _vCenterCtrl.text = _fmt(s.radialVCenterDeg);
    _vWidthCtrl.text = _fmt(s.radialVWidthDeg);
  }

  void _loadStation(Map<String, dynamic> station) {
    final params = (station['params'] as Map).cast<String, dynamic>();
    final s = widget.state;
    double d(String key, double fallback) => params[key] != null ? (params[key] as num).toDouble() : fallback;
    s.updateRadialLosParam(() {
      s.radialRangeKm = d('range_km', s.radialRangeKm);
      s.radialMinRangeKm = d('min_range_km', s.radialMinRangeKm);
      s.radialAngleStepDeg = d('angle_step_deg', s.radialAngleStepDeg);
      s.radialStartBearingDeg = d('start_bearing_deg', s.radialStartBearingDeg);
      s.radialEndBearingDeg = d('end_bearing_deg', s.radialEndBearingDeg);
      s.radialObsH = d('obs_h', s.radialObsH);
      s.radialTgtH = d('tgt_h', s.radialTgtH);
      s.radialRidgeMarginDeg = d('ridge_margin_deg', s.radialRidgeMarginDeg);
      s.radialVCenterDeg = d('vertical_center_deg', s.radialVCenterDeg);
      s.radialVWidthDeg = d('vertical_width_deg', s.radialVWidthDeg);
      if (params['tgt_unit'] is String) s.radialTgtUnit = params['tgt_unit'] as String; // FR-D-290: יחידות (עמדה ישנה — בלי שינוי)
      if (params['tgt_ref'] is String) s.radialTgtRef = params['tgt_ref'] as String; // FR-D-290: ייחוס
    });
    if (params['lat'] != null && params['lon'] != null) {
      final loadedPoint = LatLng((params['lat'] as num).toDouble(), (params['lon'] as num).toDouble());
      s.setRadialLosObserver(loadedPoint);
      s.radialLosFocusPoint = loadedPoint; // מפעיל קפיצת מצלמה ב-build() של _MapScreenState — ר' map_state.dart
    }
    _syncAllControllers();
  }

  // טעינת פריסט-הגדרות — זהה ל-_loadStation, אך בלי שום התייחסות ל-lat/lon (הפריסט מעולם לא כולל אותם)
  void _loadSettingsPreset(Map<String, dynamic> preset) {
    final params = (preset['params'] as Map).cast<String, dynamic>();
    final s = widget.state;
    double d(String key, double fallback) => params[key] != null ? (params[key] as num).toDouble() : fallback;
    s.updateRadialLosParam(() {
      s.radialRangeKm = d('range_km', s.radialRangeKm);
      s.radialMinRangeKm = d('min_range_km', s.radialMinRangeKm);
      s.radialAngleStepDeg = d('angle_step_deg', s.radialAngleStepDeg);
      s.radialStartBearingDeg = d('start_bearing_deg', s.radialStartBearingDeg);
      s.radialEndBearingDeg = d('end_bearing_deg', s.radialEndBearingDeg);
      s.radialObsH = d('obs_h', s.radialObsH);
      s.radialTgtH = d('tgt_h', s.radialTgtH);
      s.radialRidgeMarginDeg = d('ridge_margin_deg', s.radialRidgeMarginDeg);
      s.radialVCenterDeg = d('vertical_center_deg', s.radialVCenterDeg);
      s.radialVWidthDeg = d('vertical_width_deg', s.radialVWidthDeg);
      if (params['tgt_unit'] is String) s.radialTgtUnit = params['tgt_unit'] as String; // FR-D-290: יחידות (עמדה ישנה — בלי שינוי)
      if (params['tgt_ref'] is String) s.radialTgtRef = params['tgt_ref'] as String; // FR-D-290: ייחוס
    });
    _syncAllControllers();
  }

  Future<void> _deleteStation(String name) async {
    await widget.state.deleteStation('radial_los', name);
    await _refreshStations();
  }

  Future<void> _deleteSettingsPreset(String name) async {
    await widget.state.deleteStation('radial_los_settings', name);
    await _refreshSettingsPresets();
  }

  Widget _header(String text) {
    final cs = widget.cs;
    return Padding(
      padding: const EdgeInsets.only(top: 3, bottom: 1),
      child: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: cs.outlineVariant, width: 0.5))),
        padding: const EdgeInsets.only(top: 2),
        child: Text(text, style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: cs.onSurfaceVariant)),
      ),
    );
  }

  // שורת "עמדות שמורות" — שם+שמירה, ואז dropdown+טעינה/מחיקה, אותו רעיון בדיוק כמו ב-_RadarDopplerPanel
  Widget _stationUI() {
    final cs = widget.cs;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(children: [
        _unencryptedStorageNotice(cs), // F-010
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 26,
              child: TextField(
                controller: _stationNameCtrl,
                style: const TextStyle(fontSize: 10),
                decoration: const InputDecoration(
                  isDense: true, hintText: 'שם עמדה',
                  contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: _saveStation, icon: const Icon(Icons.save, size: 16),
            visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
            tooltip: 'שמור עמדה נוכחית',
          ),
        ]),
        if (_stations.isNotEmpty)
          Row(children: [
            Expanded(
              child: DropdownButton<String>(
                value: _selectedStation,
                isDense: true, isExpanded: true,
                hint: Text('בחר עמדה שמורה', style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant)),
                style: TextStyle(fontSize: 9, color: cs.onSurface),
                underline: const SizedBox.shrink(),
                items: [for (final st in _stations) DropdownMenuItem(value: st['name'] as String, child: Text(st['name'] as String))],
                onChanged: (v) => setState(() => _selectedStation = v),
              ),
            ),
            IconButton(
              onPressed: _selectedStation == null ? null : () {
                final st = _stations.firstWhere((s) => s['name'] == _selectedStation);
                _loadStation(st);
              },
              icon: const Icon(Icons.folder_open, size: 16),
              visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
              tooltip: 'טען עמדה נבחרת',
            ),
            IconButton(
              onPressed: _selectedStation == null ? null : () => _deleteStation(_selectedStation!),
              icon: const Icon(Icons.delete_outline, size: 16),
              visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
              tooltip: 'מחק עמדה נבחרת',
            ),
          ]),
      ]),
    );
  }

  // שורת "הגדרות שמורות" — זהה מבנית ל-_stationUI, אך בלי מיקום בכלל: שם+שמירה, ואז dropdown+טעינה/מחיקה
  Widget _settingsPresetUI() {
    final cs = widget.cs;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 26,
              child: TextField(
                controller: _settingsNameCtrl,
                style: const TextStyle(fontSize: 10),
                decoration: const InputDecoration(
                  isDense: true, hintText: 'שם הגדרה',
                  contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: _saveSettingsPreset, icon: const Icon(Icons.save, size: 16),
            visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
            tooltip: 'שמור הגדרות נוכחיות (בלי מיקום)',
          ),
        ]),
        if (_settingsPresets.isNotEmpty)
          Row(children: [
            Expanded(
              child: DropdownButton<String>(
                value: _selectedSettingsPreset,
                isDense: true, isExpanded: true,
                hint: Text('בחר הגדרות שמורות', style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant)),
                style: TextStyle(fontSize: 9, color: cs.onSurface),
                underline: const SizedBox.shrink(),
                items: [for (final st in _settingsPresets) DropdownMenuItem(value: st['name'] as String, child: Text(st['name'] as String))],
                onChanged: (v) => setState(() => _selectedSettingsPreset = v),
              ),
            ),
            IconButton(
              onPressed: _selectedSettingsPreset == null ? null : () {
                final st = _settingsPresets.firstWhere((s) => s['name'] == _selectedSettingsPreset);
                _loadSettingsPreset(st);
              },
              icon: const Icon(Icons.folder_open, size: 16),
              visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
              tooltip: 'טען הגדרות נבחרות',
            ),
            IconButton(
              onPressed: _selectedSettingsPreset == null ? null : () => _deleteSettingsPreset(_selectedSettingsPreset!),
              icon: const Icon(Icons.delete_outline, size: 16),
              visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
              tooltip: 'מחק הגדרות נבחרות',
            ),
          ]),
      ]),
    );
  }

  // עיגול תצוגה ל-1 ספרה אחרי הנקודה — מונע "5.0000000001" מחישובי גרירה
  String _fmt(double v) => v.toStringAsFixed(1);

  @override
  void didUpdateWidget(covariant _RadialLosPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // גרירת ידית על המפה (updateRadialLosStartFromDrag/EndFromDrag) משנה את השדות מבחוץ —
    // מסנכרן את הטקסט בשדות הרלוונטיים בלי לדרוס אם המשתמש מקליד בהם ממש עכשיו (משווה לערך המספרי, לא למחרוזת)
    _syncIfNeeded(_rangeCtrl, widget.state.radialRangeKm);
    _syncIfNeeded(_startCtrl, widget.state.radialStartBearingDeg);
    _syncIfNeeded(_endCtrl, widget.state.radialEndBearingDeg);
    if (widget.state.radialParamsEpoch != _seenRadialEpoch) { // FR-D-288: המכ"ם הפעיל החיל שדות — כולם משתנים
      _seenRadialEpoch = widget.state.radialParamsEpoch; // סונכרן
      _syncAllControllers(); // כל שדות הטקסט מה-state
    }
  }

  void _syncIfNeeded(TextEditingController ctrl, double value) {
    final parsed = double.tryParse(ctrl.text);
    if (parsed == null || (parsed - value).abs() > 0.05) ctrl.text = _fmt(value); // סובלנות קטנה לשגיאות עיגול
  }

  @override
  void dispose() {
    // שחרור כל הבקרים — מונע memory leak כשהפאנל מוסר מהעץ (למשל באיפוס מפה)
    for (final c in [_rangeCtrl, _minRangeCtrl, _stepCtrl, _startCtrl, _endCtrl, _obsHCtrl, _tgtHCtrl, _marginCtrl, _vCenterCtrl, _vWidthCtrl, _stationNameCtrl, _settingsNameCtrl]) {
      c.dispose();
    }
    for (final fn in _fieldFocusNodes.values) { fn.dispose(); }
    super.dispose();
  }

  // בונה closure שחזור עבור עריכת שדה בודד — מעדכן גם את טקסט הבקר וגם את הערך ב-state,
  // ומחזיר את הכיוון ההפוך (אותו רעיון סימטרי כמו _makeValueRestore ב-JS/MAP.py)
  Function() _makeFieldRestore(TextEditingController ctrl, void Function(double) onChanged, String targetText) {
    return () {
      final current = ctrl.text;
      final v = double.tryParse(targetText);
      if (v != null) {
        ctrl.text = targetText;
        widget.state.updateRadialLosParam(() => onChanged(v));
      }
      return _makeFieldRestore(ctrl, onChanged, current);
    };
  }

  // שורת שדה בודד: תווית מימין (RTL) + תיבת קלט קטנה — תבנית אחידה לכל 10 הפרמטרים
  Widget _field(String label, TextEditingController ctrl, void Function(double) onChanged, {bool enabled = true}) { // enabled=false: שדה סוג נעול (FR-D-288)
    final cs = widget.cs;
    // FocusNode נוצר פעם אחת בלבד לכל בקר (putIfAbsent) — לא בכל build, אחרת הפוקוס היה מתאפס בכל רינדור
    final focusNode = _fieldFocusNodes.putIfAbsent(ctrl, () {
      final fn = FocusNode();
      fn.addListener(() {
        if (fn.hasFocus) {
          _fieldFocusValue[ctrl] = ctrl.text; // ערך בכניסה לשדה — נלכד לצורך Undo ביציאה ממנו
        } else {
          final before = _fieldFocusValue.remove(ctrl);
          if (before != null && before != ctrl.text && !widget.state.isRestoringUndo) {
            widget.state.pushUndo('רדיוס ראייה: $label', _makeFieldRestore(ctrl, onChanged, before));
          }
        }
      });
      return fn;
    });
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant))),
          const SizedBox(width: 4),
          SizedBox(
            width: 52,
            height: 26,
            child: TextField(
              controller: ctrl,
              focusNode: focusNode,
              enabled: enabled, // FR-D-288: נעילה
              keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                border: OutlineInputBorder(),
              ),
              onChanged: (v) {
                final d = double.tryParse(v);
                if (d == null) return; // קלט לא תקין (או ריק זמנית) — לא מעדכן state עד שיהיה מספר תקין
                widget.state.updateRadialLosParam(() => onChanged(d)); // מעדכן state ומצייר מחדש תצוגה מקדימה על המפה
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = widget.cs;
    final s = widget.state;
    final lk = context.watch<RadarTrackController>().lockedFor('radial'); // FR-D-288: שדות הסוג נעולים (מכ"ם פעיל מהספרייה, לא מנותק)

    if (!s.radialLosMode) {
      // מצב כבוי — עיגול אייקון בלבד, כמו _CollapsibleLegend, לא חוסם את המפה
      return Material(
        color: cs.surface.withAlpha(230),
        shape: const CircleBorder(),
        elevation: 3,
        child: Semantics(
          label: 'פתח כלי רדיוס ראייה רדיאלי', // F-027
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () { s.toggleRadialLosMode(); context.read<RadarTrackController>().onToolOpened('radial'); }, // מפעיל את מצב הכלי — פותח את הפאנל המלא; FR-D-288: מחובר למכ"ם — המשקיף מוצב במיקומו
            child: Padding(
              padding: const EdgeInsets.all(12), // F-026: שטח-מגע ≥44x44 (היה 8, נותן 36x36)
              child: Icon(Icons.radar, size: 20, color: cs.onSurface),
            ),
          ),
        ),
      );
    }

    // מצב פעיל — הפאנל המלא: כותרת+סגירה, 10 שדות פרמטרים, מצב ריצה/שגיאה/תוצאה, כפתור הפעלה/ביטול
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: cs.surface.withAlpha(240),
        borderRadius: BorderRadius.circular(10),
        elevation: 4,
        child: Container(
          width: 190,
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(children: [
                    Icon(Icons.radar, size: 15, color: cs.primary), // אייקון זהה לכפתור המצומצם, לזיהוי עקבי
                    const SizedBox(width: 4),
                    Text('רדיוס ראייה', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: cs.onSurface)),
                  ]),
                  Semantics(
                    label: 'סגור כלי רדיוס ראייה רדיאלי', // F-027
                    child: InkWell(
                      onTap: s.toggleRadialLosMode, // סוגר את הכלי — גם מנקה משקיף/תוצאה קודמים (ר' MapState)
                      child: Padding(
                        padding: const EdgeInsets.all(15), // F-026: שטח-מגע ≥44x44
                        child: Icon(Icons.close, size: 15, color: cs.onSurfaceVariant),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ActiveProfileBar(cs: cs, detach: 'radial', notes: false), // FR-D-288: המכ"ם הפעיל + "צופה נפרד"
              if (s.radialLosObs == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('הקש על המפה למיקום המשקיף',
                      style: TextStyle(fontSize: 10, color: cs.primary), textAlign: TextAlign.center),
                ),
              _field('טווח (ק"מ, עד 300)', _rangeCtrl, (v) => s.radialRangeKm = v),
              _field('טווח מינימלי (ק"מ)', _minRangeCtrl, (v) => s.radialMinRangeKm = v, enabled: !lk), // FR-D-288: מהסוג
              _field('צעד זווית (°)', _stepCtrl, (v) => s.radialAngleStepDeg = v),
              _field('אזימוט התחלה (°)', _startCtrl, (v) => s.radialStartBearingDeg = v),
              _field('אזימוט סיום (°)', _endCtrl, (v) => s.radialEndBearingDeg = v),
              _field('גובה משקיף (מ\')', _obsHCtrl, (v) => s.radialObsH = v),
              _field('גובה בחינה', _tgtHCtrl, (v) => s.radialTgtH = v), // FR-D-290: גובה בחינה — ביחידות ובייחוס שמתחת
              Wrap(spacing: 6, children: [ // FR-D-290: יחידות + ייחוס לגובה הבחינה
                DropdownButton<String>(value: s.radialTgtUnit, isDense: true, // יחידות: מטר / רגל / אלפי רגל
                    items: const [DropdownMenuItem(value: 'm', child: Text('מטר', style: TextStyle(fontSize: 10))),
                      DropdownMenuItem(value: 'ft', child: Text('רגל', style: TextStyle(fontSize: 10))),
                      DropdownMenuItem(value: 'kft', child: Text('א"ר', style: TextStyle(fontSize: 10)))],
                    onChanged: (v) { if (v != null) s.updateRadialLosParam(() => s.radialTgtUnit = v); }), // שמירה במצב
                DropdownButton<String>(value: s.radialTgtRef, isDense: true, // ייחוס: מעל הקרקע / מעל פני הים
                    items: const [DropdownMenuItem(value: 'agl', child: Text('מעל הקרקע', style: TextStyle(fontSize: 10))),
                      DropdownMenuItem(value: 'msl', child: Text('מעל פני הים', style: TextStyle(fontSize: 10)))],
                    onChanged: (v) { if (v != null) s.updateRadialLosParam(() => s.radialTgtRef = v); }), // שמירה במצב
                TextButton(onPressed: () { final se = sectorFromRadar(s); // FR-D-290: גזרה מהמכ"ם — כיוון הפנים ± זווית הסריקה
                    s.applyRadialParams(() { s.radialStartBearingDeg = se.$1; s.radialEndBearingDeg = se.$2; }); }, // applyRadialParams — מסנכרן את שדות הטקסט
                    child: const Text('📐 גזרה מהמכ"ם', style: TextStyle(fontSize: 10))),
              ]),
              _field('מרווח רכס (°)', _marginCtrl, (v) => s.radialRidgeMarginDeg = v),
              _field('מרכז אלומה אנכי (°)', _vCenterCtrl, (v) => s.radialVCenterDeg = v, enabled: !lk), // FR-D-288: מהסוג
              _field('רוחב אלומה אנכי (°)', _vWidthCtrl, (v) => s.radialVWidthDeg = v, enabled: !lk), // FR-D-288: מהסוג

              _header('עמדות שמורות (מיקום+הגדרות)'),
              _stationUI(),
              _header('הגדרות שמורות (ללא מיקום)'),
              _settingsPresetUI(),

              const SizedBox(height: 4),
              if (s.radialRuns.isNotEmpty) ...[ // FR-D-309: רשימת החישובים — כמה במקביל
                _header('חישובים (${s.radialRuns.length})'),
                for (final r in s.radialRuns.reversed) toolRunRow(r, cs, selected: r == s.radialSel, // החדש למעלה
                    onShow: (v) { r.show = v; s.updateRadialLosParam(() {}); }, onSelect: () => s.selectRadialRun(r),
                    onCancel: () => s.cancelRadialRun(r), onRemove: () => s.removeRadialRun(r)),
              ],
              ...[
                if (s.radialLosError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(s.radialLosError!, style: TextStyle(fontSize: 9.5, color: cs.error), textAlign: TextAlign.center),
                  ),
                if (s.radialLosResult != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${s.radialSel != null ? '#${s.radialSel!.n}: ' : ''}${s.radialLosResult!.rangeKm.toStringAsFixed(0)} ק"מ, ${s.radialLosResult!.nBearings} כיוונים, ${s.radialLosResult!.clearCount} פנויים לגמרי'
                      '${s.radialLosResult!.rays.any((r) => r.unknown) ? ', ${s.radialLosResult!.rays.where((r) => r.unknown).length} לא ידוע (חסרים נתוני גובה)' : ''}', // FR-D-309: סיכום החישוב הנבחר. FR-D-324: + ספירת "לא ידוע"
                      style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    // מופעל רק אם כבר הוצב משקיף — לפני כן אין מה לחשב
                    onPressed: s.radialLosObs != null ? s.runRadialLos : null,
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF9E2AF), foregroundColor: Colors.black, visualDensity: VisualDensity.compact),
                    child: const Text('הפעל חישוב', style: TextStyle(fontSize: 11)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── כלי תצפית מכ"ם דופלר (רעיוני/חינוכי) — כלי שלישי, נפרד. אותו דפוס בדיוק כמו ──
// _RadialLosPanel (אייקון-תחילה, פאנל נפתח רק בבחירה), אך עם 22 שדות (4 קבוצות: גיאומטריה/
// משוואת מכ"ם/דופלר/תפוצה+סוג אנטנה) ו"עמדות שמורות" (שמירה/טעינה מקומית, ר' MapState.saveStation).
class _RadarDopplerPanel extends StatefulWidget {
  const _RadarDopplerPanel({required this.state, required this.cs});
  final MapState state;
  final ColorScheme cs;

  @override
  State<_RadarDopplerPanel> createState() => _RadarDopplerPanelState();
}

class _RadarDopplerPanelState extends State<_RadarDopplerPanel> {
  late final TextEditingController _rangeCtrl, _minRangeCtrl, _stepCtrl, _startCtrl, _endCtrl;
  late final TextEditingController _hAntCtrl, _marginCtrl, _vCenterCtrl, _vWidthCtrl;
  late final TextEditingController _powerCtrl, _gainCtrl, _sensCtrl, _rcsCtrl;
  late final TextEditingController _prfCtrl, _mdvCtrl, _speedCtrl, _headingCtrl;
  late final TextEditingController _boresightCtrl, _maxScanCtrl;
  final _tgtHCtrl = TextEditingController(); // FR-D-304: גבהי הבחינה (טקסט)
  final _stationNameCtrl = TextEditingController();
  List<Map<String, dynamic>> _stations = [];
  String? _selectedStation;
  // "הגדרות שמורות" — כמו עמדות שמורות, אך בלי מיקום (lat/lon) בכלל, ר' _RadialLosPanelState המקביל
  final _settingsNameCtrl = TextEditingController();
  List<Map<String, dynamic>> _settingsPresets = [];
  String? _selectedSettingsPreset;

  // Undo/Redo לשדות מספריים — אותו דפוס בדיוק כמו _RadialLosPanelState._fieldFocusNodes
  final Map<TextEditingController, FocusNode> _fieldFocusNodes = {};
  final Map<TextEditingController, String> _fieldFocusValue = {};

  static const List<double> _rcsOptions = [0.01, 0.1, 2, 50];
  static const List<String> _rcsLabels = ['רחפן קטן (0.01 מ"ר)', 'מל"ט בינוני (0.1 מ"ר)', 'מטוס קל (2 מ"ר)', 'מטוס תובלה (50 מ"ר)'];
  static const List<double> _freqOptions = [1300, 3000, 5000, 10000];
  static const List<String> _freqLabels = ['L-band (1.3 GHz)', 'S-band (3 GHz)', 'C-band (5 GHz)', 'X-band (10 GHz)'];

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    _rangeCtrl = TextEditingController(text: _fmt(s.radarRangeKm));
    _minRangeCtrl = TextEditingController(text: _fmt(s.radarMinRangeKm));
    _stepCtrl = TextEditingController(text: _fmt(s.radarAngleStepDeg));
    _startCtrl = TextEditingController(text: _fmt(s.radarStartBearingDeg));
    _endCtrl = TextEditingController(text: _fmt(s.radarEndBearingDeg));
    _hAntCtrl = TextEditingController(text: _fmt(s.radarHAntenna));
    _marginCtrl = TextEditingController(text: _fmt(s.radarRidgeMarginDeg));
    _vCenterCtrl = TextEditingController(text: _fmt(s.radarVCenterDeg));
    _vWidthCtrl = TextEditingController(text: _fmt(s.radarVWidthDeg));
    _powerCtrl = TextEditingController(text: _fmt(s.radarPowerKw));
    _gainCtrl = TextEditingController(text: _fmt(s.radarGainDbi));
    _sensCtrl = TextEditingController(text: _fmt(s.radarSensitivityDbm));
    _rcsCtrl = TextEditingController(text: _fmt(s.radarRcsM2));
    _prfCtrl = TextEditingController(text: _fmt(s.radarPrfHz));
    _mdvCtrl = TextEditingController(text: _fmt(s.radarMdvKt));
    _speedCtrl = TextEditingController(text: _fmt(s.radarTargetSpeedKt));
    _headingCtrl = TextEditingController(text: _fmt(s.radarTargetHeadingDeg));
    _boresightCtrl = TextEditingController(text: _fmt(s.radarBoresightDeg));
    _maxScanCtrl = TextEditingController(text: _fmt(s.radarMaxScanDeg));
    _seenParamsEpoch = s.radarParamsEpoch; // FR-D-286: המונה ברגע הפתיחה — שינוי שלו = נטען פרופיל מבחוץ
    _refreshStations();
    _refreshSettingsPresets(); // טוען גם את רשימת "הגדרות שמורות" (בלי מיקום) עם פתיחת הפאנל
  }

  String _fmt(double v) => v.toStringAsFixed(1);

  int _seenParamsEpoch = 0; // FR-D-286: מונה טעינות הפרופיל שכבר סונכרן לשדות

  @override
  void didUpdateWidget(covariant _RadarDopplerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.radarParamsEpoch != _seenParamsEpoch) { // FR-D-286: נטען פרופיל (מהבורר / מכלי המעקב) — כל השדות השתנו
      _seenParamsEpoch = widget.state.radarParamsEpoch; // סונכרן
      _syncAllControllers(); // כל שדות הטקסט מה-state
    }
    // גרירת ידית על המפה משנה את השדות מבחוץ — מסנכרן בלי לדרוס הקלדה פעילה (כמו ב-_RadialLosPanel)
    _syncIfNeeded(_rangeCtrl, widget.state.radarRangeKm);
    _syncIfNeeded(_startCtrl, widget.state.radarStartBearingDeg);
    _syncIfNeeded(_endCtrl, widget.state.radarEndBearingDeg);
  }

  void _syncIfNeeded(TextEditingController ctrl, double value) {
    final parsed = double.tryParse(ctrl.text);
    if (parsed == null || (parsed - value).abs() > 0.05) ctrl.text = _fmt(value);
  }

  // מסנכרן את כל הבקרים מה-state הנוכחי — נקרא אחרי טעינת עמדה שמורה (כל השדות משתנים בבת אחת)
  void _syncAllControllers() {
    final s = widget.state;
    _rangeCtrl.text = _fmt(s.radarRangeKm);
    _minRangeCtrl.text = _fmt(s.radarMinRangeKm);
    _stepCtrl.text = _fmt(s.radarAngleStepDeg);
    _startCtrl.text = _fmt(s.radarStartBearingDeg);
    _endCtrl.text = _fmt(s.radarEndBearingDeg);
    _hAntCtrl.text = _fmt(s.radarHAntenna);
    _marginCtrl.text = _fmt(s.radarRidgeMarginDeg);
    _vCenterCtrl.text = _fmt(s.radarVCenterDeg);
    _vWidthCtrl.text = _fmt(s.radarVWidthDeg);
    _powerCtrl.text = _fmt(s.radarPowerKw);
    _gainCtrl.text = _fmt(s.radarGainDbi);
    _sensCtrl.text = _fmt(s.radarSensitivityDbm);
    _rcsCtrl.text = _fmt(s.radarRcsM2);
    _prfCtrl.text = _fmt(s.radarPrfHz);
    _mdvCtrl.text = _fmt(s.radarMdvKt);
    _speedCtrl.text = _fmt(s.radarTargetSpeedKt);
    _headingCtrl.text = _fmt(s.radarTargetHeadingDeg);
    if (_tgtHCtrl.text != s.radarTgtHeightsText) _tgtHCtrl.text = s.radarTgtHeightsText; // FR-D-304: סנכרון שדה הגבהים
    _boresightCtrl.text = _fmt(s.radarBoresightDeg);
    _maxScanCtrl.text = _fmt(s.radarMaxScanDeg);
  }

  @override
  void dispose() {
    for (final c in [_rangeCtrl, _minRangeCtrl, _stepCtrl, _startCtrl, _endCtrl, _hAntCtrl, _marginCtrl,
        _vCenterCtrl, _vWidthCtrl, _powerCtrl, _gainCtrl, _sensCtrl, _rcsCtrl, _prfCtrl, _mdvCtrl, _speedCtrl,
        _headingCtrl, _boresightCtrl, _maxScanCtrl, _stationNameCtrl, _settingsNameCtrl, _tgtHCtrl]) { // FR-D-304: + שדה הגבהים
      c.dispose();
    }
    for (final fn in _fieldFocusNodes.values) { fn.dispose(); }
    super.dispose();
  }

  // בונה closure שחזור עבור עריכת שדה בודד — אותו דפוס בדיוק כמו _RadialLosPanelState._makeFieldRestore
  Function() _makeFieldRestore(TextEditingController ctrl, void Function(double) onChanged, String targetText) {
    return () {
      final current = ctrl.text;
      final v = double.tryParse(targetText);
      if (v != null) {
        ctrl.text = targetText;
        widget.state.updateRadarParam(() => onChanged(v));
      }
      return _makeFieldRestore(ctrl, onChanged, current);
    };
  }

  // גרסה גנרית ל"ערך יחיד" שאינו טקסט חופשי (dropdown/switch) — current/target מוחלפים ידנית
  // בין קריאות במקום getFn חי, כי הערך תמיד זורם דרך נתיב יחיד (onChanged), אין דריפט אפשרי
  Function() _makeSimpleValueRestore<T>(void Function(T) setFn, T current, T target) {
    return () {
      setFn(target);
      return _makeSimpleValueRestore<T>(setFn, target, current);
    };
  }

  Widget _field(String label, TextEditingController ctrl, void Function(double) onChanged, {bool enabled = true}) { // enabled=false: שדה סוג נעול (FR-D-288)
    final cs = widget.cs;
    final focusNode = _fieldFocusNodes.putIfAbsent(ctrl, () {
      final fn = FocusNode();
      fn.addListener(() {
        if (fn.hasFocus) {
          _fieldFocusValue[ctrl] = ctrl.text; // ערך בכניסה לשדה — נלכד לצורך Undo ביציאה ממנו
        } else {
          final before = _fieldFocusValue.remove(ctrl);
          if (before != null && before != ctrl.text && !widget.state.isRestoringUndo) {
            widget.state.pushUndo('מכ"ם דופלר: $label', _makeFieldRestore(ctrl, onChanged, before));
          }
        }
      });
      return fn;
    });
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant))),
          const SizedBox(width: 4),
          SizedBox(
            width: 52,
            height: 26,
            child: TextField(
              controller: ctrl,
              enabled: enabled, // FR-D-288: נעילה
              focusNode: focusNode,
              keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                border: OutlineInputBorder(),
              ),
              onChanged: (v) {
                final d = double.tryParse(v);
                if (d == null) return;
                widget.state.updateRadarParam(() => onChanged(d));
              },
            ),
          ),
        ],
      ),
    );
  }

  // שורת כותרת קבוצה קטנה — מפרידה חזותית בין 4 קבוצות הפרמטרים, כמו ב-Desktop (_mkHeader)
  Widget _header(String text) {
    final cs = widget.cs;
    return Padding(
      padding: const EdgeInsets.only(top: 3, bottom: 1),
      child: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: cs.outlineVariant, width: 0.5))),
        padding: const EdgeInsets.only(top: 2),
        child: Text(text, style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: cs.onSurfaceVariant)),
      ),
    );
  }

  Widget _dopplerRunRow(MapState s, DopplerRun r, ColorScheme cs) => toolRunRow(r, cs, selected: r == s.dopplerSel, // FR-D-304: שורת חישוב (משותפת, FR-D-309)
      onShow: (v) { r.show = v; s.updateRadarParam(() {}); }, onSelect: () => s.selectDopplerRun(r),
      onCancel: () => s.cancelDopplerRun(r), onRemove: () => s.removeDopplerRun(r));

  Widget _dropdownRow<T>(String label, T value, List<T> options, List<String> labels, void Function(T) onChanged, {bool enabled = true}) { // enabled=false: נעול (FR-D-288)
    final cs = widget.cs;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant))),
          const SizedBox(width: 4),
          DropdownButton<T>(
            value: value,
            isDense: true,
            style: TextStyle(fontSize: 9, color: cs.onSurface),
            underline: const SizedBox.shrink(),
            items: [for (int i = 0; i < options.length; i++) DropdownMenuItem(value: options[i], child: Text(labels[i]))],
            onChanged: !enabled ? null : (v) { // null = מושבת (FR-D-288)
              if (v == null || v == value) return;
              final prev = value;
              widget.state.updateRadarParam(() => onChanged(v));
              if (!widget.state.isRestoringUndo) {
                widget.state.pushUndo('מכ"ם דופלר: $label', _makeSimpleValueRestore<T>(
                    (nv) => widget.state.updateRadarParam(() => onChanged(nv)), v, prev));
              }
            },
          ),
        ],
      ),
    );
  }

  // dropdown "מילוי מהיר" ל-RCS — לא כמו _dropdownRow הרגיל: value נשאר null תמיד (לא נקשר
  // ל-s.radarRcsM2), כי אחרי שהמשתמש מקליד ערך מותאם אישית (לא אחד מ-4 הפריסטים) הערך הזה
  // כבר לא תואם אף item ברשימה — DropdownButton עם value לא-תואם זורק אסרשן ב-Flutter.
  // הבחירה כאן רק ממלאת את _rcsCtrl/s.radarRcsM2 — לא מקור-האמת, בדיוק כמו ב-Desktop.
  Widget _rcsPresetRow() {
    final cs = widget.cs;
    final s = widget.state;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: [
          Expanded(child: Text('סוג מטרה (מילוי מהיר)', style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant))),
          const SizedBox(width: 4),
          DropdownButton<double>(
            value: null,
            hint: Text('בחר…', style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant)),
            isDense: true,
            style: TextStyle(fontSize: 9, color: cs.onSurface),
            underline: const SizedBox.shrink(),
            items: [for (int i = 0; i < _rcsOptions.length; i++) DropdownMenuItem(value: _rcsOptions[i], child: Text(_rcsLabels[i]))],
            onChanged: (v) {
              if (v == null) return;
              final prev = s.radarRcsM2;
              _rcsCtrl.text = _fmt(v);
              s.updateRadarParam(() => s.radarRcsM2 = v);
              if (!s.isRestoringUndo && v != prev) {
                s.pushUndo('מכ"ם דופלר: סוג מטרה (RCS)', _makeFieldRestore(_rcsCtrl, (nv) => s.radarRcsM2 = nv, _fmt(prev)));
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _refreshStations() async {
    final list = await widget.state.loadStations('radar_doppler');
    if (!mounted) return;
    setState(() { _stations = list; _selectedStation = null; });
  }

  // 'radar_doppler_settings' — אותו אחסון בדיוק (SharedPreferences לפי toolKey), רק מפתח נפרד
  Future<void> _refreshSettingsPresets() async {
    final list = await widget.state.loadStations('radar_doppler_settings');
    if (!mounted) return;
    setState(() { _settingsPresets = list; _selectedSettingsPreset = null; });
  }

  // כל 22 הפרמטרים, ומיקום רק כש-includePosition — "הגדרות שמורות" קוראות עם false כדי לא לשמור lat/lon בכלל
  Map<String, dynamic> _paramsFromState({bool includePosition = true}) {
    final s = widget.state;
    final params = <String, dynamic>{
      'range_km': s.radarRangeKm, 'min_range_km': s.radarMinRangeKm, 'angle_step_deg': s.radarAngleStepDeg,
      'start_bearing_deg': s.radarStartBearingDeg, 'end_bearing_deg': s.radarEndBearingDeg,
      'h_antenna': s.radarHAntenna, 'ridge_margin_deg': s.radarRidgeMarginDeg,
      'vertical_center_deg': s.radarVCenterDeg, 'vertical_width_deg': s.radarVWidthDeg,
      'power_kw': s.radarPowerKw, 'gain_dbi': s.radarGainDbi, 'freq_mhz': s.radarFreqMhz,
      'sensitivity_dbm': s.radarSensitivityDbm, 'rcs_m2': s.radarRcsM2,
      'prf_hz': s.radarPrfHz, 'mdv_kt': s.radarMdvKt, 'target_speed_kt': s.radarTargetSpeedKt,
      'target_heading_deg': s.radarTargetHeadingDeg,
      'lobing_enabled': s.radarLobingEnabled, 'reflectivity': s.radarReflectivity,
      'antenna_type': s.radarAntennaType, 'boresight_deg': s.radarBoresightDeg, 'max_scan_deg': s.radarMaxScanDeg,
    };
    if (includePosition) {
      params['lat'] = s.radarObs?.latitude;
      params['lon'] = s.radarObs?.longitude;
    }
    return params;
  }

  Future<void> _saveStation() async {
    final name = _stationNameCtrl.text.trim();
    if (name.isEmpty) return;
    await widget.state.saveStation('radar_doppler', name, _paramsFromState());
    _stationNameCtrl.clear();
    await _refreshStations();
  }

  // שמירת פריסט-הגדרות תחת 'radar_doppler_settings' — params בלי lat/lon בכלל (includePosition: false)
  Future<void> _saveSettingsPreset() async {
    final name = _settingsNameCtrl.text.trim();
    if (name.isEmpty) return;
    await widget.state.saveStation('radar_doppler_settings', name, _paramsFromState(includePosition: false));
    _settingsNameCtrl.clear();
    await _refreshSettingsPresets();
  }

  void _loadStation(Map<String, dynamic> station) {
    final params = (station['params'] as Map).cast<String, dynamic>();
    final s = widget.state;
    double d(String key, double fallback) => params[key] != null ? (params[key] as num).toDouble() : fallback;
    s.updateRadarParam(() {
      s.radarRangeKm = d('range_km', s.radarRangeKm);
      s.radarMinRangeKm = d('min_range_km', s.radarMinRangeKm);
      s.radarAngleStepDeg = d('angle_step_deg', s.radarAngleStepDeg);
      s.radarStartBearingDeg = d('start_bearing_deg', s.radarStartBearingDeg);
      s.radarEndBearingDeg = d('end_bearing_deg', s.radarEndBearingDeg);
      s.radarHAntenna = d('h_antenna', s.radarHAntenna);
      s.radarRidgeMarginDeg = d('ridge_margin_deg', s.radarRidgeMarginDeg);
      s.radarVCenterDeg = d('vertical_center_deg', s.radarVCenterDeg);
      s.radarVWidthDeg = d('vertical_width_deg', s.radarVWidthDeg);
      s.radarPowerKw = d('power_kw', s.radarPowerKw);
      s.radarGainDbi = d('gain_dbi', s.radarGainDbi);
      s.radarFreqMhz = d('freq_mhz', s.radarFreqMhz);
      s.radarSensitivityDbm = d('sensitivity_dbm', s.radarSensitivityDbm);
      s.radarRcsM2 = d('rcs_m2', s.radarRcsM2);
      s.radarPrfHz = d('prf_hz', s.radarPrfHz);
      s.radarMdvKt = d('mdv_kt', s.radarMdvKt);
      s.radarTargetSpeedKt = d('target_speed_kt', s.radarTargetSpeedKt);
      s.radarTargetHeadingDeg = d('target_heading_deg', s.radarTargetHeadingDeg);
      if (params['lobing_enabled'] != null) s.radarLobingEnabled = params['lobing_enabled'] as bool;
      if (params['reflectivity'] != null) s.radarReflectivity = params['reflectivity'] as String;
      if (params['antenna_type'] != null) s.radarAntennaType = params['antenna_type'] as String;
      s.radarBoresightDeg = d('boresight_deg', s.radarBoresightDeg);
      s.radarMaxScanDeg = d('max_scan_deg', s.radarMaxScanDeg);
    });
    if (params['lat'] != null && params['lon'] != null) {
      final loadedPoint = LatLng((params['lat'] as num).toDouble(), (params['lon'] as num).toDouble());
      s.setRadarObserver(loadedPoint);
      s.radarFocusPoint = loadedPoint; // מפעיל קפיצת מצלמה ב-build() של _MapScreenState — ר' map_state.dart
    }
    _syncAllControllers();
  }

  Future<void> _deleteStation(String name) async {
    await widget.state.deleteStation('radar_doppler', name);
    await _refreshStations();
  }

  // טעינת פריסט-הגדרות — זהה ל-_loadStation, אך בלי שום התייחסות ל-lat/lon (הפריסט מעולם לא כולל אותם)
  void _loadSettingsPreset(Map<String, dynamic> preset) {
    final params = (preset['params'] as Map).cast<String, dynamic>();
    final s = widget.state;
    double d(String key, double fallback) => params[key] != null ? (params[key] as num).toDouble() : fallback;
    s.updateRadarParam(() {
      s.radarRangeKm = d('range_km', s.radarRangeKm);
      s.radarMinRangeKm = d('min_range_km', s.radarMinRangeKm);
      s.radarAngleStepDeg = d('angle_step_deg', s.radarAngleStepDeg);
      s.radarStartBearingDeg = d('start_bearing_deg', s.radarStartBearingDeg);
      s.radarEndBearingDeg = d('end_bearing_deg', s.radarEndBearingDeg);
      s.radarHAntenna = d('h_antenna', s.radarHAntenna);
      s.radarRidgeMarginDeg = d('ridge_margin_deg', s.radarRidgeMarginDeg);
      s.radarVCenterDeg = d('vertical_center_deg', s.radarVCenterDeg);
      s.radarVWidthDeg = d('vertical_width_deg', s.radarVWidthDeg);
      s.radarPowerKw = d('power_kw', s.radarPowerKw);
      s.radarGainDbi = d('gain_dbi', s.radarGainDbi);
      s.radarFreqMhz = d('freq_mhz', s.radarFreqMhz);
      s.radarSensitivityDbm = d('sensitivity_dbm', s.radarSensitivityDbm);
      s.radarRcsM2 = d('rcs_m2', s.radarRcsM2);
      s.radarPrfHz = d('prf_hz', s.radarPrfHz);
      s.radarMdvKt = d('mdv_kt', s.radarMdvKt);
      s.radarTargetSpeedKt = d('target_speed_kt', s.radarTargetSpeedKt);
      s.radarTargetHeadingDeg = d('target_heading_deg', s.radarTargetHeadingDeg);
      if (params['lobing_enabled'] != null) s.radarLobingEnabled = params['lobing_enabled'] as bool;
      if (params['reflectivity'] != null) s.radarReflectivity = params['reflectivity'] as String;
      if (params['antenna_type'] != null) s.radarAntennaType = params['antenna_type'] as String;
      s.radarBoresightDeg = d('boresight_deg', s.radarBoresightDeg);
      s.radarMaxScanDeg = d('max_scan_deg', s.radarMaxScanDeg);
    });
    _syncAllControllers();
  }

  Future<void> _deleteSettingsPreset(String name) async {
    await widget.state.deleteStation('radar_doppler_settings', name);
    await _refreshSettingsPresets();
  }

  // שורת "עמדות שמורות" — שם+שמירה, ואז dropdown+טעינה/מחיקה, אותו רעיון כמו _buildStationUI ב-Desktop
  Widget _stationUI() {
    final cs = widget.cs;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(children: [
        _unencryptedStorageNotice(cs), // F-010
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 26,
              child: TextField(
                controller: _stationNameCtrl,
                style: const TextStyle(fontSize: 10),
                decoration: const InputDecoration(
                  isDense: true, hintText: 'שם עמדה',
                  contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: _saveStation, icon: const Icon(Icons.save, size: 16),
            visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
            tooltip: 'שמור עמדה נוכחית',
          ),
        ]),
        if (_stations.isNotEmpty)
          Row(children: [
            Expanded(
              child: DropdownButton<String>(
                value: _selectedStation,
                isDense: true, isExpanded: true,
                hint: Text('בחר עמדה שמורה', style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant)),
                style: TextStyle(fontSize: 9, color: cs.onSurface),
                underline: const SizedBox.shrink(),
                items: [for (final st in _stations) DropdownMenuItem(value: st['name'] as String, child: Text(st['name'] as String))],
                onChanged: (v) => setState(() => _selectedStation = v),
              ),
            ),
            IconButton(
              onPressed: _selectedStation == null ? null : () {
                final st = _stations.firstWhere((s) => s['name'] == _selectedStation);
                _loadStation(st);
              },
              icon: const Icon(Icons.folder_open, size: 16),
              visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
              tooltip: 'טען עמדה נבחרת',
            ),
            IconButton(
              onPressed: _selectedStation == null ? null : () => _deleteStation(_selectedStation!),
              icon: const Icon(Icons.delete_outline, size: 16),
              visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
              tooltip: 'מחק עמדה נבחרת',
            ),
          ]),
      ]),
    );
  }

  // שורת "הגדרות שמורות" — זהה מבנית ל-_stationUI, אך בלי מיקום בכלל: שם+שמירה, ואז dropdown+טעינה/מחיקה
  Widget _settingsPresetUI() {
    final cs = widget.cs;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 26,
              child: TextField(
                controller: _settingsNameCtrl,
                style: const TextStyle(fontSize: 10),
                decoration: const InputDecoration(
                  isDense: true, hintText: 'שם הגדרה',
                  contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: _saveSettingsPreset, icon: const Icon(Icons.save, size: 16),
            visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
            tooltip: 'שמור הגדרות נוכחיות (בלי מיקום)',
          ),
        ]),
        if (_settingsPresets.isNotEmpty)
          Row(children: [
            Expanded(
              child: DropdownButton<String>(
                value: _selectedSettingsPreset,
                isDense: true, isExpanded: true,
                hint: Text('בחר הגדרות שמורות', style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant)),
                style: TextStyle(fontSize: 9, color: cs.onSurface),
                underline: const SizedBox.shrink(),
                items: [for (final st in _settingsPresets) DropdownMenuItem(value: st['name'] as String, child: Text(st['name'] as String))],
                onChanged: (v) => setState(() => _selectedSettingsPreset = v),
              ),
            ),
            IconButton(
              onPressed: _selectedSettingsPreset == null ? null : () {
                final st = _settingsPresets.firstWhere((s) => s['name'] == _selectedSettingsPreset);
                _loadSettingsPreset(st);
              },
              icon: const Icon(Icons.folder_open, size: 16),
              visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
              tooltip: 'טען הגדרות נבחרות',
            ),
            IconButton(
              onPressed: _selectedSettingsPreset == null ? null : () => _deleteSettingsPreset(_selectedSettingsPreset!),
              icon: const Icon(Icons.delete_outline, size: 16),
              visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
              tooltip: 'מחק הגדרות נבחרות',
            ),
          ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = widget.cs;
    final s = widget.state;
    final rt = context.watch<RadarTrackController>(); // FR-D-286: תווית הפרופיל שלפיו חושבה כל תוצאה
    final lk = rt.lockedFor('radar'); // FR-D-288: שדות הסוג נעולים (מכ"ם פעיל מהספרייה)

    // FR-D-286: תדר מפרופיל (למשל 5500 / 9500) שאינו ברשימה הקבועה — מתווסף כאפשרות, אחרת DropdownButton קורס
    final freqOpts = [..._freqOptions], freqLabels = [..._freqLabels]; // עותקים
    if (!freqOpts.contains(s.radarFreqMhz)) { freqOpts.add(s.radarFreqMhz); freqLabels.add('${s.radarFreqMhz.toStringAsFixed(0)} MHz'); } // הערך הנוכחי

    if (!s.radarMode) {
      // מצב כבוי — עיגול אייקון בלבד, כמו _RadialLosPanel
      return Material(
        color: cs.surface.withAlpha(230),
        shape: const CircleBorder(),
        elevation: 3,
        child: Semantics(
          label: 'פתח כלי תצפית מכ"ם דופלר', // F-027
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: s.toggleRadarMode,
            child: Padding(
              padding: const EdgeInsets.all(12), // F-026: שטח-מגע ≥44x44 (היה 8, נותן 36x36)
              child: Icon(Icons.track_changes, size: 20, color: cs.onSurface), // 🎯 אייקון שונה מ-radar (רדיוס-ראייה)
            ),
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: cs.surface.withAlpha(240),
        borderRadius: BorderRadius.circular(10),
        elevation: 4,
        child: Container(
          width: 210,
          padding: const EdgeInsets.all(8),
          // אין הגבלת/גלילת גובה כאן בכוונה — הגלילה מטופלת ברמת ה-Positioned המשולב עם
          // רדיוס-הראייה ב-map_screen.dart (build), כדי שלא יהיו שני ScrollView מקוננים
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(children: [
                      Icon(Icons.track_changes, size: 15, color: cs.primary),
                      const SizedBox(width: 4),
                      Text('תצפית מכ"ם דופלר', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: cs.onSurface)),
                    ]),
                    Semantics(
                      label: 'סגור כלי תצפית מכ"ם דופלר', // F-027
                      child: InkWell(
                        onTap: s.toggleRadarMode,
                        child: Padding(
                          padding: const EdgeInsets.all(15), // F-026: שטח-מגע ≥44x44
                          child: Icon(Icons.close, size: 15, color: cs.onSurfaceVariant),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ActiveProfileBar(cs: cs), // FR-D-286: בורר "פרופיל פעיל" — קובע את הפרמטרים לכל תהליכי המכ"ם
                if (s.radarObs == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text('הקש על המפה למיקום המשקיף',
                        style: TextStyle(fontSize: 10, color: cs.primary), textAlign: TextAlign.center),
                  ),
                _header('גיאומטריה'),
                _field('טווח (ק"מ, עד 300)', _rangeCtrl, (v) => s.radarRangeKm = v),
                _field('טווח מינימלי (ק"מ)', _minRangeCtrl, (v) => s.radarMinRangeKm = v, enabled: !lk),
                _field('צעד זווית (°)', _stepCtrl, (v) => s.radarAngleStepDeg = v),
                _field('אזימוט התחלה (°)', _startCtrl, (v) => s.radarStartBearingDeg = v),
                _field('אזימוט סיום (°)', _endCtrl, (v) => s.radarEndBearingDeg = v),
                _field('גובה אנטנה (מ\')', _hAntCtrl, (v) => s.radarHAntenna = v),
                _field('מרווח רכס (°)', _marginCtrl, (v) => s.radarRidgeMarginDeg = v),
                _field('מרכז אלומה אנכי (°)', _vCenterCtrl, (v) => s.radarVCenterDeg = v, enabled: !lk),
                _field('רוחב אלומה אנכי (°)', _vWidthCtrl, (v) => s.radarVWidthDeg = v, enabled: !lk),

                _header('משוואת מכ"ם — טווח גילוי'),
                _field('הספק שידור (קילוואט)', _powerCtrl, (v) => s.radarPowerKw = v, enabled: !lk),
                _field('רווח אנטנה (dBi)', _gainCtrl, (v) => s.radarGainDbi = v, enabled: !lk),
                _dropdownRow<double>('תדר עבודה', s.radarFreqMhz, freqOpts, freqLabels, (v) => s.radarFreqMhz = v, enabled: !lk), // FR-D-286: כולל תדר מפרופיל
                _field('רגישות מקלט (dBm)', _sensCtrl, (v) => s.radarSensitivityDbm = v, enabled: !lk),
                _field('שטח חתך רדארי (RCS, מ"ר)', _rcsCtrl, (v) => s.radarRcsM2 = v),
                _rcsPresetRow(),

                _header('סוג אנטנה'),
                _dropdownRow<String>('סוג אנטנה', s.radarAntennaType, const ['generic', 'phased_array'],
                    const ['גנרי (רווח אחיד)', 'מערך-מופעים'], (v) => s.radarAntennaType = v, enabled: !lk),
                if (s.radarAntennaType == 'phased_array') ...[
                  _field('כיוון-פנים (°)', _boresightCtrl, (v) => s.radarBoresightDeg = v),
                  _field('זווית סריקה מקסימלית (°)', _maxScanCtrl, (v) => s.radarMaxScanDeg = v, enabled: !lk),
                ],

                _header('דופלר — האם התנועה מתגלה'),
                _field('תדר חזרת פולסים (Hz)', _prfCtrl, (v) => s.radarPrfHz = v, enabled: !lk),
                _field('מהירות מינימלית לגילוי (קשר)', _mdvCtrl, (v) => s.radarMdvKt = v, enabled: !lk),
                _field('מהירות המטרה (קשר)', _speedCtrl, (v) => s.radarTargetSpeedKt = v),
                _field('כיוון תנועת המטרה (°)', _headingCtrl, (v) => s.radarTargetHeadingDeg = v),
                _dropdownRow<String>('מקור כיוון המטרה', s.radarHdgSrc, const ['field', 'custom', 'fr24'],
                    const ['כיוון קבוע (השדה)', 'מהמסלול המתוכנן', 'מטיסת FR24'], (v) => s.radarHdgSrc = v), // FR-D-304: מהמסלול — הכיוון הכללי מההתחלה לסיום

                _header('גובה היעד'), // FR-D-304: מטרה בגובה (ולא רק על הקרקע)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1.5),
                  child: Row(children: [
                    Expanded(child: Text('גבהי בחינה (אחד או כמה)', style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant))), // תווית
                    SizedBox(width: 100, child: TextField(controller: _tgtHCtrl, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11), // FR-D-304: טקסט — כמה ערכים
                        decoration: const InputDecoration(isDense: true, hintText: '32, 12, 10', contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 6)),
                        onChanged: (v) => s.radarTgtHeightsText = v)), // נשמר במצב
                  ]),
                ),
                _dropdownRow<String>('יחידות', s.radarTgtUnit, const ['m', 'ft', 'kft'], const ['מטר', 'רגל', 'א"ר (אלפי רגל)'], (v) => s.radarTgtUnit = v), // FR-D-304: יחידות
                _dropdownRow<String>('ייחוס', s.radarTgtRef, const ['agl', 'msl'], const ['מעל הקרקע (AGL)', 'מעל פני הים (MSL)'], (v) => s.radarTgtRef = v), // FR-D-304: ייחוס

                _header('תפוצה — השתקפות קרקע/ים'),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1.5),
                  child: Row(children: [
                    Expanded(child: Text('הצג השפעת ריבוד (lobing)', style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant))),
                    Switch(
                      value: s.radarLobingEnabled,
                      onChanged: (v) {
                        final prev = s.radarLobingEnabled;
                        s.updateRadarParam(() => s.radarLobingEnabled = v);
                        if (!s.isRestoringUndo) {
                          s.pushUndo('מכ"ם דופלר: הצג השפעת ריבוד', _makeSimpleValueRestore<bool>(
                              (nv) => s.updateRadarParam(() => s.radarLobingEnabled = nv), v, prev));
                        }
                      },
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ]),
                ),
                _dropdownRow<String>('סוג משטח מחזיר', s.radarReflectivity, const ['land', 'sea'],
                    const ['יבשה מחוספסת', 'ים חלק'], (v) => s.radarReflectivity = v),

                _header('עמדות שמורות (מיקום+הגדרות)'),
                _stationUI(),
                _header('הגדרות שמורות (ללא מיקום)'),
                _settingsPresetUI(),

                const SizedBox(height: 4),
                if (s.radarError != null) // FR-D-304: הודעה (קלט שגוי / אין מסלול)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(s.radarError!, style: TextStyle(fontSize: 9.5, color: cs.error), textAlign: TextAlign.center),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    onPressed: s.radarObs != null ? () { rt.markDopplerRun(); s.runRadarDoppler(); } : null, // FR-D-286: לוכד את הפרופיל הפעיל; FR-D-304: חישוב לכל גובה, גם בזמן שאחרים רצים
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF22D3EE), foregroundColor: Colors.black, visualDensity: VisualDensity.compact),
                    child: const Text('הפעל חישוב', style: TextStyle(fontSize: 11)),
                  ),
                ),
                const SizedBox(height: 4),
                _dropdownRow<String>('מסלול להערכה', s.routeEvalSrc, const ['fr24', 'custom'], const ['טיסת FR24 שנטענה', 'המסלול המתוכנן'], (v) => s.routeEvalSrc = v), // FR-D-304 שלב 2: מקור המסלול
                if (s.routeEvalError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(s.routeEvalError!, style: TextStyle(fontSize: 9.5, color: cs.error), textAlign: TextAlign.center),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    onPressed: (s.radarObs != null && (s.routeEvalSrc == 'custom' ? s.customRoutePoints.length >= 2 : (s.flightData?.trail.isNotEmpty ?? false)))
                        ? () { rt.markRouteEvalRun(); s.evaluateFlightRoute(); } : null, // FR-D-286: לוכד את הפרופיל הפעיל; FR-D-304: FR24 או מסלול מתוכנן, בכל גובה
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFCBA6F7), foregroundColor: Colors.black, visualDensity: VisualDensity.compact),
                    child: const Text('הערך מסלול מול המכ"ם', style: TextStyle(fontSize: 11)),
                  ),
                ),
                const SizedBox(height: 4),
                for (final r in s.dopplerRuns.where((r) => !r.undone)) _dopplerRunRow(s, r, cs), // FR-D-304: רשימת החישובים — מצב, הצג/הסתר, ביטול, הסרה
                if (s.dopplerSel?.scan != null && !s.dopplerSel!.undone) // FR-D-304: סיכום החישוב הנבחר
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${s.dopplerSel!.label}:\n${s.radarResult!.rangeKm.toStringAsFixed(0)} ק"מ, ${s.radarResult!.nBearings} כיוונים, '
                      '${s.radarResult!.clearCount} מזוהים, ${s.radarResult!.dopplerBlockedRays} חסומי-דופלר'
                      '${s.radarResult!.rays.any((r) => r.unknown) ? ', ${s.radarResult!.rays.where((r) => r.unknown).length} לא ידוע (חסרים נתוני גובה)' : ''}' // FR-D-324 (R-09): ספירת "לא ידוע"
                      '${rt.dopplerProfileLbl.isNotEmpty ? '\n📡 ${rt.dopplerProfileLbl}' : ''}', // FR-D-286: לפי איזה פרופיל
                      style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant), textAlign: TextAlign.center,
                    ),
                  ),
                if (s.dopplerSel?.route != null && !s.dopplerSel!.undone) // FR-D-304: סיכום הערכת המסלול הנבחרת
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${s.dopplerSel!.label}:\n${s.routeEvalResult!.detectedCount} מזוהות, ${s.routeEvalResult!.dopplerBlindCount} עיוורות-דופלר, '
                      '${s.routeEvalResult!.blockedCount} חסומות, '
                      '${s.routeEvalResult!.unknownCount > 0 ? '${s.routeEvalResult!.unknownCount} לא ידוע (חסרים נתוני גובה), ' : ''}' // FR-D-324 (R-09): ספירת "לא ידוע"
                      '${s.routeEvalResult!.outOfRangeCount} מחוץ-לטווח '
                      '(מתוך ${s.routeEvalResult!.pointsTotal}) — RCS: ${s.routeEvalResult!.rcsUsed.toStringAsFixed(1)} מ"ר'
                      '${rt.routeEvalProfileLbl.isNotEmpty ? '\n📡 ${rt.routeEvalProfileLbl}' : ''}', // FR-D-286: לפי איזה פרופיל
                      style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant), textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
        ),
      ),
    );
  }
}

// ── פאנל "מסלול טיסה מותאם" — אותו מבנה בדיוק כמו _RadialLosPanel/_RadarDopplerPanel (עיגול
// אייקון כשכבוי, פאנל מלא כשפעיל) — ר' map_state.dart לשדות/מתודות (customRouteMode וכו').
class _CustomRoutePanel extends StatefulWidget {
  const _CustomRoutePanel({required this.state, required this.cs});
  final MapState state;
  final ColorScheme cs;

  @override
  State<_CustomRoutePanel> createState() => _CustomRoutePanelState();
}

class _CustomRoutePanelState extends State<_CustomRoutePanel> {
  final _textCtrl = TextEditingController(); // תיבת הטקסט להדבקת/הקלדת קואורדינטות מרובות
  final _routeNameCtrl = TextEditingController(); // שם המסלול לשמירה
  List<Map<String, dynamic>> _savedRoutes = []; // רשימת המסלולים השמורים שנטענה מהמכשיר
  String? _selectedRoute;

  @override
  void initState() {
    super.initState();
    _refreshSavedRoutes();
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _routeNameCtrl.dispose();
    super.dispose();
  }

  // 'custom_route' — אותו אחסון גנרי בדיוק (SharedPreferences לפי toolKey) כמו "עמדות שמורות"/
  // "הגדרות שמורות" בכלי המכ"ם, רק שה-params כאן הוא {points: [...]} במקום שדות בודדים
  Future<void> _refreshSavedRoutes() async {
    final list = await widget.state.loadStations('custom_route');
    if (!mounted) return;
    setState(() { _savedRoutes = list; _selectedRoute = null; });
  }

  // מפענח כל שורה בתיבת הטקסט (ApiService.parseCoordLine, זהה בהתנהגותו ל-_parseCustomRouteLine
  // ב-MAP.py) ומוסיף נקודות תקינות למסלול; שורות שנכשלו מדווחות בדיאלוג אחד, לא נזרקות בשקט
  void _addFromText() {
    final lines = _textCtrl.text.split('\n');
    final errorLines = <int>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trim().isEmpty) continue;
      final pt = ApiService.parseCoordLine(line);
      if (pt != null) {
        widget.state.addCustomRoutePoint(pt.lat, pt.lng, alt: pt.altM);
      } else {
        errorLines.add(i + 1);
      }
    }
    widget.state.requestCustomRouteFit(); // ממקד את המפה על הנקודות שנוספו — לא נשארות "מחוץ למסך" בשקט
    _textCtrl.clear();
    if (errorLines.isNotEmpty && mounted) {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('שגיאת פענוח'),
          content: Text('שורות ${errorLines.join(', ')} לא זוהו כקואורדינטה תקינה ודולגו.'),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('אישור'))],
        ),
      );
    }
  }

  Future<void> _saveRoute() async {
    final name = _routeNameCtrl.text.trim();
    if (name.isEmpty) return;
    if (widget.state.customRoutePoints.length < 2) return; // נדרשות לפחות 2 נקודות לשמירה
    final points = widget.state.customRoutePoints
        .map((p) => {'lat': p.lat, 'lng': p.lng, 'alt': p.altM})
        .toList();
    await widget.state.saveStation('custom_route', name, {'points': points});
    _routeNameCtrl.clear();
    await _refreshSavedRoutes();
  }

  void _loadRoute(Map<String, dynamic> route) {
    final params = (route['params'] as Map).cast<String, dynamic>();
    final rawPoints = (params['points'] as List?) ?? [];
    final pts = rawPoints.map((p) {
      final m = (p as Map).cast<String, dynamic>();
      return RoutePoint(
        lat: (m['lat'] as num).toDouble(),
        lng: (m['lng'] as num).toDouble(),
        altM: m['alt'] != null ? (m['alt'] as num).toDouble() : null,
      );
    }).toList();
    widget.state.setCustomRoutePoints(pts);
    widget.state.requestCustomRouteFit(); // ממקד על כל המסלול הטעון
  }

  Future<void> _deleteRoute(String name) async {
    await widget.state.deleteStation('custom_route', name);
    await _refreshSavedRoutes();
  }

  @override
  Widget build(BuildContext context) {
    final cs = widget.cs;
    final s = widget.state;

    if (!s.customRouteMode) {
      // מצב כבוי — עיגול אייקון בלבד, כמו _RadialLosPanel/_RadarDopplerPanel
      return Material(
        color: cs.surface.withAlpha(230),
        shape: const CircleBorder(),
        elevation: 3,
        child: Semantics(
          label: 'פתח כלי מסלול טיסה מותאם', // F-027
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: s.toggleCustomRouteMode,
            child: Padding(
              padding: const EdgeInsets.all(12), // F-026: שטח-מגע ≥44x44 (היה 8, נותן 36x36)
              child: Icon(Icons.route, size: 20, color: cs.onSurface), // אייקון ייחודי — לא בשימוש בכלי אחר
            ),
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: cs.surface.withAlpha(240),
        borderRadius: BorderRadius.circular(10),
        elevation: 4,
        child: Container(
          width: 230,
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(children: [
                    Icon(Icons.route, size: 15, color: cs.primary),
                    const SizedBox(width: 4),
                    Text('מסלול טיסה מותאם', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: cs.onSurface)),
                  ]),
                  Semantics(
                    label: 'סגור כלי מסלול טיסה מותאם', // F-027
                    child: InkWell(
                      onTap: s.toggleCustomRouteMode,
                      child: Padding(
                        padding: const EdgeInsets.all(15), // F-026: שטח-מגע ≥44x44
                        child: Icon(Icons.close, size: 15, color: cs.onSurfaceVariant),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('שורה אחת לכל נקודה, גובה (מ\') אופציונלי בסוף. אפשר גם ללחוץ על המפה.',
                  style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant)),
              const SizedBox(height: 4),
              TextField(
                controller: _textCtrl,
                maxLines: 3,
                minLines: 2,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 10),
                decoration: const InputDecoration(
                  isDense: true, hintText: 'N3127.551 E3359.569',
                  contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  onPressed: _addFromText,
                  style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, minimumSize: const Size.fromHeight(30)),
                  child: const Text('הוסף מטקסט', style: TextStyle(fontSize: 11)),
                ),
              ),
              if (s.customRoutePoints.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('נקודות המסלול (${s.customRoutePoints.length}):',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: cs.onSurfaceVariant)),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 140),
                  child: SingleChildScrollView(
                    child: Column(children: [
                      for (int i = 0; i < s.customRoutePoints.length; i++) _pointRow(s, i, cs),
                    ]),
                  ),
                ),
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: s.removeLastCustomRoutePoint,
                      style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, minimumSize: const Size.fromHeight(28)),
                      child: const Text('הסר אחרונה', style: TextStyle(fontSize: 10)),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: s.clearCustomRoute,
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact, minimumSize: const Size.fromHeight(28),
                        foregroundColor: cs.error,
                      ),
                      child: const Text('נקה מסלול', style: TextStyle(fontSize: 10)),
                    ),
                  ),
                ]),
              ],
              const Divider(height: 16),
              _unencryptedStorageNotice(cs), // F-010
              Row(children: [
                Expanded(
                  child: SizedBox(
                    height: 26,
                    child: TextField(
                      controller: _routeNameCtrl,
                      style: const TextStyle(fontSize: 10),
                      decoration: const InputDecoration(
                        isDense: true, hintText: 'שם מסלול',
                        contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _saveRoute, icon: const Icon(Icons.save, size: 16),
                  visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
                  tooltip: 'שמור מסלול נוכחי',
                ),
              ]),
              if (_savedRoutes.isNotEmpty)
                Row(children: [
                  Expanded(
                    child: DropdownButton<String>(
                      value: _selectedRoute,
                      isDense: true, isExpanded: true,
                      hint: Text('בחר מסלול שמור', style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant)),
                      style: TextStyle(fontSize: 9, color: cs.onSurface),
                      underline: const SizedBox.shrink(),
                      items: [for (final r in _savedRoutes) DropdownMenuItem(value: r['name'] as String, child: Text(r['name'] as String))],
                      onChanged: (v) => setState(() => _selectedRoute = v),
                    ),
                  ),
                  IconButton(
                    onPressed: _selectedRoute == null ? null : () {
                      final r = _savedRoutes.firstWhere((x) => x['name'] == _selectedRoute);
                      _loadRoute(r);
                    },
                    icon: const Icon(Icons.folder_open, size: 16),
                    visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
                    tooltip: 'טען מסלול נבחר',
                  ),
                  IconButton(
                    onPressed: _selectedRoute == null ? null : () => _deleteRoute(_selectedRoute!),
                    icon: const Icon(Icons.delete_outline, size: 16),
                    visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(14), // F-026: ≥44x44
                    tooltip: 'מחק מסלול נבחר',
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }

  // שורת נקודה ברשימה — טקסט lat/lon + שדה גובה ניתן-לעריכה (TextFormField עם initialValue, לא
  // controller קבוע — נמנע מהצורך לנהל/לשחרר controller לכל שורה כשרשימת הנקודות משתנה) + מחיקה
  Widget _pointRow(MapState s, int i, ColorScheme cs) {
    final p = s.customRoutePoints[i];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(children: [
        Expanded(
          child: Text('${i + 1}. ${p.lat.toStringAsFixed(5)}, ${p.lng.toStringAsFixed(5)}',
              style: TextStyle(fontSize: 9, color: cs.onSurface)),
        ),
        SizedBox(
          width: 55,
          height: 24,
          child: TextFormField(
            key: ValueKey('custom_route_alt_$i'),
            initialValue: p.altM != null ? p.altM!.toStringAsFixed(0) : '',
            style: const TextStyle(fontSize: 9),
            decoration: const InputDecoration(
              isDense: true, hintText: 'גובה',
              contentPadding: EdgeInsets.symmetric(horizontal: 3, vertical: 3),
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
            onFieldSubmitted: (v) => s.updateCustomRoutePointAlt(i, double.tryParse(v)),
          ),
        ),
        IconButton(
          onPressed: () => s.removeCustomRoutePointAt(i),
          icon: Icon(Icons.close, size: 12, color: cs.error),
          visualDensity: VisualDensity.compact, constraints: const BoxConstraints(), padding: const EdgeInsets.all(16), // F-026: ≥44x44 (היה 2, נותן 16x16)
          tooltip: 'הסר נקודה ${i + 1}', // F-027: לא היה tooltip כלל, בניגוד לכפתורי save/load/delete האחיים
        ),
      ]),
    );
  }
}

// ── מקרא שכבת NOTAM רחפנים ─────────────────────────────────

// מקרא דינמי — שורת צבע+תווית לכל קטגוריה שמסומנת כרגע (ולא רשימה קבועה של קטגוריה אחת)
class _UasNotamLegend extends StatelessWidget {
  const _UasNotamLegend({required this.activeCategories});
  final Set<String> activeCategories; // מזהי הקטגוריות המסומנות כרגע בתפריט ה-toolbox

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme; // ערכת הצבעים הנוכחית
    final activeCats = kNotamCategories.where((c) => activeCategories.contains(c.id)).toList(); // רק הקטגוריות הפעילות כרגע

    return _CollapsibleLegend(
      icon: '✈', // סמל המקרא הזה במצב מצומצם
      title: '✈ אזורי פעילות טיסה (NOTAM)', // כותרת המקרא במצב פתוח
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start, // יישור שורות הצבעים לתחילת השורה
        mainAxisSize: MainAxisSize.min, // התוכן נדחס לגובהו בלבד
        children: [
          for (final cat in activeCats) // שורת צבע+תווית לכל קטגוריה פעילה
            Padding(
              padding: const EdgeInsets.only(top: 2), // רווח קטן בין שורות
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 12, height: 12, // עיגול הצבע הקטן שמייצג את הקטגוריה
                  decoration: BoxDecoration(color: Color(cat.color), shape: BoxShape.circle),
                ),
                const SizedBox(width: 6), // רווח בין העיגול לטקסט
                Text(cat.label, style: TextStyle(fontSize: 10, color: cs.onSurface)), // שם הקטגוריה בעברית
              ]),
            ),
          const SizedBox(height: 2), // רווח לפני הערת השוליים
          Text('אזור פעילות/הגבלה מוכרזת — להימנעות, לא לטיסה חופשית', // הבהרה שזה אזור להימנעות ולא אזור מותר
              style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }
}

// ── מקרא שכבת "אזורי תיאום כטב"ם" ────────────────────────
class _UasCoordLegend extends StatelessWidget {
  const _UasCoordLegend();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme; // ערכת הצבעים הנוכחית

    return _CollapsibleLegend(
      icon: '🛡', // סמל המקרא הזה במצב מצומצם — מגן, מסמל תיאום/אישור נדרש
      title: 'אזורי תיאום כטב"ם — דורש אישור נת"א', // כותרת המקרא במצב פתוח
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start, // יישור התוכן לתחילת השורה
        mainAxisSize: MainAxisSize.min, // התוכן נדחס לגובהו בלבד
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 12, height: 12, // עיגול הצבע שמייצג את שכבת אזורי התיאום
              decoration: const BoxDecoration(color: Color(0xFF6366F1), shape: BoxShape.circle),
            ),
            const SizedBox(width: 6), // רווח אחרי עיגול הצבע
          ]),
          const SizedBox(height: 2), // רווח לפני הערת השוליים
          Text('כל שימוש באזור מחייב תיאום ואישור מראש מיחידת הנת"א — לא אזור חופשי לטיסה', // הבהרת המשמעות התפעולית
              style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }
}

// ── כפתור מידע — כלל טיסת VLOS — תוכן טקסטואלי סטטי, תמיד מוצג ──
class _VlosInfoButton extends StatelessWidget {
  const _VlosInfoButton();

  static const _vlosText =
      'טיסת כטב"ם בקשר עין (VLOS) פטורה מדרישת סגירה אווירית והגשת תוכנית טיסה כאשר '
      'מתקיימים כל התנאים הבאים:\n\n'
      '• גובה שאינו עולה על 100 מטר מעל פני הקרקע\n'
      '• מחוץ לאזורים אסורים/מוגבלים/מסוכנים (אלא אם התקבל אישור מאחראי האזור)\n'
      '• במרחק הגדול מ-500 רגל מבסיס ענן\n'
      '• בתנאי ראות אופקית העולים על 3 ק"מ\n'
      '• מחוץ לתשתית תעופתית (נתיבים)\n\n'
      'שימו לב: הפטור מסגירה אווירית/תוכנית טיסה אינו מבטל את הצורך באישור נפרד '
      'להפעלה באזור פיקוח שדה תעופה (CTR) או באזור מנחת (ATZ) — פירוט מלא: פמ"ת פנים ארצי, פרק ב\'-09.';

  void _showVlosInfoSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            // useSafeArea בלבד לא תמיד מספיק להגנה על פס הניווט התחתון של אנדרואיד — הוספת padding.bottom מפורש
            padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.of(ctx).padding.bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                Row(children: [
                  Icon(Icons.info_outline, color: cs.primary),
                  const SizedBox(width: 8),
                  Text('כלל טיסת VLOS',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: cs.onSurface)),
                ]),
                const SizedBox(height: 10),
                Text(_vlosText, style: TextStyle(fontSize: 13, color: cs.onSurface, height: 1.5)),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface.withAlpha(230),
      shape: const CircleBorder(),
      elevation: 3,
      child: Semantics(
        label: 'מידע על כלל טיסת VLOS', // F-027
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _showVlosInfoSheet(context),
          child: Padding(
            padding: const EdgeInsets.all(13), // F-026: שטח-מגע ≥44x44 (היה 6, נותן 30x30)
            child: Icon(Icons.info_outline, size: 18, color: cs.primary),
          ),
        ),
      ),
    );
  }
}

// ── Scale bar ─────────────────────────────────────────────
class _ScaleBar extends StatelessWidget {
  const _ScaleBar({required this.mapController});
  final MapController mapController;

  static double _metersPerPixel(MapController c) {
    final zoom = c.camera.zoom;
    final lat  = c.camera.center.latitude;
    return 156543.03392 * cos(lat * pi / 180) / pow(2, zoom);
  }

  static double _nice(double v) {
    final exp = (log(v) / log(10)).floor();
    final f   = v / pow(10, exp);
    final n   = f < 1.5 ? 1.0 : f < 3.0 ? 2.0 : f < 7.0 ? 5.0 : 10.0;
    return n * pow(10, exp).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    double mpp;
    try { mpp = _metersPerPixel(mapController); }
    catch (_) { return const SizedBox.shrink(); }

    const maxPx   = 110.0;
    final maxM    = mpp * maxPx;
    final niceM   = _nice(maxM);
    final barW    = (niceM / mpp).clamp(20.0, 180.0);

    final km  = niceM / 1000;
    final nm  = niceM / 1852;
    final kmLabel = km >= 1
        ? '${km >= 10 ? km.toStringAsFixed(0) : km.toStringAsFixed(1)} ק"מ'
        : '${niceM.round()} מ\'';
    final nmLabel = nm >= 1
        ? '${nm >= 10 ? nm.toStringAsFixed(0) : nm.toStringAsFixed(1)} NM'
        : '${(nm * 1852).round()} מ\'';

    return Material(
      color: cs.surface.withAlpha(200),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: barW,
              height: 3,
              decoration: BoxDecoration(
                color: cs.onSurface,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
            const SizedBox(height: 2),
            Text('$kmLabel / $nmLabel',
                style: TextStyle(fontSize: 9, color: cs.onSurface, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

/// FR-D-309: שורת חישוב ברשימה — משותפת לדופלר, להערכת המסלול ולרדיוס הראייה:
/// ☑ הצגה במפה, שם עד 2 שורות (לחיצה בוחרת), מצב קצר (שגיאה בריחוף), ⏹ ביטול או 🗑 הסרה.
Widget toolRunRow(DopplerRun r, ColorScheme cs, {required bool selected, required void Function(bool) onShow,
    required VoidCallback onSelect, required VoidCallback onCancel, required VoidCallback onRemove}) {
  final st = r.running ? '⏳ ${r.total > 0 ? '${r.done}/${r.total}' : '…'}' : (r.status == 'done' ? '✅' : (r.status == 'error' ? '⚠️' : 'בוטל')); // מצב קצר
  return Container(
    margin: const EdgeInsets.only(bottom: 2),
    decoration: BoxDecoration(color: selected ? cs.primaryContainer.withAlpha(90) : null, border: Border.all(color: cs.outlineVariant), borderRadius: BorderRadius.circular(3)), // הדגשת הנבחר
    child: Row(children: [
      SizedBox(width: 30, height: 30, child: Checkbox(value: r.show, visualDensity: VisualDensity.compact, onChanged: (v) => onShow(v ?? true))), // הצג במפה
      Expanded(child: InkWell(onTap: r.status == 'done' ? onSelect : null, // בחירה
          child: Text(r.label, style: TextStyle(fontSize: 9, fontWeight: selected ? FontWeight.bold : FontWeight.normal), maxLines: 2, overflow: TextOverflow.ellipsis))), // השם (עד 2 שורות — בלי גלילה אופקית)
      Tooltip(message: r.error ?? '', child: Text(st, style: const TextStyle(fontSize: 9))), // מצב (שגיאה במעבר)
      IconButton(visualDensity: VisualDensity.compact, iconSize: 16, tooltip: r.running ? 'ביטול' : 'הסרה',
          icon: Icon(r.running ? Icons.stop : Icons.delete_outline), onPressed: r.running ? onCancel : onRemove), // ביטול/הסרה
    ]),
  );
}
