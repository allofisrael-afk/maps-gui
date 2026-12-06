# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""B2 / קובץ 3: דליפת מפתח API בהודעות שגיאה (S-4, סעיף 14.4 ב-06). מפתח SENTINEL מזויף בלבד, כל קריאת HTTP מזויפת.
בודק גם את גוף התשובה וגם את app_combined.log של העותק המבודד."""
import os  # משתני סביבה ונתיבים

import _b2_common as C  # התשתית המשותפת

SENT_G = "SENTINELGOOGLE0123456789"  # מפתח Google מזויף
SENT_W = "SENTINELOWM0123456789abcd"  # מפתח OpenWeather מזויף
os.environ["GOOGLE_API_KEY"] = SENT_G  # השרת קורא אותו בזמן הייבוא
os.environ["OPENWEATHER_API_KEY"] = SENT_W  # כנ"ל

import requests  # noqa: E402  # מוקים
import geo_server  # noqa: E402  # /geo_data
import weather_server as ws  # noqa: E402  # /weather

LOG = os.path.join(C.ISO, "app_combined.log")  # הלוג המשותף (בעותק המבודד)
gc = geo_server.app.test_client()  # לקוח גיאו
wc = ws.app.test_client()  # לקוח מזג אוויר


def log_tail_from(pos):  # מה נכתב ללוג מאז pos
    try:
        with open(LOG, encoding="utf-8", errors="replace") as f:  # הלוג
            f.seek(pos)  # מהמיקום הקודם
            return f.read()  # התוספת
    except OSError:
        return ""  # אין לוג


def log_size():  # גודל הלוג הנוכחי
    return os.path.getsize(LOG) if os.path.exists(LOG) else 0  # בבתים


def run_leak(client, path, sentinel, exc_factory):  # בקשה שהשירות החיצוני שלה נכשל עם הודעה שמכילה את המפתח
    def fake_get(url, params=None, **kw):  # requests.get מזויף
        raise exc_factory(url, params or {})  # החריגה, כמו ש-requests היה זורק
    saved = requests.get  # שמירה
    requests.get = fake_get  # החלפה
    pos = log_size()  # מיקום בלוג
    try:
        r = client.get(path)  # הבקשה
    finally:
        requests.get = saved  # שחזור
    body = r.get_data(as_text=True)  # גוף התשובה
    new_log = log_tail_from(pos)  # מה נכתב ללוג
    in_body, in_log = sentinel in body, sentinel in new_log  # האם המפתח דלף
    return {"status": r.status_code, "key_in_body": in_body, "key_in_log": in_log}, not in_body and not in_log  # אסור בשניהם


def url_with(url, params):  # בניית כתובת מלאה כמו ש-requests עושה
    return requests.Request("GET", url, params=params).prepare().url  # כולל query string


SRC_G = C.src("geo_server.py", "return jsonify({\"error\": f\"שגיאה בחיבור ל-Google API")  # מיקום
SRC_W = C.src("weather_server.py", "error_message = f\"שגיאה בשרת: {e}\"")  # מיקום
P = "דליפת מפתח בשגיאות (S-4)"  # שם התהליך

C.T("B2-LEAK-01", P, "HTTPError מ-Google", "invalid", "GET /geo_data?location=x; requests זורק HTTPError עם ה-URL המלא (כולל key=)",
    "המפתח לא מופיע בגוף התשובה ולא ב-app_combined.log",
    lambda: run_leak(gc, "/geo_data?location=x", SENT_G,
                     lambda u, p: requests.exceptions.HTTPError(f"400 Client Error: Bad Request for url: {url_with(u, p)}")), SRC_G)
C.T("B2-LEAK-02", P, "ConnectionError מ-Google", "invalid", "GET /geo_data?location=x; ConnectionError עם ה-URL",
    "המפתח לא מופיע בגוף ולא בלוג",
    lambda: run_leak(gc, "/geo_data?location=x", SENT_G,
                     lambda u, p: requests.exceptions.ConnectionError(
                         f"HTTPSConnectionPool(host='maps.googleapis.com', port=443): Max retries exceeded with url: "
                         f"{url_with(u, p).split('googleapis.com', 1)[1]}")), SRC_G)
C.T("B2-LEAK-03", P, "Timeout מ-Google", "valid", "GET /geo_data?location=x; Timeout", "408 בלי המפתח",
    lambda: (lambda d: (d[0], d[1] and d[0]["status"] == 408))(
        run_leak(gc, "/geo_data?location=x", SENT_G, lambda u, p: requests.exceptions.Timeout("read timed out"))),
    C.src("geo_server.py", "except requests.exceptions.Timeout"))
C.T("B2-LEAK-04", P, "ConnectionError מ-OpenWeather", "invalid", "GET /weather?lat=1&lon=1; ConnectionError עם appid=",
    "המפתח לא מופיע בגוף ולא בלוג",
    lambda: run_leak(wc, "/weather?lat=1&lon=1", SENT_W,
                     lambda u, p: requests.exceptions.ConnectionError(
                         f"HTTPSConnectionPool(host='api.openweathermap.org', port=443): Max retries exceeded with url: "
                         f"{url_with(u, p).split('openweathermap.org', 1)[1]}")), SRC_W)


def owm_401():  # OpenWeather מחזיר 401 (מפתח לא תקין) — ההודעה של OpenWeather עצמה לא מכילה את המפתח
    def fake_get(url, params=None, **kw):  # תשובה מזויפת
        return C.FakeResponse(401, {"cod": 401, "message": "Invalid API key. Please see https://openweathermap.org/faq#error401 for more info."}, url=url)  # כמו השירות
    saved = requests.get  # שמירה
    requests.get = fake_get  # החלפה
    pos = log_size()  # מיקום בלוג
    try:
        r = wc.get("/weather?lat=1&lon=1")  # הבקשה
    finally:
        requests.get = saved  # שחזור
    body, lg = r.get_data(as_text=True), log_tail_from(pos)  # גוף ולוג
    return {"status": r.status_code, "key_in_body": SENT_W in body, "key_in_log": SENT_W in lg}, SENT_W not in body and SENT_W not in lg  # בלי דליפה


C.T("B2-LEAK-05", P, "401 מ-OpenWeather", "valid", "GET /weather?lat=1&lon=1; OpenWeather מחזיר 401", "401 בלי המפתח", owm_401,
    C.src("weather_server.py", "return jsonify({\"error\": data.get(\"message\""))
C.done("t3_key_leak")  # סיכום
