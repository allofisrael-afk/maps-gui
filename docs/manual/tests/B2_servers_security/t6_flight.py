# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""B2 / קובץ 6: flight_server (14.6 ב-02): נרמול מספרי טיסה, התאמת טיסה (_find_in_list) מול נתוני FR24 מזויפים,
/flight_search ו-/flight_route. אין שום פנייה ל-FR24: fr_api ו-_fetch_flight_details_direct מוחלפים."""
import types  # אובייקטי טיסה מזויפים

import _b2_common as C  # התשתית המשותפת (בלי FR24_TOKEN בסביבה)

import flight_server as fs  # noqa: E402  # השרת הנבדק

client = fs.app.test_client()  # לקוח בדיקה
P_N, P_M, P_EP = "נרמול מספר טיסה", "התאמת טיסה (_find_in_list)", "נקודות קצה של flight_server"  # שמות תהליכים


def flt(callsign, number, fid=None):  # טיסה מזויפת במבנה של FlightRadar24.Flight
    return types.SimpleNamespace(callsign=callsign, number=number, id=fid or callsign.lower(), latitude=32.0, longitude=34.8,
                                 altitude=30000, ground_speed=450, heading=90, origin_airport_iata="TLV",
                                 destination_airport_iata="JFK", set_flight_details=lambda d: None)  # השדות שהשרת קורא


class FakeFR:  # fr_api מזויף
    def __init__(self, by_airline=None, global_list=None, search=None, airline_raises=False):  # מצב
        self.by_airline, self.global_list, self.search_res = by_airline or {}, global_list or [], search or {}  # הנתונים
        self.airline_raises, self.calls = airline_raises, []  # התנהגות ותיעוד

    def get_flights(self, airline=None, **kw):  # רשימת טיסות
        self.calls.append(("get_flights", airline))  # תיעוד
        if airline is not None:  # לפי חברה
            if self.airline_raises:  # כשל
                raise RuntimeError("airline query failed")  # זריקה
            return list(self.by_airline.get(airline, []))  # הרשימה
        return list(self.global_list)  # גלובלי

    def search(self, q):  # חיפוש
        self.calls.append(("search", q))  # תיעוד
        return self.search_res  # התוצאה


fs._fetch_flight_details_direct = lambda fid: {"trail": [], "airport": {}, "aircraft": {}, "airline": {}}  # בלי רשת
S_FIND = C.src("flight_server.py", "def _find_in_list")  # מיקום

# ── נרמול ──
for i, (inp, want) in enumerate([("LY001", "LY1"), ("ELY006", "ELY6"), ("LY0", "LY0"), ("9W001", "9W1"), ("U20123", "U2123")], 1):  # מקרים
    C.T(f"B2-FLT-NORM-{i:02d}", P_N, "הסרת אפסים מובילים", "boundary" if i > 2 else "valid", inp, want,
        lambda inp=inp, want=want: (lambda g: (g, g == want))(fs._normalize_flight_num(inp)), C.src("flight_server.py", "def _normalize_flight_num"),
        "קוד IATA עם ספרה (9W, U2)" if i > 3 else "")
for i, (inp, want) in enumerate([("LY", "ELY"), ("ZZ", "ZZ"), ("ELY", "ELY"), ("U2", "EZY")], 1):  # IATA→ICAO
    C.T(f"B2-FLT-ICAO-{i:02d}", P_N, "IATA ל-ICAO", "valid" if i != 2 else "invalid", inp, want,
        lambda inp=inp, want=want: (lambda g: (g, g == want))(fs._resolve_icao(inp)), C.src("flight_server.py", "def _resolve_icao"))
C.T("B2-FLT-TRAIL-01", P_N, "נקודת מסלול", "valid", "{Lat:32, Lng:34, hd:0}", "lat/lng מנורמלים, hd=0 (לא None)",
    lambda: (lambda p: (p, p["lat"] == 32 and p["lng"] == 34 and p["hd"] == 0))(fs._normalize_trail_point({"Lat": 32, "Lng": 34, "hd": 0})),
    C.src("flight_server.py", "def _normalize_trail_point"))
C.T("B2-FLT-TRAIL-02", P_N, "נקודת מסלול", "invalid", "{lng:34} בלי lat", "None",
    lambda: (lambda p: (p, p is None))(fs._normalize_trail_point({"lng": 34})), C.src("flight_server.py", "def _normalize_trail_point"))
C.T("B2-FLT-TRAIL-03", P_N, "נקודת מסלול", "boundary", "{lat:0, lng:0} (קו המשווה / גריניץ')", "נקודה תקינה (0 אינו 'חסר')",
    lambda: (lambda p: (p, p is not None and p["lat"] == 0 and p["lng"] == 0))(fs._normalize_trail_point({"lat": 0, "lng": 0})),
    C.src("flight_server.py", "pt_lng = point.get(\"lng\")"))


def route(q, fr):  # /flight_route עם fr_api מזויף
    fs.fr_api = fr  # החלפה
    r = client.get("/flight_route", query_string={"flight": q})  # הבקשה
    j = r.get_json(silent=True) or {}  # הגוף
    return {"status": r.status_code, "callsign": j.get("callsign"), "error": j.get("error")}  # תיאור


def match(id, q, lst, want_cs, kind, note="", **frkw):  # בדיקת התאמה
    fr = FakeFR(by_airline={"ELY": lst} if lst is not None else {}, **frkw)  # נתונים
    C.T(id, P_M, "התאמת מספר טיסה", kind, f"flight={q}; ELY: {[f.callsign for f in (lst or [])]}",
        f"200 callsign={want_cs}" if want_cs else "404",
        lambda: (lambda d: (d, d["callsign"] == want_cs if want_cs else d["status"] == 404))(route(q, fr)), S_FIND, note)


match("B2-FLT-M-01", "LY1", [flt("ELY12", "LY12"), flt("ELY1", "LY1")], "ELY1", "ambiguous", "B5: הכלה חלקית; ELY12 ראשונה ברשימה")
match("B2-FLT-M-02", "ELY1", [flt("ELY12", "LY12"), flt("ELY1", "LY1")], "ELY1", "ambiguous", "callsign מלא שמוכל ב-callsign ארוך יותר")
match("B2-FLT-M-03", "LY001", [flt("ELY12", "LY12"), flt("ELY1", "LY1")], "ELY1", "valid", "אפסים מובילים")
match("B2-FLT-M-04", "LY12", [flt("ELY1", "LY1"), flt("ELY12", "LY12")], "ELY12", "valid")
match("B2-FLT-M-05", "ly1", [flt("ELY1", "LY1")], "ELY1", "valid", "אותיות קטנות")
match("B2-FLT-M-06", "LY999", [flt("ELY1", "LY1")], None, "invalid", "לא קיימת")
match("B2-FLT-M-07", "LY1", [flt("ELY1", "LY1")], "ELY1", "valid", "כשל בשאילתה לפי חברה: נופל לרשימה הגלובלית",
      airline_raises=True, global_list=[flt("ELY1", "LY1")])
match("B2-FLT-M-08", "LY315", [flt("ELY3151", "LY3151"), flt("ELY315", "LY315")], "ELY315", "ambiguous", "4 ספרות מול 3")


def match_iata_digit():  # IATA עם ספרה (U2 = easyJet)
    fr = FakeFR(by_airline={"EZY": [flt("EZY123", "U2123")]}, global_list=[])  # הטיסה רק בשאילתה לפי חברה
    d = route("U20123", fr)  # המשתמש מקליד עם אפס מוביל
    return d | {"fr_calls": fr.calls}, d["callsign"] == "EZY123"  # צפוי: נמצאת


C.T("B2-FLT-M-09", P_M, "קוד IATA עם ספרה", "boundary", "flight=U20123; EZY: [EZY123 / U2123]; רשימה גלובלית ריקה", "200 callsign=EZY123",
    match_iata_digit, C.src("flight_server.py", "prefix_match = re.match(r'^([A-Z]{2,4})', flight_number)"),
    "הקידומת U2 לא נתפסת ב-^[A-Z]{2,4}, ולכן לא מתבצעת שאילתה לפי חברה")


def via_search():  # fallback של search()
    fr = FakeFR(by_airline={}, global_list=[], search={"live": [{"label": "ELY77 TLV-LHR", "id": "abc"}]})  # רק בחיפוש
    d = route("LY77", fr)  # LY77 מוכל ב-ELY77
    return d, d["status"] == 200 and (d["callsign"] or "").startswith("ELY77")  # נמצא


C.T("B2-FLT-M-10", P_M, "fallback של search", "valid", "רשימות ריקות; search מחזיר label 'ELY77 TLV-LHR'", "200 callsign מתחיל ב-ELY77",
    via_search, C.src("flight_server.py", "if flight_number in label and fid:"))

# ── נקודות קצה ──
C.T("B2-FLT-EP-01", P_EP, "פרמטר חסר", "invalid", "/flight_route בלי flight", "400",
    lambda: (lambda r: ({"status": r.status_code}, r.status_code == 400))(client.get("/flight_route")), C.src("flight_server.py", "def get_flight_route"))
C.T("B2-FLT-EP-02", P_EP, "קלט עוין", "invalid", "/flight_route?flight=<script>alert(1)</script>", "404 JSON (לא 500), application/json",
    lambda: (lambda r: ({"status": r.status_code, "ctype": r.content_type}, r.status_code == 404 and "json" in r.content_type))(
        (setattr(fs, "fr_api", FakeFR()), client.get("/flight_route", query_string={"flight": "<script>alert(1)</script>"}))[1]),
    C.src("flight_server.py", "def get_flight_route"))
C.T("B2-FLT-EP-03", P_EP, "חיפוש קצר", "boundary", "/flight_search?q=L", "[] בלי פנייה ל-FR24",
    lambda: (lambda fr: (lambda r: ({"body": r.get_json(), "fr_calls": fr.calls}, r.get_json() == [] and not fr.calls))(
        (setattr(fs, "fr_api", fr), client.get("/flight_search?q=L"))[1]))(FakeFR()), C.src("flight_server.py", "def search_flights"))
C.T("B2-FLT-EP-04", P_EP, "חיפוש", "boundary", "/flight_search?q=LY כשיש 30 טיסות ELY", "עד 20 תוצאות",
    lambda: (lambda fr: (lambda r: ({"n": len(r.get_json())}, len(r.get_json()) == 20))(
        (setattr(fs, "fr_api", fr), client.get("/flight_search?q=LY"))[1]))(FakeFR(by_airline={"ELY": [flt(f"ELY{i}", f"LY{i}") for i in range(30)]})),
    C.src("flight_server.py", "][:20]"))
C.T("B2-FLT-EP-05", P_EP, "חיפוש", "boundary", "/flight_search?q=LY0 (אפס מוביל) כשיש ELY1..ELY29", "UNCLEAR: האם החיפוש צריך לנרמל אפסים מובילים כמו /flight_route?",
    lambda: (lambda fr: (lambda r: ({"n": len(r.get_json())}, True))(
        (setattr(fs, "fr_api", fr), client.get("/flight_search?q=LY0"))[1]))(FakeFR(by_airline={"ELY": [flt(f"ELY{i}", f"LY{i}") for i in range(1, 30)]})),
    C.src("flight_server.py", "if f.callsign and query in f.callsign.upper()"))
C.done("t6_flight")  # סיכום
