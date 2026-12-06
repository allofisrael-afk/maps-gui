# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
B1 / קבוצה 5: החישובים בתוך weather_server.py — מנוע האופק (_horizon_ratchet), /los, רדיוס הראייה (/los_radial),
סריקת הדופלר (/radar_doppler) והערכת המסלול (/radar_doppler/evaluate_route). הכול דרך Flask test_client,
עם שליפת גבהים מדומה (שטח סינתטי) ובלי רשת. D-M6 (out_of_range מעל הטווח עצמו) ו-D-M7 מוחלים.
"""

import math  # חישובים
import time  # המתנה ל-job
import b1_common as C  # התשתית המשותפת

import weather_server as ws  # השרת (מהעותק המבודד)

R = C.Recorder("t5_weather_server")  # קובץ התוצאות
WS = "weather_server.py"  # מקור
OBS = (31.0, 35.0)  # המשקיף / המכ"ם
CALLS = []  # הנקודות שנשלפו (לבדיקת מיקומי הדגימה)
TERRAIN = {"fn": lambda la, lo: 100.0}  # השטח הנוכחי (מוחלף לפי בדיקה)


def fake_fetch(locations):  # תחליף ל-_fetch_elevations: (גבהים, שגיאה)
    CALLS.extend(locations)  # תיעוד
    return [TERRAIN["fn"](p["lat"], p["lon"]) for p in locations], None  # השטח הסינתטי


ws._fetch_elevations = fake_fetch  # כל ה-workers משתמשים בשם הגלובלי
ws._RADIAL_BATCH_PAUSE_SEC = 0.0  # בלי השהיה בין חבילות (אין רשת)
ws.srtm_dem.lookup = lambda pts, allow_download=True: [TERRAIN["fn"](la, lo) for la, lo in pts]  # /los משתמש ב-SRTM ישירות
client = ws.app.test_client()  # לקוח בדיקה — בלי פורטים


def dist(la, lo):  # מרחק מהמשקיף
    return ws._haversine_m(OBS[0], OBS[1], la, lo)  # haversine של השרת


def brg(la, lo):  # אזימוט מהמשקיף
    return ws._bearing_deg(OBS[0], OBS[1], la, lo)  # של השרת


def _exact_on(f, target, lo, hi):  # מוצא x שבו f(x) == target בדיוק (f עולה או יורדת בקטע)
    up = f(hi) > f(lo)  # כיוון המונוטוניות
    a, b = C.bisect_float(lambda x: (f(x) >= target) == up, lo, hi)  # שני floats צמודים סביב היעד
    for x in (a, b):  # בודקים את שניהם
        if f(x) == target:  # שוויון מדויק
            return x  # מצאנו
    return C.find_exact(f, target, b)  # ניסיון אחרון בצעדי nextafter


def at(b, d, exact=True):  # נקודה באזימוט b ובמרחק d; בכיוונים ראשיים — מרחק מדויק (שוויון float)
    la, lo = ws._destination_point(OBS[0], OBS[1], b, d)  # ניחוש
    if exact and b in (0.0, 180.0):  # צפון/דרום — מזיזים רוחב
        x = _exact_on(lambda v: dist(v, OBS[1]), d, la - 0.001, la + 0.001)  # מדויק
        if x is not None:
            la, lo = x, OBS[1]  # עדכון
    elif exact and b in (90.0, 270.0):  # מזרח/מערב — מזיזים אורך
        x = _exact_on(lambda v: dist(la, v), d, lo - 0.001, lo + 0.001)  # מדויק
        if x is not None:
            lo = x  # עדכון
    if exact and b in (0.0, 90.0, 180.0, 270.0) and dist(la, lo) != d:  # לא נמצא שוויון מדויק
        pass  # haversine לא מגיע לכל ערך — המרחק המדויק נרשם בקלט של כל בדיקה
    return la, lo  # המיקום


def wait_job(status_path, job_id, timeout=120):  # ממתין לסיום job
    t_end = time.time() + timeout  # מועד אחרון
    while time.time() < t_end:  # עד הסיום
        r = client.get(status_path, query_string={"job_id": job_id}).get_json()  # המצב
        if r.get("status") != "running":  # הסתיים
            return r  # התשובה
        time.sleep(0.05)  # המתנה קצרה
    return {"status": "timeout"}  # לא הסתיים


# ═══════════ _horizon_ratchet (בדיקה 34) ═══════════
HR = ws._horizon_ratchet  # קיצור
for sfx, off, exp in [("a", -0.001, False), ("b", 0.0, True), ("c", 0.001, True)]:  # שלשה: הנקודה שווה בדיוק לאופק
    out = HR([0.0, 5000.0, 5000.0], [100.0, 150.0, 150.0], 111.0, [0.0, 0.0, off])  # אותה דגימה פעמיים
    R.add(f"B1-36{sfx}", "weather_server._horizon_ratchet", "קו ראייה: גלוי/חסום (שוויון לאופק)", "boundary",
          {"dists": [0, 5000, 5000], "elevs": [100, 150, 150], "h_obs": 111, "offset_last": off}, exp, out[2]["visible"],
          source=f"{WS}:459", note=">= : זווית שווה בדיוק לאופק = גלוי")  # רישום
out = HR([0.0, 5000.0, 5000.0], [100.0, 150.0, 150.0], 111.0, [0.0, 0.0, 0.0], math.tan(math.radians(0.001)))  # עם מרווח
R.add("B1-36d", "weather_server._horizon_ratchet", "מרווח רכס", "boundary", {"margin_deg": 0.001}, False, out[2]["visible"], source=f"{WS}:459")  # רישום
d_, e_, h_ = 5000.0, 150.0, 111.0  # נתוני הנקודה
tst = (e_ + 0.0 - d_ * d_ / (2 * 6371000.0) * (1 - 0.13) - h_) / d_  # זווית המבחן (אותו ביטוי כמו בקוד)
for sfx, lo_s, hi_s, exp, note in [("e", tst, None, True, "min_slope = זווית המבחן בדיוק"), ("f", math.nextafter(tst, 1), None, False, "min מעט מעל"),
                                   ("g", None, tst, True, "max_slope = זווית המבחן"), ("h", None, math.nextafter(tst, -1), False, "max מעט מתחת")]:  # שדה ראייה
    out = HR([0.0, d_], [100.0, e_], h_, [0.0, 0.0], 0.0, lo_s, hi_s)  # נקודה אחת
    R.add(f"B1-36{sfx}", "weather_server._horizon_ratchet", "שדה ראייה אנכי (קצוות)", "boundary", {"test_slope": tst, "min": lo_s, "max": hi_s},
          exp, out[1]["visible"], source=f"{WS}:460-463", note=note)  # רישום
out = HR([0.0, 5000.0, 10000.0], [100.0, 100.0, 100.0], 111.0, [0.0, 0.0, 0.0])  # דוגמת המדריך
R.add("B1-36i", "weather_server._horizon_ratchet", "קו ראייה (דוגמה מספרית)", "valid",
      {"flat_m": 100, "obs_h": 11, "target_km": 10, "tgt_h": 0}, [True, True, True], [o["visible"] for o in out],
      source=f"{WS}:431-468", note=f"los_h={[o['los_h'] for o in out]}")  # רישום

# ═══════════ /los ═══════════
la10, lo10 = at(0.0, 10000.5, exact=False)  # 10.0005 ק"מ צפונה — 3 דגימות (0, 5000.25, 10000.5)
r = client.get("/los", query_string={"lat1": OBS[0], "lon1": OBS[1], "lat2": la10, "lon2": lo10}).get_json()  # בקשה
R.add("B1-37a", "/los", "קו ראייה (דוגמה מספרית)", "valid", {"flat_m": 100, "obs_h": 11, "dist_km": 10},
      {"all_visible": True, "n_points": 3}, {"all_visible": r.get("all_visible"), "n_points": len(r.get("points", [])), "dist_m": dist(la10, lo10)},
      ok=r.get("all_visible") is True and len(r.get("points", [])) == 3,
      source=f"{WS}:533-646", note=f"points={r.get('points')}")  # רישום
TERRAIN["fn"] = lambda la, lo: 400.0 if 4500 <= dist(la, lo) <= 5500 else 100.0  # רכס 400 מ' באמצע
r = client.get("/los", query_string={"lat1": OBS[0], "lon1": OBS[1], "lat2": la10, "lon2": lo10}).get_json()  # בקשה
R.add("B1-37b", "/los", "חסום ע\"י רכס", "valid", {"ridge_m": 400, "at_km": 5}, {"all_visible": False, "first_block_km": 10.0},
      {"all_visible": r.get("all_visible"), "first_block_km": r.get("first_block_km")}, source=f"{WS}:610-612")  # רישום
TERRAIN["fn"] = lambda la, lo: 400.0 if 7000 <= dist(la, lo) <= 8000 else 100.0  # רכס בין הדגימות (5 ו-10 ק"מ)
r = client.get("/los", query_string={"lat1": OBS[0], "lon1": OBS[1], "lat2": la10, "lon2": lo10}).get_json()  # בקשה
R.add("B1-37h", "/los", "חסום ע\"י רכס (רכס בין דגימות)", "boundary", {"ridge_m": 400, "at_km": "7-8", "sample_step_km": 5}, {"all_visible": False},
      {"all_visible": r.get("all_visible"), "sampled_km": [p_["dist_km"] for p_ in r.get("points", [])]}, ok=r.get("all_visible") is False,
      source=f"{WS}:568-572", note="דגימה כל 5 ק\"מ — רכס שלא נופל על דגימה לא נראה")  # רישום
TERRAIN["fn"] = lambda la, lo: 400.0 if 4500 <= dist(la, lo) <= 5500 else 100.0  # חזרה לרכס באמצע
r = client.get("/los", query_string={"lat1": OBS[0], "lon1": OBS[1], "lat2": la10, "lon2": lo10, "tgt_h": 50, "tgt_ref": "msl"}).get_json()  # יעד מתחת לקרקע
TERRAIN["fn"] = lambda la, lo: 100.0  # חזרה לשטוח
R.add("B1-37c", "/los", "יעד MSL מתחת לקרקע", "valid", {"tgt_h": 50, "tgt_ref": "msl", "ground_m": 100}, False,
      r.get("points", [{}])[-1].get("visible"), source=f"{WS}:609-610")  # רישום
def n_py_f(t):  # הנוסחה של weather_server.py:572-573
    return min(max(2, int(min(t, 500000.0) / 5000.0) + 1), 100)  # Python


def n_dart_f(t):  # הנוסחה של api_service.dart:455
    return min(max(2, math.ceil(min(t, 500000.0) / 5000.0)), 100)  # Dart


n_py = len(client.get("/los", query_string={"lat1": OBS[0], "lon1": OBS[1], "lat2": la10, "lon2": lo10}).get_json()["points"])  # Python בפועל
tot = dist(la10, lo10)  # המרחק
for sfx, t in [("d", 10000.0), ("j", 9999.0), ("k", 10001.0)]:  # שלשה סביב כפולה של 5 ק"מ
    a_, b_ = n_py_f(t), n_dart_f(t)  # שתי הנוסחאות
    R.add(f"B1-37{sfx}", "/los מול Dart", "מספר דגימות לאורך קו הראייה", "boundary", {"total_m": t}, "אותו מספר דגימות בשתי הפלטפורמות",
          {"python": a_, "dart": b_}, ok=a_ == b_, source=f"{WS}:572-573; maps-gui-android-src/lib/services/api_service.dart:455",
          note="השוואת נוסחאות (Dart לא הורץ). פער רק בכפולה מדויקת של 5 ק\"מ")  # רישום
R.add("B1-37i", "/los", "מספר דגימות בפועל (10.0005 ק\"מ)", "valid", {"dist_m": tot}, n_dart_f(tot), n_py, source=f"{WS}:572-573")  # רישום
la600, lo600 = at(0.0, 600000.0, exact=False)  # 600 ק"מ צפונה
r = client.get("/los", query_string={"lat1": OBS[0], "lon1": OBS[1], "lat2": la600, "lon2": lo600}).get_json()  # מעל 500 ק"מ
last = r.get("points", [{}])[-1]  # הנקודה האחרונה
R.add("B1-37e", "/los", "מרחק מעל 500 ק\"מ", "boundary", {"dist_km": 600},
      "המרחק המוצג לכל נקודה תואם למיקומה (או שהבקשה נדחית)",
      {"total_km": r.get("total_km"), "last_dist_km_label": last.get("dist_km"), "last_dist_km_actual": round(dist(last.get("lat", 0), last.get("lon", 0)) / 1000, 2)},
      ok=abs(last.get("dist_km", 0) - dist(last.get("lat", 0), last.get("lon", 0)) / 1000) < 1, source=f"{WS}:571-579",
      note="המרחק נחתך ל-500 ק\"מ אבל הנקודות מפוזרות על כל 600 הק\"מ")  # רישום
R.add("B1-37f", "/los", "פרמטרים חסרים", "invalid", {"lat1": "חסר"}, 400,
      client.get("/los", query_string={"lon1": 35, "lat2": 31.1, "lon2": 35}).status_code, source=f"{WS}:539-545")  # רישום


class FakeResp:  # תשובת Open-Meteo מדומה
    status_code = 200  # הצלחה

    def __init__(self, elevs):  # הגבהים
        self._e = elevs  # שמירה

    def raise_for_status(self):  # אין שגיאה
        return None  # כלום

    def json(self):  # גוף התשובה
        return {"elevation": self._e}  # כמו Open-Meteo


ORIG_GET = ws.requests.get  # שמירת הגרסה החסומה לשחזור
ws.srtm_dem.lookup = lambda pts, allow_download=True: [None for _ in pts]  # SRTM לא מכסה
ws.requests.get = lambda *a, **k: FakeResp([100.0, None, 100.0])  # Open-Meteo מחזיר null בדגימה האמצעית
resp = client.get("/los", query_string={"lat1": OBS[0], "lon1": OBS[1], "lat2": la10, "lon2": lo10})  # בקשה
R.add("B1-37g", "/los", "גובה חסר בדגימת ביניים (D-M7)", "invalid", {"elevation": [100, None, 100]},
      "הדגימה מסומנת 'לא ידוע' או הודעת שגיאה ברורה (לא 500 כללי)", {"status": resp.status_code, "body": (resp.get_json(silent=True) or {})},
      ok=resp.status_code != 500, source=f"{WS}:599-618", note="D-M7 על קו ראייה")  # רישום
ws.srtm_dem.lookup = lambda pts, allow_download=True: [TERRAIN["fn"](la, lo) for la, lo in pts]  # שחזור
ws.requests.get = ORIG_GET  # שחזור החסימה

# ═══════════ רדיוס ראייה (/los_radial) ═══════════
CALLS.clear()  # איפוס התיעוד
jid = client.get("/los_radial/start", query_string={"lat": OBS[0], "lon": OBS[1]}).get_json()["job_id"]  # ברירות מחדל
r = wait_job("/los_radial/status", jid)  # המתנה
res = r.get("result") or {}  # התוצאה
ds = sorted({round(dist(p["lat"], p["lon"])) for p in CALLS[1:]})  # מרחקי הדגימות (בלי המשקיף)
R.add("B1-38a", "/los_radial", "ברירות מחדל (range=min_range=5)", "ambiguous", {"defaults": True},
      "UNCLEAR: האם ברירת המחדל range=5 ק\"מ ו-min_range=5 ק\"מ מכוונת? (כל הדגימות באותו מרחק)",
      {"range_km": res.get("range_km"), "min_range_km": res.get("min_range_km"), "n_bearings": res.get("n_bearings"),
       "samples_per_ray": res.get("samples_per_ray"), "distinct_sample_dists_m": ds[:5]}, source=f"{WS}:673, 731, 837",
      note="באג 3 בניתוח")  # רישום
TERRAIN["fn"] = lambda la, lo: 400.0 if (3000 <= dist(la, lo) <= 3500 and (brg(la, lo) < 5 or brg(la, lo) > 355)) else 100.0  # רכס צפונה בלבד
jid = client.get("/los_radial/start", query_string={"lat": OBS[0], "lon": OBS[1], "range_km": 10, "min_range_km": 0,
                                                     "angle_step_deg": 45, "vertical_width_deg": 90}).get_json()["job_id"]  # 8 קרניים
res = (wait_job("/los_radial/status", jid).get("result") or {})  # התוצאה
rays = {round(x["bearing_deg"]): (x["blocked"], x["clear_dist_km"]) for x in res.get("rays", [])}  # לפי כיוון
R.add("B1-38b", "/los_radial", "קרן חסומה מול פנויה", "valid", {"ridge_m": 400, "at_km": "3-3.5 צפונה", "range_km": 10},
      {"north_blocked": True, "east_blocked": False}, {"north_blocked": rays.get(0, (None,))[0], "east_blocked": rays.get(90, (None,))[0]},
      source=f"{WS}:798", note=f"rays={rays}")  # רישום
TERRAIN["fn"] = lambda la, lo: None if (brg(la, lo) > 85 and brg(la, lo) < 95 and dist(la, lo) > 1) else 100.0  # הקרן מזרחה בלי גבהים
jid = client.get("/los_radial/start", query_string={"lat": OBS[0], "lon": OBS[1], "range_km": 10, "min_range_km": 0, "angle_step_deg": 45}).get_json()["job_id"]  # הרצה
res = (wait_job("/los_radial/status", jid).get("result") or {})  # התוצאה
east = next((x for x in res.get("rays", []) if round(x["bearing_deg"]) == 90), {})  # הקרן מזרחה
R.add("B1-38c", "/los_radial", "קרן בלי גבהים (D-M7)", "invalid", {"ray_90": "None בכל הדגימות"},
      "הקרן מסומנת 'לא ידוע' (ok=False), לא 'חסומה'", {"ok": east.get("ok"), "blocked": east.get("blocked"), "failed_rays": res.get("failed_rays")},
      ok=east.get("ok") is False and east.get("blocked") is not True, source=f"{WS}:757-762",
      note="D-M7: הקוד מסמן גם ok=False וגם blocked=True — חסימה במקום 'לא ידוע'")  # רישום
TERRAIN["fn"] = lambda la, lo: 100.0  # חזרה לשטוח

# ═══════════ סריקת דופלר (/radar_doppler) ═══════════


def doppler(**q):  # מריץ סריקה ומחזיר את התוצאה
    qs = {"lat": OBS[0], "lon": OBS[1]}  # מיקום
    qs.update(q)  # פרמטרים
    jid_ = client.get("/radar_doppler/start", query_string=qs).get_json()["job_id"]  # התחלה
    return wait_job("/radar_doppler/status", jid_).get("result") or {}  # התוצאה


TERRAIN["fn"] = lambda la, lo: 900.0 if (2000 <= dist(la, lo) <= 3000 and (brg(la, lo) < 5 or brg(la, lo) > 355)) else 100.0  # רכס 900 מ' ב-2-3 ק"מ צפונה
for sfx, mr, exp in [("a", 5, True), ("b", 0, True)]:  # בתוך האזור המת / בלי אזור מת
    res = doppler(range_km=10, min_range_km=mr, angle_step_deg=45, start_bearing_deg=0, end_bearing_deg=90, vertical_width_deg=90)  # סריקה
    north = next((x for x in res.get("rays", []) if round(x["bearing_deg"]) == 0), {})  # הקרן צפונה
    R.add(f"B1-39{sfx}", "/radar_doppler", "רכס בתוך האזור המת", "boundary" if sfx == "a" else "valid",
          {"ridge_m": 900, "ridge_km": "2-3", "range_km": 10, "min_range_km": mr}, {"north_blocked": exp},
          {"north_blocked": north.get("blocked"), "radar_dist_km": north.get("radar_dist_km")}, ok=north.get("blocked") is exp, source=f"{WS}:1083, 1175",
          note="באג 2: הדגימה מתחילה ב-min_range, הרכס לא נכנס לאופק" if sfx == "a" else "בקרה: בלי אזור מת הרכס חוסם")  # רישום
TERRAIN["fn"] = lambda la, lo: 100.0  # שטוח
RU = 299792458.0 / (2.0 * 20000.0)  # טווח חד-משמעי ב-PRF 20000 = התקרה
for sfx, target_m, exp in [("c", RU - 0.1, False), ("d", RU, False), ("e", RU + 0.1, True)]:  # הדגימה האחרונה ב-RU−0.1 / RU / RU+0.1
    rk = C.find_exact(lambda k: k * 1000.0, target_m, target_m / 1000.0)  # range_km שנותן בדיוק את המרחק
    res = doppler(range_km=repr(rk), min_range_km=0, prf_hz=20000, angle_step_deg=45, start_bearing_deg=0, end_bearing_deg=45, vertical_width_deg=90)  # קרן אחת, אלומה רחבה
    ray = (res.get("rays") or [{}])[0]  # הקרן
    R.add(f"B1-39{sfx}", "/radar_doppler", "תקרת מכ\"ם (rng ≤ ceiling)", "boundary",
          {"last_sample_m": (rk or 0) * 1000.0, "ceiling_m(R_u)": RU}, {"blocked": exp},
          {"blocked": ray.get("blocked"), "radar_dist_km": ray.get("radar_dist_km"), "unambig_range_km": res.get("unambig_range_km")}, ok=ray.get("blocked") is exp,
          source=f"{WS}:1171-1175", note="≤ : שוויון בטווח")  # רישום
res = doppler(range_km=10, min_range_km=0, angle_step_deg=90, target_heading_deg=90)  # מטרה נעה מזרחה
rays = {round(x["bearing_deg"]): x["doppler_ok"] for x in res.get("rays", [])}  # דופלר לפי כיוון
R.add("B1-39f", "/radar_doppler", "doppler_ok לפי כיוון (דוגמה מספרית)", "valid", {"target_heading": 90, "speed_kt": 250, "bearings": [0, 90, 180, 270]},
      {0: False, 90: True, 180: False, 270: True}, rays, ok=all(rays.get(k) is v for k, v in {0: False, 90: True, 180: False, 270: True}.items()),
      source=f"{WS}:1104-1108", note=f"clear_count={res.get('clear_count')}, doppler_blocked_rays={res.get('doppler_blocked_rays')}")  # רישום

# ═══════════ הערכת מסלול (/radar_doppler/evaluate_route) ═══════════


def route(trail, **p):  # מריץ הערכת מסלול
    body = {"lat": OBS[0], "lon": OBS[1], "trail": trail}  # גוף
    body.update(p)  # פרמטרים
    jid_ = client.post("/radar_doppler/evaluate_route/start", json=body).get_json()["job_id"]  # התחלה
    return wait_job("/radar_doppler/status", jid_).get("result") or {}  # התוצאה


def tp(b, d, alt_ft=10000, hd="radial", spd=250, exact=True):  # נקודת מסלול (פורמט FR24)
    la, lo = at(b, d, exact)  # מיקום
    return {"lat": la, "lng": lo, "alt": alt_ft, "spd": spd, "hd": (b if hd == "radial" else hd)}  # הנקודה


PTS = [(0.0, 49900.0, "detected"), (180.0, 50000.0, "detected"), (30.0, 50100.0, "out_of_range"), (60.0, 52000.0, "out_of_range"),
       (90.0, 54900.0, "out_of_range"), (270.0, 55000.0, "out_of_range"), (120.0, 55100.0, "out_of_range")]  # (אזימוט, מרחק, צפוי לפי D-M6)
trail = [tp(b, d) for b, d, _ in PTS]  # המסלול
res = route(trail, range_km=50, power_kw=1000)  # תקרה ~70.9 ק"מ, כדי שרק סף הטווח יכריע
RES_MAIN = res  # שמירה (הלולאה למטה משתמשת בה)
pts = {q.get("orig_idx"): q for q in res.get("points", [])}  # התוצאות לפי האינדקס המקורי
for k, (b, d, exp) in enumerate(PTS):  # כל נקודה
    q = pts.get(k, {})  # התוצאה שלה (נקודה שדוללה — חסרה)
    R.add(f"B1-40{'abcdefg'[k]}", "/radar_doppler/evaluate_route", "out_of_range (D-M6: הסף = range)", "boundary",
          {"dist_m": dist(trail[k]["lat"], trail[k]["lng"]), "range_km": 50, "ratio": round(d / 50000.0, 4)}, exp,
          q.get("status"), source=f"{WS}:1006, 1442-1446",
          note="D-M6: נקודה בין range ל-1.1×range שמסומנת detected = כישלון" if 50000 < d <= 55000.0000001 else "")  # רישום
pB = tp(180.0, 50000.0)  # נקודה ~50 ק"מ דרומה
dB = dist(pB["lat"], pB["lng"])  # המרחק המדויק שלה
rkB = C.find_exact(lambda k: k * 1000.0, dB, dB / 1000.0)  # range_km שבו range_m == המרחק בדיוק
qB = (route([pB], range_km=rkB, power_kw=1000).get("points") or [{}])[0]  # הערכה
R.add("B1-40k", "/radar_doppler/evaluate_route", "out_of_range (D-M6: הסף = range)", "boundary",
      {"dist_m": dB, "range_m": (rkB or 0) * 1000.0}, "detected", qB.get("status"), source=f"{WS}:1442-1446", note="בדיוק על הטווח (שוויון float)")  # רישום
pF = tp(270.0, 55000.0, exact=False)  # נקודה ~55 ק"מ מערבה
dF = dist(pF["lat"], pF["lng"])  # המרחק
rkF = C.find_exact(lambda k: k * 1000.0 * 1.1, dF, dF / 1100.0)  # range_km שבו range_m×1.1 == המרחק — הסף של הקוד
if rkF is None:  # אין שוויון מדויק — הערך הצמוד שעוד מקבל
    rkF = C.bisect_float(lambda k: k * 1000.0 * 1.1 >= dF, dF / 1100.0 * 0.999, dF / 1100.0 * 1.001)[1]  # הקטן ביותר שמכסה
for sfx, rk_, lab in [("l", rkF, "בדיוק על 1.1×range"), ("m", math.nextafter(rkF, 0), "מעט מעל 1.1×range")]:  # שוויון / מעבר
    qF = (route([pF], range_km=rk_, power_kw=1000).get("points") or [{}])[0]  # הערכה
    R.add(f"B1-40{sfx}", "/radar_doppler/evaluate_route", "out_of_range (D-M6: הסף = range)", "boundary",
          {"dist_m": dF, "range_m": rk_ * 1000.0, "ratio": dF / (rk_ * 1000.0)}, "out_of_range", qF.get("status"), source=f"{WS}:1006, 1442-1446",
          note=f"{lab}; הסף בקוד 1.1×range, ב-D-M6 ×1")  # רישום
TERRAIN["fn"] = lambda la, lo: 2000.0 if (10000 <= dist(la, lo) <= 12000 and 265 < brg(la, lo) < 275) else 100.0  # רכס מערבה
trail2 = [tp(0.0, 30000.0), tp(90.0, 45000.0), tp(180.0, 30000.0, hd=270.0), tp(270.0, 30000.0, alt_ft=1000)]  # ארבע נקודות
res = route(trail2, range_km=50)  # ברירות מחדל: תקרה ~39.9 ק"מ
got = [(q.get("status"), q.get("reason")) for q in res.get("points", [])]  # תוצאות
R.add("B1-40h", "/radar_doppler/evaluate_route", "סיווג נקודות (דוגמה מספרית)", "valid",
      {"A": "30 ק\"מ צפונה, 10000 רגל, רדיאלי", "B": "45 ק\"מ מזרחה (מעבר לתקרה 39.9)", "C": "30 ק\"מ דרומה, כיוון 270 (ניצב)",
       "D": "30 ק\"מ מערבה, 1000 רגל, רכס 2000 מ' ב-10-12 ק\"מ"},
      [["detected", "ok"], ["blocked", "radar_range"], ["doppler_blind", "doppler"], ["blocked", "terrain"]], [list(x) for x in got],
      source=f"{WS}:1572-1582", note=f"counts={res.get('counts')}")  # רישום
TERRAIN["fn"] = lambda la, lo: 100.0  # שטוח
hole = tp(0.0, 20000.0)  # נקודה שאין לה גובה
TERRAIN["fn"] = lambda la, lo: None if ws._haversine_m(la, lo, hole["lat"], hole["lng"]) < 1.0 else 100.0  # גובה חסר רק בנקודת המטוס
res = route([hole], range_km=50)  # הערכה
q = (res.get("points") or [{}])[0]  # התוצאה
R.add("B1-40i", "/radar_doppler/evaluate_route", "אין גובה בנקודת המטוס (D-M7)", "invalid", {"point_elevation": None},
      "לא ידוע (סימון נפרד, לא blocked)", [q.get("status"), q.get("reason")], ok=q.get("status") not in ("blocked", "detected"),
      source=f"{WS}:1528-1534", note="D-M7: 'אין נתוני גובה' נספר כחסום")  # רישום
TERRAIN["fn"] = lambda la, lo: 100.0  # שטוח
res = route([tp(0.0, 30000.0, hd=None, spd=0)], range_km=50)  # בלי כיוון ובלי נקודה קודמת, מהירות 0
q = (res.get("points") or [{}])[0]  # התוצאה
R.add("B1-40j", "/radar_doppler/evaluate_route", "בלי כיוון ובלי נקודה קודמת", "ambiguous", {"hd": None, "spd": 0, "prev": None},
      "UNCLEAR: נקודה בלי כיוון ובלי מהירות — detected (הקוד לא 'מעניש') או לא ידוע?", [q.get("status"), q.get("reason")],
      source=f"{WS}:1549-1554")  # רישום
print("t5 done")  # סיום
