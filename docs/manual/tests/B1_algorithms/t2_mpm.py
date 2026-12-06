# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
B1 / קבוצה 2: המנוע הבליסטי MPM — אזהרות יציבות, solve, solve_mv, אימות פגז, גיאודזיה ויחידות.
בדיקות 18-22 מסעיף 14 של _analysis/03_algorithms.md, ושלשות גבול לספי סעיף 6 של categories.md.
"""

import math  # חישובים
import time  # מדידת זמן
from dataclasses import replace  # עותק של FireParams עם שינוי

import b1_common as C  # התשתית המשותפת

import mpm_api  # בניית אטמוספרה ופרמטרי ירי (מהעותק המבודד)
from mpm import engine, fire_control as fc, geodesy, units  # המודולים הנבדקים
from mpm.projectile import Projectile, load_projectile, AERO_COLUMNS  # נתוני פגז

R = C.Recorder("t2_mpm")  # קובץ התוצאות

# ═══════════ אזהרות יציבות (סעיף 6) ═══════════


def warns(sg_m, sg_min, yaw):  # האזהרות לתוצאה סינתטית
    res = engine.TrajectoryResult(ok=True, impact={"sg_muzzle": sg_m, "sg_min": sg_min, "max_yaw_repose": {"deg": yaw}})  # פגיעה מדומה
    return engine.stability_warnings(res)  # הרשימה


def kinds(w):  # סיווג האזהרות לפי מילת מפתח
    out = []  # רשימה
    for s in w:  # כל אזהרה
        if "בלוע" in s:
            out.append("sg_muzzle<1")  # לא יציב בלוע
        elif "אובדן" in s:
            out.append("sg_min<1")  # אובדן יציבות בקודקוד
        elif "גבולית" in s:
            out.append("sg_min<1.3")  # יציבות גבולית
        elif "זווית מנוחה" in s:
            out.append("yaw>5")  # זווית מנוחה
    return out  # הסיווג


SE = "mpm/engine.py:243-257"  # מקור
for sfx, (a, b, y), exp in [  # (Sg בלוע, Sg מינימלי, זווית מנוחה) → אזהרות צפויות
        ("a", (0.999, 2.0, 1.0), ["sg_muzzle<1"]), ("b", (1.0, 2.0, 1.0), []), ("c", (1.001, 2.0, 1.0), []),
        ("d", (2.0, 0.999, 1.0), ["sg_min<1"]), ("e", (2.0, 1.0, 1.0), ["sg_min<1.3"]), ("f", (2.0, 1.001, 1.0), ["sg_min<1.3"]),
        ("g", (2.0, 1.299, 1.0), ["sg_min<1.3"]), ("h", (2.0, 1.3, 1.0), []), ("i", (2.0, 1.301, 1.0), []),
        ("j", (2.0, 2.0, 4.99), []), ("k", (2.0, 2.0, 5.0), []), ("l", (2.0, 2.0, 5.01), ["yaw>5"]),
        ("m", (0.5, 0.5, 6.0), ["sg_muzzle<1", "yaw>5"])]:
    R.add(f"B1-19{sfx}", "mpm.engine.stability_warnings", "אזהרות יציבות", "boundary" if sfx != "m" else "valid",
          {"sg_muzzle": a, "sg_min": b, "max_yaw_repose_deg": y}, exp, kinds(warns(a, b, y)), source=SE,
          note="אי-שוויון חד: ערך השווה לסף לא מקבל את האזהרה של אותו סף")  # רישום

# ═══════════ solve: טווח מרבי (בדיקה 19 בהצעה) ═══════════
PROJ = load_projectile()  # generic_155
GUN = {"lat": 31.0, "lon": 35.0, "alt_m": 0.0}  # תותח בגובה פני הים
ATMO = mpm_api._build_atmosphere({"source": "standard"}, 0.0)[0]  # אטמוספרה תקנית
AZ = 0.0  # אזימוט צפונה
FP = mpm_api._fire_params(GUN, 684.0, None, True, True, 0.05)  # צעד 0.05 שנ' לזירוז
t0 = time.time()  # מדידה
fp_t = replace(FP, target_alt=FP.gun_alt, azimuth=units.normalize_az_rad(AZ))  # בדיוק כמו באיטרציה הראשונה של solve
q_max, r_max = fc.max_range(PROJ, ATMO, fp_t)  # הטווח המרבי
print("max_range", r_max, "qe", q_max, "t", round(time.time() - t0, 1))  # אבחון
for sfx, dr, exp in [("a", -0.1, True), ("b", 0.0, True), ("c", 0.1, False)]:  # שלשה סביב r_max
    res = C.safe(fc.solve, PROJ, ATMO, FP, r_max + dr, AZ, group="low")  # פתרון
    act = {"ok": res.get("ok"), "error": res.get("error"), "residual_m": res.get("residual_range_error_m")} if isinstance(res, dict) else res  # מה שחזר
    R.add(f"B1-20{sfx}", "mpm.fire_control.solve", "מחוץ לטווח (target > r_max)", "boundary",
          {"target_range_m": r_max + dr, "r_max_m": r_max, "mv": 684, "group": "low"}, {"ok": exp},
          {"ok": act.get("ok") if isinstance(act, dict) else act}, source="mpm/fire_control.py:100-103, 122-131",
          note=f"פירוט: {act}")  # רישום
probe = {}  # בדיקת רוחב הפס שבו solve נכשל מתחת ל-r_max
for dr in (-0.5, -1.0, -1.5, -2.0, -3.0, -5.0):  # מרחקים מתחת לטווח המרבי
    rr = C.safe(fc.solve, PROJ, ATMO, FP, r_max + dr, AZ, group="low")  # פתרון
    probe[dr] = rr.get("ok") if isinstance(rr, dict) else rr  # האם הצליח
R.add("B1-20f", "mpm.fire_control.solve", "פס הכשל מתחת ל-r_max", "boundary", {"r_max_m": r_max, "offsets_m": list(probe)},
      "כל הטווחים ≤ r_max נפתרים", probe, ok=all(v is True for v in probe.values()),
      source="mpm/fire_control.py:100, 120-131",
      note="באיטרציה 2 האזימוט מתוקן לסחיפה, אבל r_max נשמר מאיטרציה 0; בדיקת ההישג (±0.5 מ') נכשלת בהודעה 'מחוץ לתחום-ההגבהות'")  # רישום
res = fc.solve(PROJ, ATMO, FP, 15000.0, AZ, group="low")  # דוגמה מספרית
R.add("B1-20d", "mpm.fire_control.solve", "פתרון ירי (דוגמה מספרית)", "valid", {"target_range_m": 15000, "mv": 684, "az": 0, "dt": 0.05},
      "ok, שארית < 0.5 מ'", {k: res.get(k) for k in ("ok", "qe", "fire_azimuth", "residual_range_error_m", "max_range_m", "warnings")} |
      {"tof_s": res.get("impact", {}).get("tof_s"), "drift_m": res.get("impact", {}).get("drift_z_m")},
      ok=res.get("ok") and abs(res.get("residual_range_error_m", 99)) < 0.5, source="mpm/fire_control.py:81-159")  # רישום
res_h = fc.solve(PROJ, ATMO, FP, 15000.0, AZ, group="high")  # ענף גבוה
R.add("B1-20e", "mpm.fire_control.solve", "פתרון ירי ענף גבוה (דוגמה)", "valid", {"target_range_m": 15000, "group": "high"},
      "ok, qe מעל qe של הטווח המרבי", {k: res_h.get(k) for k in ("ok", "qe", "residual_range_error_m", "warnings")},
      ok=res_h.get("ok") and res_h["qe"]["mils"] > units.both(q_max)["mils"], source="mpm/fire_control.py:107-108")  # רישום

# ═══════════ solve_mv: בדיקת המונוטוניות (בדיקה 20) ═══════════
QE_FIX = units.mils_to_rad(400.0)  # הגבהה קבועה
real_range_at_mv = fc._range_at_mv  # הפונקציה האמיתית


def patched(fn):  # מחליף את חישוב הטווח בטווח סינתטי (המסלול עצמו אמיתי — לסחיפה ולתוצאה)
    def f(proj, atmo, fp, mv):  # אותה חתימה
        _r, res_ = real_range_at_mv(proj, atmo, fp, mv)  # המסלול האמיתי
        return fn(mv), res_  # טווח סינתטי
    return f  # העטיפה


fc._range_at_mv = patched(lambda mv: 30000.0 - 10.0 * mv)  # טווח יורד-מונוטוני ב-mv
res = C.safe(fc.solve_mv, PROJ, ATMO, FP, 25000.0, AZ, QE_FIX, 300.0, 700.0)  # יעד 25 ק"מ → mv=500
R.add("B1-21a", "mpm.fire_control.solve_mv", "מונוטוניות (יורד)", "ambiguous",
      {"range(mv)": "30000−10·mv (סינתטי, יורד)", "mv": [300, 700], "target": 25000}, {"ok": True, "mv": 500.0},
      {"ok": res.get("ok"), "mv": res.get("muzzle_velocity_mps"), "error": res.get("error")} if isinstance(res, dict) else res,
      ok=isinstance(res, dict) and res.get("ok") and abs(res.get("muzzle_velocity_mps", 0) - 500) < 0.5,
      source="mpm/fire_control.py:185-189", note="באג 6: טווח יורד-מונוטוני נדחה")  # רישום
fc._range_at_mv = patched(lambda mv: 10000.0 + 100.0 * (mv - 300.0) if mv <= 500 else 30000.0 - 50.0 * (mv - 500.0))  # עולה ואז יורד
res = C.safe(fc.solve_mv, PROJ, ATMO, FP, 15000.0, AZ, QE_FIX, 300.0, 700.0)  # r_lo=10000, r_mid=30000, r_hi=20000
R.add("B1-21b", "mpm.fire_control.solve_mv", "מונוטוניות (לא מונוטוני)", "invalid",
      {"range(mv)": "10000→30000→20000 (סינתטי)", "mv": [300, 700], "target": 15000}, {"ok": False, "error": "לא מונוטוני"},
      {"ok": res.get("ok"), "mv": res.get("muzzle_velocity_mps"), "error": res.get("error")} if isinstance(res, dict) else res,
      ok=isinstance(res, dict) and res.get("ok") is False and "מונוטוני" in (res.get("error") or ""),
      source="mpm/fire_control.py:185-189", note="באג 6: טווח לא מונוטוני עם r_lo ≤ r_hi עובר את הבדיקה")  # רישום
fc._range_at_mv = real_range_at_mv  # שחזור
res = C.safe(fc.solve_mv, PROJ, ATMO, FP, 12000.0, AZ, QE_FIX, 300.0, 900.0)  # מקרה אמיתי
R.add("B1-21c", "mpm.fire_control.solve_mv", "מהירות לוע נדרשת (דוגמה מספרית)", "valid",
      {"target_m": 12000, "qe_mils": 400, "mv_range": [300, 900]}, "ok, שארית < 0.5 מ'",
      {k: res.get(k) for k in ("ok", "muzzle_velocity_mps", "residual_range_error_m", "error")} if isinstance(res, dict) else res,
      ok=isinstance(res, dict) and res.get("ok") and abs(res.get("residual_range_error_m", 99)) < 0.5,
      source="mpm/fire_control.py:168-233")  # רישום

# ═══════════ Projectile (בדיקה 21) ═══════════
BASE = dict(name="t", mass=43.0, diameter=0.15475, ix=0.1444, iy=1.162, twist_calibers=20.0)  # נתוני בסיס


def table(n=3, **over):  # טבלת מקדמים סינתטית
    t = {c: [0.1 * (k + 1) for k in range(n)] for c in AERO_COLUMNS}  # ערכים חיוביים
    t.update(over)  # דריסות
    return t  # הטבלה


def mk(**kw):  # בונה פגז ומחזיר "ok" או הודעת השגיאה
    a = dict(BASE, mach=[0.5, 1.0, 1.5], table=table())  # ברירות מחדל
    a.update(kw)  # דריסות
    try:
        Projectile(**a)  # בנייה (כולל אימות)
        return "ok"  # התקבל
    except ValueError as e:  # נדחה
        return f"ValueError: {e}"  # ההודעה


PV = "mpm/projectile.py:52-63"  # מקור
for sfx, kw, exp, kind, note in [  # מקרים
        ("a", {"mach": [0.5, 0.5, 1.5]}, "ValueError", "invalid", "mach לא עולה ממש (כפילות)"),
        ("b", {"mach": [0.5, 0.4, 1.5]}, "ValueError", "invalid", "mach יורד"),
        ("c", {"table": {k: v for k, v in table().items() if k != "cl_p"}}, "ValueError", "invalid", "עמודה חסרה"),
        ("d", {"table": table(cl_p=[0.1, 0.2])}, "ValueError", "invalid", "עמודה באורך שגוי"),
        ("e", {"mach": [0.5], "table": table(1)}, "ValueError", "boundary", "שורה אחת (פחות מ-2)"),
        ("f", {"mach": [0.5, 1.0], "table": table(2)}, "ok", "boundary", "בדיוק 2 שורות"),
        ("g", {"mass": 0.0}, "ValueError", "boundary", "מסה 0"),
        ("h", {"mass": 1e-9}, "ok", "boundary", "מסה חיובית זעירה"),
        ("i", {"twist_calibers": 0.0}, "ValueError", "boundary", "פיתול 0"),
        ("j", {"table": table(cm_a=[0.0, 0.0, 0.0])}, "ValueError", "invalid", "באג 7: cm_a=0 מתקבל (חלוקה באפס במנוע)"),
        ("k", {"table": table(cd0=[float("nan")] * 3)}, "ValueError", "invalid", "מקדם NaN לא נבדק")]:
    act = mk(**kw)  # התוצאה
    R.add(f"B1-22{sfx}", "mpm.projectile.Projectile", "אימות נתוני פגז", kind, {k: (v if k != "table" else "…") for k, v in kw.items()},
          exp, act, ok=act.startswith(exp), source=PV, note=note)  # רישום
p0 = Projectile(**dict(BASE, mach=[0.5, 1.0, 1.5], table=table(cm_a=[0.0, 0.0, 0.0])))  # פגז עם cm_a=0
r0 = C.safe(engine.simulate, p0, ATMO, replace(FP, qe=units.mils_to_rad(300)), False)  # מה קורה בסימולציה
R.add("B1-22l", "mpm.engine.simulate", "cm_a=0 בסימולציה", "invalid", {"cm_a": 0}, "הודעת שגיאה ברורה (לא קריסה)",
      r0 if isinstance(r0, str) else {"ok": r0.ok, "message": r0.message},
      ok=(not isinstance(r0, str)) and (not r0.ok) and bool(r0.message), source="mpm/engine.py (sg_of, alpha)",
      note="מה שקורה בפועל כש-cm_a=0 עובר את האימות")  # רישום
R.add("B1-22m", "mpm.projectile.Projectile.coeffs", "צמידה לקצוות הטבלה", "boundary", {"mach": [0.0, 0.5, 9.0]},
      [PROJ.coeffs(PROJ.mach[0]), PROJ.coeffs(PROJ.mach[-1])], [PROJ.coeffs(-1.0), PROJ.coeffs(99.0)],
      source="mpm/projectile.py:65-77", note="מתחת לטבלה = השורה הראשונה; מעל = האחרונה")  # רישום
R.add("B1-22n", "mpm.projectile.Projectile.coeffs", "mach NaN", "invalid", {"mach": "nan"}, "ValueError",
      C.safe(PROJ.coeffs, float("nan")), ok=str(C.safe(PROJ.coeffs, float("nan"))).startswith("EXC: ValueError"),
      source="mpm/projectile.py:68-69")  # רישום
sp = PROJ.muzzle_spin(684.0)  # ספין בלוע
R.add("B1-22o", "mpm.projectile.Projectile.muzzle_spin", "ספין בלוע (דוגמה מספרית)", "valid", {"mv": 684, "twist": 20, "d": 0.15475},
      "≈1388.6 rad/s ≈221.0 סל\"ש", {"rad_s": sp, "rev_s": sp / (2 * math.pi)}, ok=abs(sp - 1388.6) < 0.2,
      source="mpm/projectile.py:78-81")  # רישום

# ═══════════ גיאודזיה ויחידות (בדיקה 22) ═══════════
R.add("B1-23a", "mpm.geodesy.inverse", "נקודה עם עצמה", "boundary", {"p1": [31, 35], "p2": [31, 35]}, [0.0, 0.0],
      list(geodesy.inverse(31.0, 35.0, 31.0, 35.0)), source="mpm/geodesy.py:13-14")  # רישום
R.add("B1-23b", "mpm.geodesy.inverse", "הפרש 1e-13°", "boundary", {"p1": [31, 35], "p2": [31 + 1e-13, 35]}, [0.0, 0.0],
      list(geodesy.inverse(31.0, 35.0, 31.0 + 1e-13, 35.0)), source="mpm/geodesy.py:13", note="מתחת ל-1e-12 נחשב זהה")  # רישום
dz = geodesy.inverse(0.0, 0.0, 0.5, 179.7)  # כמעט אנטיפודי
R.add("B1-23c", "mpm.geodesy.inverse", "כמעט אנטיפודיות", "ambiguous", {"p1": [0, 0], "p2": [0.5, 179.7]}, "מרחק סופי (~2.0e7 מ')",
      list(dz), ok=math.isfinite(dz[0]) and 1.9e7 < dz[0] < 2.01e7, source="mpm/geodesy.py:38-39, 47-55",
      note="אי-התכנסות → נפילה ל-haversine")  # רישום
dv = geodesy.inverse(31.0, 35.0, 31.5, 35.5)  # דוגמה
back = geodesy.direct(31.0, 35.0, dv[1], dv[0])  # בדיקה הפוכה
R.add("B1-23d", "mpm.geodesy.inverse/direct", "Vincenty (דוגמה מספרית)", "valid", {"p1": [31.0, 35.0], "p2": [31.5, 35.5]},
      "מרחק ≈72 ק\"מ; direct מחזיר ל-(31.5,35.5) בדיוק של 1e-8°", {"dist_m": dv[0], "az_deg": dv[1], "direct_back": list(back)},
      ok=abs(back[0] - 31.5) < 1e-8 and abs(back[1] - 35.5) < 1e-8, source="mpm/geodesy.py:11-89")  # רישום
R.add("B1-23e", "mpm.units.angle_to_rad", "1600 מיל", "valid", {"v": 1600, "unit": "mils"}, math.pi / 2,
      units.angle_to_rad(1600, "mils"), ok=abs(units.angle_to_rad(1600, "mils") - math.pi / 2) < 1e-15, source="mpm/units.py:26-33")  # רישום
R.add("B1-23f", "mpm.units.angle_to_rad", "יחידה לא מוכרת", "invalid", {"v": 10, "unit": "grad"}, "ValueError",
      C.safe(units.angle_to_rad, 10, "grad"), ok=str(C.safe(units.angle_to_rad, 10, "grad")).startswith("EXC: ValueError"),
      source="mpm/units.py:33")  # רישום
print("t2 done:", len(R.items))  # סיום
