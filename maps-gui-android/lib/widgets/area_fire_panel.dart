// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
import 'dart:math'; // מינימום/מקסימום למפות החום

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng; // רק LatLng (ראה radar_track_layers.dart)
import 'package:provider/provider.dart';

import '../services/file_bridge.dart'; // שמירת CSV
import '../state/area_fire_controller.dart'; // הבקר
import '../state/radar_track_controller.dart'; // המכ"מים המוצבים (החלטה 14)
import 'radar_track_layers.dart' show rtColors; // FR-D-310: צבעי המצבים של בדיקת המעקב — לצביעה המלאה

const _green = Color(0xFF1E9E3A), _red = Color(0xFFD93025); // נצפה / לא נצפה — כמו בדסקטופ
const _launchC = Color(0xFFE8710A), _targetC = Color(0xFF8E44AD); // שיגור / מטרה — כמו בדסקטופ

double _d(dynamic v) => (v as num).toDouble(); // מספר מ-JSON → double

/// A6: שכבות המפה של "מאזור לאזור" — אזורים, ציור פעיל, מפות חום, מסלולים ירוק/אדום ומסלול נבחר.
List<Widget> buildAreaFireLayers(AreaFireController c) {
  final layers = <Widget>[]; // התוצאה
  if (c.areas.isNotEmpty) { // אזורים
    layers.add(PolygonLayer(polygons: [
      for (final a in c.areas)
        Polygon(points: a.points, color: (a.kind == 'launch' ? _launchC : _targetC).withAlpha(25), // מילוי עדין
            borderColor: a.kind == 'launch' ? _launchC : _targetC, borderStrokeWidth: 2, // גבול
            pattern: a.kind == 'target' ? StrokePattern.dashed(segments: [8, 4]) : const StrokePattern.solid()), // מטרה מקווקו — לא רק צבע (לא const: הבנאי בודק את אורך הרשימה בזמן ריצה)
    ]));
  }
  if (c.drawing && c.drawPts.isNotEmpty) { // ציור פעיל
    final col = c.drawKind == 'launch' ? _launchC : _targetC; // צבע
    layers.add(PolylineLayer(polylines: [Polyline(points: c.drawPts, color: col, strokeWidth: 2, pattern: const StrokePattern.dotted())])); // קו זמני
    layers.add(CircleLayer(circles: [for (final p in c.drawPts) CircleMarker(point: p, radius: 4, color: col)])); // הנקודות
  }
  if (c.showPaths) { // מסלולים — FR-D-310: של כל החישובים המוצגים
    final lines = <Polyline>[]; // הקטעים
    for (final rn in c.runs) {
      if (!rn.show || rn.result == null) continue; // מוסתר / בלי תוצאה
      final rows = rn.result!['rows'] as List; // השורות
      final full = rn.vis?['mode'] == 'full', trk = rn.vis?['track_mode'] == 'track'; // סוג הצביעה
      final idx = rn == c.cur ? c.filtered() : [for (var i = 0; i < rows.length; i++) i]; // הנבחר — אחרי סינון; האחרים — הכול
      for (final i in c.thinned(idx)) { // אחרי דילול
        final path = ((rows[i] as Map)['path'] as List).cast<List>(); // 21 נקודות
        final m = AreaFireController.maskOf(rn, i); // מסיכת הנראות (null = לא חושבה → הכול אדום)
        final st = full ? ((rn.vis!['states'] as List)[i] as List) : null; // FR-D-310: מצבי הנקודות בבדיקה המלאה
        final u = full ? null : ((rn.vis?['unknown'] as List?)?[i] as List?); // FR-D-324 (R-09): מסיכת "לא ידוע" של המסלול (קו ראייה)
        Color col(int k) => st != null ? (rtColors[AreaFireController.codeKey((st[k] as num).toInt(), trk)] ?? const Color(0xFF6C7086)) // אותם צבעים כמו בבדיקת המעקב
            : (m != null && m[k] != 0 ? _green // קו ראייה: לפחות מכ"ם אחד רואה בוודאות
                : (u != null && (u[k] as num) != 0 ? rtColors['unknown']! : _red)); // FR-D-324: "לא ידוע" (חסר גובה בדרך) או אדום
        var seg = <LatLng>[LatLng(_d(path[0][0]), _d(path[0][1]))]; // קטע נוכחי
        var cur = col(0); // צבעו
        for (var k = 1; k < path.length; k++) { // כל נקודה
          final pt = LatLng(_d(path[k][0]), _d(path[k][1])); // הנקודה
          final cc = col(k); // צבע הנקודה
          seg.add(pt); // ממשיכים את הקטע
          if (cc != cur) { lines.add(Polyline(points: seg, color: cur.withAlpha(190), strokeWidth: 2)); seg = [pt]; cur = cc; } // מעבר צבע
        }
        if (seg.length > 1) lines.add(Polyline(points: seg, color: cur.withAlpha(190), strokeWidth: 2)); // הקטע האחרון
      }
    }
    layers.add(PolylineLayer(polylines: lines)); // שכבה אחת
  }
  final r = c.cur?.show == false ? null : c.result; // FR-D-310: מפות החום והבחירה — של החישוב הנבחר, אם מוצג
  if (r == null) return layers; // אין עוד תוצאה
  for (final x in [if (c.heatL) ['launch', (r['resolution_m'] as Map)['launch'], const Color(0xFFDEEBF7), const Color(0xFF08519C)],  // שיגור בכחול
                   if (c.heatT) ['target', (r['resolution_m'] as Map)['target'], const Color(0xFFF2F0F7), const Color(0xFF54278F)]]) { // מטרה בסגול
    final pts = ((r['heat'] as Map)[x[0]] as List).cast<Map>(); // התאים
    final mx = max(1, pts.fold<int>(0, (m, p) => max(m, (p['count'] as num).toInt()))); // המרבי
    final half = _d(x[1]) / 2 / 111320.0; // חצי תא ברוחב
    layers.add(PolygonLayer(polygons: [
      for (final p in pts)
        Polygon(points: () { final la = _d(p['lat']), lo = _d(p['lon']), dl = half / cos(la * pi / 180); // תא סביב הנקודה
                  return [LatLng(la - half, lo - dl), LatLng(la - half, lo + dl), LatLng(la + half, lo + dl), LatLng(la + half, lo - dl)]; }(),
            color: Color.lerp(x[2] as Color, x[3] as Color, (p['count'] as num) / mx)!.withAlpha((p['count'] as num) > 0 ? 180 : 60)), // צבע בסולם רציף
    ]));
  }
  final sel = c.selected; // מסלול נבחר
  if (sel != null && sel < (r['rows'] as List).length) {
    final path = (((r['rows'] as List)[sel] as Map)['path'] as List).cast<List>(); // הנקודות
    layers.add(PolylineLayer(polylines: [Polyline(points: [for (final p in path) LatLng(_d(p[0]), _d(p[1]))], color: const Color(0xFF1565C0), strokeWidth: 5)])); // הדגשה בכחול
  }
  return layers; // השכבות
}

/// A6: לוח "מאזור לאזור" בתוך הכלי הבליסטי (מוצג במקום התותח/המטרה והטאבים כשהמתג על "מאזור לאזור").
class AreaFirePanel extends StatefulWidget {
  const AreaFirePanel({super.key, required this.cs, required this.commonParams, required this.onOpenSingle}); // בנאי
  final ColorScheme cs; // צבעים
  final Map<String, dynamic> Function() commonParams; // מהירות לוע, מטאו, פגז — מהכלי הבליסטי
  final void Function(List launch, List target) onOpenSingle; // "פתח במסלול בודד"

  @override
  State<AreaFirePanel> createState() => _AreaFirePanelState();
}

class _AreaFirePanelState extends State<AreaFirePanel> {
  final _qeMin = TextEditingController(), _qeMax = TextEditingController(), _minRange = TextEditingController(); // גבולות
  final _maxTof = TextEditingController(), _margin = TextEditingController(text: '0'); // זמן מעוף ומרווח
  final _lRes = TextEditingController(), _tRes = TextEditingController(); // FR-D-310: רזולוציות (ריק = ברירת מחדל)
  String? _set; // סט נבחר

  @override
  void initState() {
    super.initState(); // בסיס
    final c = context.read<AreaFireController>(); // הבקר
    c.commonParams = widget.commonParams; // חיבור לפרמטרי הירי
    final rt = context.read<RadarTrackController>(); // FR-D-310: בקר המכ"מים — נלכד כאן, כי החישוב יכול להסתיים אחרי שהפאנל נסגר
    c.sitesSrc = () => rt.sites; c.radarsSrc = rt.areaRadarBodies; // המכ"מים המוצבים, וגוף מלא לבדיקה המלאה
    if (c.launchRes != null) _lRes.text = '${c.launchRes}'; if (c.targetRes != null) _tRes.text = '${c.targetRes}'; // ערכים קודמים
    WidgetsBinding.instance.addPostFrameCallback((_) => c.loadSetNames()); // הסטים השמורים
  }

  @override
  void dispose() {
    for (final t in [_qeMin, _qeMax, _minRange, _maxTof, _margin, _lRes, _tRes]) { t.dispose(); } // ניקוי
    super.dispose(); // בסיס
  }

  Widget _btn(String text, String tip, VoidCallback? fn, {Color? border}) => Tooltip(message: tip, // כפתור קטן ≥44 גובה מגע
      child: OutlinedButton(onPressed: fn, style: OutlinedButton.styleFrom(minimumSize: const Size(44, 36), padding: const EdgeInsets.symmetric(horizontal: 6),
          side: border != null ? BorderSide(color: border) : null, textStyle: const TextStyle(fontSize: 10)), child: Text(text)));

  Widget _num(String label, TextEditingController t, void Function(double?) set) => Row(children: [ // שדה מספר (ריק = בלי)
        Expanded(child: Text(label, style: TextStyle(fontSize: 9.5, color: widget.cs.onSurfaceVariant))), // תווית
        SizedBox(width: 64, child: Semantics(label: label, child: TextField(controller: t, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), // השדה
            style: const TextStyle(fontSize: 11), textAlign: TextAlign.center, decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 6)),
            onChanged: (v) { set(double.tryParse(v)); context.read<AreaFireController>().scheduleEstimate(); }))), // עדכון + הערכה
      ]);

  Widget _chk(String label, bool v, void Function(bool) set) => InkWell(onTap: () => set(!v), // תיבת סימון עם שטח מגע
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(v ? Icons.check_box : Icons.check_box_outline_blank, size: 16, color: widget.cs.primary), const SizedBox(width: 3),
        Text(label, style: TextStyle(fontSize: 9.5, color: widget.cs.onSurface)),
      ])));

  Future<void> _rename(AreaFireController c, int i) async { // שינוי שם אזור
    final t = TextEditingController(text: c.areas[i].name); // השדה
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('שם האזור'), content: TextField(controller: t, autofocus: true),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ביטול')), TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('שמור'))]));
    if (ok == true) c.renameArea(i, t.text); // עדכון
    t.dispose(); // ניקוי
  }

  Future<void> _saveSet(AreaFireController c) async { // שמירת סט
    final t = TextEditingController(text: 'אזורים'); // ברירת מחדל
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('שם לסט האזורים'), content: TextField(controller: t, autofocus: true),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ביטול')), TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('שמור'))]));
    if (ok == true && t.text.trim().isNotEmpty) await c.saveSet(t.text.trim()); // שמירה
    t.dispose(); // ניקוי
  }

  /// FR-D-310: שורת המעקב בפרטי מסלול שנבחר — רק בבדיקה המלאה, כמו _afTrackLine בדסקטופ.
  String _trackLine(AreaFireController c, int i) {
    if (!c.isFull) return ''; // רק בבדיקה מלאה
    final pr = (c.vis!['rows'] as List)[i] as Map; // מדדי המסלול
    final dt = (pr['dt'] ?? 0) != 0, tk = (pr['tk'] ?? 0) != 0; // זוהה / נפתח מעקב
    if (c.vis!['track_mode'] != 'track') return '\n${dt ? 'זוהה${pr['ft'] != null ? ' לראשונה בשנ\' ${pr['ft']}' : ''}' : 'לא זוהה כלל'}'; // מצב גילוי
    return '\n${tk ? '🎯 מעקב נפתח בשנ\' ${pr['ft']}${pr['ws'] != null ? ' — זמן התרעה ${pr['ws']} שנ\'' : ''}' : (dt ? 'זוהה, אבל מעקב לא נפתח' : 'לא זוהה כלל')}'; // מצב מעקב
  }

  /// FR-D-310: שורת חישוב — ☑ הצגה, שם (לחיצה בוחרת), מצב וזמן שנותר, ⏹ ביטול או 🗑 הסרה.
  Widget _runRow(AreaFireController c, AfRun rn) {
    final cs = widget.cs, selected = rn == c.cur; // צבעים; הנבחר?
    final st = rn.running ? '⏳ ${rn.eta != null ? AreaFireController.fmtTime(rn.eta) : '…'}' // מצב קצר
        : (rn.status == 'done' ? '✅ ${(rn.result?['summary'] as Map?)?['trajectories_feasible'] ?? ''} מסלולים' : (rn.status == 'error' ? '⚠️ שגיאה' : 'בוטל'));
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(color: selected ? const Color(0xFFFFF3E0) : null, border: Border.all(color: cs.outlineVariant), borderRadius: BorderRadius.circular(3)), // הדגשת הנבחר
      child: Row(children: [
        SizedBox(width: 30, height: 30, child: Checkbox(value: rn.show, visualDensity: VisualDensity.compact, onChanged: (v) => c.update(() => rn.show = v ?? true))), // הצג במפה
        Expanded(child: InkWell(onTap: () => c.selectRun(rn), // בחירה
            child: Text(rn.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9, fontWeight: selected ? FontWeight.bold : FontWeight.normal)))),
        Tooltip(message: rn.note, child: Text(st, style: const TextStyle(fontSize: 9))), // מצב (פירוט בלחיצה ארוכה)
        IconButton(visualDensity: VisualDensity.compact, iconSize: 16, tooltip: rn.running ? 'ביטול' : 'הסרה',
            icon: Icon(rn.running ? Icons.stop : Icons.delete_outline), onPressed: () => rn.running ? c.cancelRun(rn) : c.removeRun(rn)), // ביטול/הסרה
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = widget.cs; // צבעים
    final c = context.watch<AreaFireController>(); // הבקר
    final sites = context.watch<RadarTrackController>().sites; // המכ"מים המוצבים
    final r = c.result; // התוצאה
    final idx = r != null ? c.filtered() : const <int>[]; // מסלולים אחרי סינון
    final small = TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant); // טקסט משני
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('סמן אזורי שיגור ואזורי מטרה בהקשות על המפה (רשת: ברירת מחדל כל 500 מ\' בשיגור וכל 200 מ\' במטרה — ניתן לשנות למטה). מהירות הלוע, המטאו והפגז נלקחים מההגדרות למעלה.', style: small), // הסבר
      Wrap(spacing: 3, runSpacing: 3, children: [ // כפתורי ציור
        _btn('✏️ מצולע שיגור', 'הקשות על המפה, ואז "סיים"', () => c.startDraw('launch', 'poly'), border: _launchC),
        _btn('▭ מלבן שיגור', 'שתי הקשות: פינה ופינה נגדית', () => c.startDraw('launch', 'rect'), border: _launchC),
        _btn('✏️ מצולע מטרה', 'הקשות על המפה, ואז "סיים"', () => c.startDraw('target', 'poly'), border: _targetC),
        _btn('▭ מלבן מטרה', 'שתי הקשות: פינה ופינה נגדית', () => c.startDraw('target', 'rect'), border: _targetC),
      ]),
      if (c.drawing) Row(children: [ // ציור פעיל
        Expanded(child: Text(c.drawShape == 'rect' ? (c.drawPts.isEmpty ? 'הקש על פינה ראשונה…' : 'הקש על הפינה הנגדית…') : '${c.drawPts.length} נקודות — המשך, או "סיים"', style: TextStyle(fontSize: 9.5, color: cs.primary))),
        if (c.drawShape == 'poly') _btn('✔ סיים', 'סיום המצולע', () { final e = c.finishDraw(); if (e != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e))); }),
        _btn('בטל', 'ביטול הציור', c.cancelDraw),
      ]),
      for (var i = 0; i < c.areas.length; i++) Row(children: [ // רשימת האזורים
        Text(c.areas[i].kind == 'launch' ? '🚀' : '🎯'), const SizedBox(width: 3), // סמל סוג
        Expanded(child: InkWell(onTap: () => _rename(c, i), child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(c.areas[i].name, style: TextStyle(fontSize: 10, color: cs.onSurface))))), // שם (הקשה = שינוי)
        IconButton(tooltip: 'מחיקת האזור', icon: const Icon(Icons.close, size: 16), onPressed: () => c.removeArea(i)), // מחיקה
      ]),
      if (c.areas.isEmpty) Text('אין עדיין אזורים.', style: small), // ריק
      Row(children: [ // סטים שמורים
        Expanded(child: DropdownButton<String>(isExpanded: true, isDense: true, value: c.setNames.contains(_set) ? _set : null, hint: Text('סטים שמורים', style: small),
            items: [for (final n in c.setNames) DropdownMenuItem(value: n, child: Text(n, style: const TextStyle(fontSize: 10)))], onChanged: (v) => setState(() => _set = v))),
        IconButton(tooltip: 'טען סט', icon: const Icon(Icons.folder_open, size: 18), onPressed: _set == null ? null : () => c.loadSet(_set!)),
        IconButton(tooltip: 'שמור את האזורים כסט', icon: const Icon(Icons.save_outlined, size: 18), onPressed: c.areas.isEmpty ? null : () => _saveSet(c)),
        IconButton(tooltip: 'מחק סט', icon: const Icon(Icons.delete_outline, size: 18), onPressed: _set == null ? null : () { c.deleteSet(_set!); setState(() => _set = null); }),
      ]),
      Text('אפשרויות', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: cs.onSurfaceVariant)), // כותרת
      Wrap(spacing: 10, children: [ // ענפים ורכס
        _chk('ענף נמוך', c.low, (v) => c.update(() { c.low = v; c.scheduleEstimate(); })),
        _chk('ענף גבוה', c.high, (v) => c.update(() { c.high = v; c.scheduleEstimate(); })),
        _chk('בדיקת רכס', c.crest, (v) => c.update(() { c.crest = v; c.scheduleEstimate(); })),
      ]),
      _num('הגבהה מינימלית [מיל]', _qeMin, (v) => c.qeMin = v), // גבולות
      _num('הגבהה מרבית [מיל]', _qeMax, (v) => c.qeMax = v),
      _num('טווח מינימלי [מ\']', _minRange, (v) => c.minRange = v),
      _num('זמן מעוף מרבי [ש\']', _maxTof, (v) => c.maxTof = v),
      _num('מרווח מעל השטח [מ\']', _margin, (v) => c.margin = v ?? 0),
      _num('רזולוציית שיגור [מ\'] (ריק = 500)', _lRes, (v) => c.launchRes = v), // FR-D-310: 50–5000 מ'
      _num('רזולוציית מטרה [מ\'] (ריק = 200)', _tRes, (v) => c.targetRes = v), // FR-D-310: רשת צפופה = יותר מסלולים וזמן
      if (c.estimate.isNotEmpty) Text(c.estimate, style: small), // ההערכה
      Row(children: [ // הרצה וביטול
        Expanded(child: FilledButton(onPressed: c.run, style: FilledButton.styleFrom(minimumSize: const Size(44, 40)), // FR-D-310: גם בזמן ריצה — מוסיף חישוב
            child: Text(c.bigPending ? '▶ חשב בכל זאת' : '▶ חשב מסלולים', style: const TextStyle(fontSize: 11)))), // אחרי אזהרת ריצה גדולה — לחיצת אישור
        if (c.running) ...[const SizedBox(width: 4), _btn('⏹ בטל', 'ביטול כל החישובים שרצים', c.cancel)],
      ]),
      if (c.runs.isNotEmpty) ...[ // FR-D-310: רשימת החישובים — החדש למעלה
        Text('חישובים (${c.runs.length}) — לחיצה על שם בוחרת:', style: small),
        for (final rn in c.runs.reversed) _runRow(c, rn),
      ],
      if (c.status.isNotEmpty) Semantics(liveRegion: true, child: SelectableText(c.status, style: TextStyle(fontSize: 9.5, color: cs.onSurface))), // מצב/סיכום
      if (r != null) ...[ // תוצאות
        const Divider(height: 8),
        Row(children: [ // צביעה (החלטה 16)
          _btn('🎨 עדכן צביעה', 'צביעה לפי כל המכ"מים המוצבים', () => c.recolor(sites), border: _green),
          const SizedBox(width: 4),
          Semantics(label: 'סוג הצביעה', child: DropdownButton<String>(isDense: true, value: c.colorMode, // FR-D-310: קו ראייה / בדיקה מלאה
              items: const [DropdownMenuItem(value: 'los', child: Text('קו ראייה (מהיר)', style: TextStyle(fontSize: 10))),
                            DropdownMenuItem(value: 'full', child: Text('בדיקת מעקב מלאה', style: TextStyle(fontSize: 10)))],
              onChanged: (v) => c.update(() => c.colorMode = v ?? 'los'))),
          const SizedBox(width: 4),
          if (c.isStale(sites)) Expanded(child: Text('⚠️ המכ"מים השתנו — הצביעה ישנה', style: TextStyle(fontSize: 9, color: cs.error))),
        ]),
        Text(c.isFull // FR-D-310: מקרא לפי סוג הצביעה, כמו בדסקטופ
            ? '🟢 במעקב · 🟩 דעיכה · 🔵 גילוי בלי מעקב · 🟧 עיוור לדופלר (מהירות רדיאלית מתחת לסף, למשל מסלול משיק למכ"ם) · 🟥 חסום (שטח / תקרת מכ"ם / שדה ראייה) · 🟪 לא ידוע (חסרים נתוני גובה) · ⬜ מחוץ לטווח. אותו מנוע כמו "בדוק מעקב מכ"ם", הטוב מכל המכ"מים בכל נקודה.'
            : '🟩 ירוק = לפחות מכ"ם מוצב אחד רואה את הקטע · 🟥 אדום = אף מכ"ם לא רואה (או שלא נצבע) · 🟪 לא ידוע = חסרים נתוני גובה בדרך. "רואה" = בטווח, בגזרה ולא מוסתר ע"י השטח (קו ראייה — קירוב, בלי דופלר ומשוואת מכ"ם). לבדיקה מלאה בחר "בדיקת מעקב מלאה" ו"עדכן צביעה".',
            style: TextStyle(fontSize: 8.5, color: cs.onSurfaceVariant)), // מקרא
        Wrap(spacing: 8, children: [ // שכבות
          _chk('מסלולים', c.showPaths, (v) => c.update(() => c.showPaths = v)),
          _chk('חום שיגור', c.heatL, (v) => c.update(() => c.heatL = v)),
          _chk('חום מטרה', c.heatT, (v) => c.update(() => c.heatT = v)),
        ]),
        Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [ // סינון
          DropdownButton<String>(isDense: true, value: c.fBranch, items: const [DropdownMenuItem(value: 'all', child: Text('כל הענפים', style: TextStyle(fontSize: 10))),
              DropdownMenuItem(value: 'low', child: Text('נמוך', style: TextStyle(fontSize: 10))), DropdownMenuItem(value: 'high', child: Text('גבוה', style: TextStyle(fontSize: 10)))],
              onChanged: (v) => c.update(() => c.fBranch = v ?? 'all')),
          DropdownButton<int>(isDense: true, value: c.fLaunch, items: [const DropdownMenuItem(value: -1, child: Text('כל השיגור', style: TextStyle(fontSize: 10))),
              for (var i = 0; i < ((r['areas'] as Map)['launch'] as List).length; i++) DropdownMenuItem(value: i, child: Text('${((r['areas'] as Map)['launch'] as List)[i]}', style: const TextStyle(fontSize: 10)))],
              onChanged: (v) => c.update(() => c.fLaunch = v ?? -1)),
          DropdownButton<int>(isDense: true, value: c.fTarget, items: [const DropdownMenuItem(value: -1, child: Text('כל המטרות', style: TextStyle(fontSize: 10))),
              for (var i = 0; i < ((r['areas'] as Map)['target'] as List).length; i++) DropdownMenuItem(value: i, child: Text('${((r['areas'] as Map)['target'] as List)[i]}', style: const TextStyle(fontSize: 10)))],
              onChanged: (v) => c.update(() => c.fTarget = v ?? -1)),
          _chk('רק לא נצפים', c.fUnseen, (v) => c.update(() => c.fUnseen = v)),
        ]),
        Text(idx.length > AreaFireController.maxDraw ? 'מוצגים ${AreaFireController.maxDraw} מתוך ${idx.length} מסלולים (דילול תצוגה — כולם נספרים).' : '${idx.length} מסלולים מוצגים.', style: small), // דילול
        _btn('⬇ CSV', 'ייצוא כל המסלולים לקובץ CSV', () async { // ייצוא
          try {
            final text = await c.csv(); // הטקסט
            if (text == null) return; // אין
            final saved = await FileBridge.saveText('area_fire.csv', 'text/csv', text); // שמירה/שיתוף
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(saved ? 'נשמר ✔' : 'בוטל'))); // משוב
          } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ייצוא נכשל: $e'))); } // כשל
        }),
        SizedBox(height: 170, child: ListView.builder( // טבלה (100 ראשונים)
          itemCount: min(100, idx.length),
          itemBuilder: (_, k) {
            final i = idx[k], row = (r['rows'] as List)[i] as Map, m = c.mask(i); // המסלול
            final tk = c.isFull && (((c.vis!['rows'] as List)[i] as Map)['tk'] ?? 0) != 0; // FR-D-310: נפתח מעקב
            final seen = m == null ? '—' : '${tk ? '🎯 ' : ''}${(100 * m.where((x) => x != 0).length / m.length).round()}%'; // אחוז נצפה
            return InkWell(onTap: () => c.update(() => c.selected = i), child: Container( // בחירה
              color: c.selected == i ? cs.primary.withAlpha(40) : null, padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Text('${((r['areas'] as Map)['launch'] as List)[row['la']]} #${(row['lp'] as num) + 1} → ${((r['areas'] as Map)['target'] as List)[row['ta']]} #${(row['tp'] as num) + 1} · '
                  '${row['group'] == 'low' ? 'נמוך' : 'גבוה'} · ${(row['qe'] as Map)['mils']} מיל · ${row['tof_s']} ש\' · נצפה $seen', style: const TextStyle(fontSize: 9.5)),
            ));
          },
        )),
        if (c.selected != null && c.selected! < (r['rows'] as List).length) Builder(builder: (_) { // פרטי מסלול נבחר
          final row = (r['rows'] as List)[c.selected!] as Map, m = c.mask(c.selected!); // המסלול
          var bits = 0; for (final x in m ?? const <int>[]) { bits |= x; } // מי ראה
          final who = [for (var b = 0; b < c.visRadars.length; b++) if (bits & (1 << b) != 0) c.visRadars[b]]; // שמות
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('🔵 טווח ${(row['range_m'] as num).round()} מ\' · הגבהה ${(row['qe'] as Map)['mils']} מיל · אזימוט ירי ${(row['fire_azimuth'] as Map)['mils']} מיל · קודקוד ${(row['apex_msl_m'] as num).round()} מ\'\n'
                '${m == null ? 'הצביעה עוד לא חושבה' : 'נצפה ע"י: ${who.isEmpty ? 'אף מכ"ם' : who.join(', ')}'}${_trackLine(c, c.selected!)}', style: TextStyle(fontSize: 9.5, color: cs.onSurface)),
            _btn('🔍 פתח במסלול בודד', 'מציב את התותח והמטרה של המסלול הזה בכלי הבודד, לחישוב מדויק', () => widget.onOpenSingle(row['launch'] as List, row['target'] as List)),
          ]);
        }),
      ],
    ]);
  }
}
