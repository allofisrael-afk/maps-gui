// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
// T25 (F-057): בדיקות יחידה ללוגיקה החדשה באנדרואיד — בלי מכשיר ובלי Python: מפענח המדריך, מגבלות קו הראייה,
// ובקר "מאזור לאזור" (ציור, סינון, דילול, צביעה ישנה). הרצה: flutter test (מתוך maps-gui-android-src).
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:maps_gui_android/screens/user_guide_screen.dart';
import 'package:maps_gui_android/state/area_fire_controller.dart';
import 'package:maps_gui_android/state/map_state.dart';
import 'package:maps_gui_android/state/radar_track_controller.dart'; // FR-D-309: בדיקות מעקב במקביל
import 'package:maps_gui_android/widgets/radar_track_layers.dart';
import 'package:maps_gui_android/widgets/scroll_pane.dart';
import 'package:maps_gui_android/legal/about.dart'; // FR-D-314: מה חדש במסך אודות
import 'package:maps_gui_android/version.dart'; // FR-D-314: הגרסה // FR-D-313: פס גלילה גלוי
import 'package:flutter/material.dart'; // FR-D-313: בדיקת ווידג'ט // FR-D-308: גזרות המכ"מים המוצבים
import 'package:maps_gui_android/models/route_point.dart'; // FR-D-304: מסלול מתוכנן בבדיקות
import 'package:shared_preferences/shared_preferences.dart'; // FR-D-304: MapState טוען היסטוריה — אחסון מדומה

void main() {
  group('MarkdownLite — מפענח המדריך המוטמע', () {
    const md = '# כותרת ראשית\n\nפסקה ראשונה\nהמשך הפסקה\n\n## משנה\n\n| א | ב |\n|---|---|\n| 1 | 2 |\n| 3 | 4 |\n\n> ציטוט\n\n- פריט\n  - פריט פנימי\n1. ממוספר\n\n---\n'; // כל הסוגים
    final blocks = MarkdownLite.parse(md); // הפענוח
    final kinds = blocks.map((b) => b.runtimeType.toString()).toList(); // סוגי הבלוקים
    test('כל סוגי הבלוקים מזוהים', () {
      expect(kinds.where((k) => k.contains('Heading')).length, 2); // שתי כותרות
      expect(kinds.where((k) => k.contains('Table')).length, 1); // טבלה אחת
      expect(kinds.where((k) => k.contains('Quote')).length, 1); // ציטוט
      expect(kinds.where((k) => k.contains('Item')).length, 3); // שלושה פריטים
      expect(kinds.where((k) => k.contains('Rule')).length, 1); // קו מפריד
      expect(kinds.where((k) => k.contains('Para')).length, 1); // פסקה אחת (שתי שורות מאוחדות)
    });
    test('שורת ההפרדה של הטבלה לא נספרת כשורה', () {
      final t = blocks.firstWhere((b) => b.runtimeType.toString().contains('Table')); // הטבלה
      expect((t as dynamic).rows.length, 3); // כותרת + 2 שורות
    });
    test('קובץ עם CRLF מפוענח כמו LF', () {
      expect(MarkdownLite.parse(md.replaceAll('\n', '\r\n')).length, blocks.length); // אותו מספר בלוקים
    });
  });

  group('MapState.losLimitsText / inSector — מגבלות קו הראייה (FR-D-288/290)', () {
    final obs = const LatLng(31.25, 34.80), north = const LatLng(31.35, 34.80); // יעד צפונה
    test('ידני בלי גזרה ובלי תוספת → אין שורה', () {
      expect(MapState.losLimitsText(null, obs, north, 11, 300, 300), isNull); // null
    });
    test('גזרה 300→60 דרך צפון: יעד צפוני בגזרה, דרומי מחוץ', () {
      expect(MapState.losLimitsText(null, obs, north, 11, 300, 300, 300, 60), contains('בגזרה ✔')); // בפנים
      expect(MapState.losLimitsText(null, obs, const LatLng(31.15, 34.80), 11, 300, 300, 300, 60), contains('מחוץ לגזרה')); // בחוץ
    });
    test('inSector: עטיפה דרך צפון וגזרה רגילה', () {
      expect(MapState.inSector(10, 300, 60), isTrue); // דרך צפון
      expect(MapState.inSector(180, 300, 60), isFalse); // דרום
      expect(MapState.inSector(90, 45, 135), isTrue); // רגילה
    });
    test('מכ"ם: טווח ועילוי בשדה', () {
      final r = {'label': 'R', 'antenna': 'generic', 'boresight': 0.0, 'maxScan': 60.0, 'range': 20.0, 'minRange': 0.5, 'vc': 5.0, 'vw': 30.0}; // מכ"ם
      final txt = MapState.losLimitsText(r, obs, north, 11, 305, 1300)!; // יעד גבוה
      expect(txt, contains('בטווח ✔')); // בטווח
      expect(txt, contains('בשדה ✔')); // בשדה האנכי
      expect(MapState.losLimitsText(r, obs, north, 30, 305, 1300)!, contains('מעבר לטווח')); // מעבר לטווח
    });
  });

  group('AreaFireController — ירי מאזור לאזור (A6)', () {
    test('הקשה בלי ציור לא נלכדת (לא מפריעה לכלים אחרים)', () {
      final c = AreaFireController(); // בקר
      expect(c.handleMapTap(const LatLng(31, 34)), isFalse); // לא שלנו
    });
    test('מלבן: שתי הקשות → אזור של 4 פינות, והציור נגמר', () {
      final c = AreaFireController()..startDraw('launch', 'rect'); // ציור
      expect(c.handleMapTap(const LatLng(31.0, 34.0)), isTrue); // פינה ראשונה
      c.handleMapTap(const LatLng(31.1, 34.2)); // פינה נגדית
      expect(c.areas.length, 1); // אזור אחד
      expect(c.areas.first.points.length, 4); // ארבע פינות
      expect(c.areas.first.kind, 'launch'); // סוג
      expect(c.drawing, isFalse); // הציור הסתיים
    });
    test('מצולע: פחות מ-3 נקודות נדחה, 3 נקודות מתקבלות', () {
      final c = AreaFireController()..startDraw('target', 'poly'); // ציור
      c.handleMapTap(const LatLng(31.0, 34.0)); c.handleMapTap(const LatLng(31.0, 34.1)); // שתי נקודות
      expect(c.finishDraw(), isNotNull); // שגיאה
      c.handleMapTap(const LatLng(31.1, 34.1)); // שלישית
      expect(c.finishDraw(), isNull); // תקין
      expect(c.areas.single.name, 'מטרה 1'); // מספור לפי סוג
    });
    AreaFireController withResult() { // בקר עם תוצאה מזויפת: 3 מסלולים
      final c = AreaFireController(); // בקר
      List path() => List.generate(21, (k) => [31.0 + k * 0.001, 34.0, 300.0]); // 21 נקודות
      final rn = AfRun(1, 'בדיקה')..status = 'done'; c.runs.add(rn); c.cur = rn; // FR-D-310: התוצאה שייכת לחישוב הנבחר
      rn.result = {'rows': [
        {'group': 'low', 'la': 0, 'ta': 0, 'path': path()},
        {'group': 'high', 'la': 0, 'ta': 1, 'path': path()},
        {'group': 'low', 'la': 1, 'ta': 1, 'path': path()},
      ], 'summary': {'pairs_feasible': 3, 'pairs': 3, 'trajectories_feasible': 3, 'trajectories_checked': 3, 'rejected': {}}}; // סיכום מינימלי
      return c;
    }
    test('סינון לפי ענף, אזור שיגור ואזור מטרה', () {
      final c = withResult(); // בקר
      expect(c.filtered(), [0, 1, 2]); // הכול
      c.fBranch = 'low'; expect(c.filtered(), [0, 2]); // נמוך
      c.fBranch = 'all'; c.fLaunch = 1; expect(c.filtered(), [2]); // אזור שיגור 1
      c.fLaunch = -1; c.fTarget = 1; expect(c.filtered(), [1, 2]); // אזור מטרה 1
    });
    test('"רק לא נצפים" לפי המסיכות', () {
      final c = withResult()..fUnseen = true; // בקר
      c.cur!.vis = {'masks': [List.filled(21, 0), [1, ...List.filled(20, 0)], List.filled(21, 0)]}; // השני נצפה בנקודה אחת
      expect(c.filtered(), [0, 2]); // רק לא נצפים
    });
    test('דילול שווה מעל התקרה', () {
      final c = AreaFireController(); // בקר
      final idx = List.generate(5000, (i) => i); // 5000 מסלולים
      final t = c.thinned(idx); // מדולל
      expect(t.length, AreaFireController.maxDraw); // בדיוק התקרה
      expect(t.first, 0); // מתחיל בראשון
      expect(c.thinned([1, 2, 3]), [1, 2, 3]); // מתחת לתקרה — בלי שינוי
    });
    test('צביעה ישנה: שינוי במכ"ם המוצב משנה את החתימה', () {
      final c = withResult(); // בקר
      final sites = [{'name': 'R', 'params': {'lat': 31.0, 'lon': 34.0, 'range_km': 50}}]; // מכ"ם
      c.cur!.visSig = AreaFireController.sitesSig(sites); // צביעה עדכנית
      expect(c.isStale(sites), isFalse); // לא ישנה
      final moved = [{'name': 'R', 'params': {'lat': 31.1, 'lon': 34.0, 'range_km': 50}}]; // הוזז
      expect(c.isStale(moved), isTrue); // ישנה
    });
    test('FR-D-310: בדיקה מלאה — "נצפה" = מזוהה (קוד 3+), עם ביטי המכ"מים; ומפתחות הצבע', () {
      final c = withResult()..fUnseen = true; // בקר
      c.cur!.vis = {'mode': 'full', 'track_mode': 'track', 'states': [List.filled(21, 2), [5, ...List.filled(20, 0)], List.filled(21, 1)], // עיוור / מעקב בנקודה / חסום
          'rows': [{'by': 0}, {'by': 2}, {'by': 0}]};
      expect(c.isFull, isTrue); // בדיקה מלאה
      expect(c.mask(1)!.first, 2); // ביט המכ"ם השני
      expect(c.mask(0)!.every((x) => x == 0), isTrue); // עיוור לדופלר = לא נצפה
      expect(c.filtered(), [0, 2]); // רק לא נצפים
      expect(AreaFireController.codeKey(3, true), 'detected_untracked'); // מזוהה במצב מעקב
      expect(AreaFireController.codeKey(3, false), 'detected'); // מזוהה במצב גילוי
      expect(AreaFireController.codeKey(2, true), 'doppler_blind'); // עיוור
    });
    test('FR-D-310: כמה חישובים — ביטול אחד לא נוגע באחרים; הסרת הנבחר בוחרת את האחרון עם תוצאה', () {
      final c = withResult(); // בקר — חישוב 1 עם תוצאה, נבחר
      final b = AfRun(2, 'רץ'); c.runs.add(b); // רץ
      final d = AfRun(3, 'עוד')..status = 'done'..result = {'rows': [], 'summary': {'pairs_feasible': 0, 'pairs': 0, 'trajectories_feasible': 0, 'trajectories_checked': 0, 'rejected': {}}}; c.runs.add(d); // הסתיים
      expect(c.running, isTrue); // b רץ
      c.cancelRun(b); // ביטול b
      expect(b.status, 'cancelled'); expect(c.running, isFalse); // רק הוא
      final first = c.cur; c.selectRun(d); c.removeRun(d); // בחירה והסרה
      expect(c.cur, first); // האחרון עם תוצאה
    });
    test('fmtTime: שניות, דקות, שעות', () {
      expect(AreaFireController.fmtTime(30), "30 שנ'"); // שניות
      expect(AreaFireController.fmtTime(600), "10 דק'"); // דקות
      expect(AreaFireController.fmtTime(7200), '2.0 שעות'); // שעות
    });
  });

  group('MapState — דופלר בגבהים (FR-D-304, אנדרואיד)', () {
    TestWidgetsFlutterBinding.ensureInitialized(); // נדרש ל-SharedPreferences
    SharedPreferences.setMockInitialValues({}); // אחסון מדומה
    test('גבהים: כמה ערכים, יחידות א"ר, MSL; ריק = 0 AGL; ערך שגוי = שגיאה', () {
      final s = MapState(); // המצב
      s.radarTgtHeightsText = '32, 12 10'; s.radarTgtUnit = 'kft'; s.radarTgtRef = 'msl'; // שלושה גבהים
      final hs = s.radarTargetHeights()!; // הפענוח
      expect(hs.length, 3); // שלושה
      expect(hs[0].m, closeTo(9753.6, 0.01)); // מטרים
      expect(hs[0].msl, isTrue); // MSL
      expect(hs[0].txt, '32 א"ר MSL'); // תיאור לשם החישוב
      s.radarTgtHeightsText = ''; s.radarTgtUnit = 'm'; s.radarTgtRef = 'agl'; // ריק
      expect(s.radarTargetHeights()!.single.m, 0.0); // מטרה על הקרקע — כמו קודם
      s.radarTgtHeightsText = '32, abc'; // שגוי
      expect(s.radarTargetHeights(), isNull); // שגיאה
      expect(s.radarError, contains('abc')); // עם הסבר
    });
    test('כיוון מהמסלול המתוכנן: הכיוון הכללי נכתב לשדה; מסלול סגור — הודעה', () {
      final s = MapState(); // המצב
      s.customRoutePoints = [const RoutePoint(lat: 31.0, lng: 35.0), const RoutePoint(lat: 31.5, lng: 35.0)]; // צפונה
      s.radarHdgSrc = 'custom'; // מהמסלול
      final h = s.radarHeadingFromSource()!; // הכיוון
      expect(h.deg, anyOf(0.0, 360.0)); // צפון
      expect(s.radarTargetHeadingDeg, h.deg); // נכתב לשדה
      expect(h.src, contains('מסלול מתוכנן')); // המקור בשם
      s.customRoutePoints = [const RoutePoint(lat: 31.0, lng: 35.0), const RoutePoint(lat: 31.5, lng: 35.2), const RoutePoint(lat: 31.0001, lng: 35.0001)]; // סגור
      expect(s.radarHeadingFromSource(), isNull); // אין כיוון כללי
      expect(s.radarError, contains('סגור')); // הסבר
    });
  });

  group('רדיוס ראייה — כמה חישובים במקביל (FR-D-309)', () {
    test('ביטול אחד לא נוגע באחרים; הסרת הנבחר בוחרת את האחרון שהסתיים', () {
      SharedPreferences.setMockInitialValues({}); // אחסון מדומה
      final s = MapState(); // המצב
      final a = DopplerRun(n: 1, kind: 'radial', label: 'a')..status = 'done'; // הסתיים
      final b = DopplerRun(n: 2, kind: 'radial', label: 'b'); // רץ
      final c = DopplerRun(n: 3, kind: 'radial', label: 'c')..status = 'done'; // הסתיים
      s.radialRuns.addAll([a, b, c]); // לרשימה
      expect(s.radialLosLoading, isTrue); // b רץ
      s.cancelRadialRun(b); // ביטול b בלבד
      expect(b.status, 'cancelled'); expect(a.status, 'done'); expect(s.radialLosLoading, isFalse); // האחרים לא נפגעו
      s.selectRadialRun(c); s.removeRadialRun(c); // הסרת הנבחר
      expect(s.radialSel, a); // האחרון שהסתיים נבחר במקומו
      s.setRadialLosObserver(const LatLng(31.7, 35.0)); // הצבת משקיף חדש
      expect(s.radialRuns.length, 2); // לא מחקה חישובים
    });
  });

  group('בדיקת מעקב — כמה בדיקות במקביל (FR-D-309)', () {
    test('ביטול אחת לא נוגע באחרות; הסרת הנבחרת בוחרת את האחרונה עם תוצאה', () {
      final c = RadarTrackController(); // הבקר
      Map<String, dynamic> res() => {'points': [], 'summary': {'detected_any': true, 'coverage_pct': 50, 'duration_s': 10, 'reason_seconds': {'ok': 5}}, // תוצאה מינימלית לסיכום
          'terrain': {'cells': 1, 'missing': 0}};
      final a = TrackRun(1)..status = 'done'..result = res()..opts = {'source': 'fr24'}; // הסתיימה
      final b = TrackRun(2); // רצה
      final d = TrackRun(3)..status = 'done'..result = res()..opts = {'source': 'ballistic'}; // הסתיימה
      c.runs.addAll([a, b, d]); // לרשימה
      expect(c.running, isTrue); // b רצה
      c.cancelRun(b); // ביטול b בלבד
      expect(b.status, 'cancelled'); expect(c.running, isFalse); // האחרות לא נפגעו
      c.sel = d; c.removeRun(d); // הסרת הנבחרת
      expect(c.sel, a); expect(c.result, same(a.result)); // האחרונה עם תוצאה נבחרה במקומה
      c.setBallistic(path: [{'t': 0, 'lat': 31.0, 'lon': 35.0}]); // מסלול בליסטי חדש
      expect(c.runs.contains(a), isTrue); // בדיקה ממקור אחר נשארת
    });
  });

  group('מה חדש במסך אודות (FR-D-314)', () {
    test('הכותרת תואמת לגרסת האפליקציה, והרשימה לא ריקה', () {
      expect(kWhatsNewTitle, contains(kAppVersion)); // עדכון גרסה בלי עדכון "מה חדש" — נכשל כאן
      expect(kWhatsNew.split(String.fromCharCode(10)).length, greaterThanOrEqualTo(5)); // כמה שורות
    });
  });

  group('פס גלילה בתפריטי הכלים (FR-D-313)', () {
    testWidgets('תוכן ארוך בגובה מוגבל: יש פס גלילה גלוי, וגלילה חושפת את הפרמטר האחרון', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: Center(child: SizedBox(height: 200, width: 200, // אזור קטן
          child: ScrollPane(child: Column(children: [for (var i = 0; i < 30; i++) SizedBox(height: 40, child: Text('פרמטר $i'))]))))))); // 30 שורות
      final bar = tester.widget<Scrollbar>(find.byType(Scrollbar)); // הפס
      expect(bar.thumbVisibility, isTrue); // גלוי תמיד
      expect(bar.interactive, isTrue); // ניתן לגרירה
      expect(find.text('פרמטר 29').hitTestable(), findsNothing); // האחרון מוסתר בהתחלה
      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -2000)); await tester.pumpAndSettle(); // גלילה למטה
      expect(find.text('פרמטר 29').hitTestable(), findsOneWidget); // האחרון נראה
    });
  });

  group('גזרות המכ"מים המוצבים (FR-D-308)', () {
    test('רוחב הגזרה: מעבר דרך 0°, ו-0 = מעגל מלא', () {
      expect(rsSectorSpan(300, 60), 120); // 300°→60° דרך הצפון
      expect(rsSectorSpan(0, 360), 0); // 360° = מעגל מלא
    });
    test('פוליגון: פרוסה מתחילה במכ"ם, מעגל מלא בלי מרכז, ובלי טווח — כלום', () {
      const c = LatLng(31.732, 37.0514); // נקודת המכ"ם מהבחינה
      final slice = rsSectorPoly(c, 300, 60, 100)!; // פרוסה של 120°
      expect(slice.first, c); // מתחילה במכ"ם
      expect(const Distance().as(LengthUnit.Kilometer, c, slice[1]), closeTo(100, 1)); // הקשת ברדיוס הטווח
      final full = rsSectorPoly(c, 0, 360, 50)!; // מעגל מלא
      expect(full.contains(c), isFalse); // בלי המרכז
      expect(rsSectorPoly(c, 0, 90, 0), isNull); // בלי טווח
    });
  });
}
