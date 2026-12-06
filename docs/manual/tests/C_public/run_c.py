# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
"""הרצה C (שלב 3): קריאות קטנות לשירותים ציבוריים חינמיים בלי מפתח (החלטה D-M2).
Open-Meteo: קריאת גובה אחת (6 נקודות) ופרופיל מטאו אחד. Nominatim: 3 חיפושים, אחד לשנייה לכל היותר.
אתר ה-NOTAM: שליפה אחת בלבד (בלי force), עם ספירת הפריטים שנזרקו (D-M8).
התוצאה הצפויה נכתבת כאן לפני ההרצה, לפי משמעות הקטגוריה. מריצים מתוך העותק המבודד (ISO) עם iso_env.sh."""
import json  # כתיבת התוצאות
import os  # נתיבים
import re  # זיהוי צורות רבים בטקסט NOTAM
import sys  # נתיב הייבוא של העותק
import time  # קצב בקשות ל-Nominatim

sys.path.insert(0, os.environ["ISO"])  # מייבאים רק מהעותק המבודד, לא מהריפו האמיתי
import weather_server as ws  # שרת מזג האוויר והגבהים מהעותק
import notam_drones as nd  # שליפת ה-NOTAM מהעותק
import notam_categories as nc  # הסיווג, לשם ספירת מה שנזרק

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "results", "C_public.json")  # קובץ התוצאות
results = []  # כל הרשומות


def rec(id_, process, category, inp, expected, actual, verdict, source, note=""):  # רשומה אחת בפורמט המשותף של שלב 3
    results.append(dict(id=id_, process=process, category=category, kind="public-service", input=inp,
                        expected=expected, actual=actual, verdict=verdict, source=source, note=note))  # הוספה לרשימה
    print(f"{id_}: {verdict} | {actual}")  # הדפסה למעקב


# ---------- 1. Open-Meteo: גבהים (קריאה אחת, 6 נקודות). הצפוי נכתב לפני ההרצה ----------
PTS = [  # (שם, lat, lon, טווח צפוי במטרים: min, max) — טווחים רחבים לפי ידע גיאוגרפי כללי (הסקה), לא ערך מדויק
    ("ים תיכון מול תל אביב", 32.10, 34.60, -5, 5),  # ים: גובה 0 בערך
    ("ירושלים, מרכז", 31.778, 35.235, 650, 850),  # הר
    ("ים המלח, עין בוקק", 31.20, 35.36, -440, -380),  # מתחת לפני הים: בודק שערך שלילי עובר כמו שהוא
    ("חרמון", 33.416, 35.857, 1800, 2820),  # פסגה
    ("אילת", 29.557, 34.952, 0, 120),  # חוף
    ("עמק יזרעאל", 32.60, 35.30, 20, 150),  # עמק
]
t0 = time.time()  # מדידת זמן
vals, err = ws._fetch_elevations_remote([{"lat": la, "lon": lo} for _, la, lo, _, _ in PTS])  # קריאה אחת ל-Open-Meteo
for i, (name, la, lo, mn, mx) in enumerate(PTS):  # בדיקת כל נקודה מול הטווח הצפוי
    v = None if (err or vals is None) else vals[i]  # הערך שהתקבל
    ok = v is not None and mn <= v <= mx  # בתוך הטווח הצפוי?
    rec(f"C-EL-{i+1:02d}", "גובה קרקע מ-Open-Meteo", "ערך גובה (כולל שלילי)", f"{name} ({la},{lo})",
        f"{mn}..{mx} מ'", f"{v} מ'" if v is not None else f"שגיאה: {err}", "pass" if ok else "fail",
        "weather_server.py:494-520")  # רשומה
print(f"elevation call {time.time()-t0:.1f}s")  # משך

# ---------- 2. Open-Meteo: פרופיל מטאו בשכבות (קריאה אחת) ----------
time.sleep(1)  # מרווח מנומס
try:
    surf, levels, meta = ws._fetch_met_profile_live(31.78, 35.22, 800)  # נקודה אחת, ירושלים
    n_lv = len(levels or [])  # מספר שכבות הלחץ שהתקבלו
    exp_lv = len(ws._BALLISTICS_PRESSURE_LEVELS_HPA)  # מספר השכבות שהקוד מבקש
    ok = surf is not None and n_lv >= 1  # צפוי: קרקע + לפחות שכבה אחת (בפועל צפוי n_lv == exp_lv)
    rec("C-MET-01", "פרופיל מטאו לבליסטיקה", "פרופיל מלא / חסר", "ירושלים 800 מ'",
        f"נתוני קרקע + {exp_lv} שכבות לחץ", f"קרקע={'יש' if surf else 'אין'}, שכבות={n_lv}, meta={'error' if (isinstance(meta, dict) and meta.get('error')) else 'תקין'}",
        "pass" if ok and n_lv == exp_lv else ("unclear" if ok else "fail"), "weather_server.py:2122-2170")  # רשומה
except Exception as e:  # כל חריגה נרשמת כישלון עם סוג החריגה בלבד
    rec("C-MET-01", "פרופיל מטאו לבליסטיקה", "פרופיל מלא / חסר", "ירושלים 800 מ'", "נתוני קרקע + שכבות",
        f"חריגה {type(e).__name__}", "fail", "weather_server.py:2122")  # רשומה

# ---------- 3. Nominatim: 3 חיפושים, אחד לשנייה לכל היותר ----------
QUERIES = [  # (שאילתה, צפוי) — הצפוי לפי מה שהקוד מבטיח בתיעוד שלו (weather_server.py:27-35)
    ("ירושלים", "נמצא, lat≈31.7-31.9, lon≈35.1-35.3, עם boundary"),
    ("Area C", "נמצא כפוליגון מנהלי (לפי התיעוד בקוד: Nominatim מזהה 'שטח C')"),
    ("qzxqzxqzx-nowhere", "לא נמצא: (None, None, None)"),
]
for i, (q, exp) in enumerate(QUERIES):  # כל חיפוש
    time.sleep(1.2)  # מדיניות השימוש של Nominatim: עד בקשה אחת לשנייה
    lat, lon, bnd = ws.geocode_region_nominatim(q)  # החיפוש עצמו
    rings = len((bnd or {}).get("rings") or []) if isinstance(bnd, dict) else 0  # מספר טבעות הגבול
    act = f"lat={lat}, lon={lon}, boundary={'יש' if bnd else 'אין'}, rings={rings}"  # מה התקבל
    if i == 0:  # ירושלים
        ok = lat is not None and 31.7 <= lat <= 31.9 and 35.1 <= lon <= 35.3 and bnd is not None  # בדיקה
        v = "pass" if ok else "fail"  # תוצאה
    elif i == 1:  # שטח C
        v = "pass" if (lat is not None and rings > 0) else "fail"  # צפוי פוליגון
    else:  # שאילתה שלא קיימת
        v = "pass" if lat is None else "fail"  # צפוי "לא נמצא"
    rec(f"C-GEO-{i+1:02d}", "חיפוש אזור (Nominatim)", "נמצא עם גבול / נמצא בלי גבול / לא נמצא", q, exp, act, v,
        "weather_server.py:26-70")  # רשומה

# ---------- 4. NOTAM: שליפה אחת, עם ספירת מה שנזרק (D-M8) ----------
discarded = []  # טקסטים שהסיווג החזיר עבורם רשימה ריקה
_orig = nd.classify_notam  # הפונקציה המקורית


def _counting_classify(text):  # עוטף את הסיווג רק כדי לספור; ההתנהגות לא משתנה
    cats = _orig(text)  # הסיווג המקורי
    if not cats:  # פריט שייזרק
        discarded.append(text)  # שמירה לספירה
    return cats  # אותה תוצאה בדיוק


nd.classify_notam = _counting_classify  # הזרקה לעותק בזיכרון בלבד, לא בקובץ
t0 = time.time()  # מדידת זמן
zones, text_only, fetched_at, nerr = nd.get_uas_notams(force_refresh=False)  # שליפה אחת (המטמון ריק, לכן תהיה שליפה חיה)
dur = time.time() - t0  # משך
rec("C-NOTAM-01", "שליפת NOTAM מהאתר הציבורי", "הצלחה / כשל רשת", "get_uas_notams()", "אין שגיאה, לפחות אזור אחד",
    f"אזורים={len(zones)}, טקסט בלבד={text_only}, שגיאה={'יש' if nerr else 'אין'}, {dur:.0f} שנ'",
    "pass" if (not nerr and len(zones) > 0) else ("unclear" if not nerr else "fail"), "notam_drones.py:219-300",
    note=("סוג השגיאה: " + nerr.split(":")[0][:80]) if nerr else "")  # רשומה
plural_re = re.compile(r"\b(UAVS|UASS|DRONES|HELICOPTERS|HELIPADS|AIRPORTS|RPAS|PARACHUT\w*|BALLOONS)\b")  # צורות שהניתוח חשד שאינן נתפסות
plural_hits = [t for t in discarded if plural_re.search(t)]  # נזרקו למרות שיש בהם מילה רלוונטית
rec("C-NOTAM-02", "סיווג NOTAM בנתונים אמיתיים", "נזרק בלי סיווג (D-M8: לספור)", "כל הרשומות שנשלפו",
    "0 רשומות שנזרקו ובהן מילת מפתח ברבים", f"נזרקו {len(discarded)} רשומות; מתוכן {len(plural_hits)} עם צורת רבים/נגזרת",
    "pass" if not plural_hits else "fail", "notam_categories.py:23-40, notam_drones.py:243-244",
    note="; ".join(sorted({m.group(0) for t in plural_hits for m in plural_re.finditer(t)}))[:200])  # רשומה: רק המילים, לא הטקסט המלא
cats_count = {}  # התפלגות הקטגוריות באזורים שהוצגו
for z in zones:  # כל אזור
    for c in z["categories"]:  # כל קטגוריה שלו
        cats_count[c] = cats_count.get(c, 0) + 1  # ספירה
rec("C-NOTAM-03", "סיווג NOTAM בנתונים אמיתיים", "התפלגות קטגוריות", "אזורים שהוצגו",
    "מידע בלבד (אין צפוי)", json.dumps(cats_count, ensure_ascii=False), "info", "notam_categories.py")  # רשומה
nd.classify_notam = _orig  # החזרת המקור

os.makedirs(os.path.dirname(OUT), exist_ok=True)  # תיקיית התוצאות
with open(OUT, "w", encoding="utf-8") as f:  # כתיבה
    json.dump(results, f, ensure_ascii=False, indent=1)  # JSON קריא
print("saved", os.path.abspath(OUT))  # סיום
