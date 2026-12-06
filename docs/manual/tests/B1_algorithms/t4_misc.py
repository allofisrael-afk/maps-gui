# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
B1 / קבוצה 4: רקטה (rocket_model), גבהי SRTM ממשבצות סינתטיות בתיקייה זמנית (srtm_dem), מטמון הגבהים
בזיכרון (elev_cache) והצעת מיקום (radar_placement). בדיקות 29-33 מסעיף 14 של _analysis/03_algorithms.md.
"""

import math  # חישובים
import os  # נתיבים
import shutil  # ניקוי התיקייה הזמנית
import struct  # כתיבת int16 big-endian
import tempfile  # תיקייה זמנית למשבצות
import b1_common as C  # התשתית המשותפת

import mpm_api  # אטמוספרה תקנית
import rocket_model as rm  # המודול הנבדק
import elev_cache as ec  # המודול הנבדק
import radar_placement as rpl  # המודול הנבדק
import radar_track as rt  # DEG_TO_M

R = C.Recorder("t4_misc")  # קובץ התוצאות

# ═══════════ רקטה (בדיקה 29) ═══════════
ATMO = mpm_api._build_atmosphere({"source": "standard"}, 0.0)[0]  # אטמוספרה תקנית
LAUNCH = {"lat": 31.0, "lon": 35.0, "alt_m": 0.0}  # משגר
W = 50.0 * rm.G0  # משקל של 50 ק"ג — אותו ביטוי כמו בקוד (m0·G0)
BASE = {"mass_kg": 50.0, "prop_kg": 10.0, "burn_s": 10.0, "thrust_n": W, "diam_m": 0.12, "cd": 0.4}  # רקטה בסיסית


def sim(el=90.0, **kw):  # הרצה ותוצאה מקוצרת
    r = dict(BASE, **kw)  # פרמטרים
    out = C.safe(rm.simulate, LAUNCH, el, 0.0, r, ATMO)  # הסימולציה
    if isinstance(out, str):  # חריגה
        return out  # ההודעה
    return "ok" if out["ok"] else out["message"]  # מצב


NO_LIFT = "הדחף (ברכיב האנכי) קטן מהמשקל — הרקטה לא מתרוממת"  # ההודעה בקוד
for sfx, th, exp in [("a", W - 1.0, NO_LIFT), ("b", W, NO_LIFT), ("c", W + 1.0, "ok")]:  # שלשה סביב T·sin(el) = m0·g0
    R.add(f"B1-31{sfx}", "rocket_model.simulate", "התרוממות (T·sin el מול m0·g0)", "boundary",
          {"thrust_n": th, "m0_g0": W, "el_deg": 90}, exp, sim(thrust_n=th), source="rocket_model.py:71",
          note="≤: שוויון = לא מתרוממת")  # רישום
R.add("B1-31d", "rocket_model.simulate", "התרוממות (דוגמת 45°)", "valid", {"m0": 50, "el_deg": 45, "thrust_n": 600},
      NO_LIFT, sim(el=45.0, thrust_n=600.0), source="rocket_model.py:71", note="600·sin45=424 N < 490.3 N")  # רישום
INVALID = "פרמטרי רקטה לא תקינים (מסה, דלק < מסה, זמן בעירה, דחף, קוטר, Cd)"  # ההודעה
for sfx, kw, exp in [("e", {"prop_kg": 49.999, "thrust_n": 5000.0}, "ok"), ("f", {"prop_kg": 50.0, "thrust_n": 5000.0}, INVALID),
                     ("g", {"prop_kg": 50.001, "thrust_n": 5000.0}, INVALID), ("h", {"mass_kg": 0.0}, INVALID),
                     ("i", {"burn_s": 0.0}, INVALID), ("j", {"diam_m": 0.0}, INVALID), ("k", {"cd": -0.1}, INVALID),
                     ("l", {"cd": 0.0, "thrust_n": 5000.0}, "ok")]:  # אימות
    act = sim(**kw)  # התוצאה
    if exp == "ok":  # קלט תקין: מסלול, או לפחות הודעה ברורה — לא חריגת Python
        R.add(f"B1-31{sfx}", "rocket_model.simulate", "אימות פרמטרי רקטה", "boundary", kw, "ok (או הודעת שגיאה ברורה, בלי חריגה)", act,
              ok=not str(act).startswith("EXC"), source="rocket_model.py:45-46, 57; mpm/atmosphere.py:89",
              note="דלק כמעט כל המסה: המסה בסוף הבעירה 1 גרם → התאוצה מתבדרת ל-NaN" if sfx == "e" else "")  # רישום
    else:  # קלט לא תקין
        R.add(f"B1-31{sfx}", "rocket_model.simulate", "אימות פרמטרי רקטה", "boundary", kw, exp, act, source="rocket_model.py:45-46")  # רישום
ex = rm.simulate(LAUNCH, 45.0, 0.0, {"mass_kg": 50.0, "prop_kg": 20.0, "burn_s": 5.0, "thrust_n": 5000.0, "diam_m": 0.12, "cd": 0.4}, ATMO)  # דוגמה
R.add("B1-31m", "rocket_model.simulate", "מסלול רקטה (דוגמה מספרית)", "valid",
      {"m0": 50, "prop": 20, "burn_s": 5, "thrust_n": 5000, "diam_m": 0.12, "cd": 0.4, "el": 45, "az": 0}, "ok, נחיתה",
      {k: ex.get(k) for k in ("ok", "burnout", "apex", "impact")}, ok=ex.get("ok") is True, source="rocket_model.py:30-112")  # רישום

# ═══════════ SRTM ממשבצות סינתטיות (בדיקה 30) ═══════════
import srtm_dem  # המודול הנבדק
TMP = tempfile.mkdtemp(prefix="b1_srtm_")  # תיקייה זמנית
os.environ["MAPS_GUI_DEM_DIR"] = TMP  # המודול קורא את התיקייה בכל קריאה
N = 1201  # משבצת של 3 שניות קשת


def write_tile(name, fn):  # כותב משבצת: fn(r, c) → ערך int16
    with open(os.path.join(TMP, name + ".hgt"), "wb") as f:  # קובץ
        for r in range(N):  # שורה (0 = צפון)
            f.write(struct.pack(">%dh" % N, *[fn(r, c) for c in range(N)]))  # שורה שלמה


write_tile("N32E034", lambda r, c: -30)  # ים התיכון: -30 בכל מקום
write_tile("N31E035", lambda r, c: -415)  # בקעת ים המלח: -415 בכל מקום
write_tile("N30E035", lambda r, c: -441)  # -441 (עמוק מהיבשה הנמוכה בעולם)
write_tile("N33E035", lambda r, c: -32768 if (r == 600 and c == 600) else 200)  # חור בודד במרכז
write_tile("N33E034", lambda r, c: c)  # ערך = מספר העמודה (בדיקת אינטרפולציה)
with open(os.path.join(TMP, "N29E035.hgt"), "wb") as f:  # קובץ בגודל שגוי
    f.write(b"\x00" * 1000)  # 1000 בתים


def el(lat, lon):  # גובה בלי הורדה
    return C.safe(srtm_dem.elevation, lat, lon, False)  # המודול


SD = "srtm_dem.py:173-193"  # מקור
for sfx, (la, lo), exp, kind, note in [
        ("a", (33.5, 35.5), None, "invalid", "פינה = חור (-32768)"),
        ("b", (32.5, 34.5), 0.0, "valid", "-30 מחוץ לבקעה → 0 (פני הים)"),
        ("c", (31.5, 35.5), -415.0, "valid", "-415 בתוך הבקעה → אמיתי"),
        ("d", (30.9, 35.5), 0.0, "boundary", "-441 בתוך הבקעה (מתחת ל-440-) → 0"),
        ("e", (31.5, 35.1), 0.0, "boundary", "-415 מחוץ לבקעה (אורך 35.1 < 35.25) → 0"),
        ("f", (31.5, 35.25), -415.0, "boundary", "אורך 35.25 בדיוק (גבול הבקעה, כולל)"),
        ("g", (31.5, 35.2499), 0.0, "boundary", "אורך 35.2499 (ממש מחוץ)"),
        ("h", (33.5, 34.5), 600.0, "valid", "אינטרפולציה: עמודה 600"),
        ("i", (33.5, 34.25), 300.0, "valid", "אינטרפולציה: עמודה 300"),
        ("j", (29.5, 35.5), None, "invalid", "קובץ בגודל שגוי → None (ונמחק)"),
        ("k", (60.0, 35.0), None, "boundary", "רוחב 60 (מחוץ לכיסוי, לא כולל)"),
        ("l", (float("nan"), 35.0), None, "invalid", "NaN"),
        ("m", (34.5, 35.5), None, "invalid", "משבצת חסרה בלי הורדה")]:
    R.add(f"B1-32{sfx}", "srtm_dem.elevation", "גובה SRTM", kind, {"lat": la, "lon": lo}, exp, el(la, lo), source=SD, note=note)  # רישום
R.add("B1-32n", "srtm_dem.elevation", "קובץ פגום נמחק", "invalid", {"file": "N29E035.hgt"}, False,
      os.path.exists(os.path.join(TMP, "N29E035.hgt")), source="srtm_dem.py:121-124")  # רישום
R.add("B1-32o", "srtm_dem.tile_status", "שם משבצת", "invalid", {"names": ["N31E035", "N34E035", "../etc", "N3E35"]},
      ["have", "missing", "bad", "bad"], [srtm_dem.tile_status(n) for n in ("N31E035", "N34E035", "../etc", "N3E35")],
      source="srtm_dem.py:138-149")  # רישום
R.add("B1-32p", "srtm_dem.lookup", "SRTM כבוי", "valid", {"MAPS_GUI_DEM": "off"}, [None], srtm_dem.lookup([(31.5, 35.5)]),
      source="srtm_dem.py:40-41, 196-198")  # MAPS_GUI_DEM=off בתשתית
for k in list(srtm_dem._open):  # סגירת המיפויים לפני מחיקה
    try:
        srtm_dem._open.pop(k)[0].close()  # סגירה
    except Exception:  # לא נורא
        pass  # ממשיכים
shutil.rmtree(TMP, ignore_errors=True)  # ניקוי התיקייה הזמנית

# ═══════════ elev_cache בזיכרון (בדיקה 31) ═══════════
cache = ec.ElevCache(":memory:")  # מטמון בזיכרון
cache.put_many({(31.0, 35.0): None, (31.1, 35.1): 123.4})  # None ערך אחד
R.add("B1-33a", "elev_cache.ElevCache", "None לא נשמר", "invalid", {"put": {"(31.0,35.0)": None}}, {},
      cache.get_many([(31.0, 35.0)]), source="elev_cache.py:100-101")  # רישום
R.add("B1-33b", "elev_cache.ElevCache", "ערך חוזר", "valid", {"put": {"(31.1,35.1)": 123.4}}, {"(31.1, 35.1)": 123.4},
      {str(k): v for k, v in cache.get_many([(31.1, 35.1)]).items()}, source="elev_cache.py:76-98")  # רישום
R.add("B1-33c", "elev_cache.ElevCache", "count", "valid", {}, 1, cache.count(), source="elev_cache.py:115-124")  # רישום
got = cache.get_many([(31.1000004, 35.1), (31.1000006, 35.1)])  # עיגול ל-6 ספרות
R.add("B1-33d", "elev_cache._key", "עיגול מפתח ל-6 ספרות", "boundary", {"cells": ["31.1000004", "31.1000006"]},
      {"31.1000004": 123.4, "31.1000006": None}, {"31.1000004": got.get((31.1000004, 35.1)), "31.1000006": got.get((31.1000006, 35.1))},
      source="elev_cache.py:36-37", note="הפרש מתחת לחצי מיליונית מעלה = אותו תא")  # רישום
small = ec.ElevCache(":memory:", mem_max=2)  # תקרת זיכרון קטנה
small.put_many({(1.0, 1.0): 1.0, (2.0, 2.0): 2.0, (3.0, 3.0): 3.0})  # 3 ערכים
small.put_many({(4.0, 4.0): 4.0})  # עוד אחד — הזיכרון (3 > 2) מתאפס
R.add("B1-33e", "elev_cache.ElevCache", "תקרת זיכרון", "boundary", {"mem_max": 2, "puts": 4},
      {"mem": 1, "from_db": 4}, {"mem": len(small._mem), "from_db": len(small.get_many([(1.0, 1.0), (2.0, 2.0), (3.0, 3.0), (4.0, 4.0)]))},
      source="elev_cache.py:105-106", note="הזיכרון מתאפס, ה-SQLite עדיין מחזיק הכול")  # רישום

# ═══════════ radar_placement (בדיקות 32-33) ═══════════
for sfx, r, s, exp in [("a", 3000, 500, 113), ("b", 499.9999, 500, 1), ("c", 500, 500, 5), ("d", 500.0001, 500, 5),
                       ("e", 707.1, 500, 5), ("f", 707.2, 500, 9)]:  # מספר מועמדים
    R.add(f"B1-34{sfx}", "radar_placement.candidate_grid", "מועמדים בתוך המעגל", "valid" if sfx == "a" else "boundary",
          {"radius_m": r, "step_m": s}, exp, len(rpl.candidate_grid(31.0, 35.0, r, s)), source="radar_placement.py:27-39",
          note="dx²+dy² ≤ r²+1e-6 (כולל)")  # רישום
ties = [{"name": "A", "score": 10.0, "coverage_pct": 50.0}, {"name": "B", "score": 10.0, "coverage_pct": 70.0},
        {"name": "C", "score": 10.0, "coverage_pct": 70.0}, {"name": "D", "score": None}, {"name": "E", "score": 12.0, "coverage_pct": 1.0}]  # מועמדים
R.add("B1-35a", "radar_placement.best_candidates", "מיון ושבירת שוויון", "boundary", {"candidates": ties}, ["E", "B", "C", "A"],
      [c["name"] for c in rpl.best_candidates(ties)], source="radar_placement.py:141-144",
      note="ציון, ואז כיסוי; שוויון מלא (B,C) שומר על הסדר המקורי; None לא נכלל")  # רישום
dem = rpl.DemGrid(31.0, 31.02, 35.0, 35.02)  # רשת גבהים קטנה
vals = [100.0] * (dem.n_lat * dem.n_lon)  # כולם 100
vals[0] = None  # פינה חסרה
dem.set_values(vals)  # הצבה
lat_c, lon_c = dem.node(0, 0)  # הצומת החסר
R.add("B1-35b", "radar_placement.DemGrid.at", "פינה חסרה", "boundary", {"missing": "פינה אחת"}, 100.0,
      dem.at(lat_c + 0.0001, lon_c + 0.0001), source="radar_placement.py:81-88", note="ממוצע הפינות הקיימות")  # רישום
dem.set_values([None] * (dem.n_lat * dem.n_lon))  # הכול חסר
R.add("B1-35c", "radar_placement.DemGrid.at", "בלי נתונים", "invalid", {"missing": "הכול"}, None, dem.at(31.01, 35.01),
      source="radar_placement.py:84-85")  # רישום
cand = rpl.evaluate_candidate({"lat": 31.01, "lon": 35.01, "dx_m": 0, "dy_m": 0}, [], dem, {"h_antenna": 15, "range_km": 10}, None,
                              ("detection", None, None), "coverage")  # מועמד בלי גובה
R.add("B1-35d", "radar_placement.evaluate_candidate", "מועמד בלי גובה", "invalid", {"dem": "ריק"}, "אין גובה קרקע",
      cand.get("error"), source="radar_placement.py:104-106")  # רישום
R.add("B1-35e", "radar_placement.score_of", "ציון התרעה במצב גילוי", "valid",
      {"metric": "warning", "first_detection_t": 12.5, "t_end": 40.0}, 27.5,
      rpl.score_of("warning", {"first_detection": {"t": 12.5}, "coverage_pct": 10.0}, None, 40.0), source="radar_placement.py:91-99")  # רישום
print("t4 done:", len(R.items))  # סיום
