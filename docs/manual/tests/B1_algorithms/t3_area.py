# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
B1 / קבוצה 3: ירי מאזור לאזור (area_fire) ובדיקת המעקב המלאה (area_track).
בדיקות 23-28 מסעיף 14 של _analysis/03_algorithms.md, ושלשות גבול לכל סף בסעיף 3 של categories.md:
גבולות אימות הבקשה, סיבות הפסילה (out_of_range, qe_limits, min_range, max_tof, terrain), ירוק/אדום וקודי המצב.
ערכי הגבול המדויקים של הפסילות נמצאים בבי-סקציה על ערכי float (הערך הפנימי לא חשוף בפלט).
"""

import math  # חישובים
import time  # מדידה
import b1_common as C  # התשתית המשותפת

import area_fire as af  # המודול הנבדק
import area_track as at  # המודול הנבדק
from mpm.geodesy import inverse as geo_inverse  # אותה Vincenty כמו במנוע

R = C.Recorder("t3_area")  # קובץ התוצאות
AF = "area_fire.py"  # מקור

LAT0, LON0 = 31.0, 35.0  # מרכז אזור השיגור
KX = af.M_PER_DEG_LAT * math.cos(math.radians(LAT0))  # מטרים למעלת אורך


def square(lat, lon, half_m):  # ריבוע סביב נקודה (חצי צלע במטרים)
    dla, dlo = half_m / af.M_PER_DEG_LAT, half_m / KX  # במעלות
    return [[lat - dla, lon - dlo], [lat - dla, lon + dlo], [lat + dla, lon + dlo], [lat + dla, lon - dlo]]  # 4 קודקודים


def circle(n, lat=LAT0, lon=LON0, r_m=2000.0):  # מצולע עם n קודקודים
    return [[lat + r_m / af.M_PER_DEG_LAT * math.cos(2 * math.pi * k / n), lon + r_m / KX * math.sin(2 * math.pi * k / n)] for k in range(n)]  # מעגל


TLAT = LAT0 + 4000.0 / af.M_PER_DEG_LAT  # מרכז אזור המטרה — 4 ק"מ צפונה
BASE_REQ = {"launch_areas": [{"name": "L", "polygon": square(LAT0, LON0, 100)}],
            "target_areas": [{"name": "T", "polygon": square(TLAT, LON0, 100)}],
            "groups": ["low"], "dt": 0.05, "verify_frac": 0, "crest": True, "met": {"source": "standard"}}  # בקשת בסיס


def req(**kw):  # עותק של בקשת הבסיס עם דריסות
    r = dict(BASE_REQ)  # עותק רדוד
    r.update(kw)  # דריסות
    return r  # הבקשה


def parse_res(r):  # "ok" או הודעת השגיאה
    try:
        af.parse_request(r)  # אימות
        return "ok"  # תקין
    except Exception as e:  # כל שגיאה
        return f"{type(e).__name__}: {e}"  # הודעה


# ═══════════ בדיקה 23: אימות הבקשה ═══════════
cases = [  # (סיומת, דריסות, צפוי, סוג, הערה)
    ("a", {"mv": 49.9}, "ValueError", "boundary", ""), ("b", {"mv": 50}, "ok", "boundary", ""),
    ("c", {"mv": 2000}, "ok", "boundary", ""), ("d", {"mv": 2000.1}, "ValueError", "boundary", ""),
    ("e", {"launch_res_m": 49.9}, "ValueError", "boundary", ""), ("f", {"launch_res_m": 50}, "ok", "boundary", ""),
    ("g", {"target_res_m": 5000}, "ok", "boundary", ""), ("h", {"target_res_m": 5000.1}, "ValueError", "boundary", ""),
    ("i", {"launch_areas": [{"polygon": circle(2)}]}, "ValueError", "boundary", "2 קודקודים"),
    ("j", {"launch_areas": [{"polygon": circle(3)}]}, "ok", "boundary", "3 קודקודים"),
    ("k", {"launch_areas": [{"polygon": circle(500)}]}, "ok", "boundary", "500 קודקודים"),
    ("l", {"launch_areas": [{"polygon": circle(501)}]}, "ValueError", "boundary", "501 קודקודים"),
    ("m", {"launch_areas": [{"polygon": [[89.0, 35], [89.0, 35.1], [88.9, 35.05]]}]}, "ok", "boundary", "רוחב 89 בדיוק"),
    ("n", {"launch_areas": [{"polygon": [[89.0001, 35], [89.0, 35.1], [88.9, 35.05]]}]}, "ValueError", "boundary", "רוחב 89.0001"),
    ("o", {"launch_areas": []}, "ValueError", "invalid", "אין אזור שיגור"),
    ("p", {"groups": ["mid"]}, "ValueError", "invalid", "ענף לא מוכר"),
    ("q", {"mv": "abc"}, "ValueError", "invalid", "mv לא מספרי"),
    ("r", {"mv": "nan"}, "ValueError", "invalid", "mv NaN"),
    ("s", {"launch_areas": [{"polygon": [[31, 35], [31, "x"], [31.1, 35]]}]}, "ValueError", "invalid", "קואורדינטה לא מספרית"),
]
for sfx, kw, exp, kind, note in cases:  # כל מקרה
    act = parse_res(req(**kw))  # התוצאה
    R.add(f"B1-24{sfx}", "area_fire.parse_request", "אימות בקשה", kind, {k: (v if k not in ("launch_areas",) else note or "…") for k, v in kw.items()},
          exp, act, ok=act.startswith(exp), source=f"{AF}:65-76, 118-166", note=note)  # רישום
act = parse_res(req(seed="abc"))  # seed לא מספרי
R.add("B1-24t", "area_fire.parse_request", "seed לא מספרי", "invalid", {"seed": "abc"}, "ValueError עם הודעה ברורה בעברית",
      act, ok=act.startswith("ValueError") and any("֐" <= ch <= "׿" for ch in act), source=f"{AF}:154",
      note="באג 16: הודעת Python באנגלית")  # רישום
p_dt = af.parse_request(req(dt=0.001))["dt"], af.parse_request(req(dt=0.2))["dt"]  # צמידת dt
R.add("B1-24u", "area_fire.parse_request", "צמידת dt", "boundary", {"dt": [0.001, 0.2]}, [0.005, 0.1], list(p_dt), source=f"{AF}:150")  # רישום
R.add("B1-24v", "area_fire.parse_request", "groups ריק", "ambiguous", {"groups": []},
      "UNCLEAR: רשימת ענפים ריקה — שגיאה 'נדרש לפחות ענף אחד' או ברירת המחדל low+high?",
      af.parse_request(req(groups=[]))["groups"], source=f"{AF}:128", note="הקוד: [] → ברירת המחדל")  # רישום
R.add("B1-24w", "area_fire.parse_request", "min_range_m שלילי", "invalid", {"min_range_m": -5}, 0.0,
      af.parse_request(req(min_range_m=-5))["min_range_m"], source=f"{AF}:137-141", note="נצמד ל-0")  # רישום

# ═══════════ בדיקה 24: רשת נקודות ═══════════
for sfx, half, res, exp in [("a", 500, 500, 4), ("b", 50, 500, 1), ("c", 500, 1000, 1), ("d", 500, 999.9, 1), ("e", 500, 333.3, 9)]:  # מקרים
    pts = af.grid_points([tuple(v) for v in square(LAT0, LON0, half)], res)  # הנקודות
    R.add(f"B1-25{sfx}", "area_fire.grid_points", "רשת נקודות באזור", "valid" if sfx in "ab" else "boundary",
          {"square_m": 2 * half, "res_m": res}, exp, len(pts), source=f"{AF}:97-115",
          note="אזור קטן מתא → נקודה אחת במרכז" if sfx == "b" else "")  # רישום


# ═══════════ בדיקה 25: היפוך טווח → הגבהה ═══════════
def br(ranges, qes):  # ענף סינתטי
    return [{"qe": q, "d": {"range": r, "drift": 0.01 * r, "tof": r / 300.0, "apex": r / 4.0,
                            "prof": [0.0] * af.PROFILE_N, "tprof": [0.0] * af.PROFILE_N}} for r, q in zip(ranges, qes)]  # דגימות


B_UP = br([1000.0, 2000.0, 3000.0], [100.0, 200.0, 300.0])  # ענף נמוך (טווח עולה)
B_DN = br([3000.0, 2000.0, 1000.0], [900.0, 1000.0, 1100.0])  # ענף גבוה (טווח יורד)
for sfx, b, rng, exp in [("a", B_UP, 999.9, None), ("b", B_UP, 1000.0, 100.0), ("c", B_UP, 2500.0, 250.0), ("d", B_UP, 3000.0, 300.0),
                         ("e", B_UP, 3000.1, None), ("f", B_DN, 3000.0, 900.0), ("g", B_DN, 3000.1, None), ("h", B_DN, 999.9, None)]:  # מקרים
    s = C.safe(af._invert, b, rng)  # היפוך
    act = None if s is None else (round(s["qe"], 6) if isinstance(s, dict) else s)  # ההגבהה
    R.add(f"B1-26{sfx}", "area_fire._invert", "out_of_range (טווח מחוץ לענף)", "boundary" if exp is None or sfx in "bdf" else "valid",
          {"branch_ranges": [x["d"]["range"] for x in b], "rng": rng}, exp, act, ok=(act is None) if exp is None else (act is not None and abs(act - exp) < 1e-6),
          source=f"{AF}:209-215", note="קצות הענף כלולים")  # רישום

# ═══════════ בדיקה 27: גזרת מכ"ם ═══════════
for sfx, args, exp in [("a", (350, 300, 30), True), ("b", (31, 300, 30), False), ("c", (0, 0, 360), True),
                       ("d", (300, 300, 30), True), ("e", (299.9999, 300, 30), False), ("f", (30, 300, 30), True),
                       ("g", (30.0001, 300, 30), False), ("h", (180, None, None), True), ("i", (45, 90, 90), True)]:  # מקרים
    R.add(f"B1-27{sfx}", "area_fire._in_sector", "גזרה (כולל קצוות)", "boundary" if sfx in "defg" else "valid",
          {"az": args[0], "start": args[1], "end": args[2]}, exp, af._in_sector(*args), source=f"{AF}:625-631",
          note="start==end → גזרה מלאה" if sfx == "i" else "")  # רישום

# ═══════════ run(): פסילות וגבולותיהן ═══════════
FLAT = 0.0  # שטח שטוח בגובה פני הים


def fetch_flat(cells):  # שטח שטוח
    return [FLAT for _ in cells]  # גובה קבוע


t0 = time.time()  # מדידה
base = af.run(BASE_REQ, fetch_flat)  # הרצת בסיס (בונה את טבלת הירי ושומרת במטמון)
print("base run", round(time.time() - t0, 1), "s", base["summary"]["rejected"], len(base["rows"]))  # אבחון
row = base["rows"][0] if base["rows"] else {}  # השורה היחידה
R.add("B1-28a", "area_fire.run", "מסלול אפשרי (דוגמה מספרית)", "valid",
      {"launch": [LAT0, LON0], "target": "4 ק\"מ צפונה", "mv": 684, "group": "low", "terrain": "שטוח 0 מ'", "dt": 0.05},
      "שורה אחת, בלי פסילות", {"rows": len(base["rows"]), "rejected": base["summary"]["rejected"],
                               "range_m": row.get("range_m"), "qe": row.get("qe"), "tof_s": row.get("tof_s"),
                               "apex_msl_m": row.get("apex_msl_m"), "min_terrain_margin_m": row.get("min_terrain_margin_m")},
      ok=len(base["rows"]) == 1 and sum(base["summary"]["rejected"].values()) == 0, source=f"{AF}:327-564")  # רישום

P = af.plan(BASE_REQ)  # הרשתות — לחישוב הטווח המדויק
g_pt, t_pt = P["launch"][0][0], P["target"][0][0]  # נקודת שיגור ונקודת מטרה
RNG = geo_inverse(g_pt[0], g_pt[1], t_pt[0], t_pt[1])[0]  # הטווח בדיוק כמו במנוע


def rejected(**kw):  # מריץ ומחזיר את מילון הפסילות
    return af.run(req(**kw), fetch_flat)["summary"]["rejected"]  # הפסילות


def reason_of(**kw):  # הסיבה היחידה (או "pass")
    rj = rejected(**kw)  # הפסילות
    hit = [k for k, v in rj.items() if v]  # סיבות שנספרו
    return hit[0] if hit else "pass"  # הסיבה


for sfx, mr, exp in [("a", RNG - 0.1, "pass"), ("b", RNG, "pass"), ("c", RNG + 0.1, "min_range")]:  # טווח מינימלי
    R.add(f"B1-28{sfx}m", "area_fire.run", "פסילה min_range", "boundary", {"range_m": RNG, "min_range_m": mr}, exp,
          C.safe(reason_of, min_range_m=mr), source=f"{AF}:472-473", note="< חד: טווח = מינימום עובר")  # רישום

TOF = C.bisect_float(lambda T: rejected(max_tof_s=T)["max_tof"] == 0, 0.001, 1000.0)[1]  # הערך הקטן ביותר שמתקבל = tof המדויק
for sfx, T, exp in [("a", TOF - 0.01, "max_tof"), ("b", TOF, "pass"), ("c", TOF + 0.01, "pass")]:  # זמן מעוף
    R.add(f"B1-28{sfx}t", "area_fire.run", "פסילה max_tof", "boundary", {"tof_s(exact)": TOF, "max_tof_s": T}, exp,
          C.safe(reason_of, max_tof_s=T), source=f"{AF}:474-475", note="> חד: שוויון עובר")  # רישום

QE = C.bisect_float(lambda q: rejected(qe_max=q)["qe_limits"] == 0, 0.0, 1500.0)[1]  # qe המדויק (מילים)
for sfx, q, exp in [("a", QE - 0.01, "qe_limits"), ("b", QE, "pass"), ("c", QE + 0.01, "pass")]:  # גבול עליון
    R.add(f"B1-28{sfx}q", "area_fire.run", "פסילה qe_limits (qe_max)", "boundary", {"qe_mils(exact)": QE, "qe_max": q}, exp,
          C.safe(reason_of, qe_max=q), source=f"{AF}:470-471")  # רישום
for sfx, q, exp in [("a", QE - 0.01, "pass"), ("b", QE, "pass"), ("c", QE + 0.01, "qe_limits")]:  # גבול תחתון
    R.add(f"B1-28{sfx}n", "area_fire.run", "פסילה qe_limits (qe_min)", "boundary", {"qe_mils(exact)": QE, "qe_min": q}, exp,
          C.safe(reason_of, qe_min=q), source=f"{AF}:470-471")  # רישום
R.add("B1-28d", "area_fire.run", "qe_max במעלות", "valid", {"qe_mils": QE, "qe_max_deg": QE * 360 / 6400 - 0.01, "angle_unit": "deg"},
      "qe_limits", C.safe(reason_of, qe_max=QE * 360.0 / 6400.0 - 0.01, angle_unit="deg"), source=f"{AF}:131-136")  # רישום

SM = C.bisect_float(lambda s: rejected(safety_margin_m=s)["terrain"] == 0, 0.0, 10000.0)[0]  # המרווח הגדול ביותר שעובר = גובה הפגז המינימלי
for sfx, s, exp in [("a", SM - 0.1, "pass"), ("b", SM, "pass"), ("c", SM + 0.1, "terrain")]:  # מרווח 0.1 / 0 / -0.1
    rr = C.safe(lambda: af.run(req(safety_margin_m=s), fetch_flat))  # הרצה
    act = ("terrain" if rr["summary"]["rejected"]["terrain"] else "pass") if isinstance(rr, dict) else rr  # סיבה
    mm = rr["rows"][0]["min_terrain_margin_m"] if isinstance(rr, dict) and rr["rows"] else None  # המרווח המדווח
    R.add(f"B1-28{sfx}s", "area_fire.run", "פסילה terrain (מרווח רכס)", "boundary",
          {"min_shell_height_m(exact)": SM, "safety_margin_m": s, "reported_margin_m": mm}, exp, act, source=f"{AF}:510-520",
          note="מרווח 0 בדיוק עובר; שלילי נפסל")  # רישום
R.add("B1-28e", "area_fire.run", "פסילה out_of_range", "valid", {"target": "40 ק\"מ צפונה", "mv": 684},
      "out_of_range", C.safe(reason_of, target_areas=[{"name": "far", "polygon": square(LAT0 + 40000 / af.M_PER_DEG_LAT, LON0, 100)}]),
      source=f"{AF}:465-467")  # רישום
R.add("B1-28f", "area_fire.run", "סדר פסילות", "ambiguous", {"min_range_m": RNG + 1, "max_tof_s": 0.001},
      "min_range", C.safe(reason_of, min_range_m=RNG + 1, max_tof_s=0.001), source=f"{AF}:470-476",
      note="שתי סיבות — הראשונה בסדר (min_range לפני max_tof) נספרת")  # רישום


def fetch_missing_terrain(cells):  # גבהי נקודות האזורים ידועים, תאי השטח בדרך חסרים
    out = []  # התוצאה
    for c in cells:  # כל תא
        on_area = any(abs(c[0] - p[0]) < 1e-9 and abs(c[1] - p[1]) < 1e-9 for p in (g_pt, t_pt))  # נקודת שיגור/מטרה
        out.append(FLAT if on_area else None)  # שאר התאים חסרים
    return out  # הגבהים


rr = C.safe(lambda: af.run(req(safety_margin_m=SM + 0.1), fetch_missing_terrain))  # מרווח שהיה נפסל, אבל השטח חסר
act = {"rows": len(rr["rows"]), "rejected_terrain": rr["summary"]["rejected"]["terrain"],
       "min_terrain_margin_m": rr["rows"][0]["min_terrain_margin_m"] if rr["rows"] else None} if isinstance(rr, dict) else rr  # תוצאה
R.add("B1-28g", "area_fire.run", "שטח חסר בבדיקת רכס (D-M7)", "invalid", {"terrain": "None בכל תאי הדרך", "safety_margin_m": SM + 0.1},
      "לא ידוע — לא 'עבר' בשקט (סימון נפרד)", act, ok=isinstance(act, dict) and act["rows"] == 0,
      source=f"{AF}:506-508", note="D-M7: תא בלי גובה מדולג; בלי אף תא, המסלול מתקבל עם min_terrain_margin=None")  # רישום

# ═══════════ visibility: ירוק/אדום ═══════════
RAD = {"name": "R1", "lat": LAT0, "lon": LON0, "h_antenna": 5.0, "range_km": 10.0, "start": None, "end": None, "margin_deg": 0.0}  # מכ"ם
E = 100.0  # שטח שטוח 100 מ'


def fetch_e(cells):  # שטח שטוח
    return [E for _ in cells]  # גבהים


def vis_row(points):  # שורת מסלול סינתטית עם נקודות [lat,lon,alt,t]
    return {"launch": [LAT0, LON0, E], "path": [[la, lo, alt, float(k)] for k, (la, lo, alt) in enumerate(points)]}  # שורה


def north_lat_hav(d):  # רוחב שבו _haversine_az נותן d בדיוק
    x0 = LAT0 + d / (af.R_EARTH * math.pi / 180.0)  # ניחוש
    x = C.find_exact(lambda la: af._haversine_az(LAT0, LON0, la, LON0)[0], d, x0)  # מדויק
    return x if x is not None else x0  # או הניחוש


def horizon_at(d, h_obs):  # שחזור חישוב האופק של visibility לקרן צפונה (בדיוק אותם ביטויים)
    samples, dd = [], af.TERRAIN_RES_M  # דגימות
    while dd <= d:  # עד הנקודה (far = d)
        samples.append(dd)  # מרחק
        dd += max(af.TERRAIN_RES_M, dd * af.RAY_STEP_FRAC)  # הצעד
    hmax, hz = -float("inf"), []  # אופק מצטבר
    for s in samples:  # כל דגימה
        drop = s * s / (2 * af.R_EARTH) * (1 - af.REFRACTION_K)  # עקמומיות
        hmax = max(hmax, (E - drop - h_obs) / s)  # האופק
        hz.append(hmax)  # עד כאן
    import bisect  # חיפוש
    j = bisect.bisect_left(samples, d) - 1  # הדגימה האחרונה לפני הנקודה
    return hz[j] if 0 <= j < len(hz) else -float("inf")  # האופק


d_v = 8000.0  # מרחק הנקודה
la_v = north_lat_hav(d_v)  # מיקום
dist_v = af._haversine_az(LAT0, LON0, la_v, LON0)[0]  # המרחק בפועל
H_OBS = E + 5.0  # גובה האנטנה
HZ = horizon_at(dist_v, H_OBS)  # האופק לפני הנקודה
drop_v = dist_v * dist_v / (2 * af.R_EARTH) * (1 - af.REFRACTION_K)  # עקמומיות בנקודה
def _green(a):  # האם הנקודה בגובה a ירוקה
    return af.visibility([vis_row([(la_v, LON0, a)])], [RAD], fetch_e)["masks"][0][0] == 1  # המסיכה


alt_eq = C.bisect_float(_green, 0.0, 3000.0)[1]  # הגובה הנמוך ביותר שנצבע ירוק (שכן צמוד לאדום)
LHS_EQ = (alt_eq - drop_v - H_OBS) / dist_v  # שיפוע הנקודה בגובה הזה
print("visibility boundary: lhs", repr(LHS_EQ), "hz", repr(HZ), "equal", LHS_EQ == HZ)  # האם שוויון מדויק
for sfx, alt, exp in [("a", alt_eq - 0.01, 0), ("b", alt_eq, 1), ("c", alt_eq + 0.01, 1)]:  # מתחת/על/מעל
    v = C.safe(af.visibility, [vis_row([(la_v, LON0, alt)])], [RAD], fetch_e)  # נראות
    act = v["masks"][0][0] if isinstance(v, dict) else v  # המסיכה
    R.add(f"B1-29{sfx}", "area_fire.visibility", "ירוק/אדום (שוויון לאופק)", "boundary",
          {"dist_m": dist_v, "alt_m": alt, "alt_at_horizon(exact)": alt_eq}, exp, act, source=f"{AF}:715",
          note=f">= : הגובה הנמוך ביותר שנצבע ירוק; שיפוע={LHS_EQ!r}, אופק={HZ!r}, שוויון מדויק={LHS_EQ == HZ}")  # רישום

for sfx, d, exp in [("d", 9999.9, 1), ("e", 10000.0, 1), ("f", 10000.1, 0)]:  # סביב טווח המכ"ם
    la = north_lat_hav(d)  # מיקום
    dd = af._haversine_az(LAT0, LON0, la, LON0)[0]  # המרחק בפועל
    v = C.safe(af.visibility, [vis_row([(la, LON0, 3000.0)])], [RAD], fetch_e)  # נראות (גבוה — תמיד מעל האופק)
    R.add(f"B1-29{sfx}", "area_fire.visibility", "טווח המכ\"ם (d ≤ r_max)", "boundary", {"dist_m": dd, "range_km": 10}, exp,
          v["masks"][0][0] if isinstance(v, dict) else v, source=f"{AF}:679", note="d = r_max בטווח")  # רישום
v = C.safe(af.visibility, [vis_row([(LAT0 + 0.5 / 111195.0, LON0, 3000.0)])], [RAD], fetch_e)  # חצי מטר מהמכ"ם
R.add("B1-29g", "area_fire.visibility", "נקודה פחות מ-1 מ' מהמכ\"ם", "ambiguous", {"dist_m": 0.5},
      "UNCLEAR: נקודה ישר מעל המכ\"ם — גלויה או לא? (הקוד מדלג על d<1 → אדום)", v["masks"][0][0] if isinstance(v, dict) else v,
      source=f"{AF}:679")  # רישום
for sfx, (st, en), exp in [("h", (350.0, 10.0), 1), ("i", (0.0, 10.0), 1), ("j", (0.0001, 10.0), 0), ("k", (10.0, 350.0), 0)]:  # גזרה סביב 0°
    la = north_lat_hav(5000.0)  # נקודה צפונה (אזימוט 0)
    v = C.safe(af.visibility, [vis_row([(la, LON0, 3000.0)])], [dict(RAD, start=st, end=en)], fetch_e)  # נראות
    R.add(f"B1-29{sfx}", "area_fire.visibility", "גזרת המכ\"ם", "boundary", {"az": 0.0, "start": st, "end": en}, exp,
          v["masks"][0][0] if isinstance(v, dict) else v, source=f"{AF}:625-631, 679")  # רישום

v = C.safe(af.visibility, [vis_row([(north_lat_hav(5000.0), LON0, 3000.0)])], [], fetch_e)  # בלי מכ"מים
R.add("B1-29l", "area_fire.visibility", "בלי מכ\"מים", "valid", {"radars": 0}, 0, v["masks"][0][0] if isinstance(v, dict) else v,
      source=f"{AF}:659-660", note="החלטה 14: הכול אדום")  # רישום
radars31 = [dict(RAD, name=f"R{k + 1}") for k in range(31)]  # 31 מכ"מים זהים
v = C.safe(af.visibility, [vis_row([(north_lat_hav(5000.0), LON0, 3000.0)])], radars31, fetch_e)  # נראות
act = {"radars_in_stats": len(v["radars"]), "mask": v["masks"][0][0], "warning": any(("הושמט" in str(s)) or ("30" in str(s.get("error", ""))) for s in v["radars"])} if isinstance(v, dict) else v  # תוצאה
R.add("B1-29m", "area_fire.visibility", "יותר מ-30 מכ\"מים", "boundary", {"radars": 31},
      "כל 31 המכ\"מים נבדקים, או הודעה מפורשת שהמכ\"ם ה-31 הושמט", act,
      ok=isinstance(act, dict) and (act["radars_in_stats"] == 31 or act["warning"]), source=f"{AF}:665-666", note="באג 14: השמטה שקטה")  # רישום
v = C.safe(af.visibility, [vis_row([(north_lat_hav(5000.0), LON0, 3000.0)])], radars31[:30], fetch_e)  # בדיוק 30
R.add("B1-29n", "area_fire.visibility", "בדיוק 30 מכ\"מים", "boundary", {"radars": 30}, 30, len(v["radars"]) if isinstance(v, dict) else v,
      source=f"{AF}:665")  # רישום


def fetch_hole(cells):  # המכ"ם ידוע, כל תאי השטח חסרים
    return [E if abs(c[0] - LAT0) < 1e-9 and abs(c[1] - LON0) < 1e-9 else None for c in cells]  # רק המכ"ם


def ridge_fetch(cells):  # רכס 1000 מ' ב-3 ק"מ צפונה
    out = []  # התוצאה
    for la, lo in cells:  # כל תא
        d = af._haversine_az(LAT0, LON0, la, lo)[0]  # מרחק
        out.append(1000.0 if 2800 <= d <= 3200 else E)  # רכס
    return out  # הגבהים


pt_behind = (north_lat_hav(6000.0), LON0, 300.0)  # מטרה נמוכה מאחורי הרכס
v1 = C.safe(af.visibility, [vis_row([pt_behind])], [RAD], ridge_fetch)  # שטח ידוע
R.add("B1-29o", "area_fire.visibility", "רכס חוסם (ידוע)", "valid", {"ridge_m": 1000, "target_alt": 300}, 0,
      v1["masks"][0][0] if isinstance(v1, dict) else v1, source=f"{AF}:700-716")  # רישום
v2 = C.safe(af.visibility, [vis_row([pt_behind])], [RAD], fetch_hole)  # שטח חסר
act = v2["masks"][0][0] if isinstance(v2, dict) else v2  # המסיכה
R.add("B1-29p", "area_fire.visibility", "שטח חסר (D-M7)", "invalid", {"terrain": "None בכל התאים", "target_alt": 300},
      "לא ידוע (לא ירוק)", act, ok=(act == 0), source=f"{AF}:703-706", note="D-M7: שטח חסר מדולג → הנקודה ירוקה")  # רישום

# ═══════════ area_track: קודי מצב ═══════════
for sfx, r, exp in [("a", {"track_state": "tracked", "status": "blocked"}, 5), ("b", {"track_state": "coasting", "status": "blocked"}, 4),
                    ("c", {"track_state": "detected_untracked", "status": "detected"}, 3), ("d", {"status": "doppler_blind"}, 2),
                    ("e", {"status": "blocked"}, 1), ("f", {"status": "out_of_range"}, 0)]:  # מיפוי
    R.add(f"B1-30{sfx}", "area_track.point_code", "קוד מצב", "valid", r, exp, at.point_code(r), source="area_track.py:27-34")  # רישום
R.add("B1-30g", "area_track.point_code", "סטטוס לא מוכר", "ambiguous", {"status": "weird"},
      "UNCLEAR: איזה קוד צריך לקבל סטטוס לא מוכר? (כיום 0 = out_of_range בשקט)", at.point_code({"status": "weird"}),
      source="area_track.py:34")  # רישום
R.add("B1-30h", "area_track (נצפה ≥3)", "סף 'נצפה'", "boundary", {"codes": [2, 3, 4]}, [False, True, True],
      [c >= 3 for c in (at.point_code({"status": "doppler_blind"}), at.point_code({"status": "detected"}), at.point_code({"track_state": "coasting"}))],
      source="radar_android.py:442", note="doppler_blind לא 'נצפה'; detected כן")  # רישום

rows_tc = [{"launch": [LAT0, LON0, E], "path": [[LAT0 + (2000 + 150 * k) / 111195.0, LON0, 1500.0, float(k)] for k in range(21)]}]  # מסלול 2→5 ק"מ צפונה
radars_tc = at.parse_radars([{"name": "R1", "body": {"lat": LAT0, "lon": LON0, "range_km": 15, "track_mode": "track", "scan_mode": "phased",
                                                      "revisit_s": 0.5, "vertical_center_deg": 20, "vertical_width_deg": 60}}])  # מכ"ם
tc = C.safe(at.track_check, rows_tc, radars_tc, fetch_e)  # הבדיקה המלאה
act = {"states": tc["states"][0], "row": tc["rows"][0], "summary": {k: tc["summary"][k] for k in ("trajectories_tracked", "points_by_state")}} if isinstance(tc, dict) else tc  # תוצאה
R.add("B1-30i", "area_track.track_check", "בדיקה מלאה (דוגמה מספרית)", "valid",
      {"radar": [LAT0, LON0], "path": "2→5 ק\"מ צפונה, 1500 מ', 150 מ'/ש'", "scan": "phased 0.5s, M/N 2/3"},
      "המסלול נעקב (tk=1), רוב הנקודות בקוד 5", act, ok=isinstance(act, dict) and act["row"]["tk"] == 1,
      source="area_track.py:51-136")  # רישום
print("t3 done:", len(R.items))  # סיום
