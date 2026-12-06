// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
import 'dart:async'; // Timer ל-polling ול-debounce
import 'dart:convert'; // JSON לשמירת סטים ולחתימת המכ"מים

import 'package:flutter/foundation.dart'; // ChangeNotifier
import 'package:latlong2/latlong.dart' show LatLng; // נקודות המפה
import 'package:shared_preferences/shared_preferences.dart'; // שמירת סטי אזורים במכשיר

import '../services/mpm_bridge.dart'; // הגישור ל-Python (Chaquopy)

/// אזור שיגור/מטרה: שם, סוג ומצולע.
class AfArea {
  AfArea(this.kind, this.points, this.name); // בנאי
  final String kind; // 'launch' / 'target'
  final List<LatLng> points; // קודקודי המצולע
  String name; // שם (ניתן לשינוי)
  Map<String, dynamic> toJson() => {'name': name, 'kind': kind, 'polygon': [for (final p in points) [p.latitude, p.longitude]]}; // לבקשה ולשמירה
}

/// A6: "ירי מאזור לאזור" באנדרואיד (docs/PLAN_BALLISTICS_AREA_FIRE.md) — אותו מנוע (area_fire.py) כמו בדסקטופ, דרך
/// radar_android.py. הבקר מחזיק את האזורים, מצב הציור (הקשות על המפה), ה-job, התוצאה והצביעה (ירוק/אדום).
class AreaFireController extends ChangeNotifier {
  static const maxDraw = 2000; // דילול תצוגה מעל המספר הזה (החלטה 15)
  static const _setsKey = 'area_sets_v1'; // מפתח שמירת הסטים
  static const rejectNames = {'out_of_range': 'מחוץ לטווח', 'qe_limits': 'מחוץ לגבולות ההגבהה', 'min_range': 'קרוב מטווח מינימלי',
                              'max_tof': 'זמן מעוף ארוך', 'terrain': 'פוגע בשטח (רכס)'}; // שמות הפסילות

  final List<AfArea> areas = []; // האזורים
  String? drawKind; // סוג האזור בציור (null = לא מציירים)
  String drawShape = 'poly'; // 'poly' / 'rect'
  final List<LatLng> drawPts = []; // נקודות הציור
  bool low = true, high = true, crest = true; // ענפים ורכס
  double? qeMin, qeMax, minRange, maxTof; // גבולות (null = בלי)
  double margin = 0; // מרווח בטיחות מעל השטח
  double? launchRes, targetRes; // FR-D-310: רזולוציות השיגור והמטרה (מ'); null = ברירת המחדל (500 / 200), כמו בדסקטופ
  String colorMode = 'los'; // FR-D-310: סוג הצביעה — 'los' קו ראייה (מהיר) / 'full' בדיקת מעקב מלאה
  String estimate = ''; // טקסט ההערכה
  String status = ''; // התקדמות / סיכום
  final List<AfRun> runs = []; // FR-D-310: החישובים — כמה במקביל, כל אחד על המפה
  int _runSeq = 0; // FR-D-310: מספר רץ
  AfRun? cur; // FR-D-310: החישוב הנבחר — הסיכום, הסינון, הטבלה, הצביעה, מפות החום וה-CSV
  String? _bigOk; // FR-D-310: חתימת בקשה גדולה שהמשתמש כבר ראה עליה אזהרה — הלחיצה הבאה מתחילה
  bool get bigPending => _bigOk != null; // FR-D-310: ממתין ל"חשב בכל זאת"
  static const bigEtaS = 600, bigTraj = 300000; // FR-D-310: מעל 10 דקות משוערות או 300,000 מסלולים — אזהרה, כמו בדסקטופ
  List<Map<String, dynamic>> Function()? sitesSrc; // FR-D-310: המכ"מים המוצבים (מהבקר של המכ"מים) — לצביעה האוטומטית
  List<Map<String, dynamic>> Function()? radarsSrc; // FR-D-310: גוף מלא לכל מכ"ם — לבדיקה המלאה

  bool get running => runs.any((r) => r.running); // FR-D-310: יש חישוב שרץ
  Map<String, dynamic>? get result => cur?.result; // תוצאת החישוב הנבחר
  String? get resultJob => cur?.resultJob; // ה-job שלו (לצביעה ול-CSV)
  Map<String, dynamic>? get vis => cur?.vis; // הצביעה שלו
  bool get isFull => vis?['mode'] == 'full'; // FR-D-310: הצביעה היא בדיקת מעקב מלאה
  List<String> get visRadars => [for (final x in (vis?['radars'] as List?) ?? const []) ((x as Map)['name'] ?? '').toString()]; // שמות המכ"מים לפי ביט
  String fBranch = 'all'; // סינון ענף
  int fLaunch = -1, fTarget = -1; // סינון אזורים (-1 = הכול)
  bool fUnseen = false; // רק לא נצפים
  bool showPaths = true, heatL = false, heatT = false; // שכבות
  int? selected; // מסלול שנבחר
  List<String> setNames = []; // סטים שמורים
  Timer? _estT; // טיימר ההערכה (FR-D-310: ה-polling — לכל חישוב בנפרד)

  bool get drawing => drawKind != null; // מצב ציור

  // ── ציור אזורים ──
  void startDraw(String kind, String shape) { drawKind = kind; drawShape = shape; drawPts.clear(); notifyListeners(); } // התחלה
  void cancelDraw() { drawKind = null; drawPts.clear(); notifyListeners(); } // ביטול

  /// הקשה על המפה: true אם הכלי טיפל בה (מצב ציור).
  bool handleMapTap(LatLng p) {
    if (drawKind == null) return false; // לא שלנו
    drawPts.add(p); // נקודה
    if (drawShape == 'rect' && drawPts.length == 2) { // מלבן — שתי פינות
      final a = drawPts[0], b = drawPts[1]; // הפינות
      _addArea(drawKind!, [a, LatLng(a.latitude, b.longitude), b, LatLng(b.latitude, a.longitude)]); // ארבע פינות
      drawKind = null; drawPts.clear(); // סיום
    }
    notifyListeners(); // ציור
    return true; // טופל
  }

  /// סיום מצולע (לפחות 3 נקודות). מחזיר הודעת שגיאה או null.
  String? finishDraw() {
    if (drawKind == null || drawPts.length < 3) return 'צריך לפחות 3 נקודות'; // מעט מדי
    _addArea(drawKind!, List.of(drawPts)); // הוספה
    drawKind = null; drawPts.clear(); notifyListeners(); // סיום
    return null; // תקין
  }

  void _addArea(String kind, List<LatLng> pts) { // הוספת אזור עם מספור לפי סוג
    final n = areas.where((a) => a.kind == kind).length + 1; // מספר
    areas.add(AfArea(kind, pts, '${kind == 'launch' ? 'שיגור' : 'מטרה'} $n')); // האזור
    scheduleEstimate(); // הערכה מחדש
  }

  void removeArea(int i) { areas.removeAt(i); scheduleEstimate(); notifyListeners(); } // מחיקה
  void renameArea(int i, String name) { if (name.trim().isNotEmpty) areas[i].name = name.trim().substring(0, name.trim().length.clamp(0, 80)); notifyListeners(); } // שינוי שם
  void update(VoidCallback fn) { fn(); notifyListeners(); } // שינוי כללי + ציור

  // ── בקשה, הערכה והרצה ──
  Map<String, dynamic> request(Map<String, dynamic> common) => { // בניית הבקשה (common: מהירות לוע, מטאו, פגז — מהכלי הבליסטי)
        'launch_areas': [for (final a in areas.where((a) => a.kind == 'launch')) {'name': a.name, 'polygon': a.toJson()['polygon']}], // שיגור
        'target_areas': [for (final a in areas.where((a) => a.kind == 'target')) {'name': a.name, 'polygon': a.toJson()['polygon']}], // מטרה
        'mv': common['mv'], 'met': common['met'], 'fitting': common['fitting'], 'coriolis': common['coriolis'], // פרמטרי ירי
        'earth_curvature': common['earth_curvature'], 'angle_unit': 'mils', // יחידות
        'groups': [if (low) 'low', if (high) 'high'], 'qe_min': qeMin, 'qe_max': qeMax, // ענפים וגבולות
        'min_range_m': minRange, 'max_tof_s': maxTof, 'crest': crest, 'safety_margin_m': margin, // סינונים
        'launch_res_m': launchRes, 'target_res_m': targetRes, // FR-D-310: רזולוציות (null = ברירת המחדל במנוע)
      };

  Map<String, dynamic> Function()? commonParams; // מקור פרמטרי הירי (מוגדר ע"י הכלי הבליסטי)

  void scheduleEstimate() { _bigOk = null; _estT?.cancel(); _estT = Timer(const Duration(milliseconds: 500), _estimate); } // debounce; FR-D-310: שינוי מבטל אישור ריצה גדולה

  static String fmtTime(num? s) { // שניות → טקסט
    if (s == null) return ''; // אין
    if (s < 90) return '${s.round().clamp(1, 89)} שנ\''; // שניות
    if (s < 5400) return '${(s / 60).round()} דק\''; // דקות
    return '${(s / 3600).toStringAsFixed(1)} שעות'; // שעות
  }

  Future<void> _estimate() async { // הערכה לפני הרצה (החלטה 11)
    final cp = commonParams; // פרמטרים
    if (cp == null) return; // הכלי עוד לא חובר
    final req = request(cp()); // הבקשה
    if ((req['launch_areas'] as List).isEmpty || (req['target_areas'] as List).isEmpty) { estimate = 'סמן לפחות אזור שיגור אחד ואזור מטרה אחד.'; notifyListeners(); return; } // חסר
    try {
      final d = await MpmBridge.call('radar_area_estimate', req); // ההערכה
      if (d['ok'] == false) { estimate = '⚠️ ${d['error']}'; } // שגיאה
      else {
        estimate = '${d['launch_points']} נקודות שיגור × ${d['target_points']} נקודות מטרה = ${d['pairs']} זוגות (${d['trajectories_max']} מסלולים). '
            'זמן משוער: ${fmtTime(d['eta_s'] as num?)}${(d['cells_missing'] as num) > 0 ? ' (שליפת שטח: ${fmtTime((d['eta_parts_s'] as Map)['terrain'] as num?)}; בפעם הבאה מהמטמון)' : ''}. בטלפון החישוב איטי יותר.'; // הטקסט
      }
    } catch (e) { estimate = 'הערכה נכשלה: $e'; } // כשל גישור
    notifyListeners(); // ציור
  }

  Future<void> run() async { // התחלת חישוב — FR-D-310: כל לחיצה מוסיפה חישוב; הקודמים ממשיכים לרוץ ונשארים על המפה
    final cp = commonParams; // פרמטרים
    if (cp == null) return; // לא מחובר
    final req = request(cp()); // הבקשה
    if ((req['launch_areas'] as List).isEmpty || (req['target_areas'] as List).isEmpty) { status = 'סמן לפחות אזור שיגור אחד ואזור מטרה אחד.'; notifyListeners(); return; } // חסר
    if ((req['groups'] as List).isEmpty) { status = 'בחר לפחות ענף אחד.'; notifyListeners(); return; } // בלי ענפים
    final sig = jsonEncode(req); // FR-D-310: חתימת הבקשה — האישור חל רק עליה
    if (_bigOk != sig) { // FR-D-310: עוד לא אושרה — בודקים את הגודל קודם
      status = 'בודק את גודל החישוב…'; notifyListeners(); // משוב
      try {
        final d = await MpmBridge.call('radar_area_estimate', req); // ההערכה
        if (d['ok'] == false) { status = '⚠️ ${d['error']}'; notifyListeners(); return; } // קלט שגוי (למשל רזולוציה מחוץ לטווח)
        if (((d['eta_s'] as num?) ?? 0) > bigEtaS || ((d['trajectories_max'] as num?) ?? 0) > bigTraj) { // ריצה גדולה — אזהרה, בלי חסימה
          _bigOk = sig; // הלחיצה הבאה על אותה בקשה תתחיל
          status = '⚠️ חישוב גדול: ${d['pairs']} זוגות (${d['trajectories_max']} מסלולים לבדיקה), זמן משוער ${fmtTime(d['eta_s'] as num?)}. בטלפון זה יכול לקחת יותר.\n'
              'במפה יוצג מדגם של עד 5,000 מסלולים; הסיכום, מפות החום וה-CSV יכללו את כולם.\n'
              'לחץ "▶ חשב בכל זאת" כדי להתחיל, או הקטן את האזורים / הגדל את הרזולוציה.'; // מה לעשות
          notifyListeners(); return; // ממתין לאישור
        }
      } catch (e) { status = '⚠️ $e'; notifyListeners(); return; } // כשל גישור
    }
    _bigOk = null; // FR-D-310: האישור נוצל — ריצה נוספת תיבדק שוב
    final d0 = DateTime.now(); // שעת ההתחלה
    final rn = AfRun(++_runSeq, '#$_runSeq · ${d0.hour.toString().padLeft(2, '0')}:${d0.minute.toString().padLeft(2, '0')} · '
        '${(req['launch_areas'] as List).length} שיגור × ${(req['target_areas'] as List).length} מטרה'); // FR-D-310: שם, כמו בדסקטופ
    runs.add(rn); // לרשימה
    if (cur == null || cur!.result == null) cur = rn; // אין תוצאה מוצגת — החדש נבחר; אחרת התוצאה המוצגת נשארת
    if (rn == cur) status = 'מתחיל…'; // משוב
    notifyListeners();
    try {
      final d = await MpmBridge.call('radar_area_start', req); // התחלה
      if (d['ok'] == false || d['job_id'] == null) { _runFailed(rn, '⚠️ ${d['error'] ?? 'שגיאה'}'); return; } // שגיאה — בשורת החישוב
      final id = d['job_id'] as String; rn.jobId = id; // המזהה
      rn.poll = Timer.periodic(const Duration(seconds: 1), (_) => _pollJob(rn, false)); // polling לחישוב הזה
    } catch (e) { _runFailed(rn, '⚠️ $e'); } // כשל גישור
  }

  void _runFailed(AfRun rn, String msg) { rn.status = 'error'; rn.note = msg; if (rn == cur) status = msg; notifyListeners(); } // FR-D-310: כשל בהתחלה

  /// FR-D-310: בחירת חישוב — הסיכום, הסינון, הטבלה, הצביעה, מפות החום וה-CSV עוברים אליו.
  void selectRun(AfRun rn) {
    cur = rn; selected = null; fLaunch = -1; fTarget = -1; // אזורי הסינון שייכים לחישוב
    status = rn.result != null ? summaryText() : rn.note; // הסיכום שלו
    notifyListeners(); // ציור
  }

  void _stopRun(AfRun rn) { // FR-D-310: עצירת ה-jobs של חישוב אחד
    rn.poll?.cancel(); rn.poll = null; rn.vpoll?.cancel(); rn.vpoll = null; // polling
    for (final id in [rn.jobId, rn.visJob]) { if (id != null && rn.running) MpmBridge.call('radar_job_cancel', {'job_id': id}).catchError((_) => <String, dynamic>{}); } // ביטול ב-Python
  }

  /// FR-D-310: ביטול חישוב אחד — האחרים ממשיכים.
  void cancelRun(AfRun rn) {
    rn.poll?.cancel(); rn.poll = null; // polling
    if (rn.jobId != null) MpmBridge.call('radar_job_cancel', {'job_id': rn.jobId}).catchError((_) => <String, dynamic>{}); // ביטול ב-Python
    if (rn.running) { rn.status = 'cancelled'; rn.note = 'בוטל.'; if (rn == cur) status = 'בוטל.'; } // מצב
    notifyListeners(); // ציור
  }

  /// FR-D-310: הסרת חישוב מהרשימה ומהמפה. הוסר הנבחר — האחרון עם תוצאה נבחר במקומו.
  void removeRun(AfRun rn) {
    _stopRun(rn); runs.remove(rn); // ביטול והסרה
    if (cur == rn) { // הוסר הנבחר
      cur = null; selected = null; status = ''; // ניקוי
      final next = runs.where((r) => r.result != null).toList(); // האחרון עם תוצאה
      if (next.isNotEmpty) { selectRun(next.last); return; } // נבחר במקומו
    }
    notifyListeners(); // ציור
  }

  void cancel({bool silent = false}) { // ביטול — FR-D-310: כל החישובים שעוד רצים (בלי למחוק תוצאות)
    for (final r in runs.where((r) => r.running).toList()) { cancelRun(r); } // כל מה שרץ
    if (!silent) notifyListeners(); // ציור
  }

  Future<void> _pollJob(AfRun rn, bool isVis) async { // מצב job (חישוב או צביעה) — FR-D-310: לכל חישוב polling משלו
    final id = isVis ? rn.visJob : rn.jobId; if (id == null) return; // ה-job
    try {
      final st = await MpmBridge.call('radar_job_status', {'job_id': id}); // המצב
      if ((isVis ? rn.visJob : rn.jobId) != id || !runs.contains(rn)) return; // הוחלף או הוסר
      final isCur = rn == cur; // מוצג בפאנל?
      if (st['status'] == 'running') { // עדיין רץ
        final tot = st['batches_total']; // שליפה
        final eta = st['eta_s'] as num?; // הערכה (T23; FR-D-310: לכל החישוב)
        final txt = '${isVis ? '🎨' : '⏳'} ${st['note'] ?? 'מחשב…'}${tot != null ? ' (${st['batches_done']}/$tot)' : ''}'
            '${eta != null && eta > 0 ? ' · נותרו כ-${fmtTime(eta)}${isVis ? '' : ' לכל החישוב'}' : ''}'; // התקדמות
        if (!isVis) { rn.note = txt; rn.eta = eta; } // בשורת החישוב
        if (isCur) status = txt; // ובשורת המצב אם הוא הנבחר
        notifyListeners(); return; // ממתין
      }
      if (isVis) { rn.vpoll?.cancel(); rn.vpoll = null; } else { rn.poll?.cancel(); rn.poll = null; rn.eta = null; } // עצירה — של החישוב הזה בלבד
      if (st['status'] == 'done') { // הצליח
        final r = (st['result'] as Map).cast<String, dynamic>(); // התוצאה
        if (isVis) { // צביעה
          rn.vis = r; rn.visSig = rn.visSigPending; // נשמר בחישוב
        } else { // תוצאה חדשה — נבחרת ומוצגת
          rn.status = 'done'; rn.note = ''; rn.result = r; rn.resultJob = id; rn.vis = null; rn.visJob = null; rn.visSig = null; // נשמר בחישוב
          cur = rn; selected = null; fLaunch = -1; fTarget = -1; // הנבחר
          final sites = sitesSrc?.call() ?? const <Map<String, dynamic>>[]; // המכ"מים המוצבים
          if (sites.isNotEmpty) { recolor(sites); } else { rn.visSig = sitesSig(sites); } // יש מכ"מים — צביעה ראשונה אוטומטית; אין — הכול אדום (החלטה 14)
        }
        if (rn == cur) status = summaryText(); // סיכום
      } else { // שגיאה/ביטול
        final msg = st['status'] == 'error' ? '⚠️ ${st['error'] ?? 'שגיאה'}' : (isVis ? 'הצביעה בוטלה.' : 'בוטל.'); // ההודעה
        if (!isVis) { rn.status = st['status'] == 'error' ? 'error' : 'cancelled'; rn.note = msg; } // בשורת החישוב
        if (isCur) status = msg; // בשורת המצב
      }
      notifyListeners(); // ציור
    } catch (_) { /* כשל גישור בבדיקה בודדת — ה-tick הבא */ }
  }

  String summaryText() { // טקסט הסיכום (כמו בדסקטופ)
    final r = result; if (r == null) return status; // אין
    final s = r['summary'] as Map, v = (r['verification'] as Map?) ?? {}; // קיצורים
    final lines = <String>['✅ ${s['pairs_feasible']} מתוך ${s['pairs']} זוגות אפשריים · ${s['trajectories_feasible']} מסלולים אפשריים (מתוך ${s['trajectories_checked']} שנבדקו).']; // ספירות
    final rej = (s['rejected'] as Map).entries.where((e) => (e.value as num) > 0).map((e) => '${rejectNames[e.key] ?? e.key}: ${e.value}').toList(); // פסילות
    if (rej.isNotEmpty) lines.add('נפסלו: ${rej.join(' · ')}'); // פירוט
    if (((s['terrain_unknown'] as num?) ?? 0) > 0) { // FR-D-324 (R-09, D-M7): מסלולים שבדיקת הרכס שלהם חלקית
      lines.add('❓ ${s['terrain_unknown']} מסלולים עם בדיקת רכס חלקית: חסרים נתוני גובה בדרך, ולכן לא ידוע אם הם עוברים מעל השטח.'); // FR-D-324: נוסח כמו בדסקטופ
    }
    if ((v['checked'] ?? 0) as num > 0) lines.add('דיוק (מדגם ${v['checked']}): החטאה מרבית ${v['miss_max_m']} מ\', RMS ${v['miss_rms_m']} מ\'; שגיאת הגבהה עד ${v['qe_err_max_mils']} מיל.'); // אימות
    if ((s['met'] ?? '').toString().isNotEmpty) lines.add('${s['met_stale'] == true ? '⚠️ ' : ''}מטאו: ${s['met']}'); // FR-D-299: מקור התחזית, ואזהרה אם היא שמורה (השליפה נכשלה)
    if (r['rows_sampled'] == true) lines.add('🗺️ במפה מדגם אחיד של ${(r['rows'] as List).length} מסלולים מתוך ${r['rows_total']}. הסינון, הציור והצביעה הם על המדגם; הסיכום, מפות החום וה-CSV — על כולם.'); // FR-D-310: מדגם
    final vv = vis; // הצביעה
    if (vv != null && isFull) { // FR-D-310: סיכום הבדיקה המלאה, כמו בדסקטופ
      final fs = vv['summary'] as Map, pb = ((fs['points_by_state'] as Map?) ?? const {}).cast<String, dynamic>(); // סיכום ומצבי הנקודות
      final ptot = pb.values.fold<num>(0, (a, b) => a + (b as num)), pt = ptot == 0 ? 1 : ptot; // סך הנקודות
      final trk = vv['track_mode'] == 'track'; // מצב מעקב?
      final tracked = fs['trajectories_tracked'] as num? ?? 0, detected = fs['trajectories_detected'] as num? ?? 0; // מסלולים
      lines.add('🎯 בדיקת מעקב מלאה מול ${fs['radars']} מכ"מים (${trk ? 'מצב מעקב' : 'מצב גילוי'}): $tracked${trk ? ' במעקב, ' : ' זוהו, '}'
          '${detected - (trk ? tracked : detected)} זוהו בלי מעקב, ${fs['trajectories_unseen']} לא זוהו כלל.'); // מסלולים
      String pc(String k) => '${(100 * ((pb[k] as num?) ?? 0) / pt).round()}%'; // אחוז נקודות
      final errs = [for (final x in (vv['radars'] as List?) ?? const []) if ((x as Map)['error'] != null) ' ⚠️ ${x['name']}: ${x['error']}'].join(); // שגיאות מכ"ם
      lines.add('נקודות: עיוור לדופלר ${pc('doppler_blind')} · חסום ${pc('blocked')} · '
          '${((pb['unknown'] as num?) ?? 0) > 0 ? 'לא ידוע (חסרים נתוני גובה) ${pc('unknown')} · ' : ''}' // FR-D-324 (R-09): אחוז "לא ידוע"
          'מחוץ לטווח ${pc('out_of_range')}.$errs'); // למה לא נצפה
    } else if (vv != null) { // קו ראייה
      final vs = vv['summary'] as Map; // סיכום
      lines.add('🎨 ${vs['radars']} מכ"מים: ${vs['trajectories_seen_any']} מסלולים נצפים בחלקם, ${vs['trajectories_seen_full']} במלואם, ${vs['trajectories_unseen']} לא נצפים כלל.'
          '${((vs['points_unknown'] as num?) ?? 0) > 0 ? ' ${vs['points_unknown']} נקודות "לא ידוע" (חסרים נתוני גובה).' : ''}'); // שורה. FR-D-324: + ספירת "לא ידוע"
    } else if (cur?.visSig != null && (sitesSrc?.call() ?? const []).isEmpty) { // בלי מכ"מים
      lines.add('אין מכ"מים מוצבים — הכול אדום.'); // החלטה 14
    }
    lines.add('זמן חישוב: ${fmtTime(s['elapsed_s'] as num?)}.'); // זמן
    return lines.join('\n'); // שורות
  }

  // ── צביעה (החלטות 14, 16) ──
  static String sitesSig(List<Map<String, dynamic>> sites) => jsonEncode([for (final s in sites) [s['name'], for (final k in ['lat', 'lon', 'h_antenna', 'range_km', 'start_bearing_deg', 'end_bearing_deg', 'ridge_margin_deg']) (s['params'] as Map?)?[k]]]); // חתימה
  bool isStale(List<Map<String, dynamic>> sites) => result != null && cur?.visSig != null && cur!.visSig != sitesSig(sites); // הצביעה ישנה

  Future<void> recolor([List<Map<String, dynamic>>? sitesIn]) async { // "עדכן צביעה" — כל המכ"מים המוצבים (של החישוב הנבחר)
    final rn = cur, id = rn?.resultJob; if (rn == null || id == null) return; // אין תוצאה
    final sites = sitesIn ?? sitesSrc?.call() ?? const <Map<String, dynamic>>[]; // המכ"מים
    rn.visSigPending = sitesSig(sites); // החתימה בזמן הבקשה
    if (sites.isEmpty) { rn.vis = null; rn.visSig = rn.visSigPending; status = summaryText(); notifyListeners(); return; } // בלי מכ"מים (החלטה 14)
    final full = colorMode == 'full'; // FR-D-310: סוג הבדיקה
    try {
      final d = await MpmBridge.call('radar_area_visibility', {'job_id': id, 'mode': colorMode, // התחלה
          if (full) 'radars': radarsSrc?.call() ?? const [] else 'sites': sites}); // FR-D-310: מלאה — גוף לכל מכ"ם; קו ראייה — ההצבות
      if (d['ok'] == false || d['job_id'] == null) { status = '⚠️ ${d['error'] ?? 'שגיאה'}'; notifyListeners(); return; } // שגיאה
      final vid = d['job_id'] as String; rn.visJob = vid; // המזהה — של החישוב הזה, גם אם בינתיים נבחר אחר
      rn.vpoll?.cancel(); rn.vpoll = Timer.periodic(const Duration(seconds: 1), (_) => _pollJob(rn, true)); // polling
    } catch (e) { status = '⚠️ $e'; notifyListeners(); } // כשל
  }

  /// FR-D-310: קוד מצב (area_track.CODES) → מפתח הצבע של בדיקת המעקב; 3 במצב מעקב = "גילוי בלי מעקב", כמו בדסקטופ.
  static String codeKey(int c, bool trackMode) {
    if (c == 3) return trackMode ? 'detected_untracked' : 'detected'; // מזוהה
    const keys = ['out_of_range', 'blocked', 'doppler_blind', 'detected', 'coasting', 'tracked', 'unknown']; // שאר המצבים (FR-D-324: 6 = לא ידוע)
    return c >= 0 && c < keys.length ? keys[c] : 'out_of_range'; // המפתח
  }

  /// FR-D-310: מסיכת הנראות של מסלול i בחישוב rn (null = לא נצבע). בבדיקה מלאה: "נצפה" = מזוהה (קוד 3+), עם ביטי המכ"מים שזיהו.
  static List<int>? maskOf(AfRun? rn, int i) {
    final v = rn?.vis; if (v == null) return null; // לא נצבע
    if (v['mode'] == 'full') { // בדיקה מלאה
      final st = (v['states'] as List)[i] as List, by = (((v['rows'] as List)[i] as Map)['by'] as num?)?.toInt() ?? 0; // מצבים וביטים
      return [for (final c in st) ((c as num) >= 3 && c <= 5) ? (by == 0 ? 1 : by) : 0]; // מסיכה. FR-D-324: קודים 3–5 בלבד (6 = לא ידוע, לא נצפה)
    }
    final m = (v['masks'] as List?)?[i] as List?; // קו ראייה
    return m == null ? null : [for (final x in m) (x as num).toInt()]; // המסיכה
  }
  List<int>? mask(int i) => maskOf(cur, i); // של החישוב הנבחר

  // ── סינון ──
  List<int> filtered() { // אינדקסי המסלולים אחרי הסינון (של החישוב הנבחר)
    final r = result; if (r == null) return const []; // אין
    final rows = r['rows'] as List; // השורות
    final out = <int>[]; // התוצאה
    for (var i = 0; i < rows.length; i++) { // כל מסלול
      final row = rows[i] as Map; // המסלול
      if (fBranch != 'all' && row['group'] != fBranch) continue; // ענף
      if (fLaunch >= 0 && row['la'] != fLaunch) continue; // אזור שיגור
      if (fTarget >= 0 && row['ta'] != fTarget) continue; // אזור מטרה
      if (fUnseen) { final m = mask(i); if (m != null && m.any((x) => x != 0)) continue; } // רק לא נצפים
      out.add(i); // עבר
    }
    return out; // הרשימה
  }

  List<int> thinned(List<int> idx) { // דילול שווה מעל maxDraw
    if (idx.length <= maxDraw) return idx; // מתחת לתקרה
    final step = idx.length / maxDraw; // צעד
    return [for (var k = 0; k < maxDraw; k++) idx[(k * step).floor()]]; // מדולל
  }

  // ── CSV ──
  Future<String?> csv() async { // טקסט CSV (או null)
    final id = resultJob; if (id == null) return null; // אין
    final d = await MpmBridge.call('radar_area_csv', {'job_id': id, if (cur?.visJob != null && cur?.vis != null) 'vis_job': cur!.visJob}); // הבקשה (FR-D-310: של החישוב הנבחר)
    return d['csv'] as String?; // הטקסט
  }

  // ── סטים שמורים במכשיר ──
  Future<void> loadSetNames() async { // שמות הסטים
    final prefs = await SharedPreferences.getInstance(); // האחסון
    final m = jsonDecode(prefs.getString(_setsKey) ?? '{}') as Map; // המפה
    setNames = m.keys.cast<String>().toList()..sort(); notifyListeners(); // ממוינים
  }
  Future<void> saveSet(String name) async { // שמירה
    final prefs = await SharedPreferences.getInstance(); // האחסון
    final m = (jsonDecode(prefs.getString(_setsKey) ?? '{}') as Map).cast<String, dynamic>(); // המפה
    m[name] = [for (final a in areas) a.toJson()]; // הסט
    await prefs.setString(_setsKey, jsonEncode(m)); await loadSetNames(); // שמירה ורענון
  }
  Future<void> loadSet(String name) async { // טעינה
    final prefs = await SharedPreferences.getInstance(); // האחסון
    final list = (jsonDecode(prefs.getString(_setsKey) ?? '{}') as Map)[name] as List?; // הסט
    if (list == null) return; // לא קיים
    areas..clear()..addAll([ // אזורים תקינים בלבד
      for (final a in list.cast<Map>())
        if (a['polygon'] is List && (a['polygon'] as List).length >= 3)
          AfArea(a['kind'] == 'target' ? 'target' : 'launch', [for (final p in (a['polygon'] as List).cast<List>()) LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble())], (a['name'] ?? '').toString()),
    ]);
    scheduleEstimate(); notifyListeners(); // הערכה וציור
  }
  Future<void> deleteSet(String name) async { // מחיקה
    final prefs = await SharedPreferences.getInstance(); // האחסון
    final m = (jsonDecode(prefs.getString(_setsKey) ?? '{}') as Map).cast<String, dynamic>()..remove(name); // בלי הסט
    await prefs.setString(_setsKey, jsonEncode(m)); await loadSetNames(); // שמירה ורענון
  }

  @override
  void dispose() { for (final r in runs) { r.poll?.cancel(); r.vpoll?.cancel(); } _estT?.cancel(); super.dispose(); } // ניקוי טיימרים (FR-D-310: של כל החישובים)
}

/// FR-D-310: חישוב "מאזור לאזור" אחד ברשימה — job, תוצאה, צביעה ו-polling משלו.
class AfRun {
  AfRun(this.n, this.label); // יצירה
  final int n; // מספר רץ
  final String label; // שם
  String status = 'running'; // 'running' / 'done' / 'error' / 'cancelled'
  String note = 'מתחיל…'; // התקדמות
  num? eta; // זמן שנותר לכל החישוב (שניות)
  String? jobId, resultJob, visJob; // מזהים
  Timer? poll, vpoll; // polling: חישוב, צביעה
  Map<String, dynamic>? result; // התוצאה (כפי שנשלחה לממשק — אולי מדגם)
  Map<String, dynamic>? vis; // הצביעה: masks (קו ראייה) או states+rows (בדיקה מלאה)
  String? visSig; // חתימת המכ"מים ברגע הצביעה
  String visSigPending = ''; // חתימה בזמן הבקשה
  bool show = true; // מוצג במפה
  bool get running => status == 'running'; // עדיין רץ
}
