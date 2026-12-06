# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
B1 / קבוצה 1: פיזיקת מכ"ם (radar_physics) וכלי מעקב המכ"ם (radar_track, radar_service).
בדיקות 1-17 מסעיף 14 של _analysis/03_algorithms.md, ושלשות גבול לכל סף בסעיף 2 של categories.md.
התוצאה הצפויה נכתבה לפני ההרצה, לפי משמעות הקטגוריה; D-M7 (שטח בלי גובה = "לא ידוע") מוחל.
"""

import math  # חישובים
import b1_common as C  # התשתית המשותפת (ISO ראשון, חסימת רשת, רישום)

import radar_physics as rph  # המודול הנבדק — מהעותק המבודד
import radar_track as rt  # המודול הנבדק
import radar_service as rs  # הצינור המלא

R = C.Recorder("t1_radar")  # קובץ התוצאות של הקבוצה
RP, RT = "radar_physics.py", "radar_track.py"  # קיצורים למקור

# ═══════════ radar_physics ═══════════
MDV = 10.28888  # 20 קשר במ'/ש' (כמו בהצעת הבדיקה)
LAM = 299792458.0 / 3e9  # אורך גל ב-3 GHz
PRF = 1000.0  # תדר חזרה
VB = LAM * PRF / 2.0  # מהירות עיוורת בסיסית

# בדיקה 1: v סביב MDV — מתחת: עיוור; בדיוק: מתגלה; מעל: מתגלה
for i, (v, exp) in enumerate([(10.28887, False), (10.28888, True), (10.289, True)]):  # שלשת גבול
    R.add(f"B1-01{'abc'[i]}", "radar_physics._doppler_detectable", "doppler_blind (v<MDV)", "boundary",
          {"v": v, "mdv": MDV, "lambda": LAM, "prf": PRF}, exp, C.safe(rph._doppler_detectable, v, MDV, LAM, PRF),
          source=f"{RP}:80", note="מתחת ל-MDV = עיוור; שוויון מתגלה (< חד)")  # רישום

# בדיקה 2: סביב המהירות העיוורת הראשונה, |v − v_b| = MDV בדיוק
V_UP = VB + 10.0  # מהירות מעל v_b
MDV_UP = V_UP - VB  # MDV שבו |v−v_b| == MDV בדיוק (בלי שגיאת עיגול)
for i, (v, exp) in enumerate([(V_UP - 0.001, False), (V_UP, True), (V_UP + 0.001, True)]):  # שלשה מעל v_b
    R.add(f"B1-02{'abc'[i]}", "radar_physics._doppler_detectable", "doppler_blind (חור סביב v_b)", "boundary",
          {"v": v, "v_b": VB, "mdv": MDV_UP}, exp, C.safe(rph._doppler_detectable, v, MDV_UP, LAM, PRF),
          source=f"{RP}:85-87", note="חור ±MDV סביב n·v_b; |v−v_b|=MDV בדיוק = מתגלה")  # רישום
V_DN = VB - 10.0  # מהירות מתחת ל-v_b
MDV_DN = VB - V_DN  # |v−v_b| == MDV בדיוק
for i, (v, exp) in enumerate([(V_DN - 0.001, True), (V_DN, True), (V_DN + 0.001, False)]):  # שלשה מתחת ל-v_b
    R.add(f"B1-02{'def'[i]}", "radar_physics._doppler_detectable", "doppler_blind (חור סביב v_b, צד תחתון)", "boundary",
          {"v": v, "v_b": VB, "mdv": MDV_DN}, exp, C.safe(rph._doppler_detectable, v, MDV_DN, LAM, PRF),
          source=f"{RP}:85-87", note="")  # רישום
R.add("B1-02g", "radar_physics._doppler_detectable", "doppler (דוגמה מספרית)", "valid",
      {"v": [45.0, 75.0], "v_b": round(VB, 4), "mdv": MDV}, [False, True],
      [rph._doppler_detectable(45.0, MDV, LAM, PRF), rph._doppler_detectable(75.0, MDV, LAM, PRF)],
      source=f"{RP}:75-88", note=f"v_b={VB!r} מ'/ש'; 45 → n=1 עיוור; 75 → n=2 מתגלה")  # דוגמה למדריך
R.add("B1-02h", "radar_physics._doppler_detectable", "doppler (MDV=0)", "boundary", {"v": VB, "mdv": 0.0},
      True, C.safe(rph._doppler_detectable, VB, 0.0, LAM, PRF), source=f"{RP}:86",
      note="MDV=0: אין חורים כלל, גם בדיוק על v_b")  # MDV אפס

# בדיקה 3: הפסד סריקה סביב max_scan=60
for i, (ang, exp) in enumerate([(59.9999, "covered"), (60.0, "covered"), (60.0001, 0.0)]):  # שלשה
    act = C.safe(rph._scan_loss_factor, ang, 0.0, 60.0)  # הגורם
    ok = (act > 0) if exp == "covered" else (act == 0.0)  # מכוסה = גורם חיובי
    R.add(f"B1-03{'abc'[i]}", "radar_physics._scan_loss_factor", "blocked/sector", "boundary",
          {"bearing": ang, "boresight": 0, "max_scan": 60}, exp, act, ok=ok, source=f"{RP}:109-111",
          note="שוויון לזווית המרבית = מכוסה")  # רישום
R.add("B1-03d", "radar_physics._scan_loss_factor", "scan loss (דוגמה מספרית)", "valid", {"bearing": 60, "max_scan": 60},
      "≈0.7071", rph._scan_loss_factor(60.0, 0.0, 60.0), ok=abs(rph._scan_loss_factor(60.0, 0.0, 60.0) - 0.70711) < 1e-4,
      source=f"{RP}:111", note="√cos60°")  # דוגמה

# בדיקה 4: max_scan מעל 90 — זווית בין 90 ל-max_scan
for i, ang in enumerate([89.9999, 90.0, 90.0001, 120.0]):  # שלשת גבול ב-90 ועוד 120
    act = C.safe(rph._scan_loss_factor, ang, 0.0, 180.0)  # הגורם
    ok = isinstance(act, float) and math.isfinite(act) and act >= 0  # ערך חוקי, בלי קריסה
    R.add(f"B1-04{'abcd'[i]}", "radar_physics._scan_loss_factor", "blocked/sector (max_scan>90)", "boundary",
          {"bearing": ang, "boresight": 0, "max_scan": 180}, "ערך חוקי ≥0 (0 = לא מכוסה), בלי חריגה", act, ok=ok,
          source=f"{RP}:43, 109-111", note="באג 1: √ של cos שלילי")  # רישום

# בדיקה 5: משוואת המכ"ם — ברירות מחדל ופרופיל TPQ-50
rmax = rph._radar_max_range_m(100, 30, 3000, 2, -100)  # ברירות המחדל
R.add("B1-05a", "radar_physics._radar_max_range_m", "תקרת מכ\"ם (דוגמה מספרית)", "valid",
      {"power_kw": 100, "gain_dbi": 30, "freq_mhz": 3000, "rcs_m2": 2, "sens_dbm": -100}, "≈39875 מ' (±5)", rmax,
      ok=abs(rmax - 39875) < 5, source=f"{RP}:46-60")  # רישום
rtpq = rph._radar_max_range_m(0.5, 25, 1300, 0.0316, -126.78)  # TPQ-50
R.add("B1-05b", "radar_physics._radar_max_range_m", "תקרת מכ\"ם (TPQ-50)", "valid",
      {"power_kw": 0.5, "gain_dbi": 25, "freq_mhz": 1300, "rcs_m2": 0.0316, "sens_dbm": -126.78}, "≈15004 מ' (±15)",
      rtpq, ok=abs(rtpq - 15004) < 15, source=f"{RP}:46-60", note="radar-profiles: range_km 15")  # רישום
R.add("B1-05c", "radar_physics._max_unambiguous_range_m", "טווח חד-משמעי", "valid", {"prf": 1000},
      149896.229, round(rph._max_unambiguous_range_m(1000), 3), source=f"{RP}:91-94")  # R_u
R.add("B1-05d", "radar_physics._lobing_factor", "ריבוד θ=0", "valid", {"theta": 0, "rho": 0.5}, 1.5,
      rph._lobing_factor(0.0, 15.0, LAM, 0.5), source=f"{RP}:63-72")  # 1+ρ

# בדיקה 6: קליטת פרמטרים וצמידה
P = rph._parse_radar_common_params  # קיצור
cases6 = [  # (שם, קלט, שדה, צפוי, סוג, הערה)
    ("a", {"range_km": "nan"}, "range_km", 50.0, "invalid", "NaN → ברירת מחדל"),
    ("b", {"range_km": 0.49}, "range_km", 0.5, "boundary", "מתחת למינימום → נצמד"),
    ("c", {"range_km": 0.5}, "range_km", 0.5, "boundary", "בדיוק המינימום"),
    ("d", {"range_km": 0.51}, "range_km", 0.51, "boundary", "מעל המינימום"),
    ("e", {"range_km": 300}, "range_km", 300.0, "boundary", "בדיוק המקסימום"),
    ("f", {"range_km": 300.01}, "range_km", 300.0, "boundary", "מעל המקסימום → נצמד"),
    ("g", {"range_km": "abc"}, "range_km", 50.0, "invalid", "לא מספרי → ברירת מחדל"),
    ("h", {"range_km": 10, "min_range_km": 12}, "min_range_km", 10.0, "invalid", "min > range → נצמד ל-range"),
    ("i", {"max_scan_deg": 4.9}, "max_scan_deg", 5.0, "boundary", ""),
    ("j", {"max_scan_deg": 180.1}, "max_scan_deg", 180.0, "boundary", ""),
    ("k", {"mdv_kt": -1}, "mdv_kt", 0.0, "invalid", ""),
    ("l", {"target_heading_deg": -90}, "target_heading_deg", 270.0, "valid", "mod 360"),
]
for sfx, inp, key, exp, kind, note in cases6:  # כל מקרה
    R.add(f"B1-06{sfx}", "radar_physics._parse_radar_common_params", f"צמידת {key}", kind, inp, exp,
          C.safe(lambda: P(inp)[key]), source=f"{RP}:114-166", note=note)  # רישום
act = P({"h_antenna": -50})["h_antenna"]  # גובה אנטנה שלילי
R.add("B1-06m", "radar_physics._parse_radar_common_params", "צמידת h_antenna", "invalid", {"h_antenna": -50},
      "נצמד ל-≥0 או נדחה", act, ok=act >= 0, source=f"{RP}:129", note="באג 8: אין צמידה לגובה אנטנה")  # רישום
R.add("B1-06n", "radar_physics._parse_radar_common_params", "reflectivity לא מוכר", "ambiguous", {"reflectivity": "ice"},
      "UNCLEAR: האם ערך לא מוכר צריך לחזור כשגיאה או להפוך בשקט ל-land?", P({"reflectivity": "ice"})["reflectivity_key"],
      source=f"{RP}:147-149", note="categories ❓: נופל בשקט לברירת המחדל")  # רישום
R.add("B1-06o", "radar_physics._parse_radar_common_params", "antenna_type לא מוכר", "ambiguous", {"antenna_type": "aesa"},
      "UNCLEAR: האם ערך לא מוכר צריך לחזור כשגיאה או להפוך בשקט ל-generic?", P({"antenna_type": "aesa"})["antenna_type"],
      source=f"{RP}:151-153", note="categories ❓")  # רישום

# ═══════════ radar_track.evaluate_points ═══════════
RAD = {"lat": 31.0, "lon": 35.0, "h_msl": 115.0}  # מכ"ם: קרקע 100 + אנטנה 15
GROUND = 100.0  # שטח שטוח


def pt(lat, lon, alt, t=0.0, ve=0.0, vn=0.0, vu=0.0):  # נקודת מסלול במבנה של normalize_trajectory
    return {"t": t, "lat": lat, "lon": lon, "alt": alt, "ve": ve, "vn": vn, "vu": vu,
            "speed": math.sqrt(ve * ve + vn * vn + vu * vu)}  # כולל גודל המהירות


def north_lat(d, radar=RAD):  # קו רוחב שבו המרחק הקרקעי צפונה מהמכ"ם שווה ל-d בדיוק (אם אפשר)
    x0 = radar["lat"] + d / rt.DEG_TO_M  # ניחוש
    x = C.find_exact(lambda la: rt.haversine_m(radar["lat"], radar["lon"], la, radar["lon"]), d, x0)  # ערך מדויק
    return x if x is not None else x0  # אחרת הניחוש


def params(**kw):  # פרמטרים בסיסיים + דריסות
    p = {"range_km": 10.0, "min_range_km": 0.0, "ridge_margin_deg": 0.0, "vertical_center_deg": 0.0, "vertical_width_deg": 10.0}  # בסיס
    p.update(kw)  # דריסות
    return p  # הפרמטרים


def physics(**kw):  # פיזיקה מוזרקת "שקופה" + דריסות
    ph = {"ceiling_m": 1e9, "lobing": lambda e: 1.0, "scan_loss": lambda b: 1.0, "doppler_ok": lambda v: True}  # בסיס
    ph.update(kw)  # דריסות
    return ph  # הפיזיקה


def evaluate(traj, p, ph, radar=RAD, ground=lambda la, lo: GROUND):  # הערכה עם שטח סינתטי
    plan = rt.plan_terrain_samples(radar, traj, p["range_km"] * 1000.0)  # תכנון דגימות
    elevs = [ground(la, lo) for (la, lo) in plan["cells"]]  # גבהים סינתטיים
    prof = rt.build_horizon_profiles(plan, elevs, radar["h_msl"])  # פרופילים
    return rt.evaluate_points(traj, radar, p, ph, plan, prof)  # תוצאה


def st(r):  # סטטוס/סיבה כמחרוזת
    return f"{r['status']}/{r['reason']}"  # למשל blocked/terrain


def alt_for(d, deg=1.0, radar=RAD):  # גובה שנותן עילוי של deg מעלות במרחק d
    return radar["h_msl"] + rt.curvature_drop_m(d) + d * math.tan(math.radians(deg))  # מעל האופק


# בדיקה 7: out_of_range — מרחק קרקעי מול range=10 ק"מ
for i, (d, exp) in enumerate([(9999.9, "detected/ok"), (10000.0, "detected/ok"), (10000.1, "out_of_range/out_of_range")]):  # שלשה
    la = north_lat(d)  # מיקום מדויק
    p0 = pt(la, 35.0, alt_for(d))  # הנקודה
    dd = rt.haversine_m(31.0, 35.0, la, 35.0)  # המרחק בפועל
    R.add(f"B1-07{'abc'[i]}", "radar_track.evaluate_points", "out_of_range", "boundary", {"dist_m": dd, "range_km": 10},
          exp, C.safe(lambda: st(evaluate([p0], params(), physics())[0])), source=f"{RT}:320", note="> חד: d=range בטווח")  # רישום

# בדיקה 8: min_range (טווח אלכסוני) — נקודות ישר מעל המכ"ם, שדה ראייה [0°,90°]
for i, (dh, exp) in enumerate([(999.9, "blocked/min_range"), (1000.0, "detected/ok"), (1000.1, "detected/ok")]):  # שלשה
    p0 = pt(31.0, 35.0, 115.0 + dh)  # ישר מעל
    g = rt.point_geometry(RAD, p0)  # גיאומטריה
    R.add(f"B1-08{'abc'[i]}", "radar_track.evaluate_points", "blocked/min_range", "boundary",
          {"slant_m": g["slant_m"], "min_range_km": 1.0}, exp,
          C.safe(lambda: st(evaluate([p0], params(min_range_km=1.0, vertical_center_deg=45.0, vertical_width_deg=90.0), physics())[0])),
          source=f"{RT}:322", note="< חד: slant=min לא חסום")  # רישום
p_hi = pt(north_lat(500.0), 35.0, 115.0 + 2000.0)  # 500 מ' אופקית, 2 ק"מ מעל — slant>min
R.add("B1-08d", "radar_track.evaluate_points", "min_range מול range (חפיפה)", "ambiguous",
      {"dist_m": 500, "dh_m": 2000, "min_range_km": 1.0}, "detected/ok",
      C.safe(lambda: st(evaluate([p_hi], params(min_range_km=1.0, vertical_center_deg=45.0, vertical_width_deg=90.0), physics())[0])),
      source=f"{RT}:320-322", note="נקודה קרובה אופקית אבל גבוהה: slant 2.06 ק\"מ > min → לא 'אזור מת' (מתועד בחפיפה 6.1)")  # רישום

# בדיקה 9: שדה ראייה אנכי — גבול עליון וגבול תחתון בדיוק
d9 = 5000.0  # מרחק
la9 = north_lat(d9)  # מיקום
a_up = alt_for(d9, 2.0)  # נקודה בעילוי ~2°
e_up = rt.point_geometry(RAD, pt(la9, 35.0, a_up))["elev_deg"]  # העילוי המדויק
for i, (da, exp) in enumerate([(-1.0, "detected/ok"), (0.0, "detected/ok"), (1.0, "blocked/elevation")]):  # מתחת/על/מעל
    p0 = pt(la9, 35.0, a_up + da)  # הנקודה
    R.add(f"B1-09{'abc'[i]}", "radar_track.evaluate_points", "blocked/elevation (גבול עליון)", "boundary",
          {"elev_deg": rt.point_geometry(RAD, p0)["elev_deg"], "v_hi": e_up}, exp,
          C.safe(lambda: st(evaluate([p0], params(vertical_center_deg=0.0, vertical_width_deg=2 * e_up), physics())[0])),
          source=f"{RT}:330", note="קצוות כלולים")  # רישום
a_dn = 110.0  # נקודה מתחת לאופק האנטנה
e_dn = rt.point_geometry(RAD, pt(la9, 35.0, a_dn))["elev_deg"]  # עילוי שלילי
for i, (da, exp) in enumerate([(1.0, "detected/ok"), (0.0, "detected/ok"), (-1.0, "blocked/elevation")]):  # מעל/על/מתחת
    p0 = pt(la9, 35.0, a_dn + da)  # הנקודה
    R.add(f"B1-09{'def'[i]}", "radar_track.evaluate_points", "blocked/elevation (גבול תחתון)", "boundary",
          {"elev_deg": rt.point_geometry(RAD, p0)["elev_deg"], "v_lo": e_dn}, exp,
          C.safe(lambda: st(evaluate([p0], params(vertical_center_deg=0.0, vertical_width_deg=-2 * e_dn), physics())[0])),
          source=f"{RT}:330", note="")  # רישום

# בדיקה 10: תקרת המכ"ם (טווח אלכסוני מול ceiling)
p10 = pt(la9, 35.0, a_up)  # נקודה ב-5 ק"מ
s10 = rt.point_geometry(RAD, p10)["slant_m"]  # הטווח האלכסוני
for i, (ceil, exp) in enumerate([(s10 + 0.1, "detected/ok"), (s10, "detected/ok"), (s10 - 0.1, "blocked/radar_range")]):  # שלשה
    R.add(f"B1-10{'abc'[i]}", "radar_track.evaluate_points", "blocked/radar_range", "boundary",
          {"slant_m": s10, "ceiling_m": ceil}, exp,
          C.safe(lambda: st(evaluate([p10], params(vertical_width_deg=10.0), physics(ceiling_m=ceil))[0])),
          source=f"{RT}:351", note="> חד: slant=ceiling בטווח")  # רישום

# גשם: תקרה יבשה גדולה, תקרה רטובה סביב slant
A_DB = 3.0  # הנחתה הלוך-חזור קבועה (dB)
fac = 10 ** (-A_DB / 40.0)  # הגורם על הטווח
X_eq = C.find_exact(lambda x: x * fac, s10, s10 / fac)  # תקרה יבשה שנותנת תקרה רטובה == slant
for i, (X, exp) in enumerate([(X_eq * 1.0001, "detected/ok"), (X_eq, "detected/ok"), (X_eq * 0.9999, "blocked/rain")]):  # שלשה
    R.add(f"B1-10{'def'[i]}", "radar_track.evaluate_points", "blocked/rain", "boundary",
          {"slant_m": s10, "ceiling_dry": X, "ceiling_wet": X * fac, "rain_db": A_DB}, exp,
          C.safe(lambda: st(evaluate([p10], params(), physics(ceiling_m=X, rain_db=lambda g, q: A_DB))[0])),
          source=f"{RT}:347, 353", note="רטוב < slant ≤ יבש → rain")  # רישום

# גזרה של מערך מופעים: מכ"ם על קו המשווה, נקודה מזרחה (אזימוט 90.0 בדיוק)
RAD0 = {"lat": 0.0, "lon": 0.0, "h_msl": 115.0}  # מכ"ם בקו המשווה
pE = pt(0.0, 0.05, alt_for(5560.0, 1.0, RAD0))  # נקודה מזרחה
brgE = rt.point_geometry(RAD0, pE)["bearing_deg"]  # האזימוט (90.0)
for i, (bs, exp) in enumerate([(30.001, "detected/ok"), (30.0, "detected/ok"), (29.999, "blocked/sector")]):  # זווית סריקה 59.999/60/60.001
    ph = physics(scan_loss=lambda b, bs=bs: rph._scan_loss_factor(b, bs, 60.0))  # מערך מופעים
    R.add(f"B1-10{'ghi'[i]}", "radar_track.evaluate_points", "blocked/sector", "boundary",
          {"bearing": brgE, "boresight": bs, "max_scan": 60}, exp,
          C.safe(lambda: st(evaluate([pE], params(), ph, radar=RAD0)[0])), source=f"{RT}:349; {RP}:109", note="")  # רישום

# שטח: שיפוע המטרה מול האופק בדיוק (פרופיל סינתטי של פח אחד)
g10 = rt.point_geometry(RAD, p10)  # גיאומטריה
tslope = g10["dh_m"] / g10["dist_m"]  # שיפוע המטרה
plan1 = {"start": 0.0, "bin_deg": 360.0, "n_bins": 1}  # פח יחיד
for i, (hz, exp) in enumerate([(tslope - 1e-6, "detected/ok"), (tslope, "detected/ok"), (tslope + 1e-6, "blocked/terrain")]):  # שלשה
    R.add(f"B1-10{'jkl'[i]}", "radar_track.evaluate_points", "blocked/terrain", "boundary",
          {"tgt_slope": tslope, "horizon_slope": hz, "margin": 0}, exp,
          C.safe(lambda: st(rt.evaluate_points([p10], RAD, params(), physics(), plan1, {0: ([100.0], [hz])})[0])),
          source=f"{RT}:328", note="< חד: שוויון = גלוי")  # רישום
R.add("B1-10m", "radar_track.evaluate_points", "blocked/terrain (מרווח רכס)", "boundary",
      {"tgt_slope": tslope, "horizon_slope": tslope, "ridge_margin_deg": 0.01}, "blocked/terrain",
      C.safe(lambda: st(rt.evaluate_points([p10], RAD, params(ridge_margin_deg=0.01), physics(), plan1, {0: ([100.0], [tslope])})[0])),
      source=f"{RT}:305, 328", note="על האופק בדיוק, אבל עם מרווח 0.01° → חסום")  # רישום

# דופלר בתוך evaluate_points: מהירות רדיאלית 5 מ'/ש' < MDV
ph_d = physics(doppler_ok=lambda v: rph._doppler_detectable(v, MDV, LAM, PRF))  # דופלר אמיתי
p_slow = pt(la9, 35.0, a_up, vn=5.0)  # נעה צפונה (מתרחקת) ב-5 מ'/ש'
p_fast = pt(la9, 35.0, a_up, vn=75.0)  # 75 מ'/ש'
R.add("B1-10n", "radar_track.evaluate_points", "doppler_blind", "valid", {"radial_ms": "≈5"}, "doppler_blind/doppler",
      C.safe(lambda: st(evaluate([p_slow], params(), ph_d)[0])), source=f"{RT}:355")  # רישום
R.add("B1-10o", "radar_track.evaluate_points", "detected", "valid", {"radial_ms": "≈75"}, "detected/ok",
      C.safe(lambda: st(evaluate([p_fast], params(), ph_d)[0])), source=f"{RT}:319")  # רישום


# בדיקה 11: רכס במרחק 5 ק"מ, נקודה ב-10 ק"מ מאחוריו
def ridge(la, lo):  # שטח: 600 מ' בין 4.8 ל-5.2 ק"מ צפונה, אחרת 100
    d = rt.haversine_m(31.0, 35.0, la, lo)  # מרחק מהמכ"ם
    return 600.0 if 4800 <= d <= 5200 else 100.0  # הרכס


p11 = pt(north_lat(10000.0), 35.0, 300.0)  # מטרה בגובה 300 מ' מאחורי הרכס
R.add("B1-11a", "radar_track.evaluate_points", "blocked/terrain (רכס ידוע)", "valid", {"ridge_m": 600, "target_alt": 300},
      "blocked/terrain", C.safe(lambda: st(evaluate([p11], params(), physics(), ground=ridge)[0])), source=f"{RT}:328")  # רישום
act = C.safe(lambda: st(evaluate([p11], params(), physics(), ground=lambda a, b: None)[0]))  # כל התאים חסרים
R.add("B1-11b", "radar_track.evaluate_points", "שטח חסר (D-M7)", "invalid", {"terrain": "None בכל התאים", "target_alt": 300},
      "unknown (לא detected ולא blocked)", act, ok=(act != "detected/ok"), source=f"{RT}:278-279, 328",
      note="D-M7: נקודה בלי נתוני שטח שמסומנת גלויה (detected) נרשמת כחריגה")  # הפסק לפי D-M7


def ridge_partial(la, lo):  # רק תאי הרכס חסרים
    d = rt.haversine_m(31.0, 35.0, la, lo)  # מרחק
    return None if 4800 <= d <= 5200 else 100.0  # חסר ברכס


act = C.safe(lambda: st(evaluate([p11], params(), physics(), ground=ridge_partial)[0]))  # תוצאה
R.add("B1-11c", "radar_track.evaluate_points", "שטח חסר חלקית (D-M7)", "invalid", {"terrain": "None בתאי הרכס בלבד"},
      "unknown (לא detected ולא blocked)", act, ok=(act not in ("detected/ok",)), source=f"{RT}:250-252",
      note="D-M7: תאי הרכס חסרים, השאר ידועים")  # רישום

# ═══════════ לוגיקת מעקב ═══════════


def results_seq(statuses, dt=1.0, brg=None):  # תוצאות שלב א1 סינתטיות
    out = []  # רשימה
    for k, s in enumerate(statuses):  # כל נקודה
        out.append({"t": k * dt, "status": "detected" if s else "blocked", "reason": "ok" if s else "terrain",
                    "bearing_deg": (brg(k) if brg else 0.0), "elev_deg": 0.0})  # רשומה
    return out  # הרשימה


SCAN_P = {"mode": "phased", "revisit_s": 1.0, "rot_period_s": 4.0, "phase_deg": 0.0, "track_rate_hz": 10.0,
          "max_ang_rate_dps": 30.0, "cue_delay_s": 1.0}  # סריקה במערך מופעים
res12 = results_seq([1, 1, 0, 0, 0, 0])  # גילוי ב-0,1 ואז החטאות עד 5
for i, (coast, exp_end) in enumerate([(1.999, 3.0), (2.0, 4.0), (2.001, 4.0)]):  # שלשה סביב coast=2
    trk = C.safe(rt.run_track_logic, res12, SCAN_P, {"m": 2, "n": 3, "coast_s": coast})  # הלוגיקה
    act = {k: trk["tracks"][0][k] for k in ("t_start", "t_end", "end_reason")} if isinstance(trk, dict) and trk["tracks"] else trk  # המעקב
    exp = {"t_start": 1.0, "t_end": exp_end, "end_reason": "terrain"}  # צפוי
    R.add(f"B1-12{'abc'[i]}", "radar_track.run_track_logic", "שבירת מעקב (coast)", "boundary",
          {"M/N": "2/3", "revisit": 1, "coast_s": coast, "detections": [0, 1], "misses": [2, 3, 4, 5]}, exp, act,
          source=f"{RT}:527, 538", note="פער=coast בדיוק → המעקב עדיין פתוח (> חד)")  # רישום
trk12 = rt.run_track_logic(res12, SCAN_P, {"m": 2, "n": 3, "coast_s": 2.0})  # המעקב לבדיקת מצבים
states12 = rt.track_states(res12, trk12["tracks"])  # מצב לכל נקודה
R.add("B1-12d", "radar_track.track_states", "tracked/coasting/detected_untracked", "valid", {"t": [0, 1, 2, 3, 4, 5]},
      ["detected_untracked", "tracked", "coasting", "coasting", "coasting", "blocked"], states12, source=f"{RT}:573-588",
      note="t=0 מזוהה לפני הפתיחה; 2-4 דעיכה עד השבירה ב-4; 5 אחרי השבירה")  # רישום
res12e = results_seq([1, 1, 1, 0, 0])  # מעקב שנמשך עד הסוף עם החטאות שלא עברו coast
trk12e = rt.run_track_logic(res12e, SCAN_P, {"m": 2, "n": 3, "coast_s": 8.0})  # coast ארוך
R.add("B1-12e", "radar_track.track_states", "coasting בסוף מסלול", "ambiguous", {"t": [0, 1, 2, 3, 4], "coast": 8},
      "UNCLEAR: האם נקודות אחרי הגילוי האחרון במעקב שנמשך עד הסוף צריכות להיות coasting או tracked?",
      rt.track_states(res12e, trk12e["tracks"]), source=f"{RT}:582", note="end_reason='end' → הקוד מציג tracked")  # רישום
R.add("B1-12f", "radar_track.run_track_logic", "פתיחת מעקב M מתוך N", "boundary",
      {"M/N": "2/3", "pattern": [1, 0, 1, 0, 0]}, 2.0,
      C.safe(lambda: rt.run_track_logic(results_seq([1, 0, 1, 0, 0]), SCAN_P, {"m": 2, "n": 3, "coast_s": 8})["tracks"][0]["t_start"]),
      source=f"{RT}:525-527", note="2 גילויים בחלון 3 → פתיחה בהזדמנות ה-3")  # רישום
R.add("B1-12g", "radar_track.run_track_logic", "פתיחת מעקב M מתוך N", "boundary",
      {"M/N": "2/3", "pattern": [1, 0, 0, 1, 0]}, [],
      C.safe(lambda: rt.run_track_logic(results_seq([1, 0, 0, 1, 0]), SCAN_P, {"m": 2, "n": 3, "coast_s": 8})["tracks"]),
      source=f"{RT}:525-527", note="הגילויים במרחק 3 הזדמנויות — לא באותו חלון של 3")  # רישום

# בדיקה 13: מכ"ם מעקב — קצב זוויתי מול max_ang_rate=30
SCAN_T = dict(SCAN_P, mode="tracker", track_rate_hz=2.0, cue_delay_s=0.0, max_ang_rate_dps=30.0)  # מכ"ם מעקב
for i, (rate, exp) in enumerate([(29.9, True), (30.0, True), (30.1, False)]):  # שלשה
    res13 = results_seq([1] * 11, dt=0.5, brg=lambda k, r=rate: k * r * 0.5)  # אזימוט עולה בקצב rate
    trk = rt.run_track_logic(res13, SCAN_T, {"m": 2, "n": 3, "coast_s": 8.0})  # הלוגיקה
    R.add(f"B1-13{'abc'[i]}", "radar_track.run_track_logic (tracker)", "angular_rate", "boundary",
          {"rate_dps": trk["rates"][3], "max_ang_rate_dps": 30}, {"track_opened": exp},
          {"track_opened": bool(trk["tracks"])}, source=f"{RT}:508", note="> חד: קצב=מרבי עדיין נעקב")  # רישום

# בדיקה 14: סיכום כיסוי
s14 = rt.summarize([{"t": 0.0, "status": "detected", "reason": "ok", "lat": 0, "lon": 0, "alt": 0, "dist_km": 0, "slant_km": 0},
                    {"t": 1.0, "status": "blocked", "reason": "terrain"},
                    {"t": 2.0, "status": "detected", "reason": "ok", "lat": 0, "lon": 0, "alt": 0, "dist_km": 0, "slant_km": 0}])  # שלוש נקודות
R.add("B1-14", "radar_track.summarize", "coverage_pct (דוגמה מספרית)", "valid", {"t": [0, 1, 2], "status": ["detected", "blocked", "detected"]},
      50.0, s14["coverage_pct"], source=f"{RT}:374-390", note="משקלים 0.5/1/0.5")  # רישום

# בדיקה 15-16: גשם
g15 = rt.rain_specific_attenuation(10.0, 10.0, 0.0, 0.0)  # γ
kh, ah, kv, av = rt.p838_coefficients(10.0)  # מקדמים
R.add("B1-15", "radar_track.rain_specific_attenuation", "גשם (דוגמה מספרית)", "valid", {"R_mmh": 10, "f_GHz": 10, "theta": 0, "tau": 0},
      "≈0.22 dB/ק\"מ; kH≈0.01217, αH≈1.2571", {"gamma": g15, "kH": kh, "aH": ah},
      ok=abs(g15 - 0.22) < 0.005 and abs(kh - 0.01217) < 2e-5 and abs(ah - 1.2571) < 2e-4, source=f"{RT}:642-662")  # רישום
for sfx, args, exp in [("a", (20000, 100, 5000, 3000), "≈11.84"), ("b", (20000, 3500, 5000, 3000), 0.0),
                       ("c", (20000, 100, 2000, 3000), 20.0), ("d", (20000, 100, 3000, 3000), 20.0),
                       ("e", (20000, 3000, 5000, 3000), 0.0), ("f", (20000, 100, 100, 3000), 20.0)]:  # כולל גבולות hi=top, lo=top, שווים
    act = rt.rain_path_km(*args)  # אורך בגשם
    R.add(f"B1-16{sfx}", "radar_track.rain_path_km", "אורך מסלול בגשם", "boundary" if sfx in "de" else "valid",
          {"slant_m": args[0], "radar_h": args[1], "target_alt": args[2], "rain_top": args[3]}, exp, act,
          ok=(abs(act - 11.84) < 0.01) if isinstance(exp, str) else act == exp, source=f"{RT}:665-673",
          note={"d": "hi=top בדיוק → כל הקו בגשם", "e": "lo=top בדיוק → אין גשם"}.get(sfx, ""))  # רישום
R.add("B1-16g", "radar_track.rain_specific_attenuation", "בלי גשם", "boundary", {"R_mmh": 0}, 0.0,
      rt.rain_specific_attenuation(0.0, 10.0, 0, 0), source=f"{RT}:656")  # R=0

# בדיקה 17: RCS לפי זווית
for sfx, ang, exp in [("a", 45.0, 0.02236), ("b", 0.0, 0.01), ("c", 90.0, 0.05), ("d", 180.0, 0.02), ("e", 135.0, 0.03162)]:  # זוויות
    act = rt.aspect_rcs(ang, 0.01, 0.05, 0.02)  # RCS
    R.add(f"B1-17{sfx}", "radar_track.aspect_rcs", "RCS לפי זווית", "valid" if sfx != "c" else "boundary",
          {"aspect_deg": ang, "nose/side/tail": [0.01, 0.05, 0.02]}, exp, act, ok=abs(act - exp) < 1e-4,
          source=f"{RT}:687-697")  # רישום
R.add("B1-17f", "radar_track.aspect_angle_deg", "מטרה נייחת", "boundary", {"speed": 0}, 90.0,
      rt.aspect_angle_deg({"bearing_deg": 0, "elev_deg": 0}, pt(0, 0, 0)), source=f"{RT}:679-680")  # 90

# ═══════════ צינור מלא (דוגמה מספרית למדריך) ═══════════
traj_full = [{"t": float(k), "lat": 31.0 + (3000 + 130 * k) / rt.DEG_TO_M, "lon": 35.0, "alt_msl": 600.0} for k in range(41)]  # מסלול צפונה, 130 מ'/ש' (100 מ'/ש' נופל בדיוק על מהירות עיוורת)
body = {"range_km": 15, "min_range_km": 1, "h_antenna": 15, "vertical_center_deg": 5, "vertical_width_deg": 20, "track_mode": "track", "scan_mode": "rotating"}  # פרמטרים
p_full, cfg_full, alt_ref = rs.parse_all(body)  # קליטה


def fetch_flat(cells):  # שטח שטוח 100 מ' עם רכס 700 מ' ב-5-5.5 ק"מ צפונה
    out = []  # התוצאה
    for la, lo in cells:  # כל תא
        d = rt.haversine_m(31.0, 35.0, la, lo)  # מרחק
        out.append(700.0 if 5000 <= d <= 5500 and abs(lo - 35.0) < 0.01 else 100.0)  # רכס
    return out  # הגבהים


res_full = C.safe(rs.run_check, 31.0, 35.0, p_full, traj_full, cfg_full, alt_ref, fetch_flat)  # הבדיקה המלאה
if isinstance(res_full, dict):  # הצליחה
    act = {"coverage_pct": res_full["summary"]["coverage_pct"], "counts": res_full["summary"]["counts"],
           "first_detection_t": (res_full["summary"]["first_detection"] or {}).get("t"),
           "track_initiated": res_full["track"]["track_initiated"], "warning_time_s": res_full["track"]["warning_time_s"],
           "ceiling_km": res_full["beam"]["ceiling_km"]}  # המדדים
else:  # נכשלה
    act = res_full  # ההודעה
R.add("B1-18", "radar_service.run_check", "צינור מלא (דוגמה מספרית)", "valid",
      {"radar": [31.0, 35.0], "traj": "3→8.2 ק\"מ צפונה, 600 מ' MSL, 130 מ'/ש', 40 שנ'", "ridge": "700 מ' ב-5-5.5 ק\"מ",
       "range_km": 15, "beam": "-5°..15°", "scan": "rotating 4s, M/N 2/3"},
      "מטרה מוסתרת חלקית מאחורי הרכס: coverage בין 0 ל-100, מעקב נפתח", act,
      ok=isinstance(act, dict) and 0 < act["coverage_pct"] < 100 and act["track_initiated"],
      source="radar_service.py:175-218", note="ערכים מדויקים לציטוט במדריך")  # רישום
print("t1 done:", len(R.items))  # סיום
