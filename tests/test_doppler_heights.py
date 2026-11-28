# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""FR-D-304: גובה יעד בכלי הדופלר (/radar_doppler/start, tgt_h/tgt_ref), בלי רשת (שטח סינתטי).
בודק: ברירת מחדל (מטרה על הקרקע) — זהה לחישוב הקודם; יעד בגובה — טווח אלכסוני במשוואת המכ"ם; MSL — קרקע מעל היעד חוסמת;
הצמדת ערכים; הגובה מוחזר בתוצאה. הרצה: .venv\\Scripts\\python.exe tests/test_doppler_heights.py"""
import os  # משתני סביבה
import sys  # sys.path וקוד יציאה
import tempfile  # קבצים זמניים
import time  # המתנה לסיום job

sys.stdout.reconfigure(encoding="utf-8", errors="replace")  # פלט עברית
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # שורש הפרויקט
sys.path.insert(0, ROOT)  # ייבוא
TMP = tempfile.mkdtemp(prefix="dop_h_")  # תיקייה זמנית
os.environ["MAPS_GUI_ELEV_CACHE"] = os.path.join(TMP, "c.sqlite")  # מטמון זמני
os.environ["MAPS_GUI_STATIONS_FILE"] = os.path.join(TMP, "s.json")  # קובץ עמדות זמני
os.environ.setdefault("MAPS_GUI_DEM", "off")  # בלי SRTM
os.environ.pop("MAPS_GUI_APP_TOKEN", None)  # בלי טוקן
import weather_server as ws  # noqa: E402  # השרת

ground = {"h": 100.0}  # גובה השטח הסינתטי (שטוח) — משתנה לפי הבדיקה
ws._fetch_elevations = lambda locs: ([ground["h"]] * len(locs), None)  # שטח שטוח, בלי רשת
ws._radar_track_sleep = lambda job_id, s: True  # בלי השהיות
c = ws.app.test_client()  # לקוח בדיקה
ok, fail = 0, 0  # מונים


def check(name, cond, info=""):  # רישום
    global ok, fail  # המונים
    ok, fail = (ok + 1, fail) if cond else (ok, fail + 1)  # עדכון
    print(f"[{'OK' if cond else 'FAIL'}] {name} {info}")  # פלט


BASE = dict(lat=31.25, lon=34.79, range_km=60, min_range_km=1, angle_step_deg=30, start_bearing_deg=0, end_bearing_deg=360,  # 12 כיוונים
            h_antenna=10, ridge_margin_deg=0, vertical_center_deg=45, vertical_width_deg=90, power_kw=100, gain_dbi=30, freq_mhz=3000,  # אלומה רחבה
            sensitivity_dbm=-100, rcs_m2=2, prf_hz=1000, mdv_kt=0, target_speed_kt=250, target_heading_deg=0)  # MDV 0 — בלי עיוורון דופלר


def run(**extra):  # הרצה והמתנה
    jid = c.get("/radar_doppler/start", query_string=dict(BASE, **extra)).get_json()["job_id"]  # התחלה
    for _ in range(400):  # עד ~100 שנ'
        st = c.get(f"/radar_doppler/status?job_id={jid}").get_json()  # מצב
        if st["status"] != "running":  # הסתיים
            return st["result"]  # התוצאה
        time.sleep(0.25)  # המתנה
    return None  # timeout


r0 = run()  # ברירת מחדל — מטרה על הקרקע
r0b = run(tgt_h=0, tgt_ref="agl")  # אותו דבר, מפורש
check("ברירת מחדל = tgt_h=0 AGL (אותה תוצאה בדיוק)", [x["radar_dist_km"] for x in r0["rays"]] == [x["radar_dist_km"] for x in r0b["rays"]] and r0["tgt_h"] == 0.0 and r0["tgt_ref"] == "agl")  # תאימות
ceiling_km = ws._radar_max_range_m(100, 30, 3000, 2, -100) / 1000.0  # תקרת משוואת המכ"ם (מרחק)
r1 = run(tgt_h=ceiling_km * 1000 * 0.6, tgt_ref="agl")  # יעד גבוה מאוד — 60% מהתקרה
dist = r1["rays"][0]["radar_dist_km"]  # מרחק הגילוי הקרקעי
exp = (ceiling_km ** 2 - (ceiling_km * 0.6) ** 2) ** 0.5  # הטווח האלכסוני = התקרה → מרחק קרקעי ≈ √(R²-h²) (בלי עקמומיות — קירוב)
check("יעד בגובה: הגילוי לפי טווח אלכסוני (המרחק הקרקעי קטן מהתקרה)", dist < ceiling_km * 0.95 and abs(dist - exp) < ceiling_km * 0.1, f"dist={dist:.1f} expected≈{exp:.1f} ceiling={ceiling_km:.1f}")  # טווח אלכסוני
ground["h"] = 3000.0  # שטח גבוה (3,000 מ')
r2 = run(tgt_h=2000, tgt_ref="msl")  # יעד ב-2,000 מ' MSL — מתחת לקרקע
check("MSL: קרקע מעל היעד → אין גילוי בכלל", all(x["radar_dist_km"] == 0.0 for x in r2["rays"]), str([x["radar_dist_km"] for x in r2["rays"][:3]]))  # בתוך ההר
r3 = run(tgt_h=4000, tgt_ref="msl")  # יעד ב-4,000 מ' MSL — 1,000 מ' מעל השטח
check("MSL: יעד מעל השטח → יש גילוי", all(x["radar_dist_km"] > 1.0 for x in r3["rays"]) and r3["tgt_ref"] == "msl", str(r3["rays"][0]["radar_dist_km"]))  # גלוי
ground["h"] = 100.0  # חזרה
r4 = run(tgt_h=999999, tgt_ref="weird")  # ערכים קיצוניים
check("צמידה: גובה עד 30,000 מ', ייחוס לא מוכר = AGL", r4["tgt_h"] == 30000.0 and r4["tgt_ref"] == "agl", f"{r4['tgt_h']} {r4['tgt_ref']}")  # צמידה
# ── שלב 2: בדיקת מסלול בגובה שנבחר (/radar_doppler/evaluate_route/start, alt_override_m/alt_ref) ──
def route(**extra):  # הערכת מסלול והמתנה
    trail = [{"lat": 31.25 + 0.002 * k, "lng": 34.79 + 0.05 + 0.002 * k, "alt": 1000, "spd": 250, "hd": 45} for k in range(20)]  # מסלול קצר צפון-מזרחה, 1,000 רגל
    body = dict({k: v for k, v in BASE.items() if k not in ("start_bearing_deg", "end_bearing_deg", "angle_step_deg")}, trail=trail, **extra)  # הגוף
    jid = c.post("/radar_doppler/evaluate_route/start", json=body).get_json()["job_id"]  # התחלה
    for _ in range(400):  # המתנה
        st = c.get(f"/radar_doppler/status?job_id={jid}").get_json()  # מצב
        if st["status"] != "running":  # הסתיים
            return st["result"]  # התוצאה
        time.sleep(0.25)  # המתנה
    return None  # timeout


ground["h"] = 100.0  # שטח 100 מ'
q0 = route()  # בלי דריסה — גובה המסלול עצמו (1,000 רגל)
check("מסלול בלי דריסה: גובה המסלול עצמו, alt_override_m=None", q0["alt_override_m"] is None and q0["counts"]["detected"] > 0, str(q0["counts"]))  # כמו קודם
ground["h"] = 3000.0  # שטח גבוה
q1 = route(alt_override_m=2000, alt_ref="msl")  # 2,000 מ' MSL — מתחת לקרקע
check("מסלול בדריסה MSL מתחת לקרקע → חסום שטח", q1["counts"]["detected"] == 0 and q1["counts"]["blocked"] > 0 and q1["alt_override_m"] == 2000.0, str(q1["counts"]))  # חסום
q2 = route(alt_override_m=1000, alt_ref="agl")  # 1,000 מ' מעל הקרקע בכל נקודה
check("מסלול בדריסה AGL → מעל השטח, מזוהה", q2["counts"]["detected"] > 0 and q2["alt_ref"] == "agl", str(q2["counts"]))  # מעל השטח
q3 = route(alt_override_m="abc")  # ערך לא מספרי
check("דריסה לא מספרית → מתעלמים (גובה המסלול)", q3["alt_override_m"] is None)  # קלט שגוי
ground["h"] = 100.0  # חזרה
print(f"\n{ok}/{ok + fail} passed")  # סיכום
sys.exit(1 if fail else 0)  # קוד יציאה
