// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../state/map_state.dart';
import '../data/notam_categories.dart'; // 7 קטגוריות סיווג NOTAM
import '../legal/about.dart'; // דיאלוג "אודות ורישיונות" (ביקורת רישוי)
import '../screens/user_guide_screen.dart'; // מדריך ההפעלה המוטמע (openUserGuide)

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, this.cs);
  final String text; final ColorScheme cs;
  @override
  Widget build(BuildContext context) => Text(text, style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold, fontSize: 12));
}

class _ErrText extends StatelessWidget {
  const _ErrText(this.msg, this.cs);
  final String msg; final ColorScheme cs;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(msg, style: TextStyle(color: cs.error, fontSize: 10), maxLines: 3, overflow: TextOverflow.ellipsis),
  );
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({required this.label, required this.icon, required this.enabled, required this.active, required this.onTap, required this.cs});
  final String label; final IconData icon; final bool enabled, active; final VoidCallback onTap; final ColorScheme cs;
  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
    onPressed: enabled ? onTap : null,
    icon: Icon(icon, size: 16),
    label: Text(label, style: const TextStyle(fontSize: 12)),
    style: FilledButton.styleFrom(
      backgroundColor: active ? cs.primaryContainer : null,
      foregroundColor: active ? cs.onPrimaryContainer : null,
      visualDensity: VisualDensity.compact,
      minimumSize: const Size.fromHeight(44), // F-026: שטח-מגע ≥44 (WCAG 2.5.5)
    ),
  );
}

class _ModeRow extends StatelessWidget {
  const _ModeRow({required this.selected, required this.onChanged, required this.cs});
  final DisplayMode selected; final ValueChanged<DisplayMode> onChanged; final ColorScheme cs;
  @override
  Widget build(BuildContext context) => SegmentedButton<DisplayMode>(
    segments: const [
      ButtonSegment(value: DisplayMode.heat, label: Text('חום', style: TextStyle(fontSize: 10))),
      ButtonSegment(value: DisplayMode.grid, label: Text('גריד', style: TextStyle(fontSize: 10))),
      ButtonSegment(value: DisplayMode.dots, label: Text('נקודות', style: TextStyle(fontSize: 10))),
    ],
    selected: {selected},
    onSelectionChanged: (s) => onChanged(s.first),
    style: ButtonStyle(visualDensity: VisualDensity.compact),
  );
}

class _FlightSearch extends StatefulWidget {
  const _FlightSearch({required this.state, required this.cs});
  final MapState state;
  final ColorScheme cs;
  @override
  State<_FlightSearch> createState() => _FlightSearchState();
}

class _FlightSearchState extends State<_FlightSearch> {
  final _ctrl = TextEditingController();

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  void _search() {
    if (widget.state.flightLoading) return; // מנע שתי בקשות מקבילות — אותו guard כמו הכפתור
    final q = _ctrl.text.trim();
    if (q.isEmpty) return;
    widget.state.loadFlight(q);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final cs = widget.cs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _ctrl,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]'))],
              decoration: InputDecoration(
                hintText: 'LY002 / ELY002',
                hintStyle: TextStyle(fontSize: 11, color: cs.outline),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
              ),
              style: const TextStyle(fontSize: 12),
              onSubmitted: (_) => _search(),
            ),
          ),
          const SizedBox(width: 6),
          FilledButton.tonal(
            onPressed: state.flightLoading ? null : _search,
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              minimumSize: const Size(48, 44), // F-026: שטח-מגע ≥44 (WCAG 2.5.5)
              padding: EdgeInsets.zero,
            ),
            child: state.flightLoading
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.flight_takeoff, size: 18),
          ),
        ]),
        if (state.flightError != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(state.flightError!, style: TextStyle(color: cs.error, fontSize: 10), maxLines: 2),
          ),
        if (state.flightData != null) ...[
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.flight, size: 12, color: cs.primary),
            const SizedBox(width: 4),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(state.flightData!.callsign, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: cs.onSurface)),
              if (state.flightData!.info.isNotEmpty)
                Text(state.flightData!.info, style: TextStyle(fontSize: 10, color: cs.outline)),
              Text('${state.flightData!.path.length} נקודות מסלול', style: TextStyle(fontSize: 10, color: cs.outline)),
            ])),
            TextButton(
              onPressed: state.clearFlight,
              style: TextButton.styleFrom(foregroundColor: cs.error, visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
              child: const Text('נקה', style: TextStyle(fontSize: 11)),
            ),
          ]),
        ],
        if (state.flightHistory.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6, runSpacing: 4,
            children: state.flightHistory.map((f) => ActionChip(
              label: Text(f, style: const TextStyle(fontSize: 10)),
              visualDensity: VisualDensity.compact,
              onPressed: state.flightLoading ? null : () => state.loadFlight(f),
            )).toList(),
          ),
        ],
      ],
    );
  }
}

class _LocationSection extends StatefulWidget {
  const _LocationSection({required this.state, required this.cs});
  final MapState state;
  final ColorScheme cs;
  @override
  State<_LocationSection> createState() => _LocationSectionState();
}

class _LocationSectionState extends State<_LocationSection> {
  final _latCtrl = TextEditingController();
  final _lonCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  String? _inputError;

  @override
  void dispose() { _latCtrl.dispose(); _lonCtrl.dispose(); _cityCtrl.dispose(); super.dispose(); }

  void _searchCity([String? name]) {
    final q = (name ?? _cityCtrl.text).trim();
    if (q.isEmpty || widget.state.citySearchLoading) return;
    widget.state.searchCity(q);
  }

  void _pin() {
    final lat = double.tryParse(_latCtrl.text.trim().replaceAll(',', '.'));
    final lon = double.tryParse(_lonCtrl.text.trim().replaceAll(',', '.'));
    if (lat == null || lon == null || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
      setState(() => _inputError = 'קואורדינטות לא תקינות');
      return;
    }
    setState(() => _inputError = null);
    widget.state.pinCoordinate(lat, lon);
    _latCtrl.clear();
    _lonCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final cs = widget.cs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Device GPS button
        FilledButton.tonalIcon(
          onPressed: state.locationLoading ? null : () async {
            final p = await state.goToMyLocation(); // מחכה לתוצאה כדי להציג אותה בשדות למטה
            if (p == null || !mounted) return; // כישלון (שגיאה כבר מוצגת בנפרד), או ה-widget הוסר בזמן ההמתנה
            setState(() {
              _latCtrl.text = p.latitude.toStringAsFixed(6);  // מציג את קו הרוחב שאותר בשדה LAT
              _lonCtrl.text = p.longitude.toStringAsFixed(6); // מציג את קו האורך שאותר בשדה LON
            });
          },
          icon: state.locationLoading
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.my_location, size: 16),
          label: Text(state.locationLoading ? 'מאתר...' : 'מיקום עצמי', style: const TextStyle(fontSize: 12)),
          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, minimumSize: const Size.fromHeight(44)), // F-026
        ),
        if (state.locationError != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(state.locationError!, style: TextStyle(color: cs.error, fontSize: 10), maxLines: 2),
          ),
        const SizedBox(height: 8),
        // Manual coordinate input
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: _latCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            decoration: InputDecoration(
              labelText: 'LAT',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
            ),
            style: const TextStyle(fontSize: 12),
            onSubmitted: (_) => _pin(),
          ),
        ),
        const SizedBox(height: 6),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: _lonCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            decoration: InputDecoration(
              labelText: 'LON',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
            ),
            style: const TextStyle(fontSize: 12),
            onSubmitted: (_) => _pin(),
          ),
        ),
        if (_inputError != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(_inputError!, style: TextStyle(color: cs.error, fontSize: 10)),
          ),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: FilledButton.tonal(
              onPressed: _pin,
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, minimumSize: const Size.fromHeight(32)),
              child: const Text('דקור נ.צ', style: TextStyle(fontSize: 12)),
            ),
          ),
          if (state.pinnedPoints.isNotEmpty) ...[
            const SizedBox(width: 6),
            TextButton(
              onPressed: state.clearPinnedPoints,
              style: TextButton.styleFrom(foregroundColor: cs.error, visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
              child: const Text('נקה', style: TextStyle(fontSize: 11)),
            ),
          ],
        ]),
        if (state.pinnedPoints.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('${state.pinnedPoints.length} סיכות', style: TextStyle(fontSize: 10, color: cs.outline)),
          ),
        const Divider(height: 20),
        _SectionLabel('חיפוש עיר', cs),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _cityCtrl,
              decoration: InputDecoration(
                hintText: 'שם עיר',
                hintStyle: TextStyle(fontSize: 11, color: cs.outline),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
              ),
              style: const TextStyle(fontSize: 12),
              onSubmitted: (_) => _searchCity(),
            ),
          ),
          const SizedBox(width: 6),
          FilledButton.tonal(
            onPressed: state.citySearchLoading ? null : () => _searchCity(),
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              minimumSize: const Size(48, 44), // F-026: שטח-מגע ≥44 (WCAG 2.5.5)
              padding: EdgeInsets.zero,
            ),
            child: state.citySearchLoading
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.search, size: 18),
          ),
        ]),
        if (state.citySearchError != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(state.citySearchError!, style: TextStyle(color: cs.error, fontSize: 10), maxLines: 2),
          ),
        if (state.cityBounds != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Expanded(child: Text('גבולות העיר מוצגים על המפה', style: TextStyle(fontSize: 10, color: cs.outline))),
              TextButton(
                onPressed: state.clearCitySearch,
                style: TextButton.styleFrom(foregroundColor: cs.error, visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
                child: const Text('נקה', style: TextStyle(fontSize: 11)),
              ),
            ]),
          ),
        if (state.citySearchHistory.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6, runSpacing: 4,
            children: state.citySearchHistory.map((c) => ActionChip(
              label: Text(c, style: const TextStyle(fontSize: 10)),
              visualDensity: VisualDensity.compact,
              onPressed: () => _searchCity(c),
            )).toList(),
          ),
        ],
      ],
    );
  }
}

// ── Bottom Sheet Panels ──────────────────────────────────────────────────────

Widget _sheetHandle(ColorScheme cs) => Center(
  child: Container(
    margin: const EdgeInsets.only(top: 8, bottom: 12),
    width: 40, height: 4,
    decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(2)),
  ),
);

class LayersPanel extends StatelessWidget {
  const LayersPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<MapState>();
    final cs = Theme.of(context).colorScheme;
    // גובה מוגבל במפורש + SingleChildScrollView (לא ListView(shrinkWrap:true)) — אותה תבנית
    // שתוקנה ב-LocationPanel/FlightPanel: ListView+shrinkWrap לא נתן גלילה אמיתית בפועל,
    // ופריטים בסוף הרשימה (כמו "אזורי תיאום") ננעלו מתחת לפס הניווט הקבוע ולא ניתן היה לגלול אליהם.
    final bottomInset = MediaQuery.of(context).padding.bottom + MediaQuery.of(context).viewInsets.bottom;
    final maxH = MediaQuery.of(context).size.height * 0.85;
    return Directionality(
      textDirection: TextDirection.rtl,
      // Column חיצוני — הכותרת (ידית גרירה + כפתור סגירה) יושבת מחוץ ל-SingleChildScrollView בכוונה.
      // כשהיא הייתה בתוך אזור הגלילה, גרירה למטה על הפאנל "נבלעה" ע"י מחוות הגלילה הפנימית
      // במקום להיתפס כמחוות סגירת ה-bottom sheet — לכן גרירה למטה לא סגרה את התפריט.
      child: Column(
        mainAxisSize: MainAxisSize.min, // הפאנל תופס רק את הגובה הדרוש לו, לא את כל המסך
        children: [
          Stack(
            alignment: Alignment.center, // ידית הגרירה נשארת ממורכזת כרגיל
            children: [
              _sheetHandle(cs), // ידית הגרירה החזותית — לא תלויה יותר בהצלחת מחוות הגרירה
              Positioned(
                left: 4, // מיקום כפתור הסגירה בפינה — קבוע, לא תלוי בגלילה
                top: 2,
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(), // סגירה מפורשת של ה-bottom sheet, בלי תלות בגרירה
                  icon: Icon(Icons.close, size: 20, color: cs.onSurfaceVariant), // אייקון X ברור לסגירה
                  visualDensity: VisualDensity.compact, // כפתור קטן וצפוף, לא תופס הרבה מקום בכותרת
                  tooltip: 'סגור', // הסבר נגישות לכפתור הסגירה
                ),
              ),
            ],
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH), // מגביל את גובה אזור הגלילה, לא של הכותרת הקבועה
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bottomInset), // ריפוד תחתון נוסף כדי שהפריט האחרון לא ייחסם ע"י פס הניווט
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
          _SectionLabel('שכבת רקע', cs),
          const SizedBox(height: 8),
          _TileSelector(state: state),
          const Divider(height: 24),
          _SectionLabel('גבהים', cs),
          if (state.selectionStart == null || state.selectionEnd == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Icon(Icons.info_outline, size: 12, color: cs.outline),
                const SizedBox(width: 4),
                Expanded(child: Text('לחץ 🔲 ובחר אזור על המפה', style: TextStyle(fontSize: 10, color: cs.outline))),
              ]),
            ),
          const SizedBox(height: 2),
          _ActionBtn(
            label: state.elevLoading ? 'טוען...' : 'טען גבהים',
            icon: Icons.terrain,
            enabled: !state.elevLoading && state.selectionStart != null && state.selectionEnd != null,
            active: state.activeLayer == LayerType.elevation,
            onTap: state.loadElevation,
            cs: cs,
          ),
          if (state.elevError != null) _ErrText(state.elevError!, cs),
          if (state.elevPoints.isNotEmpty) ...[
            const SizedBox(height: 6),
            _ModeRow(selected: state.elevMode, onChanged: state.setElevMode, cs: cs),
            TextButton.icon(
              onPressed: state.clearElevation,
              icon: const Icon(Icons.clear, size: 14),
              label: const Text('נקה גבהים'),
              style: TextButton.styleFrom(foregroundColor: cs.error, visualDensity: VisualDensity.compact),
            ),
          ],
          const Divider(height: 24),
          _SectionLabel('טמפרטורות', cs),
          const SizedBox(height: 2),
          _ActionBtn(
            label: state.tempLoading ? 'טוען...' : 'טען טמפרטורות',
            icon: Icons.thermostat,
            enabled: !state.tempLoading && state.selectionStart != null && state.selectionEnd != null,
            active: state.activeLayer == LayerType.temperature,
            onTap: state.loadTemperature,
            cs: cs,
          ),
          if (state.tempError != null) _ErrText(state.tempError!, cs),
          if (state.tempPoints.isNotEmpty) ...[
            const SizedBox(height: 6),
            _ModeRow(selected: state.tempMode, onChanged: state.setTempMode, cs: cs),
            TextButton.icon(
              onPressed: state.clearTemperature,
              icon: const Icon(Icons.clear, size: 14),
              label: const Text('נקה טמפרטורות'),
              style: TextButton.styleFrom(foregroundColor: cs.error, visualDensity: VisualDensity.compact),
            ),
          ],
          const Divider(height: 24),
          _SectionLabel('חום ידני', cs),
          const SizedBox(height: 2),
          Row(children: [
            Icon(Icons.info_outline, size: 12, color: cs.outline),
            const SizedBox(width: 4),
            Expanded(child: Text('הפעל 🔥 בסרגל העליון והקש על המפה להוספת נקודות', style: TextStyle(fontSize: 10, color: cs.outline))),
          ]),
          if (state.manualHeatPoints.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: Text('${state.manualHeatPoints.length} נקודות חום', style: TextStyle(fontSize: 11, color: cs.onSurface))),
              TextButton.icon(
                onPressed: state.clearManualHeatPoints,
                icon: const Icon(Icons.clear, size: 14),
                label: const Text('נקה'),
                style: TextButton.styleFrom(foregroundColor: cs.error, visualDensity: VisualDensity.compact),
              ),
            ]),
          ],
          if (state.selectionStart != null) ...[
            const Divider(height: 20),
            TextButton.icon(
              onPressed: state.clearSelection,
              icon: const Icon(Icons.crop_free, size: 14),
              label: const Text('נקה בחירה'),
              style: TextButton.styleFrom(foregroundColor: cs.outline, visualDensity: VisualDensity.compact),
            ),
          ],
          const Divider(height: 24),
          _SectionLabel('אזורי פעילות טיסה (NOTAM)', cs),
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.info_outline, size: 12, color: cs.outline),
            const SizedBox(width: 4),
            Expanded(
              child: Text('אזור פעילות/הגבלה מוכרזת — להימנעות, לא לטיסה חופשית. אפשר לסמן כמה קטגוריות',
                  style: TextStyle(fontSize: 10, color: cs.outline)),
            ),
          ]),
          const SizedBox(height: 6),
          // תיבת סימון לכל קטגוריה — אפשר להפעיל כמה בו-זמנית (בניגוד לכפתור בודד קודם).
          // הטעינה הראשונה מהשרת חד-פעמית ומשותפת לכל 7 הקטגוריות (ר' toggleNotamCategory)
          for (final cat in kNotamCategories)
            CheckboxListTile(
              value: state.activeNotamCategories.contains(cat.id),
              onChanged: state.uasNotamLoading ? null : (_) => state.toggleNotamCategory(cat.id),
              activeColor: Color(cat.color),
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(cat.label, style: TextStyle(fontSize: 12, color: cs.onSurface)),
            ),
          if (state.uasNotamLoading) ...[
            const SizedBox(height: 4),
            Row(children: [
              const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 8),
              Text('טוען נתוני NOTAM...', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
            ]),
          ],
          if (state.uasNotamError != null) _ErrText(state.uasNotamError!, cs),
          if (state.uasNotamLoaded && state.uasNotamUnclassified > 0) // FR-D-322: מוצג רק אחרי טעינה ורק אם יש פריטים שלא סווגו
            Text('${state.uasNotamUnclassified} פריטי NOTAM לא סווגו לאף קטגוריה ולכן לא מוצגים', // FR-D-322: אותו נוסח כמו בשולחן העבודה
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)), // FR-D-322: טקסט קטן ומשני, לא הודעת שגיאה
          if (state.uasNotamZones.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: Text('${state.uasNotamZones.length} אזורים נטענו',
                    style: TextStyle(fontSize: 11, color: cs.onSurface)),
              ),
              TextButton.icon(
                onPressed: state.clearUasNotamCache,
                icon: const Icon(Icons.refresh, size: 14),
                label: const Text('רענן'),
                style: TextButton.styleFrom(foregroundColor: cs.outline, visualDensity: VisualDensity.compact),
              ),
            ]),
          ],
          const Divider(height: 24),
          _SectionLabel('אזורי תיאום כטב"ם', cs),
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.info_outline, size: 12, color: cs.outline),
            const SizedBox(width: 4),
            Expanded(
              child: Text('אזור לתיאום אפשרי — לא אזור טיסה חופשית. נדרש אישור נת"א מראש לכל שימוש',
                  style: TextStyle(fontSize: 10, color: cs.outline)),
            ),
          ]),
          const SizedBox(height: 6),
          _ActionBtn(
            label: state.uasCoordActive ? 'הסתר שכבה' : 'הצג אזורי תיאום',
            icon: Icons.shield_outlined,
            enabled: true,
            active: state.uasCoordActive,
            onTap: state.toggleUasCoordZonesLayer,
            cs: cs,
          ),
          const Divider(height: 24),
          _SectionLabel('גבולות CTR שדות תעופה', cs),
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.info_outline, size: 12, color: cs.outline),
            const SizedBox(width: 4),
            Expanded(
              child: Text('גבול המרחב המבוקר הקבוע של השדה, ממקור AIP רשמי — לא נגזר מהודעות NOTAM',
                  style: TextStyle(fontSize: 10, color: cs.outline)),
            ),
          ]),
          const SizedBox(height: 6),
          _ActionBtn(
            label: state.airportCtrActive ? 'הסתר שכבה' : 'הצג גבולות CTR',
            icon: Icons.flight_takeoff,
            enabled: true,
            active: state.airportCtrActive,
            onTap: state.toggleAirportCtrLayer,
            cs: cs,
          ),
          const Divider(height: 24), // מפריד לפני מקטע "אודות" (ביקורת רישוי)
          _ActionBtn(
            label: '📖 מדריך הפעלה', // מדריך ההפעלה המוטמע ב-APK — שלבי הפעלה לכל תהליך
            icon: Icons.menu_book_outlined, // אייקון ספר
            enabled: true, // תמיד זמין (לא תלוי ברשת — הקובץ בתוך האפליקציה)
            active: false, // לא כפתור מצב
            onTap: () => openUserGuide(context), // פותח את מסך המדריך (lib/screens/user_guide_screen.dart)
            cs: cs, // ערכת הצבעים של הפאנל
          ),
          const SizedBox(height: 6), // רווח בין שני הכפתורים
          _ActionBtn(
            label: 'אודות ורישיונות', // כפתור אודות: הודעת זכויות + רשימת רישיונות צד-שלישי
            icon: Icons.info_outline, // אייקון מידע
            enabled: true, // תמיד זמין
            active: false, // לא כפתור מצב
            onTap: () => showAppAbout(context), // פותח את דיאלוג האודות (lib/legal/about.dart)
            cs: cs, // ערכת הצבעים של הפאנל
          ),
        ],
        ), // סגירת ה-Column הפנימי (תוכן הפאנל בתוך אזור הגלילה)
        ), // סגירת SingleChildScrollView
        ), // סגירת ConstrainedBox
        ], // סגירת רשימת ה-children של ה-Column החיצוני (כותרת קבועה + אזור גלילה)
      ), // סגירת ה-Column החיצוני
    );
  }
}

class LocationPanel extends StatelessWidget {
  const LocationPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<MapState>();
    final cs = Theme.of(context).colorScheme;
    // ריפוד תחתון חייב לכלול גם את פס הניווט הקבוע (padding.bottom) וגם את המקלדת
    // (viewInsets.bottom) — לא רק את המקלדת כמו קודם. זו אותה בעיה שתוקנה ב-LayersPanel:
    // ב-useSafeArea של showModalBottomSheet יש הגנה אמינה רק על החלק העליון (status bar),
    // לא על פס הניווט התחתון בפועל במכשירים כמו סמסונג.
    final bottomInset = MediaQuery.of(context).padding.bottom + MediaQuery.of(context).viewInsets.bottom;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: SingleChildScrollView( // מגן גם מ-overflow אם המקלדת פתוחה ותוכן ההיסטוריה ארוך
          padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sheetHandle(cs),
              _SectionLabel('מיקום', cs),
              const SizedBox(height: 8),
              _LocationSection(state: state, cs: cs),
            ],
          ),
        ),
      ),
    );
  }
}

class FlightPanel extends StatelessWidget {
  const FlightPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<MapState>();
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).padding.bottom + MediaQuery.of(context).viewInsets.bottom;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sheetHandle(cs),
              _SectionLabel('מסלול טיסה', cs),
              const SizedBox(height: 8),
              _FlightSearch(state: state, cs: cs),
            ],
          ),
        ),
      ),
    );
  }
}

class _TileSelector extends StatelessWidget {
  const _TileSelector({required this.state});
  final MapState state;

  static const _layers = [
    (label: 'OSM רגיל',    url: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',                                                                       attr: '© OpenStreetMap contributors'),
    (label: 'ESRI לוויין', url: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',                          attr: 'Source: Esri, Vantor, Earthstar Geographics, and the GIS User Community'), // נוסח הייחוס הרשמי של Esri (ביקורת רישוי)
    (label: 'CartoDB כהה', url: 'https://cartodb-basemaps-a.global.ssl.fastly.net/dark_all/{z}/{x}/{y}.png',                                              attr: '© CARTO, © OpenStreetMap contributors'), // CARTO דורש קרדיט CARTO + OSM (ביקורת רישוי)
  ];

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    decoration: InputDecoration(
      labelText: 'רקע',
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
    ),
    value: state.tileUrl,
    isExpanded: true,
    items: _layers.map((l) => DropdownMenuItem(value: l.url, child: Text(l.label, style: const TextStyle(fontSize: 12)))).toList(),
    onChanged: (url) {
      if (url == null) return;
      final l = _layers.firstWhere((x) => x.url == url);
      state.setTileLayer(url: l.url, attribution: l.attr);
    },
  );
}
