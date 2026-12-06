# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""B2 / קובץ 5: סיווג NOTAM (notam_categories), פרסור (notam_drones) עם HTML סינתטי, ומילון ICAO (icao_glossary).
החלטה D-M8: צורת רבים שלא נתפסת, ופריט שנזרק בלי ספירה, נרשמים כישלון. בלי רשת: requests.Session מזויף."""
import time  # גיל המטמון

import _b2_common as C  # התשתית המשותפת

import requests  # noqa: E402  # החריגות
import notam_categories as nc  # noqa: E402  # הסיווג
import notam_drones as nd  # noqa: E402  # הפרסור
import icao_glossary as ig  # noqa: E402  # המילון

nd._MORE_INFO_DELAY_SEC = 0  # בלי השהיה בין בקשות ההרחבה (מוק)
P_CAT, P_PARSE, P_GL = "סיווג NOTAM (classify_notam)", "פרסור NOTAM (notam_drones)", "מילון ICAO (render_hebrew_gloss)"  # שמות תהליכים
S_CAT = C.src("notam_categories.py", "def classify_notam")  # מיקום

# ── 14.1: סיווג ──
CASES = [  # (id, טקסט, צפוי (רשימה או UNCLEAR), סוג, הערה)
    ("01", "UAS ACT WILL TAKE PLACE", ["uas"], "valid", ""),
    ("02", "UAV PROHIBITED AREA", ["prohibited", "uas"], "valid", "מרובה תוויות, הסדר לפי הרשימה"),
    ("03", "CRANE WI CTR LLBG", ["airport_control", "restricted"], "valid", "restricted משתמע מ-airport_control"),
    ("04", "ATZ ACTIVE", ["airport_control", "restricted"], "valid", ""),
    ("05", "HELIPAD CLSD", "UNCLEAR: האם פיקוח מנחת (heliport_control) צריך לגרור גם restricted, כמו CTR/ATZ? הקוד: לא", "ambiguous",
     "אסימטריה מול airport_control (notam_categories.py:42-47)"),
    ("06", "DANGEROUS GOODS", [], "boundary", "גבול מילה: DANGEROUS אינו DANGER"),
    ("07", "UAVS ACT", ["uas"], "boundary", "D-M8: צורת רבים"),
    ("08", "HELICOPTERS ACTIVITY", ["helicopter"], "boundary", "D-M8: צורת רבים"),
    ("09", "AIRPORTS CLSD", ["airport_control", "restricted"], "boundary", "D-M8: צורת רבים"),
    ("10", "HELIPADS CLSD", ["heliport_control"], "boundary", "D-M8: צורת רבים"),
    ("11", "AIRSPACE RESTRICTION ACT", ["restricted"], "boundary", "נגזרת (לא רבים); לפי המשמעות 'הגבלה' = אזור מוגבל"),
    ("12", "SEAPORT", [], "boundary", "גבול מילה"),
    ("13", "uas", ["uas"], "valid", "אותיות קטנות"),
    ("14", "", [], "boundary", "ריק"),
    ("15", "AD CLSD", ["airport_control", "restricted"], "invalid", "קיצור ICAO נפוץ ל-Aerodrome (מחוץ להיקף המפורש של D-M8)"),
    ("16", "LLR27 ACT", ["restricted"], "invalid", "שם אזור מוגבל ישראלי (LLR..)"),
    ("17", "RPAS FLT", ["uas"], "invalid", "RPAS = כטב\"ם בטרמינולוגיית ICAO"),
    ("18", "UAS/UAV ACT", ["uas"], "valid", "לוכסן הוא גבול מילה"),
    ("19", "HELICOPTER HELIPORT", ["heliport_control", "helicopter"], "valid", "חפיפה מכוונת"),
    ("20", "RESTRICTED AREA LLR27 WI CTR", ["restricted", "airport_control"], "valid", "restricted פעם אחת בלבד (בלי כפילות)"),
]
for cid, text, want, kind, note in CASES:  # בדיקה לכל טקסט
    C.T(f"B2-NOTAM-CAT-{cid}", P_CAT, "קטגוריית NOTAM", kind, repr(text), want,
        lambda text=text, want=want: (lambda got: (got, got == want if isinstance(want, list) else True))(nc.classify_notam(text)), S_CAT, note)

# ── 14.2: פענוח קואורדינטות וגיאומטריה ──
S_COORD = C.src("notam_drones.py", "def _coord_to_latlon")  # מיקום
S_GEOM = C.src("notam_drones.py", "def _extract_geometry")  # מיקום
S_Q = C.src("notam_drones.py", "def _geometry_from_q_line")  # מיקום
S_ALT = C.src("notam_drones.py", "def _extract_altitude_text")  # מיקום
J = (31 + 46 / 60 + 43 / 3600, 35 + 5 / 60 + 39 / 3600)  # 314643N0350539E


def near(a, b, eps=1e-6):  # השוואת זוגות קואורדינטות
    return a is not None and b is not None and all(abs(x - y) < eps for x, y in zip(a, b))  # קרוב מספיק


for i, (s, want, kind) in enumerate([("314643N0350539E", J, "valid"), ("N314643E0350539", J, "valid"),
                                     ("315907.32N0345601.24E", (31 + 59 / 60 + 7.32 / 3600, 34 + 56 / 60 + 1.24 / 3600), "valid"),
                                     ("314643S0350539W", (-J[0], -J[1]), "valid"), ("31464N0350539E", None, "invalid"),
                                     ("", None, "invalid")], 1):  # מקרי קואורדינטות
    C.T(f"B2-NOTAM-COORD-{i:02d}", P_PARSE, "קואורדינטה", kind, repr(s), repr(want),
        lambda s=s, want=want: (lambda got: (got, near(got, want) if want else got is None))(nd._coord_to_latlon(s)), S_COORD)

PSN = "314643N0350539E"  # מרכז לדוגמה


def circ(text, r):  # מעגל ברדיוס r מטרים
    g = nd._extract_geometry(text)  # החילוץ
    return g, bool(g) and g["type"] == "circle" and abs(g["radius_m"] - r) < 1e-6 and g["source"] == "text"  # השוואה


C.T("B2-NOTAM-GEOM-01", P_PARSE, "מעגל", "valid", f"0.3NM RADIUS CENTERED ON PSN {PSN}", "circle 555.6 מ'", lambda: circ(f"0.3NM RADIUS CENTERED ON PSN {PSN}", 555.6), S_GEOM)
C.T("B2-NOTAM-GEOM-02", P_PARSE, "מעגל", "valid", f"2KM RADIUS CENTERED ON PSN {PSN}", "circle 2000 מ'", lambda: circ(f"2KM RADIUS CENTERED ON PSN {PSN}", 2000), S_GEOM)
C.T("B2-NOTAM-GEOM-03", P_PARSE, "מעגל", "valid", f"500M RADIUS CENTERED ON PSN {PSN}", "circle 500 מ'", lambda: circ(f"500M RADIUS CENTERED ON PSN {PSN}", 500), S_GEOM)
C.T("B2-NOTAM-GEOM-04", P_PARSE, "מעגל ברדיוס 0", "ambiguous", f"0NM RADIUS CENTERED ON PSN {PSN}",
    "UNCLEAR: מעגל ברדיוס 0 לא נראה במפה. האם להציג אותו כנקודה, או לדלג (כמו רדיוס 000 בשורת Q)?",
    lambda: (lambda g: (g, True))(nd._extract_geometry(f"0NM RADIUS CENTERED ON PSN {PSN}")), S_GEOM)
C.T("B2-NOTAM-GEOM-05", P_PARSE, "חצי מעגל", "boundary", f"1NM RADIUS SEMI-CIRCLE TO THE EAST CENTERED ON PSN {PSN} (4 מילים)", "circle 1852 מ'",
    lambda: circ(f"1NM RADIUS SEMI-CIRCLE TO THE EAST CENTERED ON PSN {PSN}", 1852), S_GEOM)
C.T("B2-NOTAM-GEOM-06", P_PARSE, "חצי מעגל", "boundary", f"1NM RADIUS SEMI-CIRCLE TO THE NORTH EAST CENTERED ON PSN {PSN} (5 מילים)",
    "UNCLEAR: עם 5 מילים הקוד לא מזהה מעגל (תקרה של 4). האם זה מכוון, או שצריך לאפשר יותר?",
    lambda: (lambda g: (g, True))(nd._extract_geometry(f"1NM RADIUS SEMI-CIRCLE TO THE NORTH EAST CENTERED ON PSN {PSN}")), S_GEOM)
C.T("B2-NOTAM-GEOM-07", P_PARSE, "פוליגון", "boundary", "2 קואורדינטות", "None (אין פוליגון בפחות מ-3)",
    lambda: (lambda g: (g, g is None))(nd._extract_geometry("BTN 314643N0350539E AND 314700N0350600E")), S_GEOM)
C.T("B2-NOTAM-GEOM-08", P_PARSE, "פוליגון", "boundary", "3 קואורדינטות", "polygon עם 3 נקודות",
    lambda: (lambda g: (g, bool(g) and g["type"] == "polygon" and len(g["points"]) == 3))(
        nd._extract_geometry("AREA 314643N0350539E 314700N0350600E N314800E0350700")), S_GEOM)
C.T("B2-NOTAM-Q-01", P_PARSE, "שורת Q", "valid", "Q) LLLL/QWULW/IV/BO/W/000/014/3143N03450E002", "circle 3704 מ', source=q_line_approx",
    lambda: (lambda g: (g, bool(g) and abs(g["radius_m"] - 3704) < 1e-6 and g["source"] == "q_line_approx"))(
        nd._geometry_from_q_line("Q) LLLL/QWULW/IV/BO/W/000/014/3143N03450E002")), S_Q)
C.T("B2-NOTAM-Q-02", P_PARSE, "שורת Q", "boundary", "רדיוס 000", "None", lambda: (lambda g: (g, g is None))(nd._geometry_from_q_line("Q) LLLL/QWULW/IV/BO/W/000/014/3143N03450E000")), S_Q)
C.T("B2-NOTAM-Q-03", P_PARSE, "שורת Q", "invalid", "בלי Q)", "None", lambda: (lambda g: (g, g is None))(nd._geometry_from_q_line("E) UAS ACT")), S_Q)
for i, (text, want, kind, note) in enumerate([("CLSD FM GND UP TO 400FT AGL.", "FM GND UP TO 400FT AGL", "valid", ""),
                                              ("FM 1,000 FT UP TO 2000FT", "FM 1,000 FT UP TO 2000FT", "valid", ""),
                                              ("SFC-400FT", "SFC-400FT", "invalid", "פורמט גובה נפוץ ב-NOTAM שאינו נתפס"),
                                              ("UP TO 400FT AGL", "UP TO 400FT AGL", "invalid", "בלי FM"),
                                              ("NO ALT", "", "valid", "")], 1):  # משפטי גובה
    C.T(f"B2-NOTAM-ALT-{i:02d}", P_PARSE, "משפט גובה", kind, repr(text), repr(want),
        lambda text=text, want=want: (lambda got: (got, got == want))(nd._extract_altitude_text(text)), S_ALT, note)


# ── 14.2: _parse_notam_blocks ו-_fetch_and_parse עם HTML סינתטי ──
def block(num, nid, texts, icao="LLLL"):  # בלוק NOTAM אחד בתבנית הדף
    tds = "".join(f'<td class="MsgText">{t}</td>' for t in texts)  # שורות הטקסט
    idcell = f'<td class="NotamID">{nid}</td>' if nid else ""  # תא מזהה (אופציונלי)
    return f'<div id="divMainInfo_{num}"><table><tr>{idcell}<td class="Location">{icao}</td>{tds}</tr></table></div>'  # הבלוק


def parse_blocks():  # בלוק בלי מזהה מדולג, כמה MsgText מתחברים ברווח
    html = "<html>" + block(1, "C1/26", ["UAS ACT", "FM GND"]) + block(2, None, ["UAS X"]) + "</html>"  # שני בלוקים
    got = nd._parse_notam_blocks(html)  # הפרסור
    return got, len(got) == 1 and got[0]["text"] == "UAS ACT FM GND"  # אחד, טקסט מחובר


C.T("B2-NOTAM-BLK-01", P_PARSE, "פירוק בלוקים", "invalid", "בלוק תקין + בלוק בלי NotamID", "בלוק אחד, טקסט 'UAS ACT FM GND'",
    parse_blocks, C.src("notam_drones.py", "def _parse_notam_blocks"))

# דף סינתטי: (מספר, מזהה, טקסט מקוצר, טקסט מורחב או None)
PAGE = [
    (101, "C101/26", f"UAS ACT WILL TAKE PLACE 0.5NM RADIUS CENTERED ON PSN {PSN}", None),  # רגיל
    (102, "C102/26", f"HELICOPTERS ACTIVITY 1NM RADIUS CENTERED ON PSN {PSN}", None),  # רבים
    (103, "C103/26", f"UAVS FLYING 1NM RADIUS CENTERED ON PSN {PSN}", None),  # רבים
    (104, "C104/26", "RWY 12/30 CLSD FOR MAINT", None),  # לא תואם אף קטגוריה
    (105, "C105/26", "CRANE ERECTED", f"CRANE ERECTED. UAS ACT 0.3NM RADIUS CENTERED ON PSN {PSN}"),  # מילת המפתח רק בהרחבה
    (106, "C106/26", "PROHIBITED AREA ACT", None),  # תואם, בלי גיאומטריה
    (107, "C107/26", "TWY B CLSD", None),  # לא תואם
]
POSTS = []  # בקשות ההרחבה שנשלחו


class FakeSession:  # requests.Session מזויף לדף ה-NOTAM
    def get(self, url, headers=None, timeout=None):  # הדף הראשי
        html = '<input id="__VIEWSTATE" value="vs"/>' + "".join(block(n, i, [t]) for n, i, t, _ in PAGE)  # כל הבלוקים
        return C.FakeResponse(200, None, text=html, url=url)  # התשובה

    def post(self, url, data=None, headers=None, timeout=None):  # בקשת "הרחבה"
        num = int(data["hidMsgNum"])  # איזו רשומה
        POSTS.append(num)  # תיעוד
        exp = {n: e for n, _, _, e in PAGE}.get(num)  # הטקסט המורחב
        body = f"1|x|f_buildMoreMsgInfo('<Msg a=\"1\"><MsgText>{exp}</MsgText></Msg>')|" if exp else "0|empty|"  # delta מזויף
        return C.FakeResponse(200, None, text=body, url=url)  # התשובה


nd.requests.Session = FakeSession  # החלפה (אותו מודול requests)
RES = {}  # תוצאת הפרסור, פעם אחת


def run_page():  # מריץ את _fetch_and_parse פעם אחת
    if not RES:  # עוד לא רץ
        zones, text_only = nd._fetch_and_parse()  # הפרסור
        RES.update(zones={z["id"]: z for z in zones}, text_only=text_only)  # שמירה
    return RES  # התוצאה


S_FP = C.src("notam_drones.py", "def _fetch_and_parse")  # מיקום
S_DROP = C.src("notam_drones.py", "continue  # לא תואם אף קטגוריה")  # מיקום הזריקה
C.T("B2-NOTAM-PG-01", P_PARSE, "NOTAM רגיל", "valid", "UAS ACT ... 0.5NM RADIUS ...", "zone עם categories=['uas'] ו-circle",
    lambda: (lambda z: ({"categories": z and z["categories"], "geom": z and z["geometry"]["type"]}, bool(z) and z["categories"] == ["uas"]))(
        run_page()["zones"].get("C101/26")), S_FP)
C.T("B2-NOTAM-PG-02", P_PARSE, "צורת רבים (D-M8)", "boundary", "HELICOPTERS ACTIVITY ... RADIUS ...", "zone עם helicopter",
    lambda: (lambda z: ({"in_layer": bool(z), "categories": z and z["categories"]}, bool(z) and "helicopter" in z["categories"]))(
        run_page()["zones"].get("C102/26")), S_DROP, "D-M8")
C.T("B2-NOTAM-PG-03", P_PARSE, "צורת רבים (D-M8)", "boundary", "UAVS FLYING ... RADIUS ...", "zone עם uas",
    lambda: (lambda z: ({"in_layer": bool(z), "categories": z and z["categories"]}, bool(z) and "uas" in z["categories"]))(
        run_page()["zones"].get("C103/26")), S_DROP, "D-M8")


def unmatched_counted():  # D-M8: פריטים שלא סווגו נספרים
    r = run_page()  # התוצאה
    zones_ids = set(r["zones"])  # מה נכנס לשכבה
    # הפונקציה מחזירה רק (zones, text_only_count) — אין שום שדה שסופר את מה שנזרק; get_uas_notams מחזיר אותו מבנה
    has_counter = False  # אין מונה כזה בממשק
    return {"zones": sorted(zones_ids), "text_only_count": r["text_only"], "return_fields": ["zones", "text_only_count"],
            "unclassified_counter": has_counter}, has_counter  # נדרש מונה


C.T("B2-NOTAM-PG-04", P_PARSE, "פריט שלא סווג (D-M8)", "invalid", "דף עם 7 NOTAM, מהם 2 שלא מתאימים לאף קטגוריה (RWY, TWY) ו-2 צורות רבים",
    "מספר הפריטים שנזרקו נספר ומוחזר (או נרשם בלוג)", unmatched_counted, S_DROP, "D-M8")
C.T("B2-NOTAM-PG-05", P_PARSE, "מילת מפתח רק בטקסט המלא", "boundary", "מקוצר: 'CRANE ERECTED'; מורחב: '... UAS ACT 0.3NM RADIUS ...'",
    "zone עם uas (הסיווג לפי הטקסט המלא)",
    lambda: (lambda z: ({"in_layer": bool(z), "expanded_requested": 105 in POSTS}, bool(z)))(run_page()["zones"].get("C105/26")),
    C.src("notam_drones.py", "categories = classify_notam(n[\"text\"])"))
C.T("B2-NOTAM-PG-06", P_PARSE, "תואם בלי גיאומטריה", "valid", "PROHIBITED AREA ACT (בלי קואורדינטות ובלי Q)", "לא בשכבה, נספר ב-text_only_count=1",
    lambda: (lambda r: ({"in_layer": "C106/26" in r["zones"], "text_only_count": r["text_only"]}, "C106/26" not in r["zones"] and r["text_only"] == 1))(run_page()),
    C.src("notam_drones.py", "text_only_count += 1"))
C.T("B2-NOTAM-PG-07", P_PARSE, "בקשות הרחבה", "valid", "7 NOTAM, 3 תואמים", "בקשת הרחבה רק לתואמים (לא לכולם)",
    lambda: (lambda r: (sorted(POSTS), set(POSTS) <= {101, 106}))(run_page()), S_FP,
    "צפוי: 101 ו-106 בלבד (102/103/105 נזרקים לפני ההרחבה)")

# ── מטמון get_uas_notams ──
S_CACHE = C.src("notam_drones.py", "def get_uas_notams")  # מיקום
CALLS = []  # קריאות לשליפה


def fake_fetch():  # שליפה מזויפת
    CALLS.append(time.time())  # תיעוד
    return [{"id": "Z"}], 0  # תוצאה


def fail_fetch():  # שליפה שנכשלת
    raise requests.exceptions.ConnectionError("down")  # כשל רשת


def cache_case(age, force=False, fetch=fake_fetch):  # מטמון בגיל נתון
    nd._fetch_and_parse = fetch  # החלפה
    nd._cache.update(zones=[{"id": "OLD"}], text_only_count=0, fetched_at=time.time() - age, error=None)  # מטמון
    CALLS.clear()  # איפוס
    out = nd.get_uas_notams(force_refresh=force)  # הקריאה
    return out, len(CALLS)  # תוצאה ומספר שליפות


C.T("B2-NOTAM-CACHE-01", P_PARSE, "מטמון 20 דקות", "boundary", "גיל 1199 שנ'", "מהמטמון (בלי שליפה)",
    lambda: (lambda o, n: ({"fetches": n, "zones": o[0]}, n == 0))(*cache_case(1199)), S_CACHE)
C.T("B2-NOTAM-CACHE-02", P_PARSE, "מטמון 20 דקות", "boundary", "גיל 1200 שנ'", "שליפה חדשה",
    lambda: (lambda o, n: ({"fetches": n}, n == 1))(*cache_case(1200)), S_CACHE)
C.T("B2-NOTAM-CACHE-03", P_PARSE, "מטמון 20 דקות", "valid", "גיל 10 שנ' עם force_refresh", "שליפה חדשה",
    lambda: (lambda o, n: ({"fetches": n}, n == 1))(*cache_case(10, force=True)), S_CACHE)
C.T("B2-NOTAM-CACHE-04", P_PARSE, "כשל רשת", "invalid", "ConnectionError, מטמון ישן קיים", "המטמון הישן + error לא ריק",
    lambda: (lambda o, n: ({"zones": o[0], "error": o[3]}, o[0] == [{"id": "OLD"}] and bool(o[3])))(*cache_case(5000, fetch=fail_fetch)), S_CACHE)


def html_error():  # שגיאה שאינה רשת בפרסור (למשל IndexError) — האם הנתיב קורס
    def bad():  # פרסור שזורק
        raise ValueError("unexpected page format")  # שגיאה שאינה RequestException
    try:
        o, n = cache_case(5000, fetch=bad)  # הקריאה
        return {"zones": o[0], "error": o[3]}, bool(o[3])  # מטמון ישן + שגיאה
    except Exception as e:  # קריסה
        return f"EXCEPTION {type(e).__name__}: {e}", False  # ה-endpoint יחזיר 500


C.T("B2-NOTAM-CACHE-05", P_PARSE, "כשל פרסור", "invalid", "_fetch_and_parse זורק ValueError (דף בפורמט לא צפוי)", "המטמון הישן + error, בלי קריסה",
    html_error, S_CACHE)

# ── 14.3: מילון ICAO ──
S_GL = C.src("icao_glossary.py", "def render_hebrew_gloss")  # מיקום
GL = [  # (id, קלט, בדיקה, תיאור הצפוי, סוג, הערה)
    ("01", "UAS ACT CLSD FM GND UP TO 400FT", lambda g: "עד" in g and "UP TO" not in g, "'UP TO' מתורגם כביטוי אחד ל'עד'", "valid", ""),
    ("02", "UP TO 400FT", lambda g: "400 רגל" in g or "400רגל" in g, "400FT מתורגם ('400 רגל')", "boundary", "אין גבול מילה בין ספרה לאות"),
    ("03", "0.3NM RADIUS CENTERED ON PSN", lambda g: "רדיוס מרכזו ב" in g and "CENTERED" not in g, "'RADIUS CENTERED ON' כביטוי אחד", "valid", ""),
    ("04", "u/s", lambda g: g == "לא תקין", "'לא תקין'", "valid", "אותיות קטנות"),
    ("05", "", lambda g: g == "", "''", "boundary", ""),
    ("06", None, lambda g: g == "", "'' (None)", "invalid", ""),
    ("07", "0.3NM", lambda g: "מייל ימי" in g, "NM מתורגם ('מייל ימי')", "boundary", "אין גבול מילה בין ספרה לאות"),
    ("08", "CLSD 30 MIN", lambda g: "מינימום" not in g, "MIN בהקשר זמן אינו 'מינימום'", "ambiguous", "ב-NOTAM, MIN אחרי מספר הוא בדרך כלל דקות"),
    ("09", "PASS", lambda g: g == "PASS", "ללא שינוי (SS בתוך מילה לא מתורגם)", "boundary", ""),
    ("10", "FM SR TIL SS", lambda g: "זריחה" in g and "שקיעה" in g, "'החל מ זריחה עד שקיעה'", "valid", ""),
]
for gid, text, chk, desc, kind, note in GL:  # בדיקה לכל קלט
    C.T(f"B2-GLOSS-{gid}", P_GL, "תרגום מקוצרים", kind, repr(text), desc,
        lambda text=text, chk=chk: (lambda g: (g, chk(g)))(ig.render_hebrew_gloss(text)), S_GL, note)
C.done("t5_notam")  # סיכום
