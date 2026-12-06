# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""תשתית משותפת לבדיקות B2 (שרתים ואבטחה) של מדריך ההפעלה, שלב 3.

- חוסמת רשת בכל תהליך בדיקה (socket זורק OSError, ו-requests זורק ConnectionError).
- מנטרלת את load_dotenv, כדי שאף קובץ .env לא ייקרא.
- מייבאת קוד רק מהעותק המבודד ($ISO), לעולם לא מהריפו האמיתי.
- רושמת כל תוצאה מיד לקובץ ה-JSON המשותף (שמירה מצטברת).
"""
import json  # קריאה וכתיבה של קובץ התוצאות
import os  # משתני סביבה ונתיבים
import socket  # חסימת רשת ברמת ה-socket
import sys  # הוספת העותק המבודד לנתיב הייבוא
import traceback  # תיעוד חריגות לא צפויות בבדיקה

HERE = os.path.dirname(os.path.abspath(__file__))  # תיקיית הבדיקות של B2
RESULTS = os.path.normpath(os.path.join(HERE, "..", "results", "B2_servers_security.json"))  # קובץ התוצאות המשותף
ISO = os.environ.get("ISO")  # העותק המבודד, מוגדר ב-iso_env.sh
if not ISO or not os.path.isdir(ISO):  # בלי העותק המבודד אסור להריץ
    raise SystemExit("ISO לא מוגדר: הרץ קודם source docs/manual/tests/iso_env.sh")  # עצירה מפורשת
ISO = os.path.normpath(ISO)  # נרמול הנתיב
if os.path.normcase(os.getcwd()) != os.path.normcase(ISO):  # הבדיקות כותבות לוג יחסי לתיקייה הנוכחית
    os.chdir(ISO)  # ה-cwd חייב להיות העותק המבודד (app_combined.log נכתב שם)
sys.path.insert(0, ISO)  # העותק המבודד ראשון בנתיב הייבוא
sys.stdout.reconfigure(encoding="utf-8", errors="replace")  # פלט עברית תקין

# ── ניקוי סביבה: אין טוקן, אין מפתחות, אין מקורות CORS נוספים ──
for _v in ("MAPS_GUI_APP_TOKEN", "MAPS_GUI_CORS_ORIGINS", "OPENWEATHER_API_KEY", "GOOGLE_API_KEY",
           "FR24_TOKEN", "FR24_USER", "FR24_PASS", "ANOTHER_API_KEY"):  # כל המשתנים שעלולים להגיע מהמחשב
    os.environ.pop(_v, None)  # מוחקים מהתהליך הזה בלבד
os.environ["MAPS_GUI_DEM"] = "off"  # בלי הורדת משבצות SRTM

# ── חסימת רשת ──
NET_ATTEMPTS = []  # כל ניסיון רשת שנחסם, לבדיקה שלא היה כזה


def _blocked(*args, **kwargs):  # מחליף את פונקציות החיבור
    NET_ATTEMPTS.append(repr(args)[:200])  # תיעוד הניסיון
    raise OSError("B2 test: network blocked")  # OSError, כמו כשל רשת אמיתי (לפי הנחיית התיאום)


socket.socket.connect = _blocked  # חיבור TCP
socket.socket.connect_ex = _blocked  # חיבור TCP בלי חריגה
socket.create_connection = _blocked  # עטיפה של connect
socket.getaddrinfo = _blocked  # פענוח שמות (DNS)

import dotenv  # noqa: E402  # חבילת dotenv שבסביבה
dotenv.load_dotenv = lambda *a, **k: False  # לא נטען שום .env
import requests  # noqa: E402  # מוקים לכל קריאת HTTP


def _requests_blocked(self, method, url, *args, **kwargs):  # ברירת המחדל: כל בקשת HTTP נחסמת
    NET_ATTEMPTS.append(f"requests {method} {url}"[:200])  # תיעוד
    raise requests.exceptions.ConnectionError(f"B2 test: HTTP blocked ({url})")  # כמו כשל רשת


requests.Session.request = _requests_blocked  # כל requests.get/post עוברים כאן


class FakeResponse:  # תשובת HTTP מזויפת
    def __init__(self, status=200, payload=None, headers=None, text=None, url="https://fake.example/"):  # שדות התשובה
        self.status_code = status  # קוד HTTP
        self._payload = payload  # גוף JSON
        self.headers = headers or {}  # כותרות
        self.text = text if text is not None else (json.dumps(payload) if payload is not None else "")  # גוף טקסט
        self.url = url  # הכתובת (requests שם אותה בהודעת השגיאה)

    def json(self):  # פענוח JSON
        if self._payload is None:  # אין JSON
            raise ValueError("no json")  # כמו requests
        return self._payload  # הגוף

    def raise_for_status(self):  # כמו requests
        if self.status_code >= 400:  # שגיאה
            raise requests.exceptions.HTTPError(f"{self.status_code} Client Error: for url: {self.url}", response=self)  # אותו נוסח


def src(fname, needle):  # מיקום בקוד: "file:line" לפי מחרוזת ייחודית בעותק המבודד
    try:
        with open(os.path.join(ISO, fname), encoding="utf-8") as f:  # קובץ המקור
            for i, line in enumerate(f, 1):  # מעבר על השורות
                if needle in line:  # נמצא
                    return f"{fname}:{i}"  # המיקום
    except OSError:
        pass  # קובץ חסר
    return fname  # לא נמצא: רק שם הקובץ


def _short(v, n=600):  # ייצוג קצר לערך בתוצאות
    s = v if isinstance(v, str) else json.dumps(v, ensure_ascii=False, default=str)  # מחרוזת
    return s if len(s) <= n else s[:n] + f"…(+{len(s) - n})"  # חיתוך


def _save(entry):  # שמירה מצטברת: מחליף רשומה עם אותו id
    os.makedirs(os.path.dirname(RESULTS), exist_ok=True)  # תיקיית התוצאות
    data = []  # תוכן קיים
    if os.path.exists(RESULTS):  # יש כבר תוצאות
        try:
            with open(RESULTS, encoding="utf-8") as f:  # קריאה
                data = json.load(f)  # הרשימה
        except (OSError, ValueError):
            data = []  # קובץ פגום: מתחילים מחדש
    data = [d for d in data if d.get("id") != entry["id"]]  # הסרת גרסה קודמת של אותה בדיקה
    data.append(entry)  # הוספה
    data.sort(key=lambda d: d["id"])  # סדר יציב
    tmp = RESULTS + ".tmp"  # כתיבה אטומית
    with open(tmp, "w", encoding="utf-8") as f:  # קובץ זמני
        json.dump(data, f, ensure_ascii=False, indent=1)  # התוכן
    import time  # ניסיון חוזר כש-Windows נועל את הקובץ לרגע (אנטי-וירוס/עורך)
    for attempt in range(20):  # עד כ-4 שניות
        try:
            os.replace(tmp, RESULTS)  # החלפה
            return  # הצליח
        except PermissionError:
            time.sleep(0.2)  # המתנה קצרה ונסיון נוסף
    os.replace(tmp, RESULTS)  # ניסיון אחרון: אם נכשל, החריגה תוצג


COUNTS = {"pass": 0, "fail": 0, "unclear": 0, "not_run": 0}  # ספירה לתהליך הנוכחי


def T(id, process, category, kind, input, expected, fn, source="", note=""):
    """בדיקה אחת. expected נכתב לפני ההרצה. fn() מחזירה (actual, ok) או (actual, ok, note_extra).
    expected שמתחיל ב-UNCLEAR נותן verdict=unclear בכל מקרה. חריגה לא צפויה נרשמת fail עם הסבר."""
    try:
        out = fn()  # הרצת הבדיקה
        actual, ok = out[0], out[1]  # התוצאה והאם תואמת
        extra = out[2] if len(out) > 2 else ""  # הערה נוספת מהבדיקה
        verdict = "pass" if ok else "fail"  # השוואה
    except NotRun as e:  # הבדיקה לא יכלה לרוץ
        actual, verdict, extra = f"NOT RUN: {e}", "not_run", ""  # סימון
    except Exception as e:  # חריגה שלא נתפסה בתוך הבדיקה
        actual = f"UNEXPECTED EXCEPTION: {type(e).__name__}: {e}"  # תיאור
        verdict = "fail"  # נרשם ככישלון, נבדק ידנית בסיכום
        extra = "traceback: " + traceback.format_exc().strip().splitlines()[-1]  # השורה האחרונה
    if isinstance(expected, str) and expected.startswith("UNCLEAR"):  # משמעות לא ברורה
        verdict = "unclear" if verdict != "not_run" else verdict  # לא מנחשים
    if verdict == "fail":  # מקור שורש הבעיה, אם אותר אחרי בדיקת ערכי הביניים
        from _b2_sources import SOURCES  # המפה
        if id in SOURCES:  # יש מיקום מדויק
            source, why = SOURCES[id]  # המקור וההסבר
            extra = "; ".join(x for x in (extra, "סיבה: " + why) if x)  # מוסיף להערה
    entry = {"id": id, "process": process, "category": category, "kind": kind, "input": _short(input),
             "expected": _short(expected), "actual": _short(actual), "verdict": verdict, "source": source,
             "note": "; ".join(x for x in (note, extra) if x)}  # הרשומה במבנה שנקבע בהנחיה
    _save(entry)  # שמירה מיד
    COUNTS[verdict] += 1  # ספירה
    print(f"[{verdict.upper():7}] {id} {process} / {category}: {_short(actual, 160)}")  # פלט קונסולה
    return entry  # למקרה שצריך


class NotRun(Exception):  # בדיקה שלא ניתן להריץ (עם סיבה)
    pass


def done(name):  # סיכום בסוף כל קובץ בדיקות
    print(f"== {name}: {COUNTS} | network attempts blocked: {len(NET_ATTEMPTS)}")  # שורת סיכום
    for a in NET_ATTEMPTS[:10]:  # הניסיונות הראשונים, לאבחון
        print("   net:", a)  # שורה לכל ניסיון
