# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
b1_common — תשתית משותפת לבדיקות B1 (מנועי האלגוריתמיקה, שלב 3 של מדריך ההפעלה).
מכין את הסביבה המבודדת (ISO ראשון ב-sys.path, תיקיית עבודה = ISO), חוסם רשת, ורושם תוצאות
לקובץ JSON לכל קבוצה מיד אחרי כל בדיקה (שמירה מצטברת — הרצה שנקטעה לא מאבדת תוצאות).
"""

import json  # כתיבת קובצי התוצאות
import math  # nextafter לחיפוש ערך גבול מדויק
import os  # נתיבים ומשתני סביבה
import socket  # חסימת רשת
import sys  # sys.path
import traceback  # תיעוד חריגות לא צפויות

ISO = os.environ.get("ISO")  # העותק המבודד (מוגדר ב-iso_env.sh)
if not ISO or not os.path.isdir(ISO):  # בלי סביבה מבודדת לא מריצים כלום
    raise SystemExit("ISO לא מוגדר — יש להריץ קודם: source docs/manual/tests/iso_env.sh")  # עצירה ברורה
sys.path.insert(0, ISO)  # ISO ראשון — כל הייבואים מהעותק המבודד, לא מהריפו
os.chdir(ISO)  # תיקיית העבודה = העותק המבודד (לוגים וקבצים יחסיים נכתבים שם)
os.environ["MAPS_GUI_DEM"] = "off"  # ברירת מחדל: בלי משבצות SRTM (בדיקות srtm מפעילות במפורש)
os.environ.pop("MAPS_GUI_APP_TOKEN", None)  # בלי טוקן הפעלה — Flask test client לא צריך אותו

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")  # תוצאות ביניים לכל קבוצה
os.makedirs(OUT_DIR, exist_ok=True)  # יצירת התיקייה אם חסרה


# ─────────────── חסימת רשת ───────────────
class NetworkBlocked(OSError):  # OSError — כדי שקוד שתופס כשלי רשת יתנהג כמו בלי חיבור
    pass  # אין תוכן נוסף


def _blocked(*_a, **_k):  # כל ניסיון התחברות נכשל
    raise NetworkBlocked("network blocked in B1 tests")  # הודעה מזוהה


socket.socket.connect = _blocked  # חסימת חיבור socket
socket.socket.connect_ex = _blocked  # גם הגרסה שמחזירה קוד
socket.create_connection = _blocked  # חסימת create_connection
try:  # requests קיים ב-venv — חוסמים גם אותו ברמת ה-API
    import requests  # הספרייה
    def _req_blocked(*_a, **_k):  # כל בקשת HTTP
        raise requests.exceptions.ConnectionError("network blocked in B1 tests")  # כמו ניתוק רשת אמיתי
    requests.get = _req_blocked  # GET
    requests.post = _req_blocked  # POST
    requests.Session.request = _req_blocked  # כל בקשה דרך Session
except ImportError:  # בלי requests — אין מה לחסום
    pass  # ממשיכים
import urllib.request  # urlopen של ספריית התקן (SRTM)
urllib.request.urlopen = _blocked  # חסימה


# ─────────────── רישום תוצאות ───────────────
class Recorder:
    """רושם בדיקות לקבוצה אחת; כותב את כל הקובץ מחדש אחרי כל בדיקה."""

    def __init__(self, group):  # group = שם הקבוצה (שם הקובץ)
        self.group = group  # נשמר
        self.path = os.path.join(OUT_DIR, f"{group}.json")  # קובץ הקבוצה
        self.items = []  # הרשומות

    def add(self, id, process, category, kind, input, expected, actual, ok=None, source="", note="", verdict=None):
        """ok: True/False לפי השוואה שנעשתה בקורא; None = השוואה ישירה expected == actual.
        expected שמתחיל ב-UNCLEAR → verdict=unclear. verdict מפורש גובר על הכול (למשל not_run)."""
        if verdict is None:  # לא נקבע מפורשות
            if isinstance(expected, str) and expected.startswith("UNCLEAR"):  # המשמעות לא ברורה
                verdict = "unclear"  # לא מנחשים
            else:  # השוואה
                good = (expected == actual) if ok is None else bool(ok)  # השוואה ישירה או לפי הקורא
                verdict = "pass" if good else "fail"  # הפסק
        rec = {"id": id, "process": process, "category": category, "kind": kind, "input": input,
               "expected": expected, "actual": actual, "verdict": verdict, "source": source, "note": note}  # הרשומה
        self.items.append(_jsonable(rec))  # לרשימה (ערכים שאפשר לכתוב ל-JSON)
        self.flush()  # שמירה מיידית
        print(f"[{verdict.upper():7}] {id} {category} | expected={_short(expected)} actual={_short(actual)}")  # פלט קונסולה
        return verdict  # לשימוש הקורא

    def flush(self):  # כתיבת הקובץ
        with open(self.path, "w", encoding="utf-8") as f:  # UTF-8 — הערות בעברית
            json.dump(self.items, f, ensure_ascii=False, indent=1)  # כל הרשומות


def _short(v, n=110):  # קיצור לתצוגה בקונסולה
    s = json.dumps(_jsonable(v), ensure_ascii=False)  # כמחרוזת
    return s if len(s) <= n else s[:n] + "…"  # חיתוך


def _jsonable(v):  # המרת ערכים לא סופיים ואובייקטים לייצוג שמתאים ל-JSON
    if isinstance(v, float):  # מספר עשרוני
        return v if math.isfinite(v) else repr(v)  # inf/nan כמחרוזת
    if isinstance(v, dict):  # מילון
        return {str(k): _jsonable(x) for k, x in v.items()}  # רקורסיה
    if isinstance(v, (list, tuple)):  # רשימה
        return [_jsonable(x) for x in v]  # רקורסיה
    if v is None or isinstance(v, (str, int, bool)):  # בסיסי
        return v  # כמו שהוא
    return repr(v)  # כל השאר כמחרוזת


def safe(fn, *a, **k):  # מריץ פונקציה ומחזיר את התוצאה, או "EXC: ..." אם נזרקה חריגה
    try:
        return fn(*a, **k)  # התוצאה
    except Exception as e:  # כל חריגה מתועדת כתוצאה, לא מפילה את כל הסקריפט
        return f"EXC: {type(e).__name__}: {e}"  # סוג והודעה


def exc_text():  # טקסט החריגה האחרונה (לאבחון)
    return traceback.format_exc(limit=3)  # שלוש שכבות


def find_exact(f, target, x0, max_steps=4000):
    """מחפש x (צעדי nextafter סביב x0) כך ש-f(x) == target בדיוק. מחזיר x או None.
    f מונוטונית בסביבה; משמש ליצירת קלט "בדיוק על הסף" למרות שגיאות עיגול."""
    x = x0  # נקודת ההתחלה
    v = f(x)  # הערך
    if v == target:  # כבר מדויק
        return x  # מצאנו
    direction = math.inf if v < target else -math.inf  # כיוון ההתקדמות (בהנחת f עולה)
    for _ in range(max_steps):  # צעדים קטנים
        x = math.nextafter(x, direction)  # הצעד הבא
        v2 = f(x)  # הערך החדש
        if v2 == target:  # מדויק
            return x  # מצאנו
        if (v2 > target) != (v > target) and v2 != v:  # עברנו את היעד בלי לפגוע בו
            break  # אין ערך מדויק בכיוון הזה
    x = x0  # ניסיון בכיוון ההפוך (f יורדת)
    direction = -direction  # היפוך
    for _ in range(max_steps):  # צעדים קטנים
        x = math.nextafter(x, direction)  # הצעד הבא
        if f(x) == target:  # מדויק
            return x  # מצאנו
    return None  # לא נמצא ערך מדויק


def bisect_float(accepts, lo, hi, iters=200):
    """בי-סקציה על ערכי float: accepts(lo) != accepts(hi). מחזיר (a, b) שכנים צמודים (nextafter) עם תשובות שונות."""
    a_lo = accepts(lo)  # התשובה בקצה התחתון
    for _ in range(iters):  # עד התכנסות
        mid = (lo + hi) / 2.0  # אמצע
        if mid == lo or mid == hi:  # שכנים צמודים — סיימנו
            break  # יציאה
        if accepts(mid) == a_lo:  # באותו צד כמו lo
            lo = mid  # מזיזים את lo
        else:  # בצד של hi
            hi = mid  # מזיזים את hi
    return lo, hi  # הגבול
