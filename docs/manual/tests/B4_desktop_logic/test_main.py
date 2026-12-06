# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# B4: בדיקות גבול/קטגוריה לעזרים של main.py (Desktop) — בלי חלון, בלי QApplication, בלי רשת.
# המתודות נקראות כפונקציות לא-קשורות עם self מזויף, כך שאף ווידג'ט לא נוצר.
# _kill_zombie_servers לא מורץ: MapApp לא נוצר, והמתודה וה-subprocess של main מוחלפים בשומר שזורק.
# הרצה: source iso_env.sh; cd "$ISO"; "$ISO_PY" <B4>/test_main.py
# התוצאה הצפויה של כל בדיקה נכתבה לפני ההרצה, לפי המשמעות.
import json  # כתיבת התוצאות
import logging  # מניעת יצירת app_combined.log בעותק המבודד
import os  # נתיבים ומשתני סביבה
import socket  # חסימת רשת
import subprocess  # הרצת node לבדיקת תחביר JS (בתהליך הבדיקה בלבד)
import sys  # sys.path
import types  # self מזויף

ISO = os.environ["ISO"]  # העותק המבודד
HERE = os.path.dirname(os.path.abspath(__file__))  # תיקיית B4
OUT = os.path.join(HERE, "_py_results.json")  # קובץ ביניים — נכתב אחרי כל בדיקה
sys.path.insert(0, ISO)  # ייבוא רק מהעותק המבודד
_real_run = subprocess.run  # הפניה מקורית ל-subprocess.run (ל-node בלבד)


def _no_net(*a, **k):  # כל ניסיון רשת נכשל
    raise OSError("network blocked by B4 test")  # הודעה ברורה


socket.socket.connect = _no_net  # חסימה
socket.create_connection = _no_net  # חסימה
logging.getLogger().addHandler(logging.NullHandler())  # basicConfig של main.py לא ייצור קובץ לוג
import dotenv  # noqa: E402
dotenv.load_dotenv = lambda *a, **k: False  # אין קריאת .env
import requests  # noqa: E402

requests.Session.request = lambda *a, **k: (_ for _ in ()).throw(OSError("requests blocked by B4 test"))  # חסימת requests

import main  # noqa: E402  מתוך $ISO

assert os.path.abspath(main.__file__).replace("\\", "/").lower().startswith(os.path.abspath(ISO).replace("\\", "/").lower()), main.__file__  # מקור מבודד
_guard_calls = []  # קריאות לשומר


def _guard(*a, **k):  # שומר: אסור להריץ פקודות מערכת מתוך main
    _guard_calls.append(a)  # רישום
    raise AssertionError("B4 guard: subprocess/_kill_zombie_servers must not run")  # עצירה


main.subprocess = types.SimpleNamespace(run=_guard, Popen=_guard)  # subprocess של main מוחלף בשומר
main.MapApp._kill_zombie_servers = _guard  # גם המתודה עצמה
MAIN_LINES = open(os.path.join(ISO, "main.py"), encoding="utf-8").read().splitlines()  # שורות המקור


def src(needle):  # מספר השורה הראשונה שמכילה טקסט
    for i, line in enumerate(MAIN_LINES):  # סריקה
        if needle in line:  # נמצא
            return f"main.py:{i + 1}"  # המקור
    return "main.py:?"  # לא נמצא


results = []  # התוצאות


def record(id_, process, category, kind, inp, expected, actual, verdict, source, note=""):  # רישום ושמירה מיידית
    results.append(dict(id=id_, process=process, category=category, kind=kind, input=inp, expected=expected, actual=actual, verdict=verdict, source=source, note=note))  # שורה
    with open(OUT, "w", encoding="utf-8") as f:  # שמירה מצטברת
        json.dump(results, f, ensure_ascii=False, indent=1, default=str)  # JSON


def node_eval_string(js_literal_body):  # בודק שמחרוזת JS במירכאות כפולות תקינה, ומחזיר את ערכה
    code = 'var s = "' + js_literal_body + '"; process.stdout.write(JSON.stringify(s));'  # קוד הבדיקה
    p = _real_run(["node", "-e", code], capture_output=True, text=True, encoding="utf-8")  # הרצה
    errs = [ln for ln in p.stderr.splitlines() if "Error" in ln]  # שורת השגיאה (למשל SyntaxError)
    return (True, json.loads(p.stdout)) if p.returncode == 0 else (False, errs[0].strip() if errs else "error")  # תוצאה


def node_check_syntax(js):  # בדיקת תחביר בלבד של קטע JS
    p = _real_run(["node", "-e", "new Function(require('fs').readFileSync(0,'utf8'))"], input=js, capture_output=True, text=True, encoding="utf-8")  # קומפילציה בלי הרצה
    errs = [ln for ln in p.stderr.splitlines() if "Error" in ln]  # שורת השגיאה
    return p.returncode == 0, (errs[0].strip() if errs else "error") if p.returncode else ""  # תוצאה


# ===================== 1. _js_str_escape =====================
esc = main.MapApp._js_str_escape  # הפונקציה
S_ESC = src("def _js_str_escape")  # מקור
P_ESC = "הטמעת טקסט חיצוני ב-JS (_js_str_escape)"  # תהליך
esc_cases = [  # (id, kind, input, expected_value_in_js)
    ("B4-PY-ESC-01", "valid", "בהיר", "בהיר"),
    ("B4-PY-ESC-02", "invalid", 'say "hi"', 'say "hi"'),
    ("B4-PY-ESC-03", "invalid", "a\\b", "a\\b"),
    ("B4-PY-ESC-04", "invalid", "it's", "it's"),
    ("B4-PY-ESC-05", "invalid", "</script><img src=x onerror=alert(1)>", "&lt;/script&gt;&lt;img src=x onerror=alert(1)&gt;"),
    ("B4-PY-ESC-06", "invalid", "line1\nline2", "line1\nline2"),
    ("B4-PY-ESC-07", "invalid", "a\rb", "a\rb"),
    ("B4-PY-ESC-08", "boundary", "", ""),
    ("B4-PY-ESC-09", "boundary", "x y", "x y"),
]
for id_, kind, inp, exp in esc_cases:  # כל מקרה
    out = esc(inp)  # ההרצה
    ok, val = node_eval_string(out)  # האם המחרוזת תקינה ב-JS ומה ערכה
    actual = {"escaped": out, "js_valid": ok, "js_value": val}  # בפועל
    verdict = "pass" if ok and val == exp else "fail"  # פסיקה
    note = "שבירת שורה לא מוברחת — מחרוזת JS לא תקינה, וה-popup לא יוצג (SyntaxError ב-runJavaScript)" if (not ok and ("\n" in inp or "\r" in inp)) else ""  # סיבה
    record(id_, P_ESC, "מחרוזת בטוחה ל-JS", kind, inp, {"js_valid": True, "js_value": exp}, actual, verdict, S_ESC, note)  # רישום


# ===================== 2. display_weather_on_map (Python) =====================
class FakeResp:  # תשובת HTTP מדומה
    def __init__(self, code, body):  # בנאי
        self.status_code = code  # קוד
        self._b = body  # גוף

    def json(self):  # JSON
        return self._b  # הגוף


def fake_self_display():  # self מזויף להצגת מזג אוויר
    js, logs = [], []  # רישום
    page = types.SimpleNamespace(runJavaScript=lambda code, *a: js.append(code))  # עמוד
    s = types.SimpleNamespace(map_view=types.SimpleNamespace(page=lambda: page), log_action=lambda m, is_success=None: logs.append((m, is_success)), _js_str_escape=main.MapApp._js_str_escape)  # self
    return s, js, logs  # הכל


main.requests.post = lambda *a, **k: FakeResp(200, {"results": [{"elevation": 754}]})  # גובה מדומה (במקום קריאה ל-127.0.0.1)
S_DW = src("def display_weather_on_map")  # מקור
P_DW = "הצגת מזג אוויר מ-Python (display_weather_on_map)"  # תהליך
dw_cases = [  # (id, kind, data, expected, check)
    ("B4-PY-DW-01", "valid", {"temperature": 22.4, "weather": "clear sky"}, "סמן עם 'טמפרטורה: 22.4°C' ו-JS תקין", lambda js, logs: len(js) >= 1 and "טמפרטורה: 22.4°C" in js[0] and node_check_syntax(js[0])[0]),
    ("B4-PY-DW-02", "boundary", {"temperature": 0, "weather": "snow"}, "סמן עם 'טמפרטורה: 0°C'", lambda js, logs: len(js) >= 1 and "טמפרטורה: 0°C" in js[0]),
    ("B4-PY-DW-03", "invalid", {"weather": "clear sky"}, "סמן עם טמפרטורה 'לא זמין' (כמו ב-JS), לא כשל שקט", lambda js, logs: len(js) >= 1 and "לא זמין" in js[0]),
    ("B4-PY-DW-04", "invalid", {"temperature": 18, "weather": 'rain "heavy"\nwind'}, "JS תקין (תיאור עם מירכאות ושבירת שורה מוצג)", lambda js, logs: len(js) >= 1 and node_check_syntax(js[0])[0]),
    ("B4-PY-DW-05", "valid", {"temperature": 20, "weather": "x", "boundary": {"rings": [[[32.0, 34.7], [32.1, 34.8], [32.0, 34.9]]]}}, "סמן + פוליגון גבול העיר", lambda js, logs: len(js) == 2 and "L.polygon" in js[1] and node_check_syntax(js[1])[0]),
]
for id_, kind, data, exp, check in dw_cases:  # כל מקרה
    s, js, logs = fake_self_display()  # self
    main.MapApp.display_weather_on_map(s, 31.77, 35.21, data)  # ההרצה
    syn = [node_check_syntax(x) for x in js]  # תחביר כל קטע
    actual = {"js_count": len(js), "js_marker_excerpt": (js[0].strip()[:260] if js else None), "js_syntax_ok": [x[0] for x in syn], "syntax_err": [x[1] for x in syn if not x[0]], "logs": logs}  # בפועל
    v = "pass" if check(js, logs) else "fail"  # פסיקה
    note = ""  # הערה
    if id_ == "B4-PY-DW-03" and v == "fail":  # סיבה
        note = "weather_data['temperature'] זורק KeyError, נתפס ונרשם ללוג 'שגיאה בהצגת המידע' בלי צבע שגיאה — שום סמן לא מוצג"  # פירוט
    if id_ == "B4-PY-DW-04" and v == "fail":  # סיבה
        note = "נגזר מ-_js_str_escape שלא מבריח שבירת שורה (B4-PY-ESC-06)"  # פירוט
    record(id_, P_DW, "תצוגת מזג אוויר — טמפרטורה/תיאור", kind, data, exp, actual, v, S_DW, note)  # רישום


# ===================== 3. save_and_send / submit_coordinates / save_and_send_city =====================
class FakeFile:  # קובץ בזיכרון — במקום coordinates_log.txt / city_log.txt בעותק המבודד
    written = []  # כל מה שנכתב

    def __init__(self, *a, **k):  # בנאי
        self.name = a[0] if a else ""  # שם

    def __enter__(self):  # with
        return self  # עצמו

    def __exit__(self, *a):  # סוף with
        return False  # לא בולע שגיאות

    def write(self, s):  # כתיבה
        FakeFile.written.append((self.name, s))  # רישום


main.open = FakeFile  # open בתוך main בלבד מופנה לזיכרון (global של המודול קודם ל-builtins)


def fake_self_coords(lat, lon):  # self מזויף לשדות קואורדינטות
    logs, sent = [], []  # רישום
    s = types.SimpleNamespace(
        lat_input=types.SimpleNamespace(value=lambda: lat), lon_input=types.SimpleNamespace(value=lambda: lon),  # שדות
        log_action=lambda m, is_success=None: logs.append((m, is_success)),  # לוג
        _fetch_weather_async=lambda on_s, on_e=None, **kw: sent.append(kw),  # שליחה (לא מתבצעת)
        weather_cache={}, display_weather_on_map=lambda *a: None)  # מטמון ותצוגה
    return s, logs, sent  # הכל


S_SS = src("def save_and_send(self)")  # מקור
S_SC = src("def submit_coordinates(self)")  # מקור
for id_, kind, lat, lon, exp_sent, note in [  # מקרים
    ("B4-PY-SS-01", "valid", 31.77, 35.21, True, ""),
    ("B4-PY-SS-02", "invalid", 0.0, 0.0, False, "0,0 (Null Island) — ערך ברירת מחדל, לא מיקום אמיתי"),
    ("B4-PY-SS-03", "boundary", 0.0, 35.21, True, "קו המשווה הוא מיקום אמיתי; ההערה בקוד מדברת על 0,0 בלבד, אבל התנאי הוא lat == 0 OR lon == 0"),
    ("B4-PY-SS-04", "boundary", 31.77, 0.0, True, "קו האורך 0 (גריניץ') הוא מיקום אמיתי"),
    ("B4-PY-SS-05", "boundary", 0.0001, 0.0001, True, "קרוב ל-0 אבל לא 0"),
]:
    s, logs, sent = fake_self_coords(lat, lon)  # self
    main.MapApp.save_and_send(s)  # ההרצה
    actual = {"sent": bool(sent), "logs": [m for m, _ in logs]}  # בפועל
    record(id_, "שליחת קואורדינטות בכפתור 'שלח' (save_and_send)", "ולידציית קואורדינטות", kind, {"lat": lat, "lon": lon}, {"sent": exp_sent}, actual, "pass" if bool(sent) == exp_sent else "fail", S_SS, note)  # רישום
s, logs, sent = fake_self_coords(0.0, 0.0)  # (0,0) בנתיב ה-debounce
main.MapApp.submit_coordinates(s)  # ההרצה
record("B4-PY-SS-06", "שליחת קואורדינטות אוטומטית אחרי הקלדה (submit_coordinates)", "ולידציית קואורדינטות", "invalid", {"lat": 0.0, "lon": 0.0}, {"sent": False, "reason": "אותה ולידציה כמו save_and_send"},
       {"sent": bool(sent), "logs": [m for m, _ in logs]}, "fail" if sent else "pass", S_SC, "B11: submit_coordinates לא מאמת בכלל, ושני הנתיבים יכולים לרוץ על אותו קלט")  # רישום

S_CITY = src("def save_and_send_city(self)")  # מקור


def fake_self_city(text):  # self מזויף לשדה העיר
    logs, cbs, shown = [], [], []  # רישום
    s = types.SimpleNamespace(
        city_name_input=types.SimpleNamespace(currentText=lambda: text),  # שדה
        log_action=lambda m, is_success=None: logs.append((m, is_success)),  # לוג
        _save_city_to_history=lambda c: None,  # היסטוריה (QSettings) — לא נוגעים
        _fetch_weather_async=lambda on_s, on_e=None, **kw: cbs.append((on_s, on_e, kw)),  # שומר את הקולבקים
        display_weather_on_map=lambda lat, lon, d: shown.append((lat, lon)))  # תצוגה
    return s, logs, cbs, shown  # הכל


for id_, kind, text, exp in [("B4-PY-CT-01", "invalid", "", "לא נשלח + הודעת שגיאה"), ("B4-PY-CT-02", "invalid", "   ", "לא נשלח + הודעת שגיאה")]:  # שם ריק
    s, logs, cbs, shown = fake_self_city(text)  # self
    main.MapApp.save_and_send_city(s)  # ההרצה
    record(id_, "חיפוש מזג אוויר לפי עיר (save_and_send_city)", "שם עיר", kind, repr(text), exp, {"sent": bool(cbs), "logs": logs}, "pass" if (not cbs and any(ok is False for _, ok in logs)) else "fail", S_CITY)  # רישום
for id_, kind, resp, exp_shown, note in [  # תשובות שרת
    ("B4-PY-CT-03", "valid", {"latitude": 32.08, "longitude": 34.78, "temperature": 20, "weather": "x"}, True, ""),
    ("B4-PY-CT-04", "boundary", {"latitude": 0.0, "longitude": 34.78, "temperature": 20, "weather": "x"}, True, "B12: if lat and lon — 0 נחשב 'לא התקבל'"),
    ("B4-PY-CT-05", "invalid", {"temperature": 20, "weather": "x"}, False, ""),
]:
    s, logs, cbs, shown = fake_self_city("תל אביב")  # self
    main.MapApp.save_and_send_city(s)  # ההרצה עד השליחה
    cbs[0][0](resp)  # הקולבק של ההצלחה עם התשובה המדומה
    record(id_, "חיפוש מזג אוויר לפי עיר — תשובת השרת", "קואורדינטות בתשובה", kind, resp, {"shown": exp_shown}, {"shown": bool(shown), "logs": [m for m, _ in logs]}, "pass" if bool(shown) == exp_shown else "fail", S_CITY, note)  # רישום
s, logs, cbs, shown = fake_self_city("תל אביב")  # שגיאת שרת
main.MapApp.save_and_send_city(s)  # ההרצה
cbs[0][1]("HTTP 404")  # קולבק השגיאה
err_logs = [x for x in logs if "שגיאה בשליחת הבקשה" in x[0]]  # רשומת השגיאה
record("B4-PY-CT-06", "חיפוש מזג אוויר לפי עיר — שגיאת שרת", "צבע הודעה ביומן", "invalid", "HTTP 404", {"is_success": False}, {"log": err_logs}, "pass" if err_logs and err_logs[0][1] is False else "fail", S_CITY, "B13: השגיאה נרשמת בלי is_success=False ולכן לא באדום")  # רישום


# ===================== 4. דשבורד: שעונים וסיכומים =====================
class FakeGauge:  # שעון מזויף
    def __init__(self):  # בנאי
        self.v, self.t = "unset", None  # ערכים

    def setValue(self, v, display_text=None):  # כמו GaugeWidget.setValue
        self.v, self.t = v, display_text  # שמירה


PD = main.ProcessDashboard  # המחלקה (לא נוצרת)
S_CG = src("def _set_cost_gauge")  # מקור
for id_, kind, raw, ceil, unit, dec, exp, note in [  # (raw, ceiling) → score
    ("B4-PY-GG-01", "valid", 125.0, PD._RAM_GAUGE_CEILING, " MB", 0, (75.0, "125 MB"), "דוגמה מהניתוח 4.12"),
    ("B4-PY-GG-02", "boundary", 0.0, PD._RAM_GAUGE_CEILING, " MB", 0, (100.0, "0 MB"), ""),
    ("B4-PY-GG-03", "boundary", 500.0, PD._RAM_GAUGE_CEILING, " MB", 0, (0.0, "500 MB"), "בדיוק בתקרה"),
    ("B4-PY-GG-04", "boundary", 600.0, PD._RAM_GAUGE_CEILING, " MB", 0, (0.0, "600 MB"), "מעל התקרה — נצמד ל-0"),
    ("B4-PY-GG-05", "invalid", None, PD._LATENCY_GAUGE_CEILING, " ms", 0, (None, None), "אין נתונים"),
    ("B4-PY-GG-06", "ambiguous", 250.0, PD._CPU_GAUGE_CEILING, "%", 1, "ציון > 0: 250% על עץ תהליכים במחשב מרובה ליבות אינו 'עומס מלא'", "B33"),
]:
    self_ = types.SimpleNamespace(gauges={("WeatherServer", "x"): FakeGauge()})  # self עם שעון אחד
    PD._set_cost_gauge(self_, "WeatherServer", "x", raw, ceil, unit, decimals=dec)  # ההרצה
    g = self_.gauges[("WeatherServer", "x")]  # השעון
    act = (g.v, g.t)  # בפועל
    v = ("pass" if g.v and g.v > 0 else "fail") if isinstance(exp, str) else ("pass" if act == exp else "fail")  # פסיקה
    record(id_, "דשבורד — שעוני עלות (_set_cost_gauge)", "ערך גולמי → ציון 0–100", kind, {"raw": raw, "ceiling": ceil}, exp, act, v, S_CG, note)  # רישום
S_SG = src("def _set_gauge(self")  # מקור
for id_, kind, data, exp in [("B4-PY-SG-01", "valid", (89, 100), 89.0), ("B4-PY-SG-02", "boundary", (0, 0), None), ("B4-PY-SG-03", "invalid", None, None), ("B4-PY-SG-04", "valid", (1, 3), 33.3)]:  # מקרים
    self_ = types.SimpleNamespace(gauges={("A", "health"): FakeGauge()})  # self
    PD._set_gauge(self_, "A", "health", data)  # ההרצה
    record(id_, "דשבורד — שעוני תקינות (_set_gauge)", "ok/total → אחוז", kind, data, exp, self_.gauges[("A", "health")].v, "pass" if self_.gauges[("A", "health")].v == exp else "fail", S_SG)  # רישום

S_UG = src("def _update_gauges")  # מקור
servers = ["GeoServer", "WeatherServer", "FlightServer"]  # שמות השרתים (מוגדרים ב-__init__ של הדשבורד, main.py:390)
self_ = types.SimpleNamespace(gauges={(sv, c): FakeGauge() for sv in servers for c in ("health", "load", "security")}, _GAUGE_SERVERS=servers,  # self
                              _last_health_results=[types.SimpleNamespace(server=servers[0], ok=True, category="health"), types.SimpleNamespace(server=servers[0], ok=False, category="health")],  # 1/2 תקין
                              _last_security_findings=[types.SimpleNamespace(server=servers[0], ok=False, severity="high"), types.SimpleNamespace(server="Global", ok=True, severity="info")])  # ממצא שרת + Global
self_._set_gauge = lambda sv, c, d, display_text=None: PD._set_gauge(self_, sv, c, d, display_text)  # קשירה
PD._update_gauges(self_)  # ההרצה
act = {sv: {c: self_.gauges[(sv, c)].v for c in ("health", "load", "security")} for sv in servers}  # בפועל
exp = {servers[0]: {"health": 50.0, "load": None, "security": 50.0}}  # השרת הראשון
for sv in servers[1:]:  # שאר השרתים: רק ממצא Global תקין
    exp[sv] = {"health": None, "load": None, "security": 100.0}  # Global נספר בכל השרתים (לפי ניתוח 4.12)
record("B4-PY-UG-01", "דשבורד — צבירת שעונים (_update_gauges)", "ממצאי Global נספרים בכל שרת", "valid", "שרת 1: בריאות 1/2, ממצא high שנכשל; Global: ממצא תקין", exp, act, "pass" if act == exp else "fail", S_UG,
       "שרת שלא נסרק בכלל מקבל 100% אבטחה רק בזכות ממצא Global — נכון לפי התיעוד, אבל עלול להטעות")  # רישום

S_HC = src("def _finish_health_check")  # מקור


def health_color(ok, total):  # מריץ את _finish_health_check ומחזיר את הצבע והטקסט
    lbl = {}  # תווית
    s = types.SimpleNamespace(health_run_button=types.SimpleNamespace(setEnabled=lambda b: None), _update_gauges=lambda: None,  # self
                              health_summary_label=types.SimpleNamespace(setText=lambda t: lbl.__setitem__("text", t), setStyleSheet=lambda c: lbl.__setitem__("style", c)))  # תווית
    res = [types.SimpleNamespace(server="A", ok=(i < ok)) for i in range(total)]  # תוצאות
    PD._finish_health_check(s, res)  # ההרצה
    return lbl  # התוצאה


GREEN, YELLOW, RED = "#a6e3a1", "#f9e2af", "#f38ba8"  # צבעי הדשבורד
for id_, kind, ok, tot, exp in [("B4-PY-HC-01", "boundary", 9, 10, GREEN), ("B4-PY-HC-02", "boundary", 899, 1000, YELLOW), ("B4-PY-HC-03", "boundary", 6, 10, YELLOW), ("B4-PY-HC-04", "boundary", 599, 1000, RED), ("B4-PY-HC-05", "valid", 10, 10, GREEN)]:  # ספים
    lbl = health_color(ok, tot)  # ההרצה
    record(id_, "דשבורד — סיכום תקינות (_finish_health_check)", "אחוז → צבע (≥90 ירוק, ≥60 צהוב)", kind, f"{ok}/{tot}", exp, lbl, "pass" if exp in lbl.get("style", "") else "fail", S_HC)  # רישום
lbl = health_color(0, 0)  # אין תוצאות
record("B4-PY-HC-06", "דשבורד — סיכום תקינות (_finish_health_check)", "אחוז → צבע", "ambiguous", "0 תוצאות", "UNCLEAR: כשאין אף תוצאה — להציג 'אין נתונים' או '0%' באדום?", lbl, "unclear", S_HC, "בפועל: 0.0% באדום")  # רישום

S_SC2 = src("def _finish_security_check")  # מקור


def sec_summary(findings):  # מריץ את _finish_security_check
    lbl = {}  # תווית
    s = types.SimpleNamespace(security_run_button=types.SimpleNamespace(setEnabled=lambda b: None), _update_gauges=lambda: None,  # self
                              security_summary_label=types.SimpleNamespace(setText=lambda t: lbl.__setitem__("text", t), setStyleSheet=lambda c: lbl.__setitem__("style", c)))  # תווית
    PD._finish_security_check(s, [types.SimpleNamespace(ok=o, severity=sev, server="A") for o, sev in findings])  # ההרצה
    return lbl  # התוצאה


for id_, kind, fnd, exp in [("B4-PY-SC-01", "valid", [(True, "info"), (True, "high")], GREEN), ("B4-PY-SC-02", "valid", [(False, "medium")], YELLOW), ("B4-PY-SC-03", "valid", [(False, "medium"), (False, "high")], RED), ("B4-PY-SC-04", "boundary", [(False, "low")], YELLOW)]:  # מקרים
    lbl = sec_summary(fnd)  # ההרצה
    record(id_, "דשבורד — סיכום אבטחה (_finish_security_check)", "חומרה → צבע (high אדום)", kind, fnd, exp, lbl, "pass" if exp in lbl.get("style", "") else "fail", S_SC2)  # רישום

S_UP = src("def _fmt_uptime")  # מקור
for id_, kind, sec, exp in [("B4-PY-UP-01", "boundary", 0, "0:00"), ("B4-PY-UP-02", "boundary", 59, "0:59"), ("B4-PY-UP-03", "boundary", 60, "1:00"), ("B4-PY-UP-04", "boundary", 3599, "59:59"), ("B4-PY-UP-05", "boundary", 3600, "1:00:00"), ("B4-PY-UP-06", "valid", 90061, "25:01:01"), ("B4-PY-UP-07", "boundary", 59.99, "0:59")]:  # מקרים
    act = PD._fmt_uptime(sec)  # ההרצה
    record(id_, "דשבורד — זמן פעילות (_fmt_uptime)", "שניות → H:MM:SS", kind, sec, exp, act, "pass" if act == exp else "fail", S_UP)  # רישום

S_B = src("_BANDS = ")  # מקור
act = [list(b) for b in main.GaugeWidget._BANDS]  # אזורי הצבע
exp = [[0, 60, RED], [60, 90, YELLOW], [90, 100, GREEN]]  # לפי ניתוח סעיף 6
record("B4-PY-GB-01", "דשבורד — אזורי צבע בשעון (GaugeWidget._BANDS)", "ספי צבע", "valid", "קבועי המחלקה", exp, act, "pass" if act == exp else "fail", S_B, "הצבע עצמו מצויר כקשת קבועה; המחוג מצביע על הערך — לא נבדק ציור בפועל (אין QApplication)")  # רישום

del main.open  # מחזירים את open האמיתי (קריאה בלבד של VERSION)
ver = open(os.path.join(ISO, "VERSION"), encoding="utf-8").read().strip()  # קובץ הגרסה
record("B4-PY-VER-01", "גרסת האפליקציה (_load_app_version)", "קריאת VERSION", "valid", "VERSION בעותק המבודד", ver, main._load_app_version(), "pass" if main._load_app_version() == ver else "fail", src("def _load_app_version"))  # רישום
record("B4-PY-SAFE-01", "בטיחות ההרצה", "_kill_zombie_servers לא הורץ", "valid", "MapApp לא נוצר; subprocess של main מוחלף בשומר", {"guard_calls": 0}, {"guard_calls": len(_guard_calls)}, "pass" if not _guard_calls else "fail", src("def _kill_zombie_servers"))  # רישום

counts = {}  # ספירה
for r in results:  # כל תוצאה
    counts[r["verdict"]] = counts.get(r["verdict"], 0) + 1  # לפי פסיקה
print("PY tests:", len(results), counts)  # סיכום
