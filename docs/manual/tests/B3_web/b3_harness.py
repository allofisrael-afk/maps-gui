# -*- coding: utf-8 -*-
# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
b3_harness.py - תשתית משותפת לבדיקות B3 (גרסת ה-Web) של מדריך ההפעלה, שלב 3.

מה הקובץ עושה (לפי _TEST_BRIEF.md):
1. מוודא שמריצים מול העותק המבודד ($ISO) ומכניס אותו ראשון ל-sys.path.
2. חוסם רשת בכל התהליך: socket.connect / create_connection / getaddrinfo זורקים OSError
   (כמו כשל רשת אמיתי, כדי שהקוד ירוץ באותו מסלול שהיה רץ בניתוק אמיתי).
3. מחליף את שכבת ה-HTTP של requests (HTTPAdapter.send) במתג שמחזיר תשובות דמה לפי host.
   כך ה-URL נבנה ע"י requests האמיתי (כולל מפתח ה-SENTINEL ב-query), וההודעות של
   raise_for_status/ConnectionError זהות לאמיתיות.
4. מזריק מודול upstash_redis מזויף (FakeRedis בזיכרון: get / set(ex) / delete בלבד),
   כי fakeredis אסור להתקנה ו-upstash_redis לא מותקן ב-venv.
5. מבטל את load_dotenv, כדי ש-.env אמיתי לעולם לא ייטען.
6. רושם תוצאות ל-JSON באופן מצטבר (אחרי כל בדיקה).
"""
import json  # כתיבת קובץ התוצאות
import os  # משתני סביבה ונתיבים
import socket  # חסימת רשת
import sys  # sys.path ו-sys.modules
import threading  # מנעול למונים (evaluate_route רץ ב-thread)
import types  # בניית מודול upstash_redis מזויף
from urllib.parse import urlparse, parse_qs  # פירוק ה-URL שבנה requests

ISO = os.environ.get("ISO")  # נתיב העותק המבודד, מוגדר ע"י iso_env.sh
if not ISO or not os.path.isdir(ISO):  # בלי העותק המבודד אסור לרוץ בכלל
    raise SystemExit("ISO env var missing - run: source docs/manual/tests/iso_env.sh")
ISO = os.path.normpath(ISO)  # נרמול לצורך השוואת נתיבים
REPO = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", ".."))  # שורש הריפו האמיתי (רק לנתיב התוצאות)
RESULTS_PATH = os.path.join(REPO, "docs", "manual", "tests", "results", "B3_web.json")  # קובץ התוצאות המצטבר
SENTINEL = "SENTINEL_B3_KEY_0xDEADBEEF"  # מפתח דמה; אם הוא מופיע בתשובה - יש דליפה

sys.path.insert(0, ISO)  # העותק המבודד ראשון ב-sys.path


# ---------- 1. חסימת רשת ----------
class NetworkBlocked(OSError):
    """OSError ייעודי, כדי שהקוד יתנהג כמו בכשל רשת אמיתי."""


_net_attempts = []  # רישום כל ניסיון חיבור שנחסם (לאימות שאין רשת)


def _block(*args, **kwargs):
    _net_attempts.append(repr(args[:2]))  # רישום הניסיון
    raise NetworkBlocked("network blocked by B3 test harness")  # כשל רשת מדומה


socket.socket.connect = _block  # חסימת connect
socket.socket.connect_ex = _block  # חסימת connect_ex
socket.create_connection = _block  # חסימת create_connection
socket.getaddrinfo = _block  # חסימת DNS (גם זה תעבורה החוצה)

# ---------- 2. ביטול load_dotenv ----------
import dotenv  # noqa: E402 - אחרי חסימת הרשת

dotenv.load_dotenv = lambda *a, **k: False  # .env לעולם לא נטען (גם לא בחיפוש כלפי מעלה)

# ---------- 3. Redis מזויף ----------
class FakeRedis:
    """תחליף מינימלי ל-upstash_redis.Redis: רק get / set(ex=) / delete, כמו שהקוד קורא.
    כל המופעים חולקים מאגר אחד (STORE), כמו Redis משותף אחד בין invocations."""
    STORE = {}  # key -> value (str)
    TTL = {}  # key -> ex שנמסר ב-set (לאימות TTL)
    CALLS = []  # (method, key) לכל קריאה
    LOCK = threading.Lock()

    def __init__(self, url=None, token=None):
        self.url, self.token = url, token  # נשמרים רק לתיעוד

    def get(self, key):
        with self.LOCK:
            self.CALLS.append(("get", key))
            return self.STORE.get(key)

    def set(self, key, value, ex=None):
        with self.LOCK:
            self.CALLS.append(("set", key))
            self.STORE[key] = value
            self.TTL[key] = ex
            return True

    def delete(self, key):
        with self.LOCK:
            self.CALLS.append(("delete", key))
            return 1 if self.STORE.pop(key, None) is not None else 0

    @classmethod
    def reset(cls):
        cls.STORE.clear(); cls.TTL.clear(); cls.CALLS.clear()


_fake_mod = types.ModuleType("upstash_redis")  # מודול מזויף במקום החבילה שלא מותקנת
_fake_mod.Redis = FakeRedis
sys.modules["upstash_redis"] = _fake_mod  # הקוד עושה "from upstash_redis import Redis" בתוך פונקציה


def redis_on():
    """מגדיר משתני סביבה מזויפים כדי שה-Store יחשוב ש-Redis מוגדר."""
    os.environ["UPSTASH_REDIS_REST_URL"] = "https://fake-redis.invalid"
    os.environ["UPSTASH_REDIS_REST_TOKEN"] = "FAKE_TOKEN_B3"


def redis_off():
    """מסיר את משתני Redis ומאפס את ה-client העצל בשני ה-stores."""
    for k in ("UPSTASH_REDIS_REST_URL", "UPSTASH_REDIS_REST_TOKEN", "KV_REST_API_URL", "KV_REST_API_TOKEN"):
        os.environ.pop(k, None)
    for mod in ("job_store", "stations_store"):
        if mod in sys.modules:
            sys.modules[mod]._client = None


# ---------- 4. HTTP מזויף ברמת ה-Adapter ----------
import requests  # noqa: E402
from requests.adapters import HTTPAdapter  # noqa: E402
from requests.models import Response  # noqa: E402

HTTP_LOG = []  # (host, path, query) לכל בקשה שעברה במתג
HANDLERS = {}  # host -> callable(prepared_request, parsed_url, query_dict) -> Response או None (None = תן לרשת החסומה)
_real_send = HTTPAdapter.send


def make_response(req, status=200, body=None, reason=None):
    """בונה requests.Response אמיתי עם ה-URL המקורי (כולל query), כמו שהשרת היה מחזיר."""
    r = Response()
    r.status_code = status
    r.reason = reason or {200: "OK", 403: "Forbidden", 429: "Too Many Requests", 500: "Internal Server Error"}.get(status, "")
    r._content = (json.dumps(body) if not isinstance(body, (bytes, str)) else body)
    if isinstance(r._content, str):
        r._content = r._content.encode("utf-8")
    r.encoding = "utf-8"
    r.url = req.url
    r.request = req
    r.headers["Content-Type"] = "application/json"
    return r


def _fake_send(self, request, **kwargs):
    u = urlparse(request.url)
    q = parse_qs(u.query)
    HTTP_LOG.append((u.hostname, u.path, u.query))
    h = HANDLERS.get(u.hostname)
    if h is not None:
        resp = h(request, u, q)
        if resp is not None:
            return resp
    return _real_send(self, request, **kwargs)  # נופל לרשת החסומה -> ConnectionError אמיתי


HTTPAdapter.send = _fake_send


# Open-Meteo elevation: מחזיר גובה קבוע/פונקציה לכל נקודה; אפשר להזריק 429 בקריאה ה-N
ELEV = {"calls": 0, "fn": lambda lat, lon: 100.0, "fail_on_call": None, "fail_status": 429}


def _elev_handler(req, u, q):
    if u.path != "/v1/elevation":
        return None
    ELEV["calls"] += 1
    if ELEV["fail_on_call"] is not None and ELEV["calls"] == ELEV["fail_on_call"]:
        return make_response(req, ELEV["fail_status"], {"error": True, "reason": "B3 mock: Daily API request limit exceeded"})
    lats = [float(x) for x in q.get("latitude", [""])[0].split(",") if x]
    lons = [float(x) for x in q.get("longitude", [""])[0].split(",") if x]
    return make_response(req, 200, {"elevation": [ELEV["fn"](a, b) for a, b in zip(lats, lons)]})


FORECAST = {"calls": 0, "body": None}  # תשובת forecast מוכנה מראש (בדיקה 32)


def _openmeteo_handler(req, u, q):
    r = _elev_handler(req, u, q)
    if r is not None:
        return r
    if u.path == "/v1/forecast" and FORECAST["body"] is not None:
        FORECAST["calls"] += 1
        return make_response(req, 200, FORECAST["body"])
    return None


HANDLERS["api.open-meteo.com"] = _openmeteo_handler


def reset_http():
    HTTP_LOG.clear()
    ELEV.update(calls=0, fn=lambda lat, lon: 100.0, fail_on_call=None, fail_status=429)
    FORECAST.update(calls=0, body=None)
    for k in list(HANDLERS):
        if k != "api.open-meteo.com":
            HANDLERS.pop(k)


# ---------- 5. ייבוא האפליקציה מהעותק המבודד ----------
def load_app():
    """מייבא את web/app.py מהעותק המבודד, עם מפתחות SENTINEL. מחזיר (app, modules)."""
    os.environ["GOOGLE_API_KEY"] = SENTINEL  # מפתח דמה ל-Google
    os.environ["OPENWEATHER_API_KEY"] = SENTINEL  # מפתח דמה ל-OpenWeather
    for k in ("FR24_TOKEN", "FR24_USER", "FR24_PASS", "ALLOWED_ORIGIN"):
        os.environ.pop(k, None)  # בלי טוקן FR24 בכלל
    redis_on()
    web_dir = os.path.join(ISO, "web")
    sys.path.insert(0, web_dir)
    import app as web_app  # noqa: E402 - web/app.py של העותק
    mods = {}
    for name in ("app", "weather", "geo", "flight", "ballistics", "job_store", "stations_store", "notam_drones", "mpm_api", "server_common"):
        m = sys.modules[name]
        f = os.path.normpath(m.__file__)
        if not f.startswith(ISO):  # הגנה: אסור לייבא מהריפו האמיתי
            raise SystemExit(f"module {name} imported from outside ISO: {f}")
        mods[name] = m
    # השהיות בין batches מבוטלות (רק לחיסכון בזמן ריצה; לא משנה לוגיקה)
    class _NoSleepTime:
        def __getattr__(self, a):
            import time as _t
            return getattr(_t, a)

        @staticmethod
        def sleep(_s):
            return None
    for name in ("weather", "ballistics", "notam_drones"):
        mods[name].time = _NoSleepTime()
    return web_app.app, mods


# ---------- 6. רישום תוצאות מצטבר ----------
RESULTS = []


def record(id, process, category, kind, input, expected, actual, ok, source, note=""):
    """רושם תוצאת בדיקה. ok: True/False/None(=unclear)/'not_run'. expected נכתב מראש בקובץ הבדיקה."""
    if ok == "not_run":
        verdict = "not_run"
    elif isinstance(expected, str) and expected.startswith("UNCLEAR"):
        verdict = "unclear"
    elif ok is None:
        verdict = "unclear"
    else:
        verdict = "pass" if ok else "fail"
    row = {"id": id, "process": process, "category": category, "kind": kind, "input": input,
           "expected": expected, "actual": actual, "verdict": verdict, "source": source, "note": note}
    RESULTS.append(row)
    os.makedirs(os.path.dirname(RESULTS_PATH), exist_ok=True)
    import time as _t  # ניסיונות חוזרים: ב-Windows הקובץ ננעל לפעמים לרגע (סורק/עורך) -> Errno 22
    for attempt in range(10):
        try:
            with open(RESULTS_PATH, "w", encoding="utf-8") as fh:
                json.dump(RESULTS, fh, ensure_ascii=False, indent=1, default=str)
            break
        except OSError:
            if attempt == 9:
                raise
            _t.sleep(0.3)
    print(f"[{verdict:7}] {id} {category}: {str(actual)[:160]}")
    return row
