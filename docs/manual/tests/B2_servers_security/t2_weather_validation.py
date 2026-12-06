# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""B2 / קובץ 2: ולידציה בנקודות הקצה של weather_server (14.3 ב-06, 14.5 ב-02): עמדות שמורות, /los, /elevation,
/temp_grid, /weather, /geo_data, _csv_safe, תקרת ה-jobs ומגבלות /radar_track/start. Open-Meteo מזויף, בלי רשת."""
import json  # בניית גופים ובדיקת גודל
import os  # משתני סביבה ונתיבים
import shutil  # העתקת קובץ העמדות
import tempfile  # תיקייה זמנית
import threading  # worker חסום לבדיקת התור
import time  # המתנה ל-jobs

import _b2_common as C  # התשתית המשותפת

TMP = tempfile.mkdtemp(prefix="b2_t2_", dir=os.path.join(C.ISO, "_isolated"))  # תיקייה זמנית בתוך העותק המבודד
STATIONS = os.path.join(TMP, "saved_stations.json")  # קובץ העמדות הזמני
os.environ["MAPS_GUI_STATIONS_FILE"] = STATIONS  # השרת יקרא רק אותו
shutil.copyfile(os.path.join(C.ISO, "saved_stations.json"), STATIONS)  # עותק של קובץ העמדות של העותק המבודד

import requests  # noqa: E402  # המודול שה-weather_server משתמש בו
import geo_server  # noqa: E402  # /geo_data
import weather_server as ws  # noqa: E402  # השרת הנבדק

assert os.path.normcase(ws._STATIONS_FILE) == os.path.normcase(STATIONS), ws._STATIONS_FILE  # מוודא שהקובץ האמיתי לא בשימוש
wc = ws.app.test_client()  # לקוח בדיקה
gc = geo_server.app.test_client()  # לקוח בדיקה לגיאו
OM_CALLS = []  # קריאות Open-Meteo המזויפות
OM_MODE = {"elev_status": 200, "fail_non_numeric": True}  # מצב המוק


def fake_get(url, params=None, timeout=None, **kw):  # Open-Meteo מזויף
    params = params or {}  # פרמטרים
    lats = str(params.get("latitude", "")).split(",")  # רשימת קווי הרוחב
    OM_CALLS.append((url, len(lats)))  # תיעוד
    if "elevation" in url:  # שירות הגבהים
        if OM_MODE["elev_status"] == 429:  # מכסה
            return C.FakeResponse(429, {"reason": "Minutely API request limit exceeded"}, url=url)  # כמו Open-Meteo
        try:
            [float(x) for x in lats]  # ערכים מספריים?
        except ValueError:
            return C.FakeResponse(400, {"error": True, "reason": "Cannot parse latitude"}, url=url)  # כמו Open-Meteo
        return C.FakeResponse(200, {"elevation": [100.0] * len(lats)}, url=url)  # גובה קבוע
    if "forecast" in url:  # תחזית
        if len(lats) == 1:  # נקודה אחת: אובייקט
            return C.FakeResponse(200, {"current": {"temperature_2m": 20.0}}, url=url)  # טמפרטורה
        return C.FakeResponse(200, [{"current": {"temperature_2m": 20.0}} for _ in lats], url=url)  # מערך
    raise requests.exceptions.ConnectionError("unexpected url in test: " + url)  # כל כתובת אחרת חסומה


requests.get = fake_get  # כל requests.get בתהליך עובר למוק
_real_sleep = time.sleep  # שינה אמיתית (לבדיקות jobs)


def resp(r, body=True):  # תיאור קצר של תשובה
    d = {"status": r.status_code}  # קוד
    if body:  # גם גוף
        d["body"] = r.get_json(silent=True)  # JSON
    return d  # התיאור


# ══ עמדות שמורות ══
P_ST = "עמדות שמורות (/stations/*)"  # שם התהליך
S_SAVE = C.src("weather_server.py", "def save_station")  # מיקום
S_DEL = C.src("weather_server.py", "def delete_station")  # מיקום
S_LOAD = C.src("weather_server.py", "def _load_stations")  # מיקום


def save(tool="los", name="a", params=None, **kw):  # שמירה
    body = {"tool": tool, "name": name, "params": {} if params is None else params}  # הגוף
    body.update(kw)  # שדות נוספים
    return wc.post("/stations/save", json=body)  # הבקשה


def listing(tool):  # רשימה
    return wc.get(f"/stations/list?tool={tool}").get_json()["stations"]  # העמדות


def st(fn_req, want_status, want_err=None):  # בדיקה גנרית לעמדות
    r = fn_req()  # הבקשה
    b = r.get_json(silent=True) or {}  # הגוף
    ok = r.status_code == want_status and (want_err is None or b.get("error") == want_err)  # השוואה
    return resp(r), ok  # תוצאה


C.T("B2-ST-01", P_ST, "אורך שם", "boundary", "שם באורך 100 בדיוק", "200", lambda: st(lambda: save(name="n" * 100), 200), S_SAVE)
C.T("B2-ST-02", P_ST, "אורך שם", "boundary", "שם באורך 101", "400 'השם ארוך מדי (עד 100 תווים)'",
    lambda: st(lambda: save(name="n" * 101), 400, "השם ארוך מדי (עד 100 תווים)"), S_SAVE)
C.T("B2-ST-03", P_ST, "אורך שם", "boundary", "שם של 100 אותיות עבריות", "200", lambda: st(lambda: save(name="ש" * 100), 200), S_SAVE)
C.T("B2-ST-04", P_ST, "אורך שם", "boundary", "שם של 101 תווים עם רווחים בקצוות (99 תווים אחרי חיתוך)", "200 (החיתוך לפני הבדיקה)",
    lambda: st(lambda: save(name=" " + "n" * 99 + " "), 200), S_SAVE)

EMPTY_PARAMS_LEN = len(json.dumps({"b": ""}, ensure_ascii=False))  # אורך מעטפת ה-params בלי תוכן
LIM = 256 * 1024  # 256KB
C.T("B2-ST-05", P_ST, "גודל params", "boundary", "params של 262,144 תווים בדיוק (ASCII)", "200",
    lambda: st(lambda: save(name="big", params={"b": "x" * (LIM - EMPTY_PARAMS_LEN)}), 200), S_SAVE)
C.T("B2-ST-06", P_ST, "גודל params", "boundary", "params של 262,145 תווים (ASCII)", "413 'הנתונים גדולים מדי...'",
    lambda: st(lambda: save(name="big2", params={"b": "x" * (LIM - EMPTY_PARAMS_LEN + 1)}), 413), S_SAVE)
C.T("B2-ST-07", P_ST, "גודל params", "ambiguous", "params של 200,000 אותיות עבריות (כ-400KB ב-UTF-8)",
    "413: התקרה מוצגת למשתמש ב-KB (בתים), ו-400KB חורג ממנה",
    lambda: st(lambda: save(name="bigheb", params={"b": "ש" * 200_000}), 413), S_SAVE,
    "הקוד מודד תווים (len של מחרוזת) ולא בתים")
C.T("B2-ST-08", P_ST, "כלי", "invalid", 'tool="evil"', "400 'כלי לא מוכר'", lambda: st(lambda: save(tool="evil"), 400, "כלי לא מוכר"), S_SAVE)
C.T("B2-ST-09", P_ST, "כלי", "invalid", "tool חסר", "400 'כלי לא מוכר'",
    lambda: st(lambda: wc.post("/stations/save", json={"name": "a", "params": {}}), 400, "כלי לא מוכר"), S_SAVE)
C.T("B2-ST-10", P_ST, "כלי", "invalid", 'tool="LOS" (רישיות)', "400 'כלי לא מוכר'", lambda: st(lambda: save(tool="LOS"), 400, "כלי לא מוכר"), S_SAVE)
C.T("B2-ST-11", P_ST, "שם", "invalid", 'name="   "', "400 'חסר שם לעמדה'", lambda: st(lambda: save(name="   "), 400, "חסר שם לעמדה"), S_SAVE)
C.T("B2-ST-12", P_ST, "שם", "invalid", "name חסר", "400 'חסר שם לעמדה'",
    lambda: st(lambda: wc.post("/stations/save", json={"tool": "los", "params": {}}), 400, "חסר שם לעמדה"), S_SAVE)
C.T("B2-ST-13", P_ST, "שם", "invalid", "name=123 (מספר)", "400 (קלט לא תקין), לא 500", lambda: st(lambda: save(name=123), 400), S_SAVE)
C.T("B2-ST-14", P_ST, "params", "invalid", "params=[]", "400 'חסרים פרמטרים'", lambda: st(lambda: save(params=[]), 400, "חסרים פרמטרים"), S_SAVE)
C.T("B2-ST-15", P_ST, "params", "invalid", "params חסר", "400 'חסרים פרמטרים'",
    lambda: st(lambda: wc.post("/stations/save", json={"tool": "los", "name": "a"}), 400, "חסרים פרמטרים"), S_SAVE)
C.T("B2-ST-16", P_ST, "גוף", "invalid", "גוף [] (מערך ריק)", "400", lambda: st(lambda: wc.post("/stations/save", json=[]), 400), S_SAVE)
C.T("B2-ST-17", P_ST, "גוף", "invalid", "גוף [1] (מערך לא ריק)", "400, לא 500", lambda: st(lambda: wc.post("/stations/save", json=[1]), 400), S_SAVE)
C.T("B2-ST-18", P_ST, "גוף", "invalid", "Content-Type: text/plain", "415 או 400 (לא נשמר)",
    lambda: (lambda r: (resp(r), r.status_code in (400, 415)))(wc.post("/stations/save", data='{"tool":"los","name":"a","params":{}}', content_type="text/plain")), S_SAVE)
C.T("B2-ST-19", P_ST, "גוף", "invalid", "JSON שבור", "400", lambda: st(lambda: wc.post("/stations/save", data="{bad", content_type="application/json"), 400), S_SAVE)


def dup_same():  # אותו שם פעמיים
    save(tool="radial_los", name="dup", params={"v": 1})  # ראשונה
    save(tool="radial_los", name="dup", params={"v": 2})  # שנייה
    items = [s for s in listing("radial_los") if s["name"] == "dup"]  # הרשומות בשם
    return items, len(items) == 1 and items[0]["params"] == {"v": 2}  # אחת, מעודכנת


C.T("B2-ST-20", P_ST, "כפילות", "invalid", "שמירה פעמיים באותו שם", "רשומה אחת, עם הערך האחרון", dup_same, S_SAVE)


def dup_ws():  # אותו שם עם רווחים
    save(tool="radial_los", name="dupws", params={"v": 1})  # בלי רווחים
    save(tool="radial_los", name="  dupws  ", params={"v": 2})  # עם רווחים
    items = [s for s in listing("radial_los") if s["name"].strip() == "dupws"]  # הרשומות
    return items, len(items) == 1  # אחת


C.T("B2-ST-21", P_ST, "כפילות", "ambiguous", "'dupws' ואחר כך '  dupws  '", "רשומה אחת (השם נחתך לפני ההשוואה)", dup_ws, S_SAVE)


def dup_case():  # רישיות שונה
    save(tool="radial_los", name="Case", params={})  # גדולה
    save(tool="radial_los", name="case", params={})  # קטנה
    items = [s for s in listing("radial_los") if s["name"].lower() == "case"]  # הרשומות
    return [s["name"] for s in items], len(items) == 2  # שתיים


C.T("B2-ST-22", P_ST, "כפילות", "ambiguous", "'Case' ו-'case'", "שתי רשומות (שמות תלויי רישיות, כמו בכל מערכת קבצים של משתמש)", dup_case, S_SAVE)


def del_ws():  # מחיקה עם רווחים
    save(tool="radial_los", name="delme", params={})  # שמירה
    r = wc.post("/stations/delete", json={"tool": "radial_los", "name": " delme "})  # מחיקה עם רווחים
    left = [s for s in listing("radial_los") if s["name"] == "delme"]  # מה נשאר
    return {"status": r.status_code, "left": len(left)}, r.status_code == 200 and not left  # נמחק


C.T("B2-ST-23", P_ST, "מחיקה", "ambiguous", "שמירה 'delme', מחיקה ' delme '",
    "נמחקה (אותו נרמול כמו בשמירה, שחותכת רווחים)", del_ws, S_DEL)
C.T("B2-ST-24", P_ST, "מחיקה", "invalid", "מחיקת שם שלא קיים", "200 ok (מתעלם בשקט, מתועד)",
    lambda: st(lambda: wc.post("/stations/delete", json={"tool": "los", "name": "nope"}), 200), S_DEL)
C.T("B2-ST-25", P_ST, "מחיקה", "invalid", "מחיקה עם tool לא מוכר", "400 'כלי לא מוכר'",
    lambda: st(lambda: wc.post("/stations/delete", json={"tool": "x", "name": "a"}), 400, "כלי לא מוכר"), S_DEL)
C.T("B2-ST-26", P_ST, "מחיקה", "invalid", "גוף [1]", "400, לא 500", lambda: st(lambda: wc.post("/stations/delete", json=[1]), 400), S_DEL)


def limit21():  # 21 שמירות בשמות שונים לכלי ריק
    tool = "custom_route"  # כלי שאין בו עמדות בעותק
    for s in listing(tool):  # ניקוי למקרה שיש
        wc.post("/stations/delete", json={"tool": tool, "name": s["name"]})  # מחיקה
    for i in range(1, 22):  # 21 שמירות
        save(tool=tool, name=f"r{i:02d}", params={"i": i})  # שמירה
    names = [s["name"] for s in listing(tool)]  # מה נשאר
    return {"count": len(names), "first": names[:2], "has_r01": "r01" in names, "has_r21": "r21" in names}, \
        len(names) == 20 and "r01" not in names and "r21" in names  # 20, הוותיקה נמחקה


C.T("B2-ST-27", P_ST, "תקרת עמדות לכלי", "boundary", "21 שמירות בשמות שונים", "20 נשארות, הראשונה (r01) נמחקה", limit21, S_SAVE)


def limit20():  # בדיוק 20
    tool = "radar_doppler_settings"  # כלי ריק
    for i in range(1, 21):  # 20 שמירות
        save(tool=tool, name=f"q{i:02d}", params={})  # שמירה
    names = [s["name"] for s in listing(tool)]  # מה נשאר
    return {"count": len(names)}, len(names) == 20 and "q01" in names  # כולן נשארו


C.T("B2-ST-28", P_ST, "תקרת עמדות לכלי", "boundary", "20 שמירות בדיוק", "20 נשארות, כולל הראשונה", limit20, S_SAVE)


def resave_moves_to_end():  # עדכון עמדה קיימת כשהרשימה מלאה
    tool = "radar_doppler_settings"  # 20 עמדות מהבדיקה הקודמת
    save(tool=tool, name="q01", params={"upd": 1})  # עדכון הוותיקה
    names = [s["name"] for s in listing(tool)]  # מה נשאר
    return {"count": len(names), "last": names[-1], "first": names[0]}, len(names) == 20 and "q01" in names  # לא נמחקה אף אחת


C.T("B2-ST-29", P_ST, "תקרת עמדות לכלי", "boundary", "עדכון עמדה קיימת (q01) כשיש 20", "20 נשארות, אף אחת לא נמחקת",
    resave_moves_to_end, S_SAVE, "העדכון מעביר את העמדה לסוף הרשימה, כלומר היא כבר לא 'הוותיקה'")
C.T("B2-ST-30", P_ST, "רשימה", "invalid", "GET /stations/list בלי tool", "400 'כלי לא מוכר'",
    lambda: st(lambda: wc.get("/stations/list"), 400, "כלי לא מוכר"), C.src("weather_server.py", "def list_stations"))


def bak_fallback():  # קובץ ראשי פגום וגיבוי תקין
    save(tool="los", name="bak1", params={})  # יוצר גרסה תקינה
    save(tool="los", name="bak2", params={})  # עכשיו ה-.bak מכיל את bak1
    with open(STATIONS, "w", encoding="utf-8") as f:  # השחתת הקובץ הראשי
        f.write("{corrupt")  # JSON שבור
    names = [s["name"] for s in listing("los")]  # מה נטען
    return {"names": names}, "bak1" in names  # נטען מהגיבוי


C.T("B2-ST-31", P_ST, "התאוששות מקובץ פגום", "invalid", "קובץ ראשי פגום, .bak תקין", "list מחזיר את העמדות מה-.bak", bak_fallback, S_LOAD)


def corrupt_then_save():  # שמירה כשהראשי פגום: האם הגיבוי נשמר
    save(tool="los", name="after", params={})  # שמירה על בסיס הגיבוי
    names = [s["name"] for s in listing("los")]  # הקובץ החדש
    return {"names": names}, "bak1" in names and "after" in names  # הנתונים מהגיבוי לא אבדו


C.T("B2-ST-32", P_ST, "התאוששות מקובץ פגום", "invalid", "שמירה חדשה אחרי שהראשי הושחת", "העמדות מהגיבוי נשמרות יחד עם החדשה",
    corrupt_then_save, C.src("weather_server.py", "def _save_stations"))

# ══ /los ══
P_LOS = "קו ראייה (/los)"  # שם התהליך
S_LOS = C.src("weather_server.py", "def line_of_sight")  # מיקום
Q = "lat1=31.77&lon1=35.21&lat2=32.08&lon2=34.78"  # ירושלים-תל אביב
C.T("B2-LOS-01", P_LOS, "פרמטר חסר", "invalid", "בלי lat2", "400 'פרמטרים חסרים'",
    lambda: st(lambda: wc.get("/los?lat1=31&lon1=35&lon2=34.8"), 400, "פרמטרים חסרים"), S_LOS)
C.T("B2-LOS-02", P_LOS, "פורמט שגוי", "invalid", "lat1=abc", "400 'פרמטרים חסרים'",
    lambda: st(lambda: wc.get("/los?lat1=abc&lon1=35&lat2=32&lon2=34.8"), 400, "פרמטרים חסרים"), S_LOS)
C.T("B2-LOS-03", P_LOS, "NaN", "invalid", "lat1=nan", "400", lambda: st(lambda: wc.get("/los?lat1=nan&lon1=35&lat2=32&lon2=34.8"), 400), S_LOS)
C.T("B2-LOS-04", P_LOS, "אינסוף", "invalid", "lon2=inf", "400", lambda: st(lambda: wc.get("/los?lat1=31&lon1=35&lat2=32&lon2=inf"), 400), S_LOS)
C.T("B2-LOS-05", P_LOS, "מחוץ לטווח", "invalid", "lat1=91", "400 (קו רוחב לא קיים)",
    lambda: st(lambda: wc.get("/los?lat1=91&lon1=35&lat2=32&lon2=34.8"), 400), S_LOS)


def los_json(qs):  # /los תקין: JSON תקני
    r = wc.get("/los?" + qs)  # הבקשה
    raw = r.get_data(as_text=True)  # הטקסט הגולמי
    try:
        json.loads(raw, parse_constant=lambda c: (_ for _ in ()).throw(ValueError(c)))  # NaN/Infinity אסורים
        strict = True  # JSON תקני
    except ValueError:
        strict = False  # לא תקני
    return r, strict  # התשובה ותקינות ה-JSON


C.T("B2-LOS-06", P_LOS, "גובה לא סופי", "invalid", "obs_h=nan&tgt_h=inf", "200 עם JSON תקני (ברירות מחדל 11/0)",
    lambda: (lambda r, s: ({"status": r.status_code, "strict_json": s, "observer_h": (r.get_json() or {}).get("observer_h")},
                           r.status_code == 200 and s))(*los_json(Q + "&obs_h=nan&tgt_h=inf")), S_LOS)
C.T("B2-LOS-07", P_LOS, "מרווח רכס", "boundary", "ridge_margin_deg=10.0001", "200, ridge_margin_deg=10",
    lambda: (lambda r: ({"status": r.status_code, "rm": r.get_json().get("ridge_margin_deg")}, r.get_json().get("ridge_margin_deg") == 10))(
        wc.get("/los?" + Q + "&ridge_margin_deg=10.0001")), S_LOS)
C.T("B2-LOS-08", P_LOS, "מרווח רכס", "boundary", "ridge_margin_deg=-1", "200, ridge_margin_deg=0",
    lambda: (lambda r: ({"status": r.status_code, "rm": r.get_json().get("ridge_margin_deg")}, r.get_json().get("ridge_margin_deg") == 0))(
        wc.get("/los?" + Q + "&ridge_margin_deg=-1")), S_LOS)
C.T("B2-LOS-09", P_LOS, "יעד מתחת לקרקע (MSL)", "boundary", "tgt_ref=msl&tgt_h=50 (קרקע 100)", "היעד visible=False",
    lambda: (lambda j: ({"last_visible": j["points"][-1]["visible"], "target_h": j["target_h"]}, j["points"][-1]["visible"] is False))(
        wc.get("/los?" + Q + "&tgt_ref=msl&tgt_h=50").get_json()), S_LOS)


def los_429():  # מכסת Open-Meteo
    OM_MODE["elev_status"] = 429  # מוק מחזיר 429
    try:
        r = wc.get("/los?" + Q)  # הבקשה
    finally:
        OM_MODE["elev_status"] = 200  # שחזור
    return resp(r), r.status_code == 429 and "בעוד דקה" in (r.get_json() or {}).get("error", "")  # 429 עם 'בעוד דקה'


C.T("B2-LOS-10", P_LOS, "מכסה", "invalid", "Open-Meteo מחזיר 429 (Minutely)", "429 עם 'נסה שוב בעוד דקה'", los_429, S_LOS)

# ══ /elevation ══
P_EL = "גבהים (/elevation)"  # שם התהליך
S_EL = C.src("weather_server.py", "def get_elevation")  # מיקום


def pts(n):  # n נקודות תקינות
    return [{"latitude": 31.0 + i * 0.001, "longitude": 35.0} for i in range(n)]  # רשימה


C.T("B2-EL-01", P_EL, "גוף ריק", "invalid", "{}", "400 'חסרות נקודות'", lambda: st(lambda: wc.post("/elevation", json={}), 400, "חסרות נקודות"), S_EL)
C.T("B2-EL-02", P_EL, "רשימה ריקה", "invalid", '{"locations": []}', "400 'חסרות נקודות'",
    lambda: st(lambda: wc.post("/elevation", json={"locations": []}), 400, "חסרות נקודות"), S_EL)
C.T("B2-EL-03", P_EL, "כמות נקודות", "boundary", "100 נקודות", "200 עם 100 תוצאות",
    lambda: (lambda r: ({"status": r.status_code, "n": len(r.get_json()["results"])}, r.status_code == 200 and len(r.get_json()["results"]) == 100))(
        wc.post("/elevation", json={"locations": pts(100)})), S_EL)
C.T("B2-EL-04", P_EL, "כמות נקודות", "boundary", "101 נקודות", "200 עם 100 תוצאות לכל היותר (חיתוך מתועד ל-100)",
    lambda: (lambda r: ({"status": r.status_code, "n": len(r.get_json()["results"]), "flag_truncated": "truncated" in r.get_json()},
                        r.status_code == 200 and len(r.get_json()["results"]) <= 100))(wc.post("/elevation", json={"locations": pts(101)})), S_EL,
    "החיתוך שקט: אין שדה שמודיע ללקוח שהנקודה ה-101 הושמטה")
C.T("B2-EL-05", P_EL, "נקודה חסרה שדה", "invalid", '[{"longitude": 35}] (בלי latitude)', "400",
    lambda: st(lambda: wc.post("/elevation", json={"locations": [{"longitude": 35}]}), 400), S_EL)
C.T("B2-EL-06", P_EL, "ערך לא מספרי", "invalid", '[{"latitude":"abc","longitude":35}]', "400",
    lambda: st(lambda: wc.post("/elevation", json={"locations": [{"latitude": "abc", "longitude": 35}]}), 400), S_EL)
C.T("B2-EL-07", P_EL, "locations לא רשימה", "invalid", '{"locations": "abc"}', "400",
    lambda: st(lambda: wc.post("/elevation", json={"locations": "abc"}), 400), S_EL)


def el_429():  # מכסה
    OM_MODE["elev_status"] = 429  # מוק 429
    try:
        r = wc.post("/elevation", json={"locations": pts(3)})  # הבקשה
    finally:
        OM_MODE["elev_status"] = 200  # שחזור
    return resp(r), r.status_code == 429 and (r.get_json() or {}).get("rate_limited") is True  # 429 + rate_limited


C.T("B2-EL-08", P_EL, "מכסה", "invalid", "Open-Meteo מחזיר 429", "429 עם rate_limited:true", el_429, S_EL)

# ══ /temp_grid ══
P_TG = "רשת טמפרטורות (/temp_grid)"  # שם התהליך
S_TG = C.src("weather_server.py", "def get_temp_grid")  # מיקום


def tg(body):  # בקשה עם שינה מנוטרלת
    time.sleep = lambda s: None  # בלי השהיות בין batches
    OM_CALLS.clear()  # איפוס הספירה
    try:
        return wc.post("/temp_grid", json=body)  # הבקשה
    finally:
        time.sleep = _real_sleep  # שחזור


C.T("B2-TG-01", P_TG, "גוף ריק", "invalid", "{}", "400 'חסר גוף הבקשה'", lambda: st(lambda: tg({}), 400, "חסר גוף הבקשה"), S_TG)
C.T("B2-TG-02", P_TG, "שדה חסר", "invalid", "בלי northeast", "400 'חסרים southwest/northeast'",
    lambda: st(lambda: tg({"southwest": {"lat": 31, "lng": 35}}), 400, "חסרים southwest/northeast"), S_TG)
C.T("B2-TG-03", P_TG, "אזור הפוך", "invalid", "ne < sw", "400 'אזור קטן מדי'",
    lambda: st(lambda: tg({"southwest": {"lat": 32, "lng": 35}, "northeast": {"lat": 31, "lng": 34}}), 400, "אזור קטן מדי"), S_TG)
C.T("B2-TG-04", P_TG, "ערך לא מספרי", "invalid", 'southwest.lat="a"', "400, לא 500",
    lambda: st(lambda: tg({"southwest": {"lat": "a", "lng": 35}, "northeast": {"lat": 32, "lng": 36}}), 400), S_TG)
C.T("B2-TG-05", P_TG, "שדה פנימי חסר", "invalid", "southwest בלי lat", "400, לא 500",
    lambda: st(lambda: tg({"southwest": {"lng": 35}, "northeast": {"lat": 32, "lng": 36}}), 400), S_TG)
C.T("B2-TG-06", P_TG, "נקודה אחת", "boundary", "ne = sw", "200 עם נקודה אחת",
    lambda: (lambda r: ({"status": r.status_code, "n": len(r.get_json() or [])}, r.status_code == 200 and len(r.get_json()) == 1))(
        tg({"southwest": {"lat": 31.5, "lng": 35}, "northeast": {"lat": 31.5, "lng": 35}})), S_TG)


def tg_big():  # 2°x2°: תקרת 500 נקודות
    r = tg({"southwest": {"lat": 31, "lng": 34}, "northeast": {"lat": 33, "lng": 36}})  # הבקשה
    n_req = sum(n for u, n in OM_CALLS)  # נקודות שנשלחו ל-Open-Meteo
    return {"status": r.status_code, "points": len(r.get_json() or []), "requested": n_req, "batches": len(OM_CALLS)}, \
        r.status_code == 200 and n_req <= 500  # עד 500


C.T("B2-TG-07", P_TG, "תקרת נקודות", "boundary", "אזור 2°×2° (31-33N, 34-36E)", "200 עם 500 נקודות לכל היותר (MAX_POINTS=500)", tg_big, S_TG)


def tg_huge():  # אזור ענק: האם נשאר בתקרה
    r = tg({"southwest": {"lat": -60, "lng": -170}, "northeast": {"lat": 60, "lng": 170}})  # כמעט כל העולם
    n_req = sum(n for u, n in OM_CALLS)  # נקודות שנשלחו
    return {"status": r.status_code, "requested": n_req, "batches": len(OM_CALLS)}, r.status_code == 200 and n_req <= 500  # עד 500


C.T("B2-TG-08", P_TG, "תקרת נקודות", "boundary", "אזור ענק (120°×340°)", "200 עם 500 נקודות לכל היותר", tg_huge, S_TG)

# ══ /weather ו-/geo_data ══
C.T("B2-WX-01", "מזג אוויר (/weather)", "פרמטר חסר", "invalid", "בלי פרמטרים", "400 \"חסר 'region' או קואורדינטות\"",
    lambda: st(lambda: wc.get("/weather"), 400, "חסר 'region' או קואורדינטות"), C.src("weather_server.py", "def get_weather"))
C.T("B2-WX-02", "מזג אוויר (/weather)", "פרמטר חסר", "invalid", "lat בלי lon", "400",
    lambda: st(lambda: wc.get("/weather?lat=31"), 400), C.src("weather_server.py", "def get_weather"))
C.T("B2-GEO-01", "גיאוקוד (/geo_data)", "פרמטר חסר", "invalid", "בלי location", "400 \"יש לספק פרמטר 'location'\"",
    lambda: st(lambda: gc.get("/geo_data"), 400, "יש לספק פרמטר 'location'"), C.src("geo_server.py", "def get_geo_data"))

# ══ _csv_safe ══
CSV = [("=1+1", "'=1+1", "invalid"), ("-5.5", "-5.5", "valid"), ("@x", "'@x", "invalid"), ("-1+cmd", "'-1+cmd", "invalid"),
       ("\t", "'\t", "invalid"), (None, "", "boundary"), ("\r=1", "'\r=1", "invalid"), ("-", "'-", "boundary"),
       ("12", "12", "valid"), ("+1", "'+1", "ambiguous")]  # (קלט, צפוי, סוג)
for i, (v, want, kind) in enumerate(CSV, 1):  # בדיקה לכל ערך
    C.T(f"B2-CSV-{i:02d}", "ייצוא CSV (_csv_safe)", "הזרקת נוסחה", kind, repr(v), repr(want),
        lambda v=v, want=want: (lambda out: (repr(out), out == want))(ws._csv_safe(v)), C.src("weather_server.py", "def _csv_safe"),
        "‏'+1' הוא מספר חיובי; גרש לפניו לא מזיק" if v == "+1" else "")

# ══ תקרת jobs (T9) ══
P_JOB = "תור ה-jobs (T9)"  # שם התהליך
S_JOB = C.src("weather_server.py", "def _jobs_full_response")  # מיקום
STARTED = []  # jobs שה-worker שלהם התחיל
GATE = threading.Event()  # שער שמחזיק את ה-workers
_orig_radial = ws._radial_worker  # ה-worker האמיתי (לא בשימוש בבדיקה)


def fake_radial(job_id, *args):  # worker חסום
    STARTED.append(job_id)  # התחיל
    GATE.wait(60)  # מחכה לשחרור
    with ws._radial_jobs_lock:  # סיום
        j = ws._radial_jobs.get(job_id)  # ה-job
        if j:  # קיים
            j["status"], j["finished"] = "done", time.time()  # הסתיים


def fake_track(job_id, *args):  # worker מהיר לבדיקת מעקב מכ"ם
    with ws._radar_jobs_lock:  # סיום מיידי
        j = ws._radar_jobs.get(job_id)  # ה-job
        if j:  # קיים
            j["status"], j["finished"], j["result"] = "done", time.time(), {"fake": True}  # הסתיים


ws._radial_worker = fake_radial  # החלפה
ws._radar_track_worker = fake_track  # החלפה
TRAJ = lambda n: [{"t": i * 0.1, "lat": 31.0, "lon": 35.0 + i * 1e-4, "alt_msl": 1000.0} for i in range(n)]  # מסלול סינתטי
JOB_IDS = []  # ה-jobs שנפתחו


def start16():  # 16 jobs פעילים
    codes = []  # קודי התשובה
    for _ in range(16):  # 16 בקשות
        r = wc.get("/los_radial/start?lat=31&lon=35")  # התחלה
        codes.append(r.status_code)  # הקוד
        if r.status_code == 200:  # נפתח
            JOB_IDS.append(r.get_json()["job_id"])  # המזהה
    _real_sleep(0.5)  # זמן ל-threads להתחיל
    return {"codes_200": codes.count(200), "running_workers": len(STARTED), "active": ws._jobs_active()}, \
        codes.count(200) == 16 and len(STARTED) == 4  # 16 התקבלו, 4 רצים


C.T("B2-JOB-01", P_JOB, "16 פעילים, 4 במקביל", "boundary", "16 בקשות /los_radial/start עם worker חסום",
    "כל ה-16 מקבלים 200; רק 4 רצים בפועל, 12 בתור", start16, S_JOB)
C.T("B2-JOB-02", P_JOB, "חריגה מהתקרה", "boundary", "בקשה 17 (/los_radial/start)", "429 'יש כבר 16 חישובים פעילים...'",
    lambda: (lambda r: (resp(r), r.status_code == 429 and "16" in (r.get_json() or {}).get("error", "")))(wc.get("/los_radial/start?lat=31&lon=35")), S_JOB)
C.T("B2-JOB-03", P_JOB, "חריגה מהתקרה בכלי אחר", "boundary", "POST /radar_track/start תקין כשיש 16 פעילים",
    "429 (התקרה משותפת לכל הכלים)",
    lambda: (lambda r: (resp(r), r.status_code == 429))(wc.post("/radar_track/start", json={"lat": 31, "lon": 34.9, "trajectory": TRAJ(5)})), S_JOB)


def queued_note():  # הודעת "ממתין בתור"
    queued = [j for j in JOB_IDS if j not in STARTED]  # jobs בתור
    st_ = wc.get("/los_radial/status?job_id=" + queued[0]).get_json()  # מצב אחד מהם
    return st_, st_.get("status") == "running"  # עדיין running (בתור)


C.T("B2-JOB-04", P_JOB, "job בתור", "valid", "status של job שממתין בתור", "status=running (ממתין)", queued_note,
    C.src("weather_server.py", "def radial_los_status"), "/los_radial/status לא מחזיר את השדה note, ולכן הממשק לא יכול להציג 'ממתין בתור' לרדיוס ראייה")


def cancel_queued():  # ביטול job בתור
    queued = [j for j in JOB_IDS if j not in STARTED]  # בתור
    victim = queued[-1]  # האחרון בתור
    wc.post("/los_radial/cancel?job_id=" + victim)  # ביטול
    GATE.set()  # שחרור כל ה-workers
    for _ in range(100):  # המתנה לסיום
        with ws._radial_jobs_lock:  # בדיקה
            if all(ws._radial_jobs[j]["status"] != "running" for j in JOB_IDS):  # כולם הסתיימו
                break  # יציאה
        _real_sleep(0.05)  # המתנה
    stv = wc.get("/los_radial/status?job_id=" + victim).get_json()  # מצב הקורבן
    return {"victim_status": stv.get("status"), "worker_started": victim in STARTED, "active_after": ws._jobs_active()}, \
        stv.get("status") == "cancelled" and victim not in STARTED  # בוטל בלי לרוץ


C.T("B2-JOB-05", P_JOB, "ביטול בתור", "valid", "ביטול job שממתין בתור, ואז שחרור התור", "status=cancelled, ה-worker לא התחיל",
    cancel_queued, C.src("weather_server.py", "def _start_job"))
C.T("B2-JOB-06", P_JOB, "job לא קיים", "invalid", "/los_radial/status?job_id=nope", "404",
    lambda: st(lambda: wc.get("/los_radial/status?job_id=nope"), 404), C.src("weather_server.py", "def radial_los_status"))
C.T("B2-JOB-07", P_JOB, "job לא קיים", "invalid", "/radar_doppler/status בלי job_id", "404",
    lambda: st(lambda: wc.get("/radar_doppler/status"), 404), C.src("weather_server.py", "def radar_doppler_status"))


def ttl_radial():  # B3: job שנוצר לפני 601 שנ' והסתיים עכשיו
    old = "b2-old-radial"  # מזהה
    with ws._radial_jobs_lock:  # הזרקה
        ws._radial_jobs[old] = {"status": "done", "batches_done": 1, "batches_total": 1, "result": {"x": 1}, "error": None,
                                "cancelled": False, "created": time.time() - 601, "finished": time.time()}  # הסתיים הרגע
    wc.get("/los_radial/start?lat=31&lon=35")  # התחלה חדשה מפעילה את הניקוי
    r = wc.get("/los_radial/status?job_id=" + old)  # התוצאה הקודמת
    return resp(r, body=False), r.status_code == 200  # עדיין זמינה


C.T("B2-JOB-08", P_JOB, "ניקוי jobs (TTL)", "boundary", "job רדיוס ראייה שנוצר לפני 601 שנ' והסתיים עכשיו, ואז start חדש",
    "200: תוצאה שהסתיימה הרגע עדיין זמינה (ה-TTL נמדד מהסיום)", ttl_radial, C.src("weather_server.py", "def _cleanup_old_radial_jobs"))


def ttl_radar():  # אותו מצב במאגר המכ"ם (להשוואה)
    old = "b2-old-radar"  # מזהה
    with ws._radar_jobs_lock:  # הזרקה
        ws._radar_jobs[old] = {"status": "done", "batches_done": 1, "batches_total": 1, "result": {"x": 1}, "error": None,
                               "cancelled": False, "created": time.time() - 601, "finished": time.time()}  # הסתיים הרגע
    wc.post("/radar_track/start", json={"lat": 31, "lon": 34.9, "trajectory": TRAJ(3)})  # start חדש מפעיל ניקוי
    r = wc.get("/radar_doppler/status?job_id=" + old)  # התוצאה הקודמת
    return resp(r, body=False), r.status_code == 200  # עדיין זמינה


C.T("B2-JOB-09", P_JOB, "ניקוי jobs (TTL)", "boundary", "אותו מצב ב-job של מכ\"ם", "200", ttl_radar,
    C.src("weather_server.py", "def _cleanup_old_radar_jobs"))

# ══ /radar_track/start ══
P_RT = "בדיקת מעקב מכ\"ם (/radar_track/start)"  # שם התהליך
S_RT = C.src("weather_server.py", "def start_radar_track")  # מיקום


def rt(n=5, lat=31.0, lon=34.9, **kw):  # בקשה
    body = {"lat": lat, "lon": lon, "trajectory": TRAJ(n)}  # הגוף
    body.update(kw)  # שדות נוספים
    return wc.post("/radar_track/start", json=body)  # הבקשה


C.T("B2-RT-01", P_RT, "אורך מסלול", "boundary", "נקודה אחת", "400 'מסלול חסר או קצר מדי'", lambda: st(lambda: rt(1), 400, "מסלול חסר או קצר מדי"), S_RT)
C.T("B2-RT-02", P_RT, "אורך מסלול", "boundary", "2 נקודות", "200", lambda: st(lambda: rt(2), 200), S_RT)
C.T("B2-RT-03", P_RT, "אורך מסלול", "boundary", "6000 נקודות", "200", lambda: st(lambda: rt(6000), 200), S_RT)
C.T("B2-RT-04", P_RT, "אורך מסלול", "boundary", "6001 נקודות", "400 'מסלול ארוך מדי (מעל 6000 נקודות)'",
    lambda: st(lambda: rt(6001), 400, "מסלול ארוך מדי (מעל 6000 נקודות)"), S_RT)
C.T("B2-RT-05", P_RT, "גובה מעל הקרקע", "boundary", "alt_ref=agl, 600 נקודות", "200", lambda: st(lambda: rt(600, alt_ref="agl"), 200), S_RT)
C.T("B2-RT-06", P_RT, "גובה מעל הקרקע", "boundary", "alt_ref=agl, 601 נקודות", "400 \"גובה 'מעל הקרקע' נתמך עד 600 נקודות\"",
    lambda: st(lambda: rt(601, alt_ref="agl"), 400, "גובה 'מעל הקרקע' נתמך עד 600 נקודות"), S_RT)
C.T("B2-RT-07", P_RT, "מיקום המכ\"ם", "boundary", "lat=90", "200", lambda: st(lambda: rt(3, lat=90), 200), S_RT)
C.T("B2-RT-08", P_RT, "מיקום המכ\"ם", "boundary", "lat=91", "400 עם 'מיקום המכ\"ם לא תקין'",
    lambda: (lambda r: (resp(r), r.status_code == 400 and "מיקום" in (r.get_json() or {}).get("error", "")))(rt(3, lat=91)), S_RT)
C.T("B2-RT-09", P_RT, "מיקום המכ\"ם", "invalid", "lat חסר", "400 'מיקום המכ\"ם חסר'",
    lambda: st(lambda: wc.post("/radar_track/start", json={"lon": 35, "trajectory": TRAJ(3)}), 400, 'מיקום המכ"ם חסר'), S_RT)
C.T("B2-RT-10", P_RT, "מסלול", "invalid", "trajectory כמחרוזת", "400", lambda: st(lambda: wc.post("/radar_track/start", json={"lat": 31, "lon": 35, "trajectory": "abc"}), 400), S_RT)


def compare_no_sites():  # /radar_track/compare בלי מכ"מים מוצבים
    saved = ws._STATIONS_FILE  # הקובץ הנוכחי
    ws._STATIONS_FILE = os.path.join(TMP, "empty_stations.json")  # קובץ ריק
    try:
        r = wc.post("/radar_track/compare", json={"trajectory": TRAJ(3)})  # הבקשה
    finally:
        ws._STATIONS_FILE = saved  # שחזור
    return resp(r), r.status_code == 400 and "אין מכ" in (r.get_json() or {}).get("error", "")  # 400 עם הסבר


C.T("B2-RT-11", "השוואת מכ\"מים (/radar_track/compare)", "אין מכ\"מים", "invalid", "בלי radar_sites", "400 'אין מכ\"מים מוצבים...'",
    compare_no_sites, C.src("weather_server.py", "def radar_track_compare"))

GATE.set()  # שחרור אחרון למקרה שנשאר worker
shutil.rmtree(TMP, ignore_errors=True)  # ניקוי
C.done("t2_weather_validation")  # סיכום
