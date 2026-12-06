# -*- coding: utf-8 -*-
# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
test_b3_web.py - בדיקות B3: גרסת ה-Web (web/app.py) מול העותק המבודד, דרך Flask test_client.
מכסה את 32 הבדיקות של סעיף 14 (14.1-14.5) ב-docs/manual/_analysis/05_web.md.

הרצה (Git Bash, משורש הריפו):
  source docs/manual/tests/iso_env.sh && cd "$ISO" && "$ISO_PY" "D:/PY-IS/maps-gui/docs/manual/tests/B3_web/test_b3_web.py"

כל בדיקה מגדירה expected *לפני* ההרצה, לפי משמעות הקטגוריה (מה שמשתמש היה מצפה לו),
ולא לפי מה שהקוד עושה היום. התוצאות נכתבות מצטבר ל-docs/manual/tests/results/B3_web.json.
האתר הציבורי הוסר ב-11/11/2026; כאן נבדק הקוד כמו שהוא.
"""
import ast  # קריאת _STATIONS_VALID_TOOLS מ-weather_server.py בלי לייבא אותו
import datetime  # בניית סדרת שעות למטאו live (בדיקה 32)
import hashlib  # השוואת קבצים לפני/אחרי build
import json  # פענוח תשובות ומצב job ב-Redis המזויף
import logging  # לכידת לוגים לבדיקת דליפת מפתח
import math  # ceil לחישוב batches
import os  # נתיבים
import queue  # קריאת פלט תהליך-בן עם timeout
import re  # חילוץ נתיבי fetch מ-MAP.py
import subprocess  # בדיקות dt בתהליך נפרד
import sys  # sys.path
import threading  # קריאת stdout של תהליך-בן
import time  # מדידת זמן

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # כדי לייבא את b3_harness
import b3_harness as H  # noqa: E402 - חוסם רשת, Redis מזויף, HTTP מזויף

ISO = H.ISO  # העותק המבודד
app, M = H.load_app()  # web/app.py מהעותק
client = app.test_client()  # Flask test client (בלי שרת, בלי פורט)
W, G, F, B = M["weather"], M["geo"], M["flight"], M["ballistics"]  # מודולי ה-blueprints


def src(rel, pattern):
    """מחזיר 'rel:line' לשורה הראשונה בקובץ (בעותק) שמתאימה ל-pattern - מיקום אמיתי, לא מהזיכרון."""
    path = os.path.join(ISO, rel)
    with open(path, encoding="utf-8") as fh:
        for i, line in enumerate(fh, 1):
            if re.search(pattern, line):
                return f"{rel}:{i}"
    return f"{rel}:?"


def jget(resp):
    """JSON של תשובה, או None."""
    try:
        return resp.get_json(silent=True)
    except Exception:
        return None


def job_state(job_id):
    """קורא את מצב ה-job ישירות מה-Redis המזויף (נתוני ביניים)."""
    raw = H.FakeRedis.STORE.get(f"job:{job_id}")
    return json.loads(raw) if raw else None


def run_case(fn):
    """מריץ פונקציית בדיקה; חריגה בלתי צפויה נרשמת כ-not_run עם הסיבה."""
    try:
        fn()
    except Exception as e:  # כשל של רתמת הבדיקה עצמה, לא של המוצר
        import traceback
        H.record(fn.__name__, "harness", "harness error", "invalid", "", "test runs", f"{type(e).__name__}: {e}",
                 "not_run", "", traceback.format_exc()[-600:])


# =====================================================================
# 14.1 מבנה ו-drift
# =====================================================================
SPEC_ROUTES = {  # 05_web.md §2.2 (הטבלה מונה 28 נתיבים; הטקסט ב-§14 אומר "26")
    "/", "/geo_data", "/uas_notams", "/weather", "/heatmap_data", "/elevation", "/temp_grid", "/los",
    "/los_radial/start", "/los_radial/status", "/los_radial/cancel",
    "/radar_doppler/start", "/radar_doppler/status", "/radar_doppler/cancel", "/radar_doppler/profile",
    "/radar_doppler/evaluate_route/start", "/stations/list", "/stations/save", "/stations/delete",
    "/flight_route", "/flight_search",
    "/ballistics/trajectory", "/ballistics/solve", "/ballistics/solve_mv", "/ballistics/table",
    "/ballistics/calibrate", "/ballistics/terrain_check", "/ballistics/min_qe_for_crest",
}


def app_routes():
    return {r.rule for r in app.url_map.iter_rules() if not r.rule.startswith("/static")}


def map_fetch_paths():
    """כל נתיב API שה-UI (MAP.py) קורא לו: http://localhost:5002|5003/<path> ו-{api_base}/<path>."""
    with open(os.path.join(ISO, "MAP.py"), encoding="utf-8") as fh:
        text = fh.read()
    paths = {}
    for m in re.finditer(r"(?:http://localhost:500[23]|\{api_base\})(/[a-z_]+(?:/[a-z_]+)*)", text):
        line = text.count("\n", 0, m.start()) + 1
        paths.setdefault(m.group(1), []).append(line)
    return paths


def t01_routes():
    routes = app_routes()
    H.record("B3-01a", "web.structure", "route list vs §2.2", "valid", "app.url_map",
             "url_map == 28 routes listed in 05_web.md §2.2", sorted(routes ^ SPEC_ROUTES) or "identical",
             routes == SPEC_ROUTES, "web/app.py:39-42", f"{len(routes)} routes in url_map")
    paths = map_fetch_paths()
    missing = {p: paths[p] for p in sorted(paths) if p not in routes}
    H.record("B3-01b", "web.structure", "UI fetch paths vs backend (drift)", "invalid",
             f"{len(paths)} distinct fetch paths in MAP.py",
             "every MAP.py fetch path exists in web url_map (deployed UI must not call 404 endpoints)",
             {"missing_count": len(missing), "missing": {k: v for k, v in missing.items()}},
             not missing, "MAP.py (lines in actual) vs web/app.py:39-42",
             "B2. MAP.py is rebuilt into the web UI on every deploy; these calls would 404 on web")


def _tools_from_ast(rel):
    with open(os.path.join(ISO, rel), encoding="utf-8") as fh:
        tree = ast.parse(fh.read())
    for node in ast.walk(tree):
        if isinstance(node, ast.Assign) and any(getattr(t, "id", None) == "_STATIONS_VALID_TOOLS" for t in node.targets):
            return set(ast.literal_eval(node.value))
    return set()


def t02_stations_tools():
    desk = _tools_from_ast("weather_server.py")
    web = set(W._STATIONS_VALID_TOOLS)
    H.record("B3-02a", "web.stations", "valid tool list web ⊇ desktop", "valid", "_STATIONS_VALID_TOOLS",
             "web tools ⊇ desktop tools", {"missing_in_web": sorted(desk - web), "web": sorted(web)},
             desk <= web, src("web/api/weather.py", r"^_STATIONS_VALID_TOOLS"),
             "categories.md §8: UI sends 3 tools the web server rejects")
    H.redis_on(); H.FakeRedis.reset()
    for tool, pat in (("radar_sites", r"tool: 'radar_sites'"), ("radar_profile", r"tool: 'radar_profile'"),
                      ("ballistics_areas", r"tool: 'ballistics_areas'")):
        r = client.post("/stations/save", json={"tool": tool, "name": "b3", "params": {"a": 1}})
        H.record(f"B3-02-{tool}", "web.stations", "tool sent by UI", "valid",
                 {"tool": tool, "ui_source": src("MAP.py", pat)}, "200 {ok:true} (the UI sends this tool)",
                 {"status": r.status_code, "body": jget(r)}, r.status_code == 200,
                 src("web/api/weather.py", r"^_STATIONS_VALID_TOOLS"))


def _sha(p):
    with open(p, "rb") as fh:
        return hashlib.sha256(fh.read()).hexdigest()


def t03_build():
    # web/build_web.py לא מורץ ישירות: הוא דורס את web/public/index.html (קובץ מחויב בעותק).
    # במקום זה קוראים לאותה פונקציה בדיוק (MAP.create_map(target='web', api_base='')) עם פלט ל-scratch.
    out_dir = os.path.join(os.path.dirname(ISO), "..", "b3_build")
    out_dir = os.path.normpath(out_dir)
    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, "index.html")
    root_map = os.path.join(ISO, "map.html")
    pub = os.path.join(ISO, "web", "public", "index.html")
    before = (_sha(root_map), _sha(pub))
    import MAP  # MAP.py מהעותק (ISO ראשון ב-sys.path)
    assert os.path.normpath(MAP.__file__).startswith(ISO)
    MAP.create_map(target="web", api_base="", output_path=out)
    with open(out, encoding="utf-8") as fh:
        html = fh.read()
    checks = {"WebNotamControl": "WebNotamControl" in html,
              "serversRunning = true": "serversRunning = true" in html,
              "_setServersRunning(true);": "_setServersRunning(true);" in html,
              "localhost:5002 count": html.count("localhost:5002"),
              "localhost:5003 count": html.count("localhost:5003")}
    ok = checks["WebNotamControl"] and checks["serversRunning = true"] and checks["_setServersRunning(true);"] \
        and checks["localhost:5002 count"] == 0 and checks["localhost:5003 count"] == 0
    H.record("B3-03a", "web.build", "web build output", "valid", "MAP.create_map(target='web', api_base='') -> scratch",
             "contains WebNotamControl, 'serversRunning = true', '_setServersRunning(true);'; 0 x localhost:5002/5003",
             checks, ok, src("MAP.py", r"def create_map"),
             "build_web.py itself not executed (would overwrite tracked web/public/index.html in ISO); same function called")
    after = (_sha(root_map), _sha(pub))
    H.record("B3-03b", "web.build", "build must not touch desktop map.html (FR-D-240)", "valid", "sha256 before/after",
             "root map.html unchanged", {"map.html_unchanged": before[0] == after[0], "public_index_unchanged": before[1] == after[1]},
             before[0] == after[0], src("web/build_web.py", r"_generated_map.html"))
    import importlib.util
    spec = importlib.util.spec_from_file_location("b3_build_web_static", os.path.join(ISO, "web", "build_web.py"))
    with open(os.path.join(ISO, "web", "build_web.py"), encoding="utf-8") as fh:
        bw = fh.read()
    H.record("B3-03c", "web.build", "build_web writes only inside web/", "valid", "static read of build_web.py",
             "intermediate file is web/_generated_map.html, never root map.html",
             {"uses_generated": "'web', '_generated_map.html'" in bw, "mentions_root_map_output": "output_path=None" in bw.split("def main")[1].split("MAP.create_map")[1][:80]},
             "'web', '_generated_map.html'" in bw, src("web/build_web.py", r"generated = "))
    with open(pub, encoding="utf-8") as fh:
        committed = fh.read()
    attr = "Elevation &amp; weather data by"
    H.record("B3-03d", "web.build", "committed index.html attribution (CLAUDE.md)", "valid",
             "web/public/index.html (tracked copy)", "contains Open-Meteo attribution like a fresh build",
             {"fresh_build_has_it": attr in html, "committed_has_it": attr in committed},
             attr in committed, "web/public/index.html (stale, built 10/11) vs " + src("MAP.py", r"Elevation &amp; weather data by"),
             "B13: committed build copy is stale and is distributed in the public repo")


def t04_index():
    r = client.get("/")
    H.record("B3-04", "web.structure", "GET /", "valid", "GET /", "200 text/html",
             {"status": r.status_code, "ctype": r.content_type}, r.status_code == 200 and r.content_type.startswith("text/html"),
             src("web/app.py", r"@app.route\('/'\)"))


# =====================================================================
# 14.2 radial ודופלר
# =====================================================================
def _start(qs):
    return client.get("/los_radial/start?" + qs)


def t05_valid_radial():
    H.redis_on(); H.FakeRedis.reset(); H.reset_http()
    r = _start("lat=31.7&lon=35.2&range_km=10&min_range_km=1&angle_step_deg=45")
    jid = (jget(r) or {}).get("job_id")
    polls, st = 0, None
    while jid and polls < 60:
        st = jget(client.get(f"/los_radial/status?job_id={jid}"))
        polls += 1
        if st.get("status") in ("done", "error"):
            break
    res = (st or {}).get("result") or {}
    spr = res.get("samples_per_ray")
    exp_batches = math.ceil(8 * spr / 30) if spr else None
    actual = {"start_status": r.status_code, "final": (st or {}).get("status"), "n_bearings": res.get("n_bearings"),
              "samples_per_ray": spr, "batches_total": (st or {}).get("batches_total"), "expected_batches": exp_batches,
              "polls": polls, "elev_calls": H.ELEV["calls"], "redis_ttl": H.FakeRedis.TTL.get(f"job:{jid}")}
    ok = (st or {}).get("status") == "done" and res.get("n_bearings") == 8 and (st or {}).get("batches_total") == exp_batches
    H.record("B3-05", "web.radial_job", "valid chunked job", "valid", "range 10, min 1, step 45",
             "job_id, polls reach done, n_bearings=8, batches_total=ceil(8*samples/30)", actual, ok,
             src("web/api/weather.py", r'route\("/los_radial/start"'), "Redis = in-memory FakeRedis; TTL expected 1800")


def t06_range_clamp():
    H.redis_on(); H.FakeRedis.reset(); H.reset_http()
    for val, exp, kind in ((0.5, 0.5, "boundary"), (0.49, 0.5, "boundary"), (0.51, 0.51, "boundary"),
                           (300, 300.0, "boundary"), (300.1, 300.0, "boundary")):
        r = _start(f"lat=31.7&lon=35.2&range_km={val}&min_range_km=0.1&angle_step_deg=45")
        jid = (jget(r) or {}).get("job_id")
        js = job_state(jid) or {}
        got = (js.get("params") or {}).get("range_km")
        H.record(f"B3-06-{val}", "web.radial_job", "range_km clamp [0.5,300]", kind, f"range_km={val}",
                 f"clamped to {exp}", {"status": r.status_code, "range_km": got,
                                       "min_range_km": (js.get("params") or {}).get("min_range_km")},
                 r.status_code == 200 and got == exp, src("web/api/weather.py", r"range_km = min\(max\(range_km"))


def t07_angle_ridge_clamp():
    H.redis_on(); H.FakeRedis.reset(); H.reset_http()
    for val, exp in ((2.9, 3.0), (3, 3.0), (45, 45.0), (45.1, 45.0)):
        r = _start(f"lat=31.7&lon=35.2&range_km=10&min_range_km=1&angle_step_deg={val}")
        js = job_state((jget(r) or {}).get("job_id")) or {}
        got = js.get("angle_step_deg")
        H.record(f"B3-07-step-{val}", "web.radial_job", "angle_step_deg clamp [3,45]", "boundary", f"angle_step_deg={val}",
                 f"effective step {exp}", {"status": r.status_code, "angle_step_deg": got, "n_bearings": js.get("n_bearings")},
                 got is not None and abs(got - exp) < 1e-9, src("web/api/weather.py", r"angle_step_deg = min\(max\(angle_step_deg"))
    for val, exp in ((-1, 0.0), (0, 0.0), (10, 10.0), (10.1, 10.0)):
        r = _start(f"lat=31.7&lon=35.2&range_km=10&min_range_km=1&angle_step_deg=45&ridge_margin_deg={val}")
        js = job_state((jget(r) or {}).get("job_id")) or {}
        got = (js.get("params") or {}).get("ridge_margin_deg")
        H.record(f"B3-07-ridge-{val}", "web.radial_job", "ridge_margin_deg clamp [0,10]", "boundary", f"ridge_margin_deg={val}",
                 f"clamped to {exp}", {"status": r.status_code, "ridge_margin_deg": got}, got == exp,
                 src("web/api/weather.py", r"ridge_margin_deg = min\(max\(ridge_margin_deg"))


def t08_bad_latlon():
    H.redis_on(); H.FakeRedis.reset(); H.reset_http()
    cases = [("missing lat", "lon=35.2", "invalid"), ("lat=abc", "lat=abc&lon=35.2", "invalid"),
             ("lat=999 (out of range)", "lat=999&lon=35.2&range_km=10&min_range_km=1&angle_step_deg=45", "invalid"),
             ("lat=nan", "lat=nan&lon=35.2&range_km=10&min_range_km=1&angle_step_deg=45", "invalid")]
    for name, qs, kind in cases:
        H.ELEV["calls"] = 0
        r = _start(qs)
        body = jget(r) or {}
        H.record(f"B3-08-{name.split()[0]}", "web.radial_job", "lat/lon validation", kind, qs,
                 "400 (missing / non-numeric / out of [-90,90] / NaN coordinate is not a location)",
                 {"status": r.status_code, "body": body, "elev_calls": H.ELEV["calls"]}, r.status_code == 400,
                 src("web/api/weather.py", r"lat = float\(request.args.get\('lat'\)\)"),
                 "missing/abc -> 'פרמטרים חסרים'" if r.status_code == 400 else "no range/finite check on lat/lon")


def t09_nan():
    H.redis_on(); H.FakeRedis.reset(); H.reset_http()
    for p in ("range_km", "angle_step_deg"):
        qs = f"lat=31.7&lon=35.2&min_range_km=1&{p}=nan" + ("&angle_step_deg=45" if p == "range_km" else "&range_km=10")
        r = _start(qs)
        H.record(f"B3-09-{p}", "web.radial_job", "NaN numeric param", "invalid", qs,
                 "400 or fallback to default - never 500", {"status": r.status_code, "body": (r.data[:120]).decode("utf-8", "replace")},
                 r.status_code in (200, 400) and r.status_code != 500,
                 src("web/api/weather.py", r"spacing_based = round") if p == "range_km" else src("web/api/weather.py", r"n_bearings = max\(1, round\(span"),
                 "B5: max(nan,x)=nan survives clamp; round(nan) raises ValueError -> unhandled 500")


def t10_defaults():
    H.redis_on(); H.FakeRedis.reset(); H.reset_http()
    r = _start("lat=31.7&lon=35.2")
    js = job_state((jget(r) or {}).get("job_id")) or {}
    dists = sorted({p["dist_m"] for p in js.get("all_points", [])})
    p = js.get("params") or {}
    H.record("B3-10", "web.radial_job", "defaults only (no range/min_range)", "ambiguous", "lat,lon only",
             "rays have non-zero length (distinct sample distances, min_range < range)",
             {"range_km": p.get("range_km"), "min_range_km": p.get("min_range_km"), "distinct_dist_m": dists[:5]},
             len(dists) > 1, src("web/api/weather.py", r"min_range_km = min\(max\(min_range_km, 0.0\), range_km\)"),
             "B14: default range 5 = default min_range 5 -> every sample at 5000 m (zero-length ray)")


def t11_no_redis():
    H.redis_off(); H.reset_http()
    r = _start("lat=31.7&lon=35.2&range_km=10&min_range_km=1&angle_step_deg=45")
    body = jget(r) or {}
    H.record("B3-11a", "web.radial_job", "no Redis configured: start", "invalid", "no UPSTASH_* env",
             "503 with 'Redis לא מוגדר'", {"status": r.status_code, "error": body.get("error", "")[:60]},
             r.status_code == 503 and "Redis לא מוגדר" in body.get("error", ""), src("web/lib/job_store.py", r"raise RuntimeError"))
    H.record("B3-11b", "web.radial_job", "no Redis: external calls before 503", "invalid", "no UPSTASH_* env",
             "0 Open-Meteo calls (fail fast before spending quota)", {"elev_calls_before_503": H.ELEV["calls"]},
             H.ELEV["calls"] == 0, src("web/api/weather.py", r"job = _run_one_batch\(job\)  # batch 0"),
             "setup + batch 0 run before _jobstore_set discovers Redis is missing")
    r = client.post("/los_radial/cancel?job_id=x")
    H.record("B3-11c", "web.radial_job", "no Redis: cancel", "invalid", "POST cancel", "200 {ok:true}",
             {"status": r.status_code, "body": jget(r)}, r.status_code == 200 and (jget(r) or {}).get("ok") is True,
             src("web/api/weather.py", r"def cancel_radial_los"))
    r = client.get("/los_radial/status?job_id=x")
    H.record("B3-11d", "web.radial_job", "no Redis: status", "invalid", "GET status", "503",
             {"status": r.status_code}, r.status_code == 503, src("web/api/weather.py", r"def radial_los_status"))
    H.redis_on()


def t12_unknown_job():
    H.redis_on(); H.FakeRedis.reset()
    r1 = client.get("/los_radial/status?job_id=does-not-exist")
    r2 = client.get("/los_radial/status")
    H.record("B3-12a", "web.radial_job", "status unknown job_id", "invalid", "job_id=does-not-exist",
             "404 'job לא נמצא ...'", {"status": r1.status_code, "body": jget(r1)},
             r1.status_code == 404 and "job לא נמצא" in (jget(r1) or {}).get("error", ""), src("web/api/weather.py", r"job לא נמצא"))
    H.record("B3-12b", "web.radial_job", "status without job_id", "invalid", "(no job_id)", "404 (or 400 missing param)",
             {"status": r2.status_code, "redis_key_read": [c for c in H.FakeRedis.CALLS if c[0] == "get"][-1:]},
             r2.status_code in (400, 404), src("web/api/weather.py", r"def radial_los_status"),
             "code looks up key 'job:None'")


def t13_429():
    H.redis_on(); H.FakeRedis.reset(); H.reset_http()
    H.ELEV["fail_on_call"] = 3  # קריאה 1 = גובה משקיף, 2 = batch 0, 3 = batch 1 (ה-batch השני)
    r = _start("lat=31.7&lon=35.2&range_km=10&min_range_km=1&angle_step_deg=45")
    jid = (jget(r) or {}).get("job_id")
    st = jget(client.get(f"/los_radial/status?job_id={jid}")) or {}
    H.record("B3-13", "web.radial_job", "Open-Meteo 429 in 2nd batch", "invalid", "elevation call #3 -> 429",
             "status='error', error = 429 reason", {"status": st.get("status"), "error": st.get("error"),
                                                    "batches_done": st.get("batches_done")},
             st.get("status") == "error" and st.get("error") == "B3 mock: Daily API request limit exceeded",
             src("web/api/weather.py", r"if err and err.get\('rate_limited'\)"))
    H.reset_http()


def t14_evaluate_route():
    H.redis_on(); H.FakeRedis.reset(); H.reset_http()
    trail = [{"lat": 31.75, "lng": 35.25, "alt": 10000, "spd": 250, "hd": 45},
             {"lat": 31.80, "lng": 35.30, "alt": 10000, "spd": 250, "hd": 45},
             {"lat": 31.85, "lng": 35.35, "alt": 10000, "spd": 250, "hd": 45}]
    r = client.post("/radar_doppler/evaluate_route/start", json={"lat": 31.7, "lon": 35.2, "trail": trail})
    jid = (jget(r) or {}).get("job_id")
    t0 = time.time()
    while time.time() - t0 < 15:  # מחכים שה-thread בזיכרון יסיים (נתון ביניים)
        mem = W._radar_jobs.get(jid, {})
        if mem.get("status") in ("done", "error"):
            break
        time.sleep(0.1)
    mem = W._radar_jobs.get(jid, {})
    s = client.get(f"/radar_doppler/status?job_id={jid}")
    H.record("B3-14", "web.radar_route_eval", "evaluate_route start -> status polling", "valid",
             "POST evaluate_route/start (3-point trail) then GET /radar_doppler/status (the path MAP.py polls)",
             "status 200 and eventually 'done' with per-point results",
             {"start": r.status_code, "status_http": s.status_code, "status_body": jget(s),
              "in_memory_job_status": mem.get("status"), "in_memory_points": len(((mem.get("result") or {}).get("points") or []))},
             s.status_code == 200 and (jget(s) or {}).get("status") == "done",
             src("web/api/weather.py", r"_radar_jobs\[job_id\] = \{") + " vs " + src("web/api/weather.py", r"def radar_doppler_status"),
             "B1: job lives in in-process dict _radar_jobs, status reads only Redis -> always 404")


def t15_evaluate_route_bad():
    for name, body in (("no trail", {"lat": 31.7, "lon": 35.2}), ("trail=[]", {"lat": 31.7, "lon": 35.2, "trail": []}),
                       ("trail='abc'", {"lat": 31.7, "lon": 35.2, "trail": "abc"})):
        r = client.post("/radar_doppler/evaluate_route/start", json=body)
        H.record(f"B3-15-{name.split('=')[0].replace(' ', '_')}", "web.radar_route_eval", "trail validation", "invalid", body,
                 "400 'מסלול טיסה חסר או ריק'", {"status": r.status_code, "body": jget(r)},
                 r.status_code == 400 and (jget(r) or {}).get("error") == "מסלול טיסה חסר או ריק",
                 src("web/api/weather.py", r"מסלול טיסה חסר או ריק"))


def t05r_radar_doppler():
    H.redis_on(); H.FakeRedis.reset(); H.reset_http()
    r = client.get("/radar_doppler/start?lat=31.7&lon=35.2&range_km=10&min_range_km=1&angle_step_deg=45")
    jid = (jget(r) or {}).get("job_id")
    st, n = {}, 0
    while jid and n < 60:
        st = jget(client.get(f"/radar_doppler/status?job_id={jid}")) or {}
        n += 1
        if st.get("status") in ("done", "error"):
            break
    H.record("B3-05r", "web.radar_doppler_job", "valid doppler chunked job", "valid", "range 10, step 45",
             "reaches done", {"start": r.status_code, "final": st.get("status"), "polls": n}, st.get("status") == "done",
             src("web/api/weather.py", r'route\("/radar_doppler/start"'))
    r = client.get("/radar_doppler/start?lat=31.7&lon=35.2&range_km=10&min_range_km=1&angle_step_deg=45&reflectivity=xyz&antenna_type=foo")
    js = job_state((jget(r) or {}).get("job_id")) or {}
    p = js.get("params") or {}
    H.record("B3-05r-enum", "web.radar_doppler_job", "unknown reflectivity / antenna_type", "ambiguous",
             "reflectivity=xyz, antenna_type=foo",
             "UNCLEAR: should an unknown enum be rejected (400) or silently replaced by the default (land/generic)?",
             {"status": r.status_code, "reflectivity_key": p.get("reflectivity_key"), "antenna_type": p.get("antenna_type")},
             None, src("web/api/weather.py", r"reflectivity_key = _RADAR_REFLECTIVITY_DEFAULT"),
             "categories.md §8 ❓: silently falls back to default")


# =====================================================================
# 14.3 עמדות שמורות
# =====================================================================
def _list(tool="los"):
    return (jget(client.get(f"/stations/list?tool={tool}")) or {}).get("stations")


def t16_18_stations():
    H.redis_on(); H.FakeRedis.reset()
    r1 = client.post("/stations/save", json={"tool": "los", "name": "A", "params": {"lat": 1}})
    l1 = _list()
    r2 = client.post("/stations/delete", json={"tool": "los", "name": "A"})
    l2 = _list()
    H.record("B3-16", "web.stations", "save/list/delete", "valid", "tool=los, name=A",
             "save 200 -> list has A -> delete 200 -> list empty",
             {"save": r1.status_code, "after_save": l1, "delete": r2.status_code, "after_delete": l2},
             r1.status_code == 200 and l1 == [{"name": "A", "params": {"lat": 1}}] and r2.status_code == 200 and l2 == [],
             src("web/lib/stations_store.py", r"def save_station"))
    client.post("/stations/save", json={"tool": "los", "name": "A", "params": {"v": 1}})
    client.post("/stations/save", json={"tool": "los", "name": "A", "params": {"v": 2}})
    l3 = _list()
    H.record("B3-17", "web.stations", "duplicate name", "boundary", "save A twice",
             "one entry A with the newer params", l3, l3 == [{"name": "A", "params": {"v": 2}}],
             src("web/lib/stations_store.py", r"s.get\('name'\) != name"))
    H.FakeRedis.reset()
    for i in range(1, 22):
        client.post("/stations/save", json={"tool": "los", "name": f"S{i}", "params": {"i": i}})
    l4 = _list()
    names = [s["name"] for s in l4]
    H.record("B3-18a", "web.stations", "cap 20 per tool", "boundary", "21 saves S1..S21",
             "20 remain, S1 (oldest) trimmed", {"count": len(names), "first": names[:1], "last": names[-1:]},
             len(names) == 20 and "S1" not in names and names[-1] == "S21", src("web/lib/stations_store.py", r"_MAX_PER_TOOL = 20"))
    H.FakeRedis.reset()
    for i in range(1, 21):
        client.post("/stations/save", json={"tool": "los", "name": f"S{i}", "params": {"i": i}})
    l5 = _list()
    H.record("B3-18b", "web.stations", "cap 20 per tool", "boundary", "exactly 20 saves", "all 20 kept",
             {"count": len(l5)}, len(l5) == 20, src("web/lib/stations_store.py", r"_MAX_PER_TOOL = 20"))


def t19_validation():
    H.redis_on(); H.FakeRedis.reset()
    cases = [("tool=xyz", "/stations/save", {"tool": "xyz", "name": "A", "params": {}}, 400, "כלי לא מוכר"),
             ("name=' '", "/stations/save", {"tool": "los", "name": " ", "params": {}}, 400, "חסר שם לעמדה"),
             ("params='str'", "/stations/save", {"tool": "los", "name": "A", "params": "str"}, 400, "חסרים פרמטרים"),
             ("delete without name", "/stations/delete", {"tool": "los"}, 400, "חסר שם")]
    for name, path, body, exp_code, exp_err in cases:
        r = client.post(path, json=body)
        b = jget(r) or {}
        H.record(f"B3-19-{name.split('=')[0].split()[0]}", "web.stations", "input validation", "invalid", body,
                 f"{exp_code} '{exp_err}'", {"status": r.status_code, "body": b},
                 r.status_code == exp_code and exp_err in (b.get("error") or ""),
                 src("web/api/weather.py", r"def delete_station") if "delete" in path else src("web/api/weather.py", r"def save_station"))
    r = client.get("/stations/list?tool=xyz")
    H.record("B3-19-list-xyz", "web.stations", "input validation", "invalid", "list?tool=xyz", "400 'כלי לא מוכר'",
             {"status": r.status_code}, r.status_code == 400, src("web/api/weather.py", r"def list_stations"))


def t20_sizes():
    H.redis_on(); H.FakeRedis.reset()
    for n, exp_ok in ((100, True), (101, False), (10000, False)):
        r = client.post("/stations/save", json={"tool": "los", "name": "N" * n, "params": {}})
        H.record(f"B3-20-name{n}", "web.stations", "name length (Desktop T8 limit 100)", "boundary" if n < 1000 else "invalid",
                 f"name of {n} chars", "200" if exp_ok else "400 (name too long, as Desktop)",
                 {"status": r.status_code}, (r.status_code == 200) == exp_ok,
                 src("web/api/weather.py", r"def save_station"), "S4: no length limit in web; Desktop weather_server.py rejects >100")
    big = {"blob": "x" * (1024 * 1024)}
    r = client.post("/stations/save", json={"tool": "los", "name": "big", "params": big})
    stored = len(H.FakeRedis.STORE.get("stations:los", ""))
    H.record("B3-20-params1MB", "web.stations", "params size (Desktop limit 256KB)", "invalid", "params ~1 MB",
             "400/413 (too large)", {"status": r.status_code, "redis_value_bytes": stored}, r.status_code in (400, 413),
             src("web/api/weather.py", r"def save_station"), "S4: shared list can be flooded")
    H.record("B3-20-maxlen", "web.structure", "MAX_CONTENT_LENGTH", "invalid", "app.config",
             "8 MB like Desktop server_common (T8)", {"MAX_CONTENT_LENGTH": app.config.get("MAX_CONTENT_LENGTH")},
             app.config.get("MAX_CONTENT_LENGTH") is not None, src("web/lib/server_common.py", r"app = Flask"))


# =====================================================================
# 14.4 geo / weather / flight / NOTAM
# =====================================================================
class _LogGrab(logging.Handler):
    def __init__(self):
        super().__init__(); self.msgs = []

    def emit(self, rec):
        try:
            self.msgs.append(rec.getMessage())
        except Exception:
            pass


def t21_24_geo_weather():
    H.reset_http()
    r = client.get("/geo_data")
    H.record("B3-21", "web.geo", "missing location", "invalid", "/geo_data", "400",
             {"status": r.status_code, "body": jget(r)}, r.status_code == 400, src("web/api/geo.py", r"יש לספק פרמטר 'location'"))
    google = {"mode": "ok"}

    def g_handler(req, u, q):
        m = google["mode"]
        if m == "ok":
            return H.make_response(req, 200, {"status": "OK", "results": [{"formatted_address": "Jerusalem",
                                                                          "geometry": {"location": {"lat": 31.77, "lng": 35.21}}}]})
        if m == "zero":
            return H.make_response(req, 200, {"status": "ZERO_RESULTS", "results": []})
        if m == "denied":
            return H.make_response(req, 200, {"status": "REQUEST_DENIED", "error_message": "The provided API key is invalid."})
        if m == "403":
            return H.make_response(req, 403, {"error": "forbidden"})
        if m == "timeout":
            import requests
            raise requests.exceptions.ReadTimeout("B3 mock read timeout")
        return None  # "net" -> נופל לרשת החסומה -> ConnectionError אמיתי
    H.HANDLERS["maps.googleapis.com"] = g_handler
    r = client.get("/geo_data?location=Jerusalem")
    H.record("B3-22-ok", "web.geo", "Google OK", "valid", "location=Jerusalem (mock OK)", "200 with address/lat/lng",
             {"status": r.status_code, "body": jget(r)}, r.status_code == 200 and (jget(r) or {}).get("latitude") == 31.77,
             src("web/api/geo.py", r'if data\["status"\] == "OK"'))
    google["mode"] = "zero"
    r = client.get("/geo_data?location=zzzz")
    H.record("B3-22-zero", "web.geo", "Google ZERO_RESULTS", "valid", "mock ZERO_RESULTS", "404 'מיקום לא נמצא'",
             {"status": r.status_code, "body": jget(r)}, r.status_code == 404, src("web/api/geo.py", r"מיקום לא נמצא"))
    google["mode"] = "denied"
    r = client.get("/geo_data?location=Jerusalem")
    H.record("B3-22-denied", "web.geo", "Google REQUEST_DENIED (bad/missing key)", "invalid", "mock REQUEST_DENIED",
             "service/config error (5xx), not 404 'location not found'", {"status": r.status_code, "body": jget(r)},
             r.status_code >= 500, src("web/api/geo.py", r"מיקום לא נמצא"), "B7: misleading diagnosis")
    google["mode"] = "timeout"
    r = client.get("/geo_data?location=Jerusalem")
    H.record("B3-22-timeout", "web.geo", "Google timeout", "invalid", "mock ReadTimeout", "408",
             {"status": r.status_code, "body": jget(r)}, r.status_code == 408, src("web/api/geo.py", r"Timeout"))
    # --- דליפת מפתח (S2) ---
    grab = _LogGrab(); logging.getLogger().addHandler(grab)
    for mode, label in (("403", "HTTPError 403"), ("net", "ConnectionError (socket blocked)")):
        google["mode"] = mode
        grab.msgs.clear()
        r = client.get("/geo_data?location=Jerusalem")
        text = r.data.decode("utf-8", "replace")
        H.record(f"B3-23-{mode}", "web.geo", "API key leak in error response", "invalid",
                 f"GOOGLE_API_KEY=SENTINEL, {label}", "SENTINEL not in HTTP response",
                 {"status": r.status_code, "sentinel_in_response": H.SENTINEL in text,
                  "sentinel_in_logs": any(H.SENTINEL in m for m in grab.msgs),
                  "response_excerpt": text[:200].replace(H.SENTINEL, "<SENTINEL>")},
                 H.SENTINEL not in text, src("web/api/geo.py", r"שגיאה בחיבור ל-Google API: \{str\(e\)\}\"\}"),
                 "S2: str(e) of requests includes the full URL with key=")
    # /weather
    r = client.get("/weather")
    H.record("B3-24a", "web.weather", "no params", "invalid", "/weather", "400 \"חסר 'region' או קואורדינטות\"",
             {"status": r.status_code, "body": jget(r)}, r.status_code == 400 and "חסר 'region'" in (jget(r) or {}).get("error", ""),
             src("web/api/weather.py", r"חסר 'region' או קואורדינטות"))
    r = client.get("/weather?lat=31.7")
    H.record("B3-24b", "web.weather", "lat without lon", "invalid", "lat=31.7", "400",
             {"status": r.status_code}, r.status_code == 400, src("web/api/weather.py", r"if not region and \(not lat or not lon\)"))
    H.HANDLERS["api.openweathermap.org"] = lambda req, u, q: H.make_response(req, 200, {
        "weather": [{"description": "בהיר"}], "main": {"temp": 21.5}, "coord": {"lat": 31.7, "lon": 35.2}})
    r = client.get("/weather?lat=31.7&lon=35.2")
    H.record("B3-24c", "web.weather", "lat/lon valid (mock OpenWeather)", "valid", "lat=31.7&lon=35.2", "200 temperature 21.5",
             {"status": r.status_code, "body": jget(r)}, r.status_code == 200 and (jget(r) or {}).get("temperature") == 21.5,
             src("web/api/weather.py", r'route\("/weather"'))
    H.HANDLERS.pop("api.openweathermap.org")
    grab.msgs.clear()
    r = client.get("/weather?lat=31.7&lon=35.2")
    text = r.data.decode("utf-8", "replace")
    H.record("B3-23-weather", "web.weather", "API key leak in error response", "invalid",
             "OPENWEATHER_API_KEY=SENTINEL, ConnectionError", "SENTINEL not in HTTP response",
             {"status": r.status_code, "sentinel_in_response": H.SENTINEL in text,
              "sentinel_in_logs": any(H.SENTINEL in m for m in grab.msgs)},
             H.SENTINEL not in text, src("web/api/weather.py", r'error_message = f"שגיאה בשרת: \{e\}"'),
             "S2 also in /weather (appid=)")
    logging.getLogger().removeHandler(grab)
    H.reset_http()


def t25_notams():
    nd = M["notam_drones"]
    real = nd._fetch_and_parse
    calls = {"n": 0}

    def fake_fetch():
        calls["n"] += 1
        return ([{"id": f"Z{calls['n']}"}], 0)
    nd._fetch_and_parse = fake_fetch
    try:
        for redis_mode in ("memory", "redis"):
            calls["n"] = 0
            nd._cache.update({"zones": [], "text_only_count": 0, "fetched_at": 0.0, "error": None})
            if redis_mode == "redis":
                H.redis_on(); H.FakeRedis.reset()
            else:
                H.redis_off()
            client.get("/uas_notams"); client.get("/uas_notams")
            after_two = calls["n"]
            client.get("/uas_notams?force=1")
            after_force1 = calls["n"]
            client.get("/uas_notams?force=true")
            after_true = calls["n"]
            H.record(f"B3-25-cache-{redis_mode}", "web.notam", "20-min cache", "valid", f"2 calls within 20 min ({redis_mode})",
                     "1 fetch", {"fetches": after_two}, after_two == 1, src("web/lib/notam_drones.py", r"age < _CACHE_TTL_SEC"))
            H.record(f"B3-25-force1-{redis_mode}", "web.notam", "force=1 bypass", "valid", "force=1", "+1 fetch",
                     {"fetches": after_force1}, after_force1 == 2, src("web/api/geo.py", r'request.args.get\("force"\) == "1"'))
            H.record(f"B3-25-forcetrue-{redis_mode}", "web.notam", "force=true", "ambiguous", "force=true",
                     "UNCLEAR: should 'true' count as force (only '1' is documented)?",
                     {"extra_fetch": after_true - after_force1}, None, src("web/api/geo.py", r'request.args.get\("force"\) == "1"'),
                     "only the exact string '1' forces")
        H.redis_off()
        import requests

        def failing():
            raise requests.exceptions.ConnectionError("B3 mock down")
        nd._fetch_and_parse = failing
        body = jget(client.get("/uas_notams?force=1")) or {}
        H.record("B3-25-fail", "web.notam", "fetch failure keeps old cache", "invalid", "force=1 with fetch error",
                 "old zones returned + error set", {"zones": body.get("zones"), "error": body.get("error")},
                 bool(body.get("zones")) and bool(body.get("error")), src("web/lib/notam_drones.py", r'state\["error"\] = str\(e\)'))
    finally:
        nd._fetch_and_parse = real
        H.redis_on()


class _FakeFlight:
    def __init__(self, callsign="ELY001", number="LY1", fid="abc123"):
        self.callsign, self.number, self.id = callsign, number, fid
        self.latitude, self.longitude, self.altitude = 32.0, 34.9, 35000
        self.ground_speed, self.heading = 480, 270
        self.origin_airport_iata, self.destination_airport_iata = "TLV", "JFK"

    def set_flight_details(self, d):
        self.details = d


class _FakeFR:
    def __init__(self, flights):
        self.flights, self.calls = flights, []

    def get_flights(self, airline=None, **k):
        self.calls.append(("get_flights", airline))
        return list(self.flights)

    def search(self, q):
        self.calls.append(("search", q))
        return {"live": []}


def t26_27_flight():
    real_api, real_fetch = F.fr_api, F._fetch_flight_details_direct
    try:
        fake = _FakeFR([_FakeFlight()])
        F.fr_api = fake
        r = client.get("/flight_route")
        H.record("B3-26a", "web.flight", "missing flight", "invalid", "/flight_route", "400",
                 {"status": r.status_code, "body": jget(r)}, r.status_code == 400, src("web/api/flight.py", r"יש לספק מספר טיסה"))
        r = client.get("/flight_search?q=L")
        H.record("B3-26b", "web.flight", "flight_search below 2 chars", "boundary", "q=L", "[] and no FR24 call",
                 {"body": jget(r), "fr24_calls": len(fake.calls)}, jget(r) == [] and not fake.calls,
                 src("web/api/flight.py", r"if len\(query\) < 2"))
        r = client.get("/flight_search?q=LY")
        H.record("B3-26c", "web.flight", "flight_search exactly 2 chars", "boundary", "q=LY", "searches FR24, returns matches",
                 {"body": jget(r), "fr24_calls": fake.calls}, bool(jget(r)) and bool(fake.calls),
                 src("web/api/flight.py", r"if len\(query\) < 2"))
        fake.flights = []
        r = client.get("/flight_route?flight=ZZ999")
        H.record("B3-26d", "web.flight", "flight not found", "invalid", "flight=ZZ999 (no match)", "404 'לא נמצאה טיסה פעילה ...'",
                 {"status": r.status_code}, r.status_code == 404, src("web/api/flight.py", r"לא נמצאה טיסה פעילה"))
        fake.flights = [_FakeFlight()]
        F._fetch_flight_details_direct = lambda fid: {
            "trail": [{"lat": 32.0, "lng": 34.9, "alt": 35000, "spd": 480, "hd": 270, "ts": 1764800000},
                      {"lat": 32.1, "lng": 34.8, "alt": 35000, "spd": 480, "hd": 270, "ts": 1764800060}],
            "airport": {}, "aircraft": {"model": {"text": "B787", "code": "B789"}}, "airline": {"name": "EL AL"}}
        r = client.get("/flight_route?flight=ELY001")
        trail = (jget(r) or {}).get("trail") or []
        H.record("B3-27", "web.flight", "trail point ts (Desktop parity)", "valid", "FR24 trail with ts",
                 "each trail point keeps 'ts' (as Desktop flight_server.py)", {"status": r.status_code, "point_keys": sorted(trail[0]) if trail else None},
                 bool(trail) and "ts" in trail[0], src("web/api/flight.py", r"def _normalize_trail_point"),
                 "B3 drift: web copy never got the ts field")
    finally:
        F.fr_api, F._fetch_flight_details_direct = real_api, real_fetch


# =====================================================================
# 14.5 בליסטיקה
# =====================================================================
GUN = {"lat": 31.7, "lon": 35.2, "alt_m": 100}
STD = {"source": "standard"}


def t28_trajectory():
    r = client.post("/ballistics/trajectory", json={"gun": GUN, "qe": 800, "azimuth": 0, "mv": 800, "met": STD})
    b = jget(r) or {}
    H.record("B3-28a", "web.ballistics", "trajectory valid", "valid", "qe=800, az=0, mv=800, standard met",
             "200 ok:true with impact", {"status": r.status_code, "ok": b.get("ok"), "impact_range_m": (b.get("impact") or {}).get("ground_range_m")},
             r.status_code == 200 and b.get("ok") is True and bool(b.get("impact")), src("web/api/ballistics.py", r'route\("/ballistics/trajectory"'))
    r = client.post("/ballistics/trajectory", json={"qe": 800, "azimuth": 0, "mv": 800, "met": STD})
    b = jget(r) or {}
    H.record("B3-28b", "web.ballistics", "trajectory without gun", "invalid", "no gun", "400 \"קלט לא תקין: 'gun'\"",
             {"status": r.status_code, "body": b}, r.status_code == 400 and b.get("error") == "קלט לא תקין: 'gun'",
             src("web/api/ballistics.py", r"קלט לא תקין"))


def t29_table():
    base = {"gun": GUN, "azimuth": 0, "mv": 150, "met": STD}
    r = client.post("/ballistics/table", json=dict(base, qe_start=50, qe_end=60, qe_step=0))
    b = jget(r) or {}
    H.record("B3-29-step0", "web.ballistics", "table qe_step=0", "invalid", "qe_step=0", "ok:false 'טווח זוויות לא תקין'",
             {"status": r.status_code, "body": b}, b.get("ok") is False and b.get("error") == "טווח זוויות לא תקין",
             src("mpm_api.py", r"טווח זוויות לא תקין"))
    r = client.post("/ballistics/table", json=dict(base, qe_start=60, qe_end=50, qe_step=1))
    b = jget(r) or {}
    H.record("B3-29-reversed", "web.ballistics", "table qe_end<qe_start", "invalid", "start 60, end 50", "ok:false 'טווח זוויות לא תקין'",
             {"status": r.status_code, "body": b}, b.get("ok") is False, src("mpm_api.py", r"טווח זוויות לא תקין"))
    # שורות = מספר הצעדים + 1 (גם qe_start וגם qe_end בטבלה). ההודעה: "יותר מ-400 שורות".
    W_ = M["mpm_api"]
    for rows in (399, 400, 401, 402):
        steps = rows - 1
        qe_start, qe_step = 50.0, 0.25
        qe_end = qe_start + qe_step * steps
        a, bb, st = (W_.angle_to_rad(x, "mils") for x in (qe_start, qe_end, qe_step))
        ratio = (bb - a) / st
        t0 = time.time()
        r = client.post("/ballistics/table", json=dict(base, qe_start=qe_start, qe_end=qe_end, qe_step=qe_step))
        b = jget(r) or {}
        exp_ok = rows <= 400
        got_rows = len(b.get("rows") or [])
        H.record(f"B3-29-rows{rows}", "web.ballistics", "table row limit (max 400 rows)", "boundary",
                 f"qe {qe_start}..{qe_end} step {qe_step} mils -> {rows} rows",
                 "ok:true with all rows" if exp_ok else "ok:false 'יותר מ-400 שורות'",
                 {"ok": b.get("ok"), "rows_returned": got_rows, "error": b.get("error"), "ratio_(b-a)/st": ratio,
                  "secs": round(time.time() - t0, 1)},
                 (b.get("ok") is True and got_rows == rows) if exp_ok else (b.get("ok") is False and "400" in (b.get("error") or "")),
                 src("mpm_api.py", r"if \(b - a\) / st > 400"),
                 "check counts intervals (steps), not rows: steps=400 -> 401 rows pass" if rows == 401 else "")


def _run_child(case, timeout_s=5.0):
    """מריץ את dt_child.py בתהליך נפרד; timeout חיצוני של timeout_s שניות מרגע שהבן מוכן (אחרי import)."""
    child = os.path.join(os.path.dirname(os.path.abspath(__file__)), "dt_child.py")
    p = subprocess.Popen([sys.executable, child, json.dumps(case)], cwd=ISO, stdout=subprocess.PIPE,
                         stderr=subprocess.DEVNULL, text=True, encoding="utf-8")
    q = queue.Queue()
    threading.Thread(target=lambda: [q.put(l) for l in p.stdout], daemon=True).start()
    ready_deadline = time.time() + 60
    while True:
        line = q.get(timeout=max(0.1, ready_deadline - time.time()))
        if line.strip() == "READY":
            break
    t0 = time.time()
    try:
        while True:  # שורות לוג (stdout) מדולגות; מחכים לשורת התוצאה
            line = q.get(timeout=max(0.01, timeout_s - (time.time() - t0)))
            if line.startswith('{"status"'):
                break
        el = time.time() - t0
        p.wait(timeout=10)
        return {"timed_out": False, "secs": round(el, 2), **json.loads(line)}
    except queue.Empty:
        p.kill(); p.wait()
        return {"timed_out": True, "secs": timeout_s}


def t30_dt():
    for dt, kind, exp in ((0.02, "valid", "200 ok:true within 5 s (control)"),
                          (0.0001, "invalid", "400 (dt below sane minimum) within 5 s"),
                          (-0.02, "invalid", "400 (negative dt) within 5 s"),
                          (0, "ambiguous", "UNCLEAR: dt=0 - reject (400) or use default 0.02?"),
                          ("abc", "invalid", "400 'קלט לא תקין'")):
        case = {"gun": GUN, "qe": 800, "azimuth": 0, "mv": 800, "met": STD, "dt": dt}
        res = _run_child(case, 5.0)
        if kind == "valid":
            ok = (not res["timed_out"]) and res.get("status") == 200 and res.get("ok") is True
        elif dt == "abc":
            ok = (not res["timed_out"]) and res.get("status") == 400
        else:
            ok = (not res["timed_out"]) and res.get("status") == 400
        note = "S3: dt passed straight to engine (mpm_api.py _fire_params: float(dt or 0.02))"
        if dt == -0.02 and res.get("status") == 400:
            note += "; rejected only incidentally (engine NaN-Mach guard), message does not mention dt"
        if dt == 0:
            note += "; dt=0 is silently replaced by 0.02 ('dt or 0.02')"
        H.record(f"B3-30-dt{dt}", "web.ballistics", "dt abuse (DoS)", kind, f"trajectory dt={dt} (subprocess, 5 s external timeout)",
                 exp, res, ok, src("mpm/engine.py", r"while t < fp.max_time"), note)
    # מדידת משך בפועל של dt=0.0001 (timeout חיצוני 120 ש') - מול maxDuration=35 של Vercel
    case = {"gun": GUN, "qe": 800, "azimuth": 0, "mv": 800, "met": STD, "dt": 0.0001}
    res = _run_child(case, 120.0)
    H.record("B3-30-dt0.0001-duration", "web.ballistics", "dt abuse (DoS)", "invalid",
             "trajectory dt=0.0001 (subprocess, 120 s external timeout)",
             "rejected fast; in any case must finish under Vercel maxDuration 35 s", res,
             (not res["timed_out"]) and res["secs"] < 35 and res.get("status") == 400,
             src("mpm/engine.py", r"while t < fp.max_time"), "measures how long a single request holds the function")


def t31_terrain():
    import math as _m
    path = []
    for i in range(1000):  # 1000 נקודות, 10 מ' ביניהן, צפונה מהתותח
        d = i * 10.0
        path.append({"ground_dist": d, "lat": 31.7 + d / 111320.0, "lon": 35.2, "alt_msl": 100 + 500 * _m.sin(_m.pi * i / 999)})
    real = B._fetch_elevations
    for res_m, kind in ((0.01, "invalid"), (0, "invalid"), (-5, "invalid"), (75, "valid")):
        calls = {"n": 0, "pts": 0}

        def counting(locs, _real=real):
            calls["n"] += 1; calls["pts"] += len(locs)
            return _real(locs)
        B._fetch_elevations = counting
        H.reset_http()
        try:
            r = client.post("/ballistics/terrain_check", json={"path": path, "resolution_m": res_m})
        finally:
            B._fetch_elevations = real
        b = jget(r) or {}
        if kind == "valid":
            exp, ok = "200 ok:true, ~135 samples in 2 fetch calls", r.status_code == 200 and b.get("ok") is True and calls["n"] <= 2
        else:
            exp = "400 (resolution_m must be positive and above a sane minimum); elevation fetches bounded"
            ok = r.status_code == 400
        H.record(f"B3-31-res{res_m}", "web.ballistics", "terrain_check resolution_m bound", kind,
                 f"path 1000 pts / 9.99 km, resolution_m={res_m}", exp,
                 {"status": r.status_code, "ok": b.get("ok"), "fetch_calls": calls["n"], "points_fetched": calls["pts"],
                  "open_meteo_requests": H.ELEV["calls"]}, ok, src("mpm_api.py", r"next_mark \+= resolution_m"),
                 "S3: no lower bound; tiny/zero/negative resolution samples every path point")


def t32_met_live():
    now = datetime.datetime.now(datetime.timezone.utc)
    day = now.replace(hour=0, minute=0, second=0, microsecond=0)
    times = [(day + datetime.timedelta(hours=h)).strftime("%Y-%m-%dT%H:%M") for h in range(24)]
    hourly = {"time": times, "temperature_2m": [10 + h for h in range(24)], "surface_pressure": [1000.0] * 24,
              "wind_speed_10m": [1.0] * 24, "wind_direction_10m": [90.0] * 24}
    for p in B._BALLISTICS_PRESSURE_LEVELS_HPA:
        hourly[f"temperature_{p}hPa"] = [0.0] * 24
        hourly[f"wind_speed_{p}hPa"] = [5.0] * 24
        hourly[f"wind_direction_{p}hPa"] = [270.0] * 24
        hourly[f"geopotential_height_{p}hPa"] = [44330.8 * (1 - (p / 1013.25) ** 0.190263)] * 24
    H.reset_http()
    H.FORECAST["body"] = {"elevation": 100.0, "hourly": hourly}
    r = client.post("/ballistics/trajectory", json={"gun": GUN, "qe": 800, "azimuth": 0, "mv": 800, "met": {"source": "live"}})
    b = jget(r) or {}
    used = (b.get("met_used") or {}).get("valid_time_utc")
    expected_hour = now.replace(minute=0, second=0, microsecond=0) + (datetime.timedelta(hours=1) if now.minute >= 30 else datetime.timedelta())
    exp_str = expected_hour.strftime("%Y-%m-%dT%H:%M")
    H.record("B3-32", "web.ballistics", "live met hour selection", "valid",
             f"mock Open-Meteo 24 h ({times[0]}..{times[-1]}), now={now.strftime('%H:%M')}Z, no time_utc",
             f"hour nearest to now ({exp_str})", {"status": r.status_code, "valid_time_utc": used, "forecast_calls": H.FORECAST["calls"]},
             used == exp_str, src("web/api/ballistics.py", r"^    i = 0"), "B4: always times[0] (00:00 UTC); Desktop fixed (FR-D-299)")
    H.reset_http()


ALL = [t01_routes, t02_stations_tools, t03_build, t04_index, t05_valid_radial, t05r_radar_doppler, t06_range_clamp,
       t07_angle_ridge_clamp, t08_bad_latlon, t09_nan, t10_defaults, t11_no_redis, t12_unknown_job, t13_429,
       t14_evaluate_route, t15_evaluate_route_bad, t16_18_stations, t19_validation, t20_sizes, t21_24_geo_weather,
       t25_notams, t26_27_flight, t28_trajectory, t29_table, t30_dt, t31_terrain, t32_met_live]

if __name__ == "__main__":
    only = sys.argv[1:]  # אפשר להריץ רק חלק: test_b3_web.py t01_routes t30_dt
    t_start = time.time()
    for fn in ALL:
        if only and fn.__name__ not in only:
            continue
        run_case(fn)
    counts = {}
    for row in H.RESULTS:
        counts[row["verdict"]] = counts.get(row["verdict"], 0) + 1
    print("COUNTS", counts, "net_attempts_blocked", len(H._net_attempts), "secs", round(time.time() - t_start, 1))
