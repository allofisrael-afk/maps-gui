# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""B2 / קובץ 1: טוקן ההפעלה (14.1), CORS (14.2) ותקרת גוף הבקשה. Flask test client בלבד, בלי רשת."""
import os  # משתני סביבה
import shutil  # העתקת קובץ העמדות
import subprocess  # תהליך חדש לבדיקת ensure_token
import sys  # נתיב המפרש
import tempfile  # תיקייה זמנית

import _b2_common as C  # התשתית המשותפת (חוסמת רשת ומכינה את sys.path)

TMP = tempfile.mkdtemp(prefix="b2_t1_", dir=os.path.join(C.ISO, "_isolated"))  # תיקייה זמנית בתוך העותק המבודד
os.environ["MAPS_GUI_STATIONS_FILE"] = os.path.join(TMP, "saved_stations.json")  # קובץ עמדות זמני
shutil.copyfile(os.path.join(C.ISO, "saved_stations.json"), os.environ["MAPS_GUI_STATIONS_FILE"])  # עותק של קובץ העמדות של העותק המבודד

import app_token  # noqa: E402  # המודול הנבדק
import server_common  # noqa: E402  # CORS
import geo_server  # noqa: E402  # שרת הגיאו (נקודות קצה ו-/metrics)
import weather_server as ws  # noqa: E402  # שרת מזג האוויר (עמדות)

geo = geo_server.app.test_client()  # לקוח בדיקה לשרת הגיאו
wc = ws.app.test_client()  # לקוח בדיקה לשרת מזג האוויר
TOK = "t" * 43  # טוקן בדיקה באורך של טוקן אמיתי
ERR = "בקשה בלי טוקן הפעלה תקין"  # הודעת הדחייה הצפויה
SRC_CHK = C.src("app_token.py", "def check_request")  # מיקום בדיקת הטוקן
SRC_CORS = C.src("server_common.py", "def _cors_origins")  # מיקום רשימת המקורות
P_TOK, P_CORS = "טוקן הפעלה (T5)", "CORS (T4)"  # שמות התהליכים


def with_token(fn):  # מריץ פונקציה כשהטוקן מוגדר, ומחזיר את הסביבה למצבה
    def run():  # העטיפה
        os.environ[app_token.TOKEN_ENV] = TOK  # הטוקן מוגדר
        try:
            return fn()  # הבדיקה
        finally:
            os.environ.pop(app_token.TOKEN_ENV, None)  # ניקוי
    return run  # לשימוש ב-T


def resp(r):  # תיאור קצר של תשובה
    return {"status": r.status_code, "body": r.get_json(silent=True), "ACAO": r.headers.get("Access-Control-Allow-Origin")}  # קוד, גוף, כותרת CORS


# ── 14.1 טוקן ──
def t(r_fn, want_status, want_body=None):  # בדיקה גנרית: קוד ואופציונלית גוף
    r = r_fn()  # הבקשה
    ok = r.status_code == want_status and (want_body is None or r.get_json(silent=True) == want_body)  # השוואה
    return resp(r), ok  # תוצאה


C.T("B2-TOK-01", P_TOK, "טוקן נכון", "valid", "GET /metrics, X-App-Token=<נכון>", "200",
    with_token(lambda: t(lambda: geo.get("/metrics", headers={"X-App-Token": TOK}), 200)), SRC_CHK)
C.T("B2-TOK-02", P_TOK, "טוקן חסר", "invalid", "GET /metrics בלי כותרת", f'403 {{"error":"{ERR}"}}',
    with_token(lambda: t(lambda: geo.get("/metrics"), 403, {"error": ERR})), SRC_CHK)
C.T("B2-TOK-03", P_TOK, "טוקן ריק", "invalid", 'X-App-Token: ""', "403",
    with_token(lambda: t(lambda: geo.get("/metrics", headers={"X-App-Token": ""}), 403)), SRC_CHK)
C.T("B2-TOK-04", P_TOK, "טוקן שגוי באותו אורך", "boundary", "התו האחרון שונה", "403",
    with_token(lambda: t(lambda: geo.get("/metrics", headers={"X-App-Token": TOK[:-1] + "u"}), 403)), SRC_CHK)
C.T("B2-TOK-05", P_TOK, "טוקן ארוך בתו אחד", "boundary", "טוקן + 't'", "403",
    with_token(lambda: t(lambda: geo.get("/metrics", headers={"X-App-Token": TOK + "t"}), 403)), SRC_CHK)
C.T("B2-TOK-06", P_TOK, "טוקן עם רווח בסוף", "ambiguous", "טוקן + ' '",
    "200 או 403: לפי RFC 7230 רווח בסוף ערך כותרת אינו חלק מהערך, ולכן בשרת אמיתי הוא נחתך. בבדיקה הזו מתקבל כל אחד מהשניים, ובלבד שאין 500",
    with_token(lambda: (lambda r: (resp(r), r.status_code in (200, 403)))(geo.get("/metrics", headers={"X-App-Token": TOK + " "}))),
    SRC_CHK, "werkzeug test client; ב-HTTP אמיתי הפרסר חותך רווחים")
C.T("B2-TOK-07", P_TOK, "שם כותרת באותיות קטנות", "valid", "x-app-token: <נכון>", "200 (שמות כותרות HTTP לא תלויי רישיות)",
    with_token(lambda: t(lambda: geo.get("/metrics", headers={"x-app-token": TOK}), 200)), SRC_CHK)
C.T("B2-TOK-08", P_TOK, "preflight בלי טוקן", "valid",
    "OPTIONS /stations/save, Origin: file://, ACRM: POST, ACRH: X-App-Token, Content-Type",
    "200, ACAO=file://, X-App-Token ב-Allow-Headers",
    with_token(lambda: (lambda r: ({"status": r.status_code, "ACAO": r.headers.get("Access-Control-Allow-Origin"),
                                    "ACAH": r.headers.get("Access-Control-Allow-Headers")},
                                   r.status_code == 200 and r.headers.get("Access-Control-Allow-Origin") == "file://"
                                   and "x-app-token" in (r.headers.get("Access-Control-Allow-Headers") or "").lower()))(
        wc.open("/stations/save", method="OPTIONS", headers={"Origin": "file://", "Access-Control-Request-Method": "POST",
                                                              "Access-Control-Request-Headers": "X-App-Token, Content-Type"}))),
    SRC_CHK)
C.T("B2-TOK-09", P_TOK, "OPTIONS לא עוקף טוקן בבקשה אמיתית", "invalid", "POST /stations/save בלי טוקן (אחרי preflight)",
    "403, ולא נשמרה עמדה",
    with_token(lambda: (lambda r: (resp(r), r.status_code == 403))(
        wc.post("/stations/save", json={"tool": "los", "name": "b2-no-token", "params": {}}))), SRC_CHK)
C.T("B2-TOK-10", P_TOK, "שרת בלי טוקן (מצב ללא אכיפה)", "valid", "בלי MAPS_GUI_APP_TOKEN, GET /metrics בלי כותרת",
    "200 (התנהגות מכוונת: שרת שהורץ ידנית או לבדיקות)",
    lambda: t(lambda: geo.get("/metrics"), 200), SRC_CHK, "מתועד בקוד app_token.py:9 כמכוון")
C.T("B2-TOK-11", P_TOK, "טוקן מוגדר ריק", "boundary", 'MAPS_GUI_APP_TOKEN="" ובקשה בלי כותרת',
    "200: ערך ריק = אין טוקן (אין אכיפה), כמו בלי המשתנה",
    lambda: (lambda: (os.environ.__setitem__(app_token.TOKEN_ENV, ""), t(lambda: geo.get("/metrics"), 200),
                      os.environ.pop(app_token.TOKEN_ENV, None))[1])(), SRC_CHK)


def ensure_twice():  # ensure_token פעמיים באותו תהליך, ופעם בתהליך חדש
    os.environ.pop(app_token.TOKEN_ENV, None)  # מתחילים בלי טוקן
    a = app_token.ensure_token()  # ראשון
    b = app_token.ensure_token()  # שני
    os.environ.pop(app_token.TOKEN_ENV, None)  # ניקוי
    env = {k: v for k, v in os.environ.items() if k != app_token.TOKEN_ENV}  # סביבה בלי טוקן
    other = subprocess.run([sys.executable, "-c", "import app_token;print(app_token.ensure_token())"], cwd=C.ISO,
                           env=env, capture_output=True, text=True, timeout=60).stdout.strip()  # תהליך חדש
    ok = a == b and len(a) == 43 and other and other != a and len(other) == 43  # אותו ערך, אורך 43, שונה בתהליך חדש
    return {"same_in_process": a == b, "len": len(a), "new_process_differs": bool(other) and other != a}, ok  # בלי להדפיס את הטוקן


C.T("B2-TOK-12", P_TOK, "יצירת טוקן", "valid", "ensure_token() פעמיים + תהליך חדש", "אותו ערך בתהליך; אורך 43; ערך שונה בתהליך חדש",
    ensure_twice, C.src("app_token.py", "def ensure_token"))

LOCAL_CASES = [("http://127.0.0.1:5002/x", True), ("http://localhost:5004", True), ("http://127.0.0.1:5005/", False),
               ("http://127.0.0.1:5001/", False), ("https://evil.example:5002/", False),
               ("http://127.0.0.1.evil.example:5002/", False), ("::bad", False), ("http://[::1]:5002/", False),
               ("http://LOCALHOST:5003/", True), ("http://127.0.0.1:99999/", False)]  # (כתובת, צפוי)
for i, (url, want) in enumerate(LOCAL_CASES, 1):  # בדיקה לכל כתובת
    kind = "valid" if want else ("boundary" if "500" in url else "invalid")  # סוג הדוגמה
    note = ""  # הערה
    if url == "http://[::1]:5002/":  # IPv6 loopback
        note = "‏::1 הוא localhost אבל השרתים מאזינים על 127.0.0.1 בלבד; False כאן לא מזיק (לא נשלח טוקן)"  # הסבר
    if url == "http://LOCALHOST:5003/":  # רישיות
        note = "urlsplit מחזיר hostname באותיות קטנות"  # הסבר
    C.T(f"B2-TOK-13.{i:02d}", P_TOK, "is_local_server_url", kind, url, str(want),
        lambda url=url, want=want: (lambda v: (v, v is want))(app_token.is_local_server_url(url)),
        C.src("app_token.py", "def is_local_server_url"), note)


def wrap_test():  # install_requests_header: עטיפה אחת, כותרת רק לשרת מקומי
    import requests  # המודול
    seen = []  # הבקשות שהגיעו לפונקציה ה"מקורית"
    saved = requests.Session.request  # החוסם של התשתית
    def rec(self, method, url, *a, **k):  # מקליט במקום רשת
        seen.append((url, dict(k.get("headers") or {})))  # הכתובת והכותרות
        return C.FakeResponse(200, {})  # תשובה מזויפת
    requests.Session.request = rec  # "המקורי" לצורך הבדיקה
    os.environ[app_token.TOKEN_ENV] = TOK  # טוקן מוגדר
    try:
        app_token.install_requests_header()  # התקנה ראשונה
        first = requests.Session.request  # העטיפה
        app_token.install_requests_header()  # התקנה שנייה
        once = requests.Session.request is first  # לא נעטף פעמיים
        requests.get("https://api.example/x", headers={"A": "1"})  # שירות חיצוני
        requests.get("http://127.0.0.1:5002/metrics")  # שרת מקומי
        ext_has = "X-App-Token" in seen[0][1]  # האם דלף לחיצוני
        loc_has = seen[1][1].get("X-App-Token") == TOK  # האם נשלח למקומי
    finally:
        requests.Session.request = saved  # שחזור החוסם
        os.environ.pop(app_token.TOKEN_ENV, None)  # ניקוי
    return {"wrapped_once": once, "external_has_token": ext_has, "local_has_token": loc_has}, once and not ext_has and loc_has  # תוצאה


C.T("B2-TOK-14", P_TOK, "install_requests_header", "valid", "פעמיים; בקשה ל-https://api.example ול-127.0.0.1:5002",
    "עטיפה אחת; לחיצוני אין X-App-Token; למקומי יש", wrap_test, C.src("app_token.py", "def install_requests_header"))

# ── 14.2 CORS ──
def cors(origin, want_acao):  # GET /metrics עם Origin נתון
    r = geo.get("/metrics", headers={"Origin": origin})  # בלי טוקן (אין אכיפה כאן)
    return resp(r), r.headers.get("Access-Control-Allow-Origin") == want_acao  # השוואה


C.T("B2-CORS-01", P_CORS, "מקור הממשק", "valid", "Origin: file://", "ACAO=file://", lambda: cors("file://", "file://"), SRC_CORS)
C.T("B2-CORS-02", P_CORS, "מקור null", "ambiguous", "Origin: null",
    "אין ACAO: לפי המשמעות 'רק הממשק' — null נשלח גם מ-iframe עם sandbox ומ-data: של כל אתר (S-7)",
    lambda: cors("null", None), SRC_CORS, "הקוד מתיר null במכוון (server_common.py:46) לדפדפנים שטוענים file:// — זה גם פתח לכל אתר זר דרך iframe sandbox")
C.T("B2-CORS-03", P_CORS, "אתר זר", "invalid", "Origin: https://evil.example", "אין ACAO", lambda: cors("https://evil.example", None), SRC_CORS)
C.T("B2-CORS-04", P_CORS, "התאמה לא מדויקת", "boundary", "Origin: file://evil", "אין ACAO", lambda: cors("file://evil", None), SRC_CORS)
C.T("B2-CORS-05", P_CORS, "רישיות שונה", "boundary", "Origin: FILE://", "אין ACAO (מקור הוא התאמה מדויקת)", lambda: cors("FILE://", None), SRC_CORS)
C.T("B2-CORS-06", P_CORS, "localhost לא מורשה כברירת מחדל", "invalid", "Origin: http://localhost:8000", "אין ACAO",
    lambda: cors("http://localhost:8000", None), SRC_CORS)


def cors_env():  # פענוח MAPS_GUI_CORS_ORIGINS
    os.environ["MAPS_GUI_CORS_ORIGINS"] = " http://localhost:8000 , ,"  # רווחים ופריטים ריקים
    try:
        v = server_common._cors_origins()  # הרשימה
    finally:
        os.environ.pop("MAPS_GUI_CORS_ORIGINS", None)  # ניקוי
    return v, v == ["file://", "null", "http://localhost:8000"]  # השוואה


C.T("B2-CORS-07", P_CORS, "הרחבה ממשתנה סביבה", "boundary", 'MAPS_GUI_CORS_ORIGINS=" http://localhost:8000 , ,"',
    '["file://","null","http://localhost:8000"]', cors_env, SRC_CORS)


def foreign_read():  # בלי טוקן: בקשה מאתר זר מבוצעת, אבל בלי ACAO
    r = wc.get("/stations/list?tool=radar_doppler", headers={"Origin": "https://evil.example"})  # בקשה פשוטה מאתר זר
    return resp(r) | {"body": "(הושמט)"}, r.status_code == 200 and r.headers.get("Access-Control-Allow-Origin") is None  # הדפדפן יחסום את הקריאה


C.T("B2-CORS-08", P_CORS, "אתר זר, שרת בלי טוקן", "invalid", "GET /stations/list?tool=radar_doppler, Origin: evil",
    "200 בלי ACAO (הבקשה מבוצעת, הדפדפן חוסם את קריאת התשובה)", foreign_read, SRC_CORS,
    "בקשות GET פשוטות מאתר זר עדיין מגיעות לשרת; כשהטוקן מוגדר הן נחסמות ב-403")


def foreign_write_with_token():  # עם טוקן: POST מאתר זר (בלי טוקן) נחסם
    os.environ[app_token.TOKEN_ENV] = TOK  # טוקן מוגדר
    try:
        r = wc.post("/stations/delete", data='{"tool":"los","name":"x"}', content_type="text/plain",
                    headers={"Origin": "https://evil.example"})  # "simple request" שלא דורש preflight
    finally:
        os.environ.pop(app_token.TOKEN_ENV, None)  # ניקוי
    return resp(r), r.status_code == 403  # נחסם לפני הנתיב


C.T("B2-CORS-09", P_CORS, "CSRF בבקשה פשוטה", "invalid", "POST /stations/delete text/plain מאתר זר, עם טוקן מוגדר",
    "403", foreign_write_with_token, SRC_CHK)

# ── תקרת גוף הבקשה (MAX_CONTENT_LENGTH = 8MB) ──
LIMIT = 8 * 1024 * 1024  # 8MB


def body_of(size):  # גוף JSON בגודל מדויק בבתים
    head = '{"tool":"evil","name":"a","params":{},"pad":"'  # תחילת הגוף (כלי לא מוכר, כדי שלא יישמר דבר)
    tail = '"}'  # סוף הגוף
    return head + "x" * (size - len(head) - len(tail)) + tail  # ריפוד לגודל


def post_size(size, want):  # שליחה ובדיקת קוד
    b = body_of(size)  # הגוף
    r = wc.post("/stations/save", data=b, content_type="application/json")  # הבקשה
    return {"bytes": len(b.encode()), "status": r.status_code, "body": r.get_json(silent=True)}, r.status_code == want  # תוצאה


SRC_MCL = C.src("server_common.py", "MAX_CONTENT_LENGTH")  # מיקום התקרה
C.T("B2-BODY-01", "תקרת גוף בקשה (T8)", "בדיוק 8MB", "boundary", "POST /stations/save בגוף של 8,388,608 בתים (כלי לא מוכר)",
    "400 'כלי לא מוכר' (הגוף התקבל ונבדק)", lambda: post_size(LIMIT, 400), SRC_MCL)
C.T("B2-BODY-02", "תקרת גוף בקשה (T8)", "8MB + בית", "boundary", "גוף של 8,388,609 בתים", "413",
    lambda: post_size(LIMIT + 1, 413), SRC_MCL)

shutil.rmtree(TMP, ignore_errors=True)  # ניקוי התיקייה הזמנית
C.done("t1_token_cors")  # סיכום
