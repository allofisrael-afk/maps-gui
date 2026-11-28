// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/map_state.dart';
import '../state/radar_track_controller.dart';
import 'radar_track_layers.dart';

/// פאנל כלי בדיקת מעקב המכ"ם באנדרואיד (שלב ג', MAPS-GUI_SRS.md FR-D-283) — מקביל לטאב "🎯 מעקב מכ"ם" בדסקטופ:
/// מקור מסלול, סריקה ומעקב, RCS וגשם, פרופילים, הפעלה, סיכום, ציר זמן, גרף צד, פרופיל שטח, CSV והצעת מיקום.
/// פאנל נפרד ונגלל (ולא טאב בפאנל הבליסטי, שגובה טאב בו 230 פיקסלים). פרמטרי המכ"ם — מכלי הדופלר הקיים.
class RadarTrackPanel extends StatefulWidget {
  const RadarTrackPanel({super.key, required this.cs});
  final ColorScheme cs; // ערכת הצבעים

  @override
  State<RadarTrackPanel> createState() => _RadarTrackPanelState();
}

class _RadarTrackPanelState extends State<RadarTrackPanel> {
  bool _open = false; // מצומצם / פתוח — כמו שאר הכלים
  final _profName = TextEditingController(); // שם פרופיל לשמירה
  String? _profSel; // פרופיל שנבחר
  List<String> _profNames = []; // הפרופילים השמורים
  String _profStatus = ''; // הודעת פרופילים
  final _summaryKey = GlobalKey(); // T23 (F-055): עוגן לסיכום — לגלילה אליו בסיום
  Object? _shownResult; // T23: התוצאה האחרונה שכבר גללנו אליה (גלילה פעם אחת לכל תוצאה)

  @override
  void dispose() {
    _profName.dispose(); // ניקוי
    super.dispose();
  }

  Future<void> _refreshProfiles(RadarTrackController c) async {
    final names = await c.profileNames(); // מהאחסון
    if (!mounted) return; // נסגר
    setState(() { _profNames = names; if (!names.contains(_profSel)) _profSel = names.isEmpty ? null : names.first; }); // עדכון
  }

  // ── רכיבי טופס קטנים ──
  Widget _num(String label, double value, void Function(double) onChanged, {String? tip, bool enabled = true}) =>
      _NumField(label: label, value: value, onChanged: onChanged, cs: widget.cs, tip: tip, enabled: enabled); // שדה מספרי (enabled=false: שדה סוג נעול, FR-D-288)

  Widget _drop<T>(String label, T value, List<(T, String)> items, void Function(T) onChanged, {bool enabled = true}) { // enabled=false: נעול (FR-D-288)
    final cs = widget.cs; // צבעים
    return Row(children: [
      Expanded(child: Text(label, style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant))), // תווית
      DropdownButton<T>(
        value: value, isDense: true, // הערך
        items: [for (final it in items) DropdownMenuItem<T>(value: it.$1, child: Text(it.$2, style: const TextStyle(fontSize: 10)))], // אפשרויות
        onChanged: enabled ? (v) { if (v != null) onChanged(v); } : null, // שינוי (null = מושבת)
      ),
    ]);
  }

  Widget _section(String title, List<Widget> children) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent), // בלי קווי הפרדה
        child: ExpansionTile(
          title: Text(title, style: const TextStyle(fontSize: 10.5)), // כותרת
          tilePadding: EdgeInsets.zero, childrenPadding: const EdgeInsets.only(bottom: 4), dense: true, // צפוף
          children: children,
        ),
      );

  Widget _small(String text) => Text(text, style: TextStyle(fontSize: 9, color: widget.cs.onSurfaceVariant)); // טקסט משני

  Widget _btn(String text, VoidCallback? onTap, {bool primary = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1.5),
        child: primary
            ? FilledButton.tonal(onPressed: onTap, child: Text(text, style: const TextStyle(fontSize: 10.5))) // ראשי
            : OutlinedButton(onPressed: onTap, child: Text(text, style: const TextStyle(fontSize: 10))), // משני
      );

  // ── מקור המסלול ──
  List<Widget> _sourceFields(RadarTrackController c) {
    final f = <Widget>[]; // השדות
    final u = c.update; // עדכון
    if (const ['custom', 'loiter', 'csv'].contains(c.source)) {
      f.add(_drop('גובה המסלול', c.altRef, const [('msl', 'מעל פני הים'), ('agl', 'מעל הקרקע')], (v) => u(() => c.altRef = v))); // ייחוס
    }
    switch (c.source) {
      case 'ballistic':
        f.add(_small(c.ballisticPath == null ? 'חשב מסלול בפאנל הבליסטי (מסלול בודד / פתרון ירי)' : 'מסלול אחרון: ${c.ballisticPath!.length} נקודות ✔'));
        break;
      case 'rocket':
        f.add(_small('המשגר = התותח בפאנל הבליסטי. דחף קבוע ואחריו מעוף בליסטי — מודל רעיוני.'));
        f.addAll([
          _num('זווית שיגור [°]', c.rkElev, (v) => u(() => c.rkElev = v)), _num('אזימוט [°]', c.rkAz, (v) => u(() => c.rkAz = v)),
          _num('מסה בשיגור [ק"ג]', c.rkMass, (v) => u(() => c.rkMass = v)), _num('מסת דלק [ק"ג]', c.rkProp, (v) => u(() => c.rkProp = v)),
          _num('זמן בעירה [שנ\']', c.rkBurn, (v) => u(() => c.rkBurn = v)), _num('דחף [N]', c.rkThrust, (v) => u(() => c.rkThrust = v)),
          _num('קוטר [מ\']', c.rkDiam, (v) => u(() => c.rkDiam = v)), _num('מקדם גרר Cd', c.rkCd, (v) => u(() => c.rkCd = v)),
        ]);
        break;
      case 'fr24':
        f.add(Row(children: [
          Checkbox(value: c.frRcsAuto, onChanged: (v) => u(() => c.frRcsAuto = v ?? true)), // RCS אוטומטי
          Expanded(child: _small('RCS לפי סוג המטוס (במקום השדה בכלי הדופלר)')),
        ]));
        break;
      case 'custom':
        f.addAll([_num('מהירות [קשר]', c.customSpeedKt, (v) => u(() => c.customSpeedKt = v)),
                  _num('גובה לנקודות בלי גובה [מ\']', c.customDefaultAlt, (v) => u(() => c.customDefaultAlt = v))]);
        break;
      case 'loiter':
        f.add(Row(children: [
          _btn(c.pick == RtPick.loiter ? 'לחץ על המפה…' : '📍 בחר מרכז', () => u(() => c.pick = RtPick.loiter)), // בחירה
          Expanded(child: _small(c.loiterCenter == null ? 'לא נבחר' : '${c.loiterCenter!.latitude.toStringAsFixed(4)}, ${c.loiterCenter!.longitude.toStringAsFixed(4)}')),
        ]));
        f.addAll([
          _num('רדיוס [מ\']', c.loiterRadius, (v) => u(() => c.loiterRadius = v)), _num('גובה [מ\']', c.loiterAlt, (v) => u(() => c.loiterAlt = v)),
          _num('מהירות [קשר]', c.loiterSpeedKt, (v) => u(() => c.loiterSpeedKt = v)),
          _num('מספר סיבובים', c.loiterLaps.toDouble(), (v) => u(() => c.loiterLaps = v.round().clamp(1, 50))),
          _drop('כיוון', c.loiterCw, const [(true, 'עם כיוון השעון'), (false, 'נגד כיוון השעון')], (v) => u(() => c.loiterCw = v)),
        ]);
        break;
      case 'csv':
        f.add(Row(children: [_btn('📂 טען CSV', c.loadCsv), Expanded(child: _small(c.csvLabel.isEmpty ? 't, lat, lon, alt [מ\']' : c.csvLabel))]));
        break;
    }
    return f; // השדות
  }
  /// FR-D-309: שורת בדיקה — ☑ הצגה, שם עד 2 שורות (לחיצה בוחרת), מצב, ⏹ ביטול או 🗑 הסרה.
  Widget _runRow(RadarTrackController c, TrackRun rn) {
    final cs = widget.cs, selected = rn == c.sel; // צבעים; הנבחרת?
    final st = rn.running ? '⏳' : (rn.status == 'done' ? '✅' : (rn.status == 'error' ? '⚠️' : 'בוטל')); // מצב קצר
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(color: selected ? cs.primaryContainer.withAlpha(90) : null, border: Border.all(color: cs.outlineVariant), borderRadius: BorderRadius.circular(3)), // הדגשת הנבחרת
      child: Row(children: [
        SizedBox(width: 30, height: 30, child: Checkbox(value: rn.show, visualDensity: VisualDensity.compact, onChanged: (v) => c.update(() => rn.show = v ?? true))), // הצג במפה
        Expanded(child: InkWell(onTap: rn.result != null ? () => c.selectRun(rn) : null, // בחירה
            child: Text(rn.running && rn.note.isNotEmpty ? '${rn.label}\n${rn.note}' : rn.label, maxLines: 2, overflow: TextOverflow.ellipsis, // שם (ובזמן ריצה — ההתקדמות)
                style: TextStyle(fontSize: 9, fontWeight: selected ? FontWeight.bold : FontWeight.normal)))),
        Tooltip(message: rn.error ?? '', child: Text(st, style: const TextStyle(fontSize: 9))), // מצב (שגיאה במעבר)
        IconButton(visualDensity: VisualDensity.compact, iconSize: 16, tooltip: rn.running ? 'ביטול' : 'הסרה',
            icon: Icon(rn.running ? Icons.stop : Icons.delete_outline), onPressed: () => rn.running ? c.cancelRun(rn) : c.removeRun(rn)), // ביטול/הסרה
      ]),
    );
  }


  @override
  Widget build(BuildContext context) {
    final cs = widget.cs; // צבעים
    final c = context.watch<RadarTrackController>(); // הבקר
    final map = context.watch<MapState>(); // מיקום המכ"ם
    if (!_open) { // מצומצם — אייקון בלבד, כמו שאר הכלים
      return Material(
        color: cs.surface.withAlpha(230), shape: const CircleBorder(), elevation: 3,
        child: Semantics(
          label: 'פתח כלי בדיקת מעקב מכ"ם', // נגישות
          child: InkWell(customBorder: const CircleBorder(), onTap: () { setState(() => _open = true); _refreshProfiles(c); },
              child: Padding(padding: const EdgeInsets.all(12), child: Icon(Icons.track_changes, size: 20, color: cs.onSurface))), // ≥44x44
        ),
      );
    }
    final u = c.update; // עדכון
    final r = c.result; // התוצאה
    if (r != null && !identical(r, _shownResult)) { // T23 (F-055): תוצאה חדשה — גוללים אליה פעם אחת, כדי שהסיכום לא יישאר מתחת לתחתית המסך
      _shownResult = r; // T23: לא לגלול שוב באותה תוצאה
      WidgetsBinding.instance.addPostFrameCallback((_) { // T23: אחרי שהסיכום צויר
        final ctx = _summaryKey.currentContext; // T23: מיקום הסיכום
        if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd); // T23: גלילה רכה בעמודת הכלים
      });
    }
    final pl = c.placement; // מפת החום
    final isTrack = c.trackMode == 'track'; // מצב מעקב
    final lk = c.lockedFor('radar'); // FR-D-288: שדות הסוג נעולים (מכ"ם פעיל מהספרייה)
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: cs.surface.withAlpha(240), borderRadius: BorderRadius.circular(10), elevation: 4,
        child: Container(
          width: 285, padding: const EdgeInsets.all(8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [ // כותרת
              Row(children: [Icon(Icons.track_changes, size: 15, color: cs.primary), const SizedBox(width: 4),
                  Text('בדיקת מעקב מכ"ם', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: cs.onSurface))]),
              Semantics(label: 'סגור כלי בדיקת מעקב מכ"ם', child: InkWell(onTap: () => setState(() => _open = false),
                  child: Padding(padding: const EdgeInsets.all(15), child: Icon(Icons.close, size: 15, color: cs.onSurfaceVariant)))), // ≥44x44
            ]),
            _small('הפרמטרים של המכ"ם — מכלי תצפית המכ"ם או מהפרופיל הפעיל. פרופילי הספרייה מבוססים על נתונים פומביים בלבד — רעיוניים/חינוכיים, לא מפרט אמיתי.'), // FR-D-286
            ActiveProfileBar(cs: cs), // FR-D-286: בורר "פרופיל פעיל" — אותו בורר כמו בפאנל תצפית המכ"ם, מסונכרן דרך הבקר
            Row(children: [ // הצבת מכ"ם בלי לפתוח את כלי הדופלר
              _btn(c.pick == RtPick.radar ? 'לחץ על המפה…' : '📍 הצב/הזז מכ"ם', () => u(() => c.pick = RtPick.radar)),
              Expanded(child: _small(map.radarObs == null ? 'לא הוצב' : '${map.radarObs!.latitude.toStringAsFixed(4)}, ${map.radarObs!.longitude.toStringAsFixed(4)}')),
            ]),
            _drop('מקור המסלול', c.source, const [('ballistic', 'מסלול בליסטי אחרון'), ('rocket', 'רקטה (מודל דחיפה)'), ('fr24', 'טיסה שנטענה'),
                ('custom', 'מסלול מצויר'), ('loiter', 'שיוט במעגל'), ('csv', 'קובץ CSV')], (v) => u(() => c.source = v)),
            ..._sourceFields(c),
            _section('⚙ סריקה ומעקב${lk ? ' 🔒' : ''}', [ // FR-D-288: 🔒 = שדות הסוג נעולים (מכ"ם מהספרייה)
              _drop('מצב בדיקה', c.trackMode, const [('track', 'מעקב (סריקה + M מתוך N)'), ('detection', 'גילוי לכל נקודה')], (v) => u(() => c.trackMode = v)),
              if (isTrack) _drop('סוג סריקה', c.scanMode, const [('rotating', 'אנטנה מסתובבת'), ('phased', 'מערך-מופע'), ('tracker', 'מכ"ם מעקב ייעודי')], (v) => u(() => c.scanMode = v), enabled: !lk),
              if (isTrack && c.scanMode == 'rotating') ...[_num('זמן סיבוב [שנ\']', c.rotPeriod, (v) => u(() => c.rotPeriod = v), enabled: !lk),
                  _num('כיוון אלומה בהתחלה [°]', c.phase, (v) => u(() => c.phase = v))],
              if (isTrack && c.scanMode == 'phased') _num('זמן ביקור [שנ\']', c.revisit, (v) => u(() => c.revisit = v), enabled: !lk),
              if (isTrack && c.scanMode == 'tracker') ...[_num('קצב עדכון [Hz]', c.trackRate, (v) => u(() => c.trackRate = v), enabled: !lk),
                  _num('קצב סיבוב מרבי [°/שנ\']', c.maxAngRate, (v) => u(() => c.maxAngRate = v), enabled: !lk),
                  _num('השהיית הכוונה [שנ\']', c.cueDelay, (v) => u(() => c.cueDelay = v), enabled: !lk)],
              if (isTrack) ...[_num('M — גילויים לפתיחה', c.trackM.toDouble(), (v) => u(() => c.trackM = v.round().clamp(1, 10)), enabled: !lk),
                  _num('N — מתוך הזדמנויות', c.trackN.toDouble(), (v) => u(() => c.trackN = v.round().clamp(1, 10)), enabled: !lk),
                  _num('זמן דעיכה [שנ\']', c.coast, (v) => u(() => c.coast = v), enabled: !lk)],
            ]),
            _section('⚙ RCS וגשם', [
              _drop('RCS', c.rcsMode, const [('fixed', 'קבוע (מכלי הדופלר)'), ('aspect', 'לפי זווית הסתכלות')], (v) => u(() => c.rcsMode = v)),
              if (c.rcsMode == 'aspect') ...[
                _drop<String>('מילוי מהיר (משוער)', '', const [('', '—'), ('0.005,0.02,0.01', 'פגז'), ('0.02,0.3,0.05', 'רקטה'),
                    ('0.01,0.03,0.01', 'רחפן קטן'), ('0.5,3,1', 'מטוס קל')], (v) {
                  if (v.isEmpty) return; // "—"
                  final x = v.split(',').map(double.parse).toList(); // חרטום, צד, זנב
                  u(() { c.rcsNose = x[0]; c.rcsSide = x[1]; c.rcsTail = x[2]; }); // מילוי
                }),
                _num('חרטום [מ"ר]', c.rcsNose, (v) => u(() => c.rcsNose = v)), _num('צד [מ"ר]', c.rcsSide, (v) => u(() => c.rcsSide = v)),
                _num('זנב [מ"ר]', c.rcsTail, (v) => u(() => c.rcsTail = v)),
              ],
              _num('עוצמת גשם [מ"מ/שעה]', c.rainRate, (v) => u(() => c.rainRate = v), tip: '0 = יבש'),
              _num('תקרת הגשם [מ\']', c.rainTop, (v) => u(() => c.rainTop = v)),
              _drop('קיטוב', c.pol, const [('h', 'אופקי'), ('v', 'אנכי'), ('c', 'מעגלי')], (v) => u(() => c.pol = v)),
              const Directionality(textDirection: TextDirection.ltr, // ציון מקור — חובה לפי החלטת הבעלים D8
                  child: Text('Rain attenuation model: Recommendation ITU-R P.838-3 (ITU)', style: TextStyle(fontSize: 8, color: Colors.grey))),
            ]),
            _section('💾 פרופילי מכ"ם', [
              Row(children: [
                Expanded(child: SizedBox(height: 30, child: TextField(controller: _profName, style: const TextStyle(fontSize: 11),
                    decoration: const InputDecoration(hintText: 'שם פרופיל', isDense: true, border: OutlineInputBorder())))), // שם
                IconButton(tooltip: 'שמור', icon: const Icon(Icons.save, size: 18), onPressed: () async { // שמירה
                  if (_profName.text.trim().isEmpty) return; // בלי שם
                  await c.saveProfile(_profName.text.trim()); _profName.clear(); await _refreshProfiles(c); }),
              ]),
              Row(children: [
                Expanded(child: DropdownButton<String>(value: _profSel, isExpanded: true, isDense: true, hint: _small('(אין פרופילים)'),
                    items: [for (final n in _profNames) DropdownMenuItem(value: n, child: Text(n, style: const TextStyle(fontSize: 10)))],
                    onChanged: (v) => setState(() => _profSel = v))), // בחירה
                IconButton(tooltip: 'טען', icon: const Icon(Icons.folder_open, size: 18), onPressed: _profSel == null ? null : () async {
                  final n = await c.loadProfile(_profSel!); setState(() => _profStatus = 'נטענו $n שדות ✔'); }), // טעינה
                IconButton(tooltip: 'מחק', icon: const Icon(Icons.delete_outline, size: 18), onPressed: _profSel == null ? null : () async {
                  await c.deleteProfile(_profSel!); await _refreshProfiles(c); }), // מחיקה
              ]),
              Row(children: [
                Expanded(child: _btn('⬇ ייצוא JSON', () async { final m = await c.exportProfileJson(); setState(() => _profStatus = m); })),
                Expanded(child: _btn('⬆ ייבוא JSON', () async { final m = await c.importProfileJson(); setState(() => _profStatus = m); })),
              ]),
              if (_profStatus.isNotEmpty) _small(_profStatus),
            ]),
            const SizedBox(height: 4),
            Row(children: [ // הפעלה
              Expanded(child: _btn('🎯 בדוק מעקב מכ"ם', () => c.run(), primary: true)), // FR-D-309: גם בזמן שבדיקה רצה — מוסיפה בדיקה
              _btn('בטל', c.running ? () => c.cancel() : null), _btn('נקה', c.runs.isEmpty && c.rocketPath == null ? null : c.clear), // בטל = כל מה שרץ; נקה = הכול
            ]),
            if (c.running) const LinearProgressIndicator(minHeight: 2), // התקדמות
            if (c.runs.isNotEmpty) ...[ // FR-D-309: רשימת הבדיקות — החדשה למעלה
              _small('בדיקות (${c.runs.length}) — לחיצה על שם בוחרת:'),
              for (final rn in c.runs.reversed) _runRow(c, rn),
            ],
            if (c.status.isNotEmpty) Padding(key: _summaryKey, padding: const EdgeInsets.only(top: 4), // T23: עוגן הגלילה
                child: SelectableText(c.status, style: TextStyle(fontSize: 9.5, color: cs.onSurface))), // הסיכום
            if (r != null && r['track'] != null) SizedBox(width: 269, height: 42, child: CustomPaint(painter: RtTimelinePainter(r['track'] as Map))), // ציר זמן
            if (r != null) ...[
              Row(children: [
                Checkbox(value: c.showFan, onChanged: (v) => u(() => c.showFan = v ?? true)), _small('קווי LOS מהמכ"ם'), const Spacer(), // מניפה
                _btn('⬇ CSV', () async { final m = await c.exportCsv(); if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('CSV: $m'))); }),
              ]),
              Container(decoration: BoxDecoration(border: Border.all(color: Colors.black12)),
                  child: SizedBox(width: 269, height: 120, child: CustomPaint(painter: RtSidePainter(r)))), // גרף צד
              _small('לחיצה על קטע במסלול או על קו LOS — פרטים ופרופיל שטח.'),
            ],
            _section('🗺 הצעת מיקום (מפת חום)', [
              _small('מיקומים סביב המכ"ם, על המסלול של הבדיקה האחרונה. רשת גבהים גסה — סינון ראשוני; מאמתים בבדיקה הרגילה.'),
              _num('רדיוס חיפוש [ק"מ]', c.plRadiusKm, (v) => u(() => c.plRadiusKm = v)),
              _num('מרווח בין מיקומים [מ\']', c.plStepM, (v) => u(() => c.plStepM = v)),
              _drop('מה נחשב טוב', c.plMetric, const [('warning', 'זמן התרעה מרבי'), ('coverage', 'אחוז כיסוי מרבי')], (v) => u(() => c.plMetric = v)),
              Row(children: [
                Expanded(child: _btn('🗺 חשב מפת חום', c.plRunning ? null : c.runPlacement, primary: true)),
                _btn('בטל', c.plRunning ? () => c.cancelPlacement() : null), _btn('נקה', pl == null ? null : c.clearPlacement),
              ]),
              if (c.plRunning) const LinearProgressIndicator(minHeight: 2),
              if (c.plStatus.isNotEmpty) _small(c.plStatus),
              if (pl != null) Builder(builder: (_) { // מקרא
                final sc = (pl['candidates'] as List).cast<Map>().where((m) => m['score'] != null).map((m) => (m['score'] as num).toDouble()).toList();
                if (sc.isEmpty) return const SizedBox.shrink(); // אין
                final unit = pl['metric'] == 'coverage' ? '%' : ' שנ\''; // יחידה
                final name = pl['metric'] == 'coverage' ? (pl['track_mode'] == 'track' ? 'במעקב' : 'כיסוי') : 'זמן התרעה'; // שם
                return SizedBox(width: 269, height: 30, child: CustomPaint(painter: RtLegendPainter(sc.reduce((a, b) => a < b ? a : b), sc.reduce((a, b) => a > b ? a : b), name, unit)));
              }),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// שדה מספרי שמתעדכן מבחוץ (טעינת פרופיל) כשהוא לא בפוקוס, ומדווח כל שינוי תקין.
class _NumField extends StatefulWidget {
  const _NumField({required this.label, required this.value, required this.onChanged, required this.cs, this.tip, this.enabled = true});
  final bool enabled; // FR-D-288: false = שדה סוג נעול
  final String label; // תווית
  final double value; // הערך הנוכחי
  final void Function(double) onChanged; // דיווח
  final ColorScheme cs; // צבעים
  final String? tip; // הסבר

  @override
  State<_NumField> createState() => _NumFieldState();
}

class _NumFieldState extends State<_NumField> {
  late final TextEditingController _ctrl = TextEditingController(text: _fmt(widget.value)); // התוכן
  final _focus = FocusNode(); // פוקוס

  static String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v'; // בלי ".0" מיותר

  @override
  void didUpdateWidget(covariant _NumField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && double.tryParse(_ctrl.text) != widget.value) _ctrl.text = _fmt(widget.value); // עדכון מבחוץ
  }

  @override
  void dispose() { _ctrl.dispose(); _focus.dispose(); super.dispose(); } // ניקוי

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.5),
        child: Row(children: [
          Expanded(child: Tooltip(message: widget.tip ?? '', child: Text(widget.label, style: TextStyle(fontSize: 10, color: widget.cs.onSurfaceVariant)))), // תווית
          SizedBox(width: 70, height: 28, child: TextField(
            controller: _ctrl, focusNode: _focus, enabled: widget.enabled, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11), // enabled — נעילה
            keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true), // מקלדת מספרים
            decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 4), border: OutlineInputBorder()),
            onChanged: (t) { final v = double.tryParse(t); if (v != null) widget.onChanged(v); }, // רק ערך תקין
          )),
        ]),
      );
}

/// פס "מכ"ם פעיל" בכלי (FR-D-288) — מסונכרן עם הבורר הגלובלי דרך הבקר. detach = 'los'/'radial' מוסיף "צופה נפרד";
/// notes מציג "מה פורסם ומה הונח" של סוג מהספרייה. החלפת מכ"ם כאן = החלפה בכל הכלים.
class ActiveProfileBar extends StatefulWidget {
  const ActiveProfileBar({super.key, required this.cs, this.detach, this.notes = true});
  final ColorScheme cs; // ערכת הצבעים
  final String? detach; // הכלי שאפשר לנתק ('los' / 'radial'), או null
  final bool notes; // להציג את אזור המקורות

  @override
  State<ActiveProfileBar> createState() => _ActiveProfileBarState();
}

class _ActiveProfileBarState extends State<ActiveProfileBar> {
  bool _showNotes = false; // אזור "מה פורסם ומה הונח" פתוח
  static const _green = Color(0xFF2ECC40); // צבע כלי המכ"ם — כמו בדסקטופ

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) { // אחרי הציור הראשון — לא בתוך build
      if (mounted) context.read<RadarTrackController>().loadLibrary(); // הספרייה, הסוגים שלי והמכ"מים המוצבים (פעם אחת)
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = widget.cs; // צבעים
    final c = context.watch<RadarTrackController>(); // הבקר
    const st = TextStyle(fontSize: 10); // גופן הרשימה
    final det = widget.detach != null && (c.detached[widget.detach] ?? false); // הכלי מנותק?
    final items = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: '', child: Text('— ללא מכ"ם (ידני) —', style: st)), // ידני
      for (final s in c.sites)
        DropdownMenuItem(value: '${s['name']}', child: Text('📡 ${s['name']} — ${c.siteTypeName(s)}', style: st, maxLines: 2, overflow: TextOverflow.ellipsis)), // כל מכ"ם (FR-D-312: עד 2 שורות — השם המלא נראה)
      if (c.library.isNotEmpty || c.myProfileNames.isNotEmpty) // כותרת: כל הסוגים — בחירה יוצרת מכ"ם מוצב בלחיצה אחת
        DropdownMenuItem(value: '#new', enabled: false, child: Text('➕ מכ"ם חדש מסוג:', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: cs.onSurfaceVariant))),
      for (final p in c.library)
        DropdownMenuItem(value: 'new:lib:${p['file']}', child: Text('➕ 📚 ${p['name']}', style: st, maxLines: 2, overflow: TextOverflow.ellipsis)), // סוג מהספרייה (FR-D-312: עד 2 שורות)
      for (final n in c.myProfileNames)
        DropdownMenuItem(value: 'new:my:$n', child: Text('➕ 👤 $n', style: st, maxLines: 2, overflow: TextOverflow.ellipsis)), // סוג שלי (FR-D-312: עד 2 שורות)
      if (c.library.isEmpty) DropdownMenuItem(value: '#loading', enabled: false, child: Text('(ספריית הסוגים נטענת…)', style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant))),
    ];
    final value = items.any((it) => it.value == c.activeSite) ? c.activeSite : ''; // ערך שלא ברשימה — "ידני" (מונע קריסת DropdownButton)
    final t = c.activeType, s = c.site; // הסוג והמכ"ם הפעיל
    final String statusText; // שורת המצב — עם סימן, לא רק צבע
    final Color statusColor; // צבעה
    if (det) {
      statusText = 'צופה נפרד: הכלי הזה עובד עם השדות והמיקום שלו.'; statusColor = cs.onSurfaceVariant;
    } else if (s == null) {
      statusText = 'ידני: כל כלי עובד עם השדות שלו, כמו קודם.'; statusColor = cs.onSurfaceVariant;
    } else {
      final p = s['params'] as Map; // ההצבה
      final where = p['lat'] != null ? '${(p['lat'] as num).toStringAsFixed(4)}, ${(p['lon'] as num).toStringAsFixed(4)}' : 'לא הוצב — "📍 מקם"'; // מיקום
      final kind = t == null ? ' (סוג חסר!)' : (t['lib'] == true ? ' (ספרייה, נעול)' : ' (שלי)'); // סוג
      statusText = '${t != null && t['lib'] == true ? '🔒' : '✎'} סוג: ${c.siteTypeName(s)}$kind · $where';
      statusColor = t == null ? const Color(0xFFB91C1C) : const Color(0xFF15803D); // אדום-כהה / ירוק-כהה
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(border: Border.all(color: _green), borderRadius: BorderRadius.circular(5), color: _green.withAlpha(22)), // מסגרת בולטת
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('📡 מכ"ם פעיל (הצופה)', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: cs.onSurface)), // תווית — FR-D-312: בשורה משלה
        Row(children: [ // FR-D-312: הבורר בשורה נפרדת, ברוחב מלא — שם המכ"ם הנבחר נראה
          Expanded(child: Semantics(label: 'מכ"ם פעיל לכל הכלים', child: DropdownButton<String>( // הבורר
            value: value, isExpanded: true, isDense: true, items: items, menuMaxHeight: 420, // FR-D-312: רשימה גלילה בגובה סביר
            onChanged: (v) async { // בחירה = בכל הכלים
              if (v == null || v.startsWith('#')) return; // כותרות
              if (v.startsWith('new:')) { // סוג — יצירת מכ"ם מוצב ממנו
                final m = await c.quickCreate(v.substring(4));
                if (context.mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(m, textDirection: TextDirection.rtl))); // משוב
                return;
              }
              c.activateSite(v); // מכ"ם מוצב / ידני
            },
          ))),
        ]),
        Text(statusText, style: TextStyle(fontSize: 9, color: statusColor)), // מצב
        if (widget.detach != null)
          InkWell( // "צופה נפרד" — שטח מגע מורחב
            onTap: () => c.setDetached(widget.detach!, !det),
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(det ? Icons.check_box : Icons.check_box_outline_blank, size: 16, color: cs.primary), const SizedBox(width: 4),
              Text('צופה נפרד (לא לפי המכ"ם הפעיל)', style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant)),
            ])),
          ),
        if (widget.notes && !det && c.activeNotes != null) ...[
          InkWell( // פתיחה/סגירה של המקורות
            onTap: () => setState(() => _showNotes = !_showNotes),
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('${_showNotes ? '▾' : '◂'} מה פורסם ומה הונח', style: TextStyle(fontSize: 9, color: cs.primary))),
          ),
          if (_showNotes)
            ConstrainedBox(constraints: const BoxConstraints(maxHeight: 170), child: SingleChildScrollView( // גלילה פנימית
              child: Directionality(textDirection: TextDirection.ltr, // המקורות באנגלית — משמאל לימין
                  child: SelectableText(c.notesText(), style: TextStyle(fontSize: 8.5, color: cs.onSurfaceVariant))), // ניתן להעתקה
            )),
        ],
      ]),
    );
  }
}

/// הבורר הגלובלי (FR-D-288) — תמיד גלוי בראש המפה: המכ"ם הפעיל, וניהול הרשימה (חדש / עריכה / מיקום / שכפול / מחיקה /
/// ייצוא / ייבוא). אותה רשימה ואותו פורמט JSON כמו בדסקטופ.
class GlobalRadarBar extends StatefulWidget {
  const GlobalRadarBar({super.key, required this.cs, this.onZoom});
  final ColorScheme cs; // ערכת הצבעים
  final void Function(double lat, double lon)? onZoom; // FR-D-308: מרכוז המפה על מכ"ם מרשימת הניהול (מסך המפה מספק)

  @override
  State<GlobalRadarBar> createState() => _GlobalRadarBarState();
}

class _GlobalRadarBarState extends State<GlobalRadarBar> {
  bool _open = false; // כפתורי הניהול גלויים
  String _msg = ''; // הודעה אחרונה
  bool _min = false; // FR-D-312: הפס מכווץ לכפתור קטן — מפנה את המפה
  String? _lastActive; // FR-D-312: המכ"ם הפעיל בציור הקודם — לזיהוי בחירה חדשה

  Future<void> _editDialog(RadarTrackController c, {String? oldName}) async {
    // חלון: שם וסוג — מכ"ם חדש, או עריכת המכ"ם הפעיל
    await c.loadLibrary(); // הספרייה זמינה
    if (!mounted) return;
    final nameCtrl = TextEditingController(text: oldName ?? 'מכ"ם ${c.sites.length + 1}'); // שם
    final types = <(String, String)>[for (final p in c.library) ('lib:${p['file']}', '📚 ${p['name']}'), for (final n in c.myProfileNames) ('my:$n', '👤 $n')]; // סוגים
    String type = oldName != null ? '${(c.site!['params'] as Map)['type_key']}' : ''; // T22 (F-054): מכ"ם חדש — בלי סוג מראש, חובה לבחור
    if (oldName != null && !types.any((x) => x.$1 == type) && types.isNotEmpty) type = types.first.$1; // עריכה: סוג שכבר לא ברשימה
    final res = await showDialog<String>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setD) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text(oldName == null ? 'מכ"ם מוצב חדש' : 'עריכת מכ"ם', style: const TextStyle(fontSize: 14)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtrl, maxLength: 100, decoration: const InputDecoration(labelText: 'שם')), // שם
          DropdownButton<String>(value: types.any((x) => x.$1 == type) ? type : null, isExpanded: true, hint: Text(types.isEmpty ? 'אין סוגים' : '— בחר סוג מכ"ם —'), // T22: שורת הנחיה עד שבוחרים
              items: [for (final x in types) DropdownMenuItem(value: x.$1, child: Text(x.$2, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setD(() => type = v ?? type)), // סוג
          Text('גובה אנטנה, סקטור וטווח מתמלאים מהסוג וניתנים לשינוי בכלים.', style: TextStyle(fontSize: 10, color: widget.cs.onSurfaceVariant)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ביטול')),
          FilledButton(onPressed: type.isEmpty ? null : () async { final e = await c.saveSite(nameCtrl.text, type, oldName: oldName); if (ctx.mounted) Navigator.pop(ctx, e ?? 'ok'); }, // T22: שמירה רק אחרי בחירת סוג
              child: const Text('שמור')),
        ],
      ),
    )));
    if (res != null && mounted) setState(() => _msg = res == 'ok' ? (c.sitePick ? 'הקש על המפה למיקום המכ"ם' : '✔ נשמר') : res); // משוב
  }

  Future<void> _cloneDialog(RadarTrackController c) async {
    // "שכפל לעריכה" — שם לעותק
    final t = c.activeType; if (t == null) return; // אין סוג
    final base = '${t['name']}'.replaceAll(' (נתונים פומביים)', ''); // שם בסיס
    final ctrl = TextEditingController(text: '$base (עותק)'); // שם מוצע
    final name = await showDialog<String>(context: context, builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
      title: const Text('שכפל לעריכה', style: TextStyle(fontSize: 14)),
      content: TextField(controller: ctrl, maxLength: 100, decoration: const InputDecoration(labelText: 'שם לעותק הניתן לעריכה')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ביטול')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('שכפל'))],
    )));
    if (name == null || name.trim().isEmpty) return; // בוטל
    final e = await c.cloneActiveType(name); // השכפול
    if (mounted) setState(() => _msg = e ?? '✔ הסוג שוכפל — השדות פתוחים לעריכה');
  }

  Future<void> _confirmDelete(RadarTrackController c, [String? name]) async {
    // אישור מחיקת מכ"ם: לפי שם (FR-D-308, מרשימת הניהול), או הפעיל כשלא נמסר שם
    final n = name ?? (c.site?['name'] as String?); if (n == null) return; // אין
    final ok = await showDialog<bool>(context: context, builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
      content: Text('למחוק את "$n"?'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ביטול')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('מחק'))],
    )));
    if (ok == true) { await c.deleteSite(n); if (mounted) setState(() => _msg = 'נמחק'); } // FR-D-308: מחיקה לפי שם
  }

  /// FR-D-308: רשימת הניהול — כל המכ"מים המוצבים: לחיצה על השם מפעילה, 🔍 זום, 🗑 מחיקה; ומתג הצגת הגזרות.
  Widget _manageList(RadarTrackController c) {
    final cs = widget.cs; // צבעים
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('📋 מכ"מים מוצבים (${c.sites.length})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold))), // כותרת עם מספר
        Semantics(label: 'הצג גזרות כיסוי על המפה', child: Checkbox(value: c.showSiteSectors, visualDensity: VisualDensity.compact, // מתג הגזרות
            onChanged: (v) => c.setShowSiteSectors(v ?? true))),
        const Text('גזרות', style: TextStyle(fontSize: 10)), // תווית המתג
      ]),
      if (c.sites.isEmpty) Text('אין מכ"מים מוצבים. "+" מוסיף.', style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)), // ריק
      if (c.sites.isNotEmpty) ConstrainedBox(constraints: const BoxConstraints(maxHeight: 160), child: ListView(shrinkWrap: true, children: [ // גלילה כשהרשימה ארוכה
        for (final s in c.sites) Builder(builder: (_) {
          final p = (s['params'] as Map?) ?? const {}, n = '${s['name']}', act = n == c.activeSite; // פרמטרים, שם, פעיל?
          final lat = (p['lat'] as num?)?.toDouble(), lon = (p['lon'] as num?)?.toDouble(); // מיקום
          return Container(color: act ? const Color(0xFFE8F5E9) : null, child: Row(children: [ // שורה; הפעיל ברקע ירוק בהיר
            Expanded(child: Semantics(button: true, label: act ? 'המכ"ם הפעיל: $n' : 'הפעלת $n', child: InkWell( // שם — לחיצה מפעילה
              onTap: act ? null : () => c.activateSite(n),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2), child: Text('${act ? '✔ ' : ''}$n', maxLines: 2, overflow: TextOverflow.ellipsis, // שטח לחיצה ≥44; FR-D-312: עד 2 שורות
                  style: TextStyle(fontSize: 11, fontWeight: act ? FontWeight.bold : FontWeight.normal, color: Colors.black87))),
            ))),
            if (lat != null && lon != null && widget.onZoom != null) IconButton(tooltip: 'זום ל-$n', icon: const Icon(Icons.zoom_in, size: 18), // זום
                padding: const EdgeInsets.all(12), constraints: const BoxConstraints(), onPressed: () => widget.onZoom!(lat, lon)),
            IconButton(tooltip: 'מחיקת $n', icon: const Icon(Icons.delete_outline, size: 18), // מחיקה, באישור
                padding: const EdgeInsets.all(12), constraints: const BoxConstraints(), onPressed: () => _confirmDelete(c, n)),
          ]));
        }),
      ])),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final cs = widget.cs; // צבעים
    final c = context.watch<RadarTrackController>(); // הבקר
    final hasSite = c.site != null, locked = c.activeType?['lib'] == true; // מצב
    Widget btn(IconData ic, String tip, VoidCallback? fn) => Semantics(label: tip, button: true, child: IconButton( // כפתור ≥44×44
        tooltip: tip, onPressed: fn, icon: Icon(ic, size: 18), padding: const EdgeInsets.all(12), constraints: const BoxConstraints()));
    if (c.activeSite != _lastActive) { // FR-D-312: המכ"ם הפעיל השתנה
      final chosen = _lastActive != null && c.activeSite.isNotEmpty; // נבחר צופה (לא בציור הראשון, ולא מעבר לידני)
      _lastActive = c.activeSite; // לפעם הבאה
      if (chosen && !_open) WidgetsBinding.instance.addPostFrameCallback((_) { // אחרי הציור — לא בתוך build
        if (mounted && !context.read<RadarTrackController>().sitePick) setState(() => _min = true); // מתכווץ — אלא אם ממתינים להקשה למיקום המכ"ם
      });
    }
    if (_min && !c.sitePick) { // FR-D-312: כפתור קטן בלבד — שם הצופה; הקשה פותחת את הפס להחלפה
      final s = c.site; // המכ"ם הפעיל
      final lbl = s == null ? '📡 ידני — בחר צופה' : '📡 ${s['name']}'; // הטקסט
      return Directionality(textDirection: TextDirection.rtl, child: Semantics(button: true, label: 'שינוי צופה. הצופה הנוכחי: ${s == null ? 'ידני' : s['name']}', // שם נגיש
        child: Material(color: cs.surface.withAlpha(235), borderRadius: BorderRadius.circular(18), elevation: 3, // גלולה קטנה
          child: InkWell(borderRadius: BorderRadius.circular(18), onTap: () => setState(() => _min = false), // פתיחת הפס
            child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 36, maxWidth: 200), // גובה מגע סביר, רוחב מוגבל
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(lbl, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: s == null ? cs.onSurfaceVariant : const Color(0xFF16A34A)))), // שם הצופה (ירוק = פעיל)
                const SizedBox(width: 4),
                Icon(Icons.swap_horiz, size: 16, color: cs.onSurfaceVariant), // סימן "החלפה"
              ])))))));
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Semantics(container: true, label: 'בורר מכ"ם פעיל וניהול המכ"מים המוצבים', child: Material( // T12 (F-041): שם נגיש לבורר הגלובלי
        color: cs.surface.withAlpha(240), borderRadius: BorderRadius.circular(10), elevation: 4,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420), padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), // רוחב גמיש — מתאים לטלפון צר; FR-D-312: רחב יותר, כדי שהשמות ייראו
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: ActiveProfileBar(cs: cs, notes: false)), // אותו פס כמו בכלים
              btn(_open ? Icons.expand_less : Icons.tune, _open ? 'הסתר ניהול מכ"מים' : 'ניהול מכ"מים מוצבים', () => setState(() => _open = !_open)), // הרחבה
              btn(Icons.close_fullscreen, 'הסתר את הפס (נשאר כפתור קטן לשינוי צופה)', () => setState(() { _min = true; _open = false; })), // FR-D-312: פינוי המפה
            ]),
            if (c.sitePick) Text('הקש על המפה למיקום המכ"ם הפעיל', style: TextStyle(fontSize: 10, color: cs.primary)), // מצב מיקום
            if (_open || hasSite) // T1 (F-036, Q-R5-2): הבהרה בולטת כשמוצג שם מוצר או כשהניהול פתוח
              Container( // T1: מסגרת צהובה עדינה, כמו בדסקטופ
                margin: const EdgeInsets.only(top: 2), padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1), // T1: ריווח קטן
                decoration: BoxDecoration(color: const Color(0xFFFFF8E1), border: Border.all(color: const Color(0xFFFFE08A)), borderRadius: BorderRadius.circular(3)), // T1: רקע וגבול
                child: const Text('ℹ️ שמות המוצרים שייכים לבעליהם; אין קשר ליצרנים ואין אישור מהם. הערכים משוערים מנתונים פומביים, ואינם מפרט רשמי.', // T1: אותו נוסח כמו בדסקטופ
                    style: TextStyle(fontSize: 9, color: Color(0xFF6B4F00), height: 1.3)), // T1: טקסט קטן וקריא
              ),
            if (_open) Wrap(alignment: WrapAlignment.center, children: [
              btn(Icons.add, 'מכ"ם מוצב חדש', () => _editDialog(c)), // חדש
              btn(Icons.edit, 'עריכת שם או סוג', hasSite ? () => _editDialog(c, oldName: c.activeSite) : null), // עריכה
              btn(Icons.place, 'מקם על המפה (הלחיצה הבאה)', hasSite ? () => c.update(() => c.sitePick = true) : null), // מיקום
              btn(Icons.copy, 'שכפל לעריכה (עותק פתוח של הסוג)', hasSite && locked ? () => _cloneDialog(c) : null), // שכפול
              btn(Icons.delete_outline, 'מחק את המכ"ם הפעיל', hasSite ? () => _confirmDelete(c) : null), // מחיקה
              btn(Icons.file_download, 'ייצוא JSON (גם לדסקטופ)', () async { final m = await c.exportSites(); if (mounted) setState(() => _msg = m); }), // ייצוא
              btn(Icons.file_upload, 'ייבוא JSON', () async { final m = await c.importSites(); if (mounted) setState(() => _msg = m); }), // ייבוא
            ]),
            if (_open) _manageList(c), // FR-D-308: רשימת הניהול
            if (_open && _msg.isNotEmpty) Text(_msg, style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant), textAlign: TextAlign.center), // הודעה
          ]),
        ),
      )), // T12: סוף ה-Semantics של הבורר הגלובלי
    );
  }
}

/// FR-D-290: שדה מספרי ציבורי (עוטף את _NumField) — לשימוש במסך המפה (טופס קו הראייה).
class NumBox extends StatelessWidget {
  const NumBox({super.key, required this.label, required this.value, required this.onChanged, required this.cs, this.tip});
  final String label; // תווית
  final double value; // הערך
  final void Function(double) onChanged; // דיווח
  final ColorScheme cs; // צבעים
  final String? tip; // הסבר
  @override
  Widget build(BuildContext context) => _NumField(label: label, value: value, onChanged: onChanged, cs: cs, tip: tip);
}

/// FR-D-290: טופס קו הראייה הנקודתי — גובה בחינה (מ'/רגל/א"ר, AGL/MSL), מרווח רכס וגזרה, עם "📐 גזרה מהמכ"ם".
/// עם מכ"ם פעיל ומחובר — מרווח הרכס והגזרה הם של ההצבה (מסונכרנים דרך הבקר).
class LosParamsForm extends StatelessWidget {
  const LosParamsForm({super.key, required this.cs});
  final ColorScheme cs; // צבעים

  @override
  Widget build(BuildContext context) {
    final s = context.watch<MapState>(); // המצב
    Widget drop(String label, String value, List<(String, String)> items, void Function(String) on) => Semantics(label: label, child: DropdownButton<String>( // בורר קטן; T12 (F-041): שם נגיש
        value: value, isDense: true, items: [for (final it in items) DropdownMenuItem(value: it.$1, child: Text(it.$2, style: const TextStyle(fontSize: 10)))],
        onChanged: (v) { if (v != null) s.updateRadialLosParam(() => on(v)); }));
    return Semantics(container: true, label: 'פרמטרי קו ראייה: גובה בחינה, יחידות, ייחוס, מרווח רכס וגזרה', child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [ // T12 (F-041): קבוצה עם שם
      NumBox(label: 'גובה בחינה', value: s.losTgtH, cs: cs, tip: 'גובה היעד — ביחידות ובייחוס שמתחת', onChanged: (v) => s.updateRadialLosParam(() => s.losTgtH = v)),
      Wrap(spacing: 6, children: [
        drop('יחידות גובה הבחינה', s.losTgtUnit, const [('m', 'מטר'), ('ft', 'רגל'), ('kft', 'א"ר')], (v) => s.losTgtUnit = v), // יחידות
        drop('ייחוס גובה הבחינה', s.losTgtRef, const [('agl', 'מעל הקרקע'), ('msl', 'מעל פני הים')], (v) => s.losTgtRef = v), // ייחוס
      ]),
      NumBox(label: 'מרווח רכס (°)', value: s.losMarginDeg, cs: cs, tip: 'שולי ביטחון מעל הרכס — משפיע על הטווח', onChanged: (v) => s.updateRadialLosParam(() => s.losMarginDeg = v)),
      NumBox(label: 'גזרה — מ- (°)', value: s.losSecStart, cs: cs, onChanged: (v) => s.updateRadialLosParam(() => s.losSecStart = v)),
      NumBox(label: 'גזרה — עד (°)', value: s.losSecEnd, cs: cs, tip: '0–360 = בלי הגבלת גזרה', onChanged: (v) => s.updateRadialLosParam(() => s.losSecEnd = v)),
      TextButton(onPressed: () { final se = sectorFromRadar(s); s.updateRadialLosParam(() { s.losSecStart = se.$1; s.losSecEnd = se.$2; }); },
          child: const Text('📐 גזרה מהמכ"ם', style: TextStyle(fontSize: 10))), // כיוון הפנים ± זווית הסריקה
    ])); // T12: סוף ה-Semantics
  }
}

/// FR-D-290: גזרה מהמכ"ם — כיוון הפנים ± זווית הסריקה (מערך מופע), או 0–360 (אנטנה גנרית). זהה לדסקטופ.
(double, double) sectorFromRadar(MapState s) {
  if (s.radarAntennaType != 'phased_array') return (0.0, 360.0); // גנרי — מעגל מלא
  final b = s.radarBoresightDeg, ms = s.radarMaxScanDeg; // כיוון וזווית
  return (((b - ms) % 360 + 360) % 360, ((b + ms) % 360 + 360) % 360); // הגזרה
}
