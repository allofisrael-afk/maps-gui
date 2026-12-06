# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
"""שלב 3: איחוד כל תוצאות ההרצה לטבלאות של test-report.md.
1. כותב את results/D_e2e.json ואת results/E_android.json, מתוך מה שנצפה בהרצה (הלוג וצילומי המסך).
2. ממפה כל רשומה לקבוצת קטגוריות (לפי process ו-category), ומדפיס טבלת הצלחה לכל קבוצה ולכל הרצה.
3. כותב נספח מלא, test-report-full.md, עם כל הבדיקות. אחוז ההצלחה מחושב רק מתוך הבדיקות שהוכרעו (עבר/נכשל)."""
import collections  # ספירות
import glob  # קבצי התוצאות
import json  # קריאה וכתיבה
import os  # נתיבים
import sys  # פלט

sys.stdout.reconfigure(encoding="utf-8")  # פלט עברי
HERE = os.path.dirname(os.path.abspath(__file__))  # docs/manual/tests
RES = os.path.join(HERE, "results")  # תיקיית התוצאות


def r(id_, process, category, inp, expected, actual, verdict, source, note=""):  # רשומה בפורמט המשותף
    return dict(id=id_, process=process, category=category, kind="e2e", input=inp, expected=expected,
                actual=actual, verdict=verdict, source=source, note=note)  # המבנה


# ---------- D: בדיקת קצה לקצה של ה-Desktop (tests/e2e_all_tools.py בעותק המבודד, 05/12) ----------
D = [r(f"D-E2E-{i:02d}", "Desktop מקצה לקצה (map.html מול weather_server)", cat, inp, "ok, בלי שגיאות קונסול", act, "pass",
       "tests/e2e_all_tools.py", "results/D_e2e.log")
     for i, (cat, inp, act) in enumerate([
         ("מצב התחלתי ומכ\"ם ידני", "טעינת map.html", "ok"),
         ("קו ראייה: גלוי", "/los ברירות מחדל, 5 ק\"מ", "all_visible=true, ‏2 נקודות"),
         ("קו ראייה: חסום", "/los ‏32 אלף רגל MSL, מרווח רכס 1°", "all_visible=false"),
         ("רדיוס ראייה", "/los_radial ‏10 ק\"מ, צעד 30°", "done, ‏3 כיוונים"),
         ("תצפית דופלר", "/radar_doppler ‏10 ק\"מ", "done, קרן אחת עיוורת-דופלר"),
         ("בדיקת מעקב מכ\"ם", "/radar_track שיוט במעגל", "done, ‏325 נקודות"),
         ("מפת חום להצבה", "/radar_track/placement רדיוס 3 ק\"מ", "done, ‏113 מועמדים"),
         ("בידוד ונתוני המשתמש", "hash של saved_stations.json", "לא השתנה; console errors: none"),
     ], 1)]
D.append(r("D-SCR-01", "צילומי מסך של ה-Desktop (MapApp מהעותק)", "הפעלה, שרתים, מפה, 8 כלים, דשבורד", "d_screens.py",
           "כל המסכים נפתחים, בלי שגיאה בצעד", "15 צילומים, 0 שגיאות צעד; כל הכפתורים נמצאו", "pass",
           "docs/manual/tests/D_desktop/d_screens.py", "D_desktop/screens/"))  # רתמת הצילומים
D.append(r("D-SCR-02", "ייחוס מפות (CLAUDE.md)", "ייחוס גלוי", "שכבות טופו ולוויין",
           "OSM, ‏OpenTopoMap, ‏Open-Meteo, ‏USGS, ‏Esri גלויים", "כולם גלויים בפס התחתון (D03, D17)", "pass", "MAP.py"))  # ייחוס

# ---------- E: Android באמולטור הקיים (bonus34), ה-APK הקיים 2.1.0, ‏05/12 ----------
E = [r(f"E-{i:02d}", "Android באמולטור", cat, inp, exp, act, v, src, note)
     for i, (cat, inp, exp, act, v, src, note) in enumerate([
         ("הפעלה ראשונה", "התקנה והפעלה", "מדריך משתמש נפתח", "נפתח", "pass", "screens/01", ""),
         ("ייחוס מפות (CLAUDE.md)", "מסך ראשי", "ייחוס OSM, ‏Open-Meteo ו-SRTM גלוי (לא מכווץ)", "גלוי", "pass", "screens/02", ""),
         ("פאנל שכבות", "הקשה על 'שכבות'", "נפתח", "נפתח", "pass", "screens/03", ""),
         ("פאנל מיקום", "הקשה על 'מיקום'", "נפתח", "נפתח", "pass", "screens/04", ""),
         ("מידע VLOS", "הקשה על (i)", "נפתח", "נפתח", "pass", "screens/05", ""),
         ("כלי רדיוס ראייה", "פתיחה", "נפתח", "נפתח; ברירות מחדל 5.0 ו-5.0", "pass", "screens/06", ""),
         ("כלי דופלר", "פתיחה", "נפתח", "נפתח", "pass", "screens/07", ""),
         ("מסלול טיסה מותאם", "פתיחה", "נפתח", "נפתח", "pass", "screens/08", ""),
         ("מסלול בליסטי", "פתיחה", "נפתח", "נפתח", "pass", "screens/09", ""),
         ("בדיקת מעקב מכ\"ם", "פתיחה", "נפתח", "נפתח", "pass", "screens/10", ""),
         ("בורר המכ\"ם", "פתיחה", "רשימת סוגים", "רשימת הספרייה (נתונים פומביים)", "pass", "screens/11", ""),
         ("מנהל מכ\"מים מוצבים", "פתיחה", "נפתח", "נפתח, 0 מכ\"מים", "pass", "screens/12", ""),
         ("דיאלוג איפוס", "הקשה על איפוס", "שאלת אישור", "'כל השכבות... יימחקו. להמשיך?'", "pass", "screens/13", ""),
         ("רדיוס ראייה: ברירות מחדל", "הפעל חישוב עם 5/5 ק\"מ",
          "רצועה ברוחב חיובי, או הודעת שגיאה שהטווח המינימלי אינו קטן מהטווח",
          "✅ '5 ק\"מ, 9 כיוונים, 9 פנויים לגמרי' על רצועה ברוחב 0; לא צויר כלום", "fail",
          "maps-gui-android-src/lib/state/map_state.dart:574-575", "אותו באג ב-B1-38a וב-B3-10"),
         ("טיסות", "—", "לא נבדק (FR24, ‏RUN_PLAN §3)", "לא נפתח", "not_run", "", "החלטה: לא לגעת בשירות FR24"),
         ("Dart unit tests", "flutter test", "—", "Flutter לא מותקן (D-M9)", "not_run", "maps-gui-android-src/test", ""),
     ], 1)]
for name, data in (("D_e2e.json", D), ("E_android.json", E)):  # כתיבת שני הקבצים
    with open(os.path.join(RES, name), "w", encoding="utf-8") as f:  # קובץ
        json.dump(data, f, ensure_ascii=False, indent=1)  # JSON

# ---------- מיפוי לקבוצות קטגוריות ----------
FAMILIES = [  # (שם הקבוצה, מילות מפתח ב-process או ב-category). הראשונה שמתאימה זוכה
    ("אבטחת שרתים: טוקן, CORS, מגבלות, דליפות", ["T5", "CORS", "T8", "S-4", "_csv_safe", "jobs", "T9", "בטיחות ההרצה", "web.structure", "web.build"]),
    ("דשבורד אבטחה ותקינות", ["דשבורד", "CIS", "security_checks"]),
    ("NOTAM ומילון ICAO", ["NOTAM", "notam", "ICAO", "classifyNotam"]),
    ("טיסות ו-RCS", ["טיסה", "flight", "RCS", "rcs"]),
    ("בליסטיקה (MPM, רקטה)", ["mpm", "rocket", "ballistic", "בליסטי"]),
    ("ירי מאזור לאזור", ["area_fire", "area_track", "afCode", "מאזור"]),
    ("מעקב מכ\"ם והערכת מסלול", ["radar_track", "evaluate_route", "route_eval", "_drawRouteEval", "radar_service", "מעקב"]),
    ("הצבת מכ\"ם", ["placement", "הצבה"]),
    ("פיזיקת מכ\"ם ודופלר", ["radar_physics", "radar_doppler", "דופלר", "_radarTargetHeights", "_drawRadarScan", "_rsHeightM"]),
    ("קו ראייה ורדיוס ראייה", ["/los", "los", "radial", "_horizon", "רדיוס ראייה", "קו ראייה", "_rsLosLimits"]),
    ("גבהים ונתוני שטח", ["srtm", "elev", "גבה", "/elevation", "Open-Meteo"]),
    ("מכ\"מים מוצבים ועמדות שמורות", ["stations", "עמדות", "_rsStatus", "_rsInSector", "מוצבים", "בורר", "מנהל"]),
    ("מזג אוויר וגיאוקוד", ["weather", "מזג", "geo", "Nominatim", "temp_grid", "עיר", "מטאו"]),
    ("קלט, תצוגה וניווט ב-Desktop/Android", []),  # כל השאר
]


def family(rec):  # קבוצת הקטגוריה של רשומה
    text = f"{rec.get('process','')} {rec.get('category','')}"  # הטקסט לחיפוש
    for name, keys in FAMILIES:  # לפי הסדר
        if any(k in text for k in keys):  # התאמה
            return name  # הקבוצה
    return FAMILIES[-1][0]  # ברירת מחדל


RUN_NAMES = {"B1": "B1 אלגוריתמים", "B2": "B2 שרתים ואבטחה", "B3": "B3 Web", "B4": "B4 לוגיקת Desktop",
             "C_": "C שירותים ציבוריים", "D_": "D Desktop מקצה לקצה", "E_": "E Android"}  # שמות ההרצות
allrecs = []  # כל הרשומות
for fpath in sorted(glob.glob(os.path.join(RES, "*.json"))):  # כל קובצי התוצאות
    base = os.path.basename(fpath)  # שם הקובץ
    run = next((v for k, v in RUN_NAMES.items() if base.startswith(k)), base)  # ההרצה
    for rec in json.load(open(fpath, encoding="utf-8")):  # כל רשומה
        rec["_run"], rec["_fam"] = run, family(rec)  # תגיות
        allrecs.append(rec)  # הוספה

V = ["pass", "fail", "unclear", "not_run", "info"]  # סוגי התוצאות


def table(key, title):  # טבלת ספירה לפי מפתח
    c = collections.defaultdict(collections.Counter)  # ספירה
    for rec in allrecs:  # כל רשומה
        c[rec[key]][rec["verdict"]] += 1  # ספירה
    lines = [f"| {title} | סה\"כ | עבר | נכשל | לא ברור | לא הורץ | אחוז הצלחה* |", "|---|---|---|---|---|---|---|"]  # כותרת
    tot = collections.Counter()  # סיכום
    for k in sorted(c, key=lambda k: -sum(c[k].values())):  # מהגדולה לקטנה
        n = c[k]; tot.update(n)  # הספירה
        dec = n["pass"] + n["fail"]  # הוכרעו
        pct = f"{100*n['pass']/dec:.0f}%" if dec else "—"  # אחוז
        lines.append(f"| {k} | {sum(n.values())} | {n['pass']} | {n['fail']} | {n['unclear']} | {n['not_run']} | {pct} |")  # שורה
    dec = tot["pass"] + tot["fail"]  # סך הכרעות
    lines.append(f"| **סה\"כ** | **{sum(tot.values())}** | **{tot['pass']}** | **{tot['fail']}** | **{tot['unclear']}** | **{tot['not_run']}** | **{100*tot['pass']/dec:.0f}%** |")  # סיכום
    return "\n".join(lines)  # הטבלה


print(table("_run", "הרצה"))  # לפי הרצה
print()
print(table("_fam", "קבוצת קטגוריות"))  # לפי קבוצה

with open(os.path.join(HERE, "..", "test-report-full.md"), "w", encoding="utf-8") as f:  # הנספח המלא
    f.write("# נספח לדוח הבדיקות: כל הבדיקות (שלב 3, 04-05/12/2026)\n\n")  # כותרת
    f.write("נוצר אוטומטית על ידי `docs/manual/tests/build_report.py` מתוך `docs/manual/tests/results/*.json`. "
            "הפרטים המלאים של כל בדיקה (קלט, צפוי, בפועל, מקור והערה) נמצאים בקובצי ה-JSON.\n\n")  # הסבר
    f.write("מקרא: ✅ עבר · ❌ נכשל · ❔ לא ברור · ⏸ לא הורץ · ℹ מידע\n\n")  # מקרא
    icon = {"pass": "✅", "fail": "❌", "unclear": "❔", "not_run": "⏸", "info": "ℹ"}  # סמלים
    for fam in [x[0] for x in FAMILIES]:  # לפי קבוצה
        rows = [x for x in allrecs if x["_fam"] == fam]  # הרשומות בקבוצה
        if not rows:  # קבוצה ריקה
            continue  # דילוג
        f.write(f"## {fam} ({len(rows)})\n\n| מזהה | תהליך | קטגוריה | תוצאה | מקור |\n|---|---|---|---|---|\n")  # כותרת טבלה
        for x in rows:  # כל בדיקה
            cell = lambda s: str(s).replace("|", "\\|").replace("\n", " ")[:90]  # תא בטוח לטבלה
            f.write(f"| {x['id']} | {cell(x['process'])} | {cell(x['category'])} | {icon.get(x['verdict'], x['verdict'])} | {cell(x.get('source',''))} |\n")  # שורה
        f.write("\n")  # רווח
print("\nfull appendix rows:", len(allrecs))  # סיכום
