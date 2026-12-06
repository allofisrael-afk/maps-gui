# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""B2 / קובץ 4: סיווג ממצאי דשבורד האבטחה (security_checks + cis_checks, סעיף 14.5 ב-06).
הכול במוקים: psutil, subprocess, requests ו-registry. אסור לקרוא את ה-registry האמיתי או להריץ PowerShell/secedit:
subprocess.run ו-winreg.OpenKey מוחלפים בשומר שזורק שגיאה אם נקראו בטעות."""
import json  # פלט pip-audit מזויף
import os  # נתיבים
import subprocess  # השומר
import tempfile  # APK זמני
import types  # אובייקטים מזויפים
import zipfile  # בניית APK זמני

import _b2_common as C  # התשתית המשותפת

GUARD_HITS = []  # קריאות אסורות שנתפסו


def _guard(*a, **k):  # שומר: אסור להריץ תהליך אמיתי
    GUARD_HITS.append(repr(a)[:120])  # תיעוד
    raise AssertionError("B2: real subprocess call blocked")  # עצירה


subprocess.run = _guard  # כל subprocess.run בתהליך (הקוד הנבדק משתמש רק ב-run; Popen לא מוחלף כי מודולים יורשים ממנו)

import winreg  # noqa: E402  # רק בשביל הקבועים
winreg.OpenKey = _guard  # אסור לפתוח מפתח registry אמיתי
winreg.QueryValueEx = _guard  # וגם לקרוא ערך

import psutil  # noqa: E402  # נשתמש בקבועים ובחריגה
import requests  # noqa: E402  # מוק ל-CORS
import security_checks as sc  # noqa: E402  # המודול הנבדק
import cis_checks as cc  # noqa: E402  # המודול הנבדק
from ports import GEO_PORT, WEATHER_PORT, FLIGHT_PORT  # noqa: E402  # פורטים

HKLM, HKCU = winreg.HKEY_LOCAL_MACHINE, winreg.HKEY_CURRENT_USER  # קבועי hive
REG = {}  # registry מזויף: (hive, value_name) -> ערך
PS = {}  # PowerShell מזויף: מילת מפתח בפקודה -> פלט
SECEDIT = {"text": None}  # פלט secedit מזויף


def fake_reg(hive, path, name):  # קריאת registry מזויפת
    return REG.get((hive, name))  # None = חסר


def fake_ps(command, timeout=None):  # PowerShell מזויף
    for k, v in PS.items():  # חיפוש לפי מילת מפתח
        if k in command:  # נמצא
            return v  # הפלט
    return None  # "נכשל"


cc._read_registry_value = fake_reg  # החלפה
cc._run_powershell = fake_ps  # החלפה
cc._run_secedit_export = lambda: SECEDIT["text"]  # החלפה
P_SC, P_CIS = "דשבורד אבטחה: security_checks", "דשבורד אבטחה: CIS"  # שמות התהליכים


def f2d(fs):  # ממצאים לייצוג קצר
    return [{"check": f.check[:60], "sev": f.severity, "ok": f.ok, "msg": f.message[:90], "server": f.server} for f in fs]  # רשימה


def one(fn):  # בדיקה שמחזירה ממצא יחיד
    fs = fn()  # הרצה
    return fs[0] if len(fs) == 1 else None, fs  # הממצא והרשימה


def conn(ip, port, status=psutil.CONN_LISTEN):  # חיבור מזויף
    return types.SimpleNamespace(laddr=types.SimpleNamespace(ip=ip, port=port), status=status)  # כמו psutil


def bind(conns=None, exc=None):  # _check_bind_exposure עם רשימת חיבורים
    def nc(kind="inet"):  # net_connections מזויף
        if exc:  # חריגה
            raise exc  # זריקה
        return conns  # החיבורים
    saved = sc.psutil.net_connections  # שמירה
    sc.psutil.net_connections = nc  # החלפה
    try:
        return sc._check_bind_exposure("127.0.0.1")  # הבדיקה
    finally:
        sc.psutil.net_connections = saved  # שחזור


S_BIND = C.src("security_checks.py", "def _check_bind_exposure")  # מיקום


def bind_mixed():  # Weather מקומי, Geo חשוף, Flight כבוי
    fs = bind([conn("127.0.0.1", WEATHER_PORT), conn("0.0.0.0", GEO_PORT)])  # המצב
    by = {f.server: (f.severity, f.ok) for f in fs}  # לפי שרת
    ok = by.get("WeatherServer", (None, None))[1] is True and by.get("GeoServer", (None, None))[1] is False \
        and by.get("FlightServer") == ("info", True)  # השוואה
    return f2d(fs), ok  # תוצאה


C.T("B2-DASH-01", P_SC, "חשיפת debug console", "valid", "LISTEN: 127.0.0.1:5002, 0.0.0.0:5003, כלום ב-5004",
    "Weather ok=True; Geo ok=False (חשוף); Flight info/True (לא פעיל)", bind_mixed, S_BIND)
C.T("B2-DASH-02", P_SC, "חומרה של ממצא תקין", "ambiguous", "השרת מאזין רק על 127.0.0.1",
    "ממצא תקין (ok=True) לא מסומן בחומרה 'high' (בטבלה הוא נצבע כחומרה אמיתית)",
    lambda: (lambda f: ({"sev": f.severity, "ok": f.ok}, f.ok and f.severity != "high"))(
        [f for f in bind([conn("127.0.0.1", WEATHER_PORT)]) if f.server == "WeatherServer"][0]), S_BIND)
C.T("B2-DASH-03", P_SC, "חשיפת debug console", "valid", "LISTEN על ::1:5002", "Weather ok=True",
    lambda: (lambda f: ({"sev": f.severity, "ok": f.ok, "msg": f.message}, f.ok is True))(
        [f for f in bind([conn("::1", WEATHER_PORT)]) if f.server == "WeatherServer"][0]), S_BIND)
C.T("B2-DASH-04", P_SC, "חשיפת debug console", "invalid", "LISTEN על 192.168.1.5:5004 (כתובת LAN)", "Flight ok=False",
    lambda: (lambda f: ({"sev": f.severity, "ok": f.ok}, f.ok is False))(
        [f for f in bind([conn("192.168.1.5", FLIGHT_PORT)]) if f.server == "FlightServer"][0]), S_BIND)
C.T("B2-DASH-05", P_SC, "לא ניתן לבדוק (אין הרשאה)", "ambiguous", "psutil.AccessDenied",
    "ממצא Global יחיד, לא נספר כ'תקין' (ok≠True)",
    lambda: (lambda fs: (f2d(fs), len(fs) == 1 and fs[0].server == "Global" and fs[0].ok is not True))(bind(exc=psutil.AccessDenied())), S_BIND)
C.T("B2-DASH-06", P_SC, "חשיפת debug console", "boundary", "מאזין על 0.0.0.0 אבל בסטטוס ESTABLISHED (לא LISTEN)", "Weather info/True (לא נחשב מאזין)",
    lambda: (lambda f: ({"sev": f.severity, "ok": f.ok}, f.severity == "info" and f.ok))(
        [f for f in bind([conn("0.0.0.0", WEATHER_PORT, psutil.CONN_ESTABLISHED)]) if f.server == "WeatherServer"][0]), S_BIND)

# ── סריקת סודות בתגובות ──
S_SEC = C.src("security_checks.py", "def _check_secrets_leak")  # מיקום


def secrets(env, bodies):  # _check_secrets_leak עם ערכי סביבה ותגובות מזויפות
    for k in sc._SECRET_ENV_VARS:  # ניקוי
        os.environ.pop(k, None)  # מחיקה
    os.environ.update(env)  # הערכים לבדיקה
    saved = sc.run_health_checks  # שמירה
    sc.run_health_checks = lambda host=None, load_cases=None, **k: [types.SimpleNamespace(server=s, name=n, body=b) for s, n, b in bodies]  # תגובות מזויפות
    try:
        return sc._check_secrets_leak("127.0.0.1")  # הבדיקה
    finally:
        sc.run_health_checks = saved  # שחזור
        for k in env:  # ניקוי
            os.environ.pop(k, None)  # מחיקה


BODIES = [("WeatherServer", "w1", '{"x":"ABCDEFGH"}'), ("GeoServer", "g1", '{"y":1}')]  # Weather מכיל ערך של 8 תווים
C.T("B2-DASH-07", P_SC, "סודות בתגובות: אורך מינימלי", "boundary", "GOOGLE_API_KEY באורך 7 ('ABCDEFG')",
    "info/True 'לא נמצאו מפתחות ב-.env לבדיקה' (ערך קצר מ-8 לא נבדק, למניעת התאמות שווא)",
    lambda: (lambda fs: (f2d(fs), len(fs) == 1 and fs[0].ok and "לא נמצאו מפתחות" in fs[0].message))(secrets({"GOOGLE_API_KEY": "ABCDEFG"}, BODIES)), S_SEC)
C.T("B2-DASH-08", P_SC, "סודות בתגובות: אורך מינימלי", "boundary", "GOOGLE_API_KEY באורך 8 שמופיע בתגובה של WeatherServer",
    "high/False ל-WeatherServer בלבד; GeoServer info/True",
    lambda: (lambda fs: (f2d(fs), {(f.server, f.ok, f.severity) for f in fs} == {("WeatherServer", False, "high"), ("GeoServer", True, "info")}))(
        secrets({"GOOGLE_API_KEY": "ABCDEFGH"}, BODIES)), S_SEC)

# ── CORS ──
S_CORS = C.src("security_checks.py", "def _check_cors_policy")  # מיקום


def cors_with(fake):  # _check_cors_policy עם requests.get מזויף
    saved = sc.requests.get  # שמירה
    sc.requests.get = fake  # החלפה
    try:
        return sc._check_cors_policy("127.0.0.1")  # הבדיקה
    finally:
        sc.requests.get = saved  # שחזור


for i, (hdr, want_sev, want_ok) in enumerate([("*", "low", False), ("file://", "info", True), (None, "info", True)], 1):  # שלושה מצבים
    C.T(f"B2-DASH-09.{i}", P_SC, "מדיניות CORS", "valid", f"כל השרתים מחזירים ACAO={hdr!r}", f"{want_sev}/{want_ok} לכל שרת",
        lambda hdr=hdr, want_sev=want_sev, want_ok=want_ok: (lambda fs: (f2d(fs), len(fs) == 3 and all(f.severity == want_sev and f.ok is want_ok for f in fs)))(
            cors_with(lambda url, timeout=None, **k: C.FakeResponse(200, {}, headers={"Access-Control-Allow-Origin": hdr} if hdr else {}))), S_CORS)
C.T("B2-DASH-09.4", P_SC, "מדיניות CORS", "invalid", "ConnectionError לכל השרתים", "info/True 'השרת לא פעיל — לא ניתן לבדוק'",
    lambda: (lambda fs: (f2d(fs), all(f.ok and "לא פעיל" in f.message for f in fs)))(
        cors_with(lambda url, timeout=None, **k: (_ for _ in ()).throw(requests.exceptions.ConnectionError("down")))), S_CORS)


def cors_real():  # הבדיקה מול שרת הגיאו האמיתי (מתיר null)
    import geo_server  # השרת
    client = geo_server.app.test_client()  # לקוח בדיקה
    sent = []  # הכותרות שהבדיקה שלחה

    def fake(url, timeout=None, headers=None, **k):  # מעביר את הבקשה לשרת דרך test client
        sent.append(dict(headers or {}))  # מה נשלח
        r = client.get("/metrics", headers=headers or {})  # אותה בקשה
        return C.FakeResponse(r.status_code, {}, headers=dict(r.headers))  # הכותרות האמיתיות
    fs = cors_with(fake)  # הבדיקה
    ok = any(f.ok is False for f in fs)  # האם הבדיקה זיהתה שמקור לא-ממשק (null) מורשה
    return {"findings": f2d(fs), "origin_header_sent": any("Origin" in h for h in sent)}, ok  # תוצאה


C.T("B2-DASH-10", P_SC, "מדיניות CORS מול שרת אמיתי", "invalid", "_check_cors_policy מול geo_server (שמתיר Origin: null)",
    "הבדיקה מזהה שמקור שאינו הממשק (null) מורשה, ומסמנת ממצא (S-7)", cors_real, S_CORS,
    "הבדיקה שולחת GET בלי Origin, ולכן לא יכולה לראות את המדיניות האמיתית")

# ── pip-audit ──
S_PIP = C.src("security_checks.py", "def _check_dependency_vulnerabilities")  # מיקום


def pip_with(fake):  # _check_dependency_vulnerabilities עם subprocess.run מזויף
    sc.subprocess.run = fake  # החלפה (אותו מודול subprocess)
    try:
        return sc._check_dependency_vulnerabilities()  # הבדיקה
    finally:
        sc.subprocess.run = _guard  # חזרה לשומר


def pip_ok_with(stdout):  # pip-audit מותקן ומחזיר stdout נתון
    def fake(cmd, **k):  # מוק
        return types.SimpleNamespace(returncode=0, stdout=stdout if "--version" not in cmd else "pip-audit 2.7", stderr="")  # התשובה
    return fake  # הפונקציה


C.T("B2-DASH-11", P_SC, "סריקת CVE: כלי חסר", "invalid", "subprocess.run זורק FileNotFoundError",
    "לא נספר כ'תקין' (ok≠True): היעדר סריקה אינו 'אין פגיעויות' (S-9)",
    lambda: (lambda f: (f2d([f]), f.ok is not True))(pip_with(lambda *a, **k: (_ for _ in ()).throw(FileNotFoundError()))[0]), S_PIP)
C.T("B2-DASH-12", P_SC, "סריקת CVE: פגיעויות", "valid", "חבילה x 1.0 עם 2 vulns", "high/False 'x 1.0 (2 CVE)'",
    lambda: (lambda f: (f2d([f]), f.severity == "high" and f.ok is False and "x 1.0 (2 CVE)" in f.message))(
        pip_with(pip_ok_with(json.dumps({"dependencies": [{"name": "x", "version": "1.0", "vulns": [{"id": "A"}, {"id": "B"}]},
                                                          {"name": "y", "version": "2", "vulns": []}]})))[0]), S_PIP)
C.T("B2-DASH-13", P_SC, "סריקת CVE: אין פגיעויות", "valid", "2 חבילות בלי vulns", "info/True '2 חבילות נבדקו'",
    lambda: (lambda f: (f2d([f]), f.ok is True and f.message.startswith("2 חבילות")))(
        pip_with(pip_ok_with(json.dumps({"dependencies": [{"name": "x", "version": "1", "vulns": []}, {"name": "y", "version": "2", "vulns": []}]})))[0]), S_PIP)
C.T("B2-DASH-14", P_SC, "סריקת CVE: פלט פגום", "invalid", "stdout שאינו JSON", "לא נספר כ'תקין' (הסריקה נכשלה)",
    lambda: (lambda f: (f2d([f]), f.ok is not True))(pip_with(pip_ok_with("ERROR: network unreachable"))[0]), S_PIP)
C.T("B2-DASH-15", P_SC, "סריקת CVE: פלט ריק", "invalid", "stdout ריק (pip-audit נכשל בשקט)", "לא נספר כ'תקין' (לא נבדקה אף חבילה)",
    lambda: (lambda f: (f2d([f]), f.ok is not True))(pip_with(pip_ok_with(""))[0]), S_PIP)

# ── סודות ב-APK ──
S_APK = C.src("security_checks.py", "def _check_apk_secrets")  # מיקום
FAKE_SECRET = "FAKESECRET_B2_ABCDEFGH1234"  # סוד מזויף (לא הטוקן האמיתי)
TMPD = tempfile.mkdtemp(prefix="b2_t4_", dir=os.path.join(C.ISO, "_isolated"))  # תיקייה זמנית
sc._extract_dart_hardcoded_secrets = lambda: {"Android hardcoded: fakeToken": FAKE_SECRET}  # לא קוראים את api_service.dart האמיתי


def apk(entries):  # APK זמני עם קבצים נתונים
    path = os.path.join(TMPD, f"app{len(os.listdir(TMPD))}.apk")  # נתיב ייחודי
    with zipfile.ZipFile(path, "w") as z:  # ZIP
        for name, data in entries.items():  # כל קובץ
            z.writestr(name, data)  # כתיבה
    sc._APK_PATH = __import__("pathlib").Path(path)  # הבדיקה תקרא אותו
    return sc._check_apk_secrets()  # הבדיקה


for i, (entry, kind, want_found, note) in enumerate([
        ("lib/arm64-v8a/libapp.so", "valid", True, ""),
        ("assets/flutter_assets/AssetManifest.json", "valid", True, ""),
        ("assets/other.txt", "invalid", True, "סוד בקובץ assets שאינו של Flutter"),
        ("classes.dex", "invalid", True, "סוד בקוד Java/Kotlin (תוסף Android) נמצא ב-classes.dex"),
        ("res/raw/config.json", "invalid", True, "סוד במשאב raw")], 1):  # מקומות שונים בתוך ה-APK
    C.T(f"B2-DASH-16.{i}", P_SC, "סודות ב-APK", kind, f"סוד מזויף בתוך {entry}",
        "medium/False (נמצא)" if want_found else "info/True",
        lambda entry=entry, want_found=want_found: (lambda f: (f2d([f]), (f.ok is False) == want_found))(
            apk({entry: b"xx" + FAKE_SECRET.encode() + b"yy", "AndroidManifest.xml": b"m"})[0]), S_APK, note)


def apk_missing():  # אין APK
    sc._APK_PATH = __import__("pathlib").Path(TMPD) / "missing.apk"  # נתיב שלא קיים
    f = sc._check_apk_secrets()[0]  # הבדיקה
    return f2d([f]), f.ok is True and f.severity == "info"  # אין APK = אין מה להפיץ


C.T("B2-DASH-17", P_SC, "סודות ב-APK", "boundary", "אין קובץ APK", "info/True 'APK לא נמצא' (לא נבנה, אין הפצה)", apk_missing, S_APK)

# ── summarize_findings ──
F = sc.SecurityFinding  # קיצור


def summ():  # ספירה
    r = sc.summarize_findings([F("a", "high", True, ""), F("b", "high", False, ""), F("c", "low", False, ""), F("d", "weird", False, "")])  # הקלט
    return list(r), r == (3, {"high": 1, "medium": 0, "low": 1, "info": 0, "weird": 1})  # השוואה


C.T("B2-DASH-18", P_SC, "סיכום ממצאים", "valid", "[ok high, notok high, notok low, notok 'weird']",
    '(3, {"high":1,"medium":0,"low":1,"info":0,"weird":1})', summ, C.src("security_checks.py", "def summarize_findings"),
    "חומרה לא מוכרת נספרת במפתח חדש; הטבלה בדשבורד צובעת אותה בצבע ברירת מחדל")

# ══ CIS ══
def cis(fn, reg=None, ps=None, sec=None):  # הרצת בדיקת CIS במצב מזויף
    REG.clear(); REG.update(reg or {})  # registry
    PS.clear(); PS.update(ps or {})  # PowerShell
    SECEDIT["text"] = sec  # secedit
    return fn()  # הבדיקה


def cis_case(id, fn, kind, inp, expected, reg=None, ps=None, sec=None, want=None, note=""):  # בדיקת CIS אחת
    name = fn.__name__  # שם הפונקציה
    def run():  # ההרצה
        try:
            fs = cis(fn, reg, ps, sec)  # הממצאים
        except Exception as e:  # חריגה מהקוד הנבדק
            return f"EXCEPTION {type(e).__name__}: {e}", want == "no_exception_unknown" and False  # תמיד כישלון: הבדיקה קרסה
        return f2d(fs), want(fs[0]) if callable(want) else False  # השוואה
    C.T(id, P_CIS, name.replace("_check_", ""), kind, inp, expected, run, C.src("cis_checks.py", f"def {name}("), note)


NOT_PASS = lambda f: f.ok is not True  # "לא ניתן לבדוק" לא נספר כתקין
OKT = lambda f: f.ok is True  # תקין
OKF = lambda f: f.ok is False  # ממצא

cis_case("B2-CIS-01", cc._check_password_policy, "valid", "MinimumPasswordLength = 14, PasswordComplexity = 1", "info/True",
         sec="MinimumPasswordLength = 14\nPasswordComplexity = 1\n", want=OKT)
cis_case("B2-CIS-02", cc._check_password_policy, "boundary", "MinimumPasswordLength = 13, PasswordComplexity = 1", "medium/False",
         sec="MinimumPasswordLength = 13\nPasswordComplexity = 1\n", want=lambda f: f.ok is False and f.severity == "medium")
cis_case("B2-CIS-03", cc._check_password_policy, "invalid", "MinimumPasswordLength = abc", "ממצא 'לא ניתן לבדוק', בלי חריגה",
         sec="MinimumPasswordLength = abc\nPasswordComplexity = 1\n", want=NOT_PASS)
cis_case("B2-CIS-04", cc._check_password_policy, "invalid", "בלי MinimumPasswordLength", "medium/False",
         sec="PasswordComplexity = 1\n", want=OKF)
cis_case("B2-CIS-05", cc._check_password_policy, "invalid", "secedit נכשל (None)", "לא נספר כ'תקין'", sec=None, want=NOT_PASS)
for i, (val, want, kind) in enumerate([("0", OKF, "boundary"), ("1", OKT, "boundary"), ("5", OKT, "boundary"), ("6", OKF, "boundary"),
                                       (None, OKF, "invalid"), ("abc", NOT_PASS, "invalid")], 1):  # ספי נעילה
    cis_case(f"B2-CIS-06.{i}", cc._check_account_lockout_policy, kind, f"LockoutBadCount = {val}",
             {OKF: "ok=False", OKT: "ok=True", NOT_PASS: "'לא ניתן לבדוק', בלי חריגה"}[want],
             sec=("" if val is None else f"LockoutBadCount = {val}\n"), want=want)
for i, (val, want) in enumerate([(0, OKF), (1, OKT), (900, OKT), (901, OKF), (None, OKF)], 1):  # נעילת מסך
    cis_case(f"B2-CIS-07.{i}", cc._check_inactivity_lock, "boundary", f"InactivityTimeoutSecs = {val}", "ok=True" if want is OKT else "ok=False",
             reg={(HKLM, "InactivityTimeoutSecs"): val}, want=want)
for i, (val, want) in enumerate([(255, OKT), (145, OKF), (None, OKF)], 1):  # AutoRun
    cis_case(f"B2-CIS-08.{i}", cc._check_autorun_disabled, "boundary", f"NoDriveTypeAutoRun = {val}", "ok=True" if want is OKT else "ok=False",
             reg={(HKLM, "NoDriveTypeAutoRun"): val}, want=want)
for i, (lm, cu, want) in enumerate([(1, 1, lambda f: f.ok is False and f.severity == "high"), (1, 0, OKT), (None, 1, OKT)], 1):  # AlwaysInstallElevated
    cis_case(f"B2-CIS-09.{i}", cc._check_always_install_elevated_disabled, "boundary", f"HKLM={lm}, HKCU={cu}",
             "high/False" if i == 1 else "ok=True", reg={(HKLM, "AlwaysInstallElevated"): lm, (HKCU, "AlwaysInstallElevated"): cu}, want=want)


def rdp_overlap():  # חפיפת RDP בין L1 ל-L2
    l1 = cis(cc._check_rdp_nla, {(HKLM, "fDenyTSConnections"): 0, (HKLM, "UserAuthentication"): 1})[0]  # L1
    l2 = cis(cc._check_rdp_disabled_entirely, {(HKLM, "fDenyTSConnections"): 0, (HKLM, "UserAuthentication"): 1})[0]  # L2
    return {"L1_ok": l1.ok, "L2_ok": l2.ok}, l1.ok is True and l2.ok is False  # L1 עובר, L2 נכשל


C.T("B2-CIS-10", P_CIS, "חפיפת RDP (L1 #13 מול L2 #9)", "ambiguous", "fDenyTSConnections=0, UserAuthentication=1",
    "L1 ok=True, L2 ok=False (L2 מחמיר במכוון)", rdp_overlap, C.src("cis_checks.py", "def _check_rdp_disabled_entirely"),
    "אותו ערך registry מוצג בשתי שורות עם תוצאות הפוכות")
for i, (val, want, exp) in enumerate([(None, OKT, "ok=True"), ("", lambda f: f.ok is False and f.severity == "medium", "medium/False"),
                                      ("O:BAG:BAD:(A;;RC;;;BA)", OKT, "ok=True")], 1):  # RestrictRemoteSAM
    cis_case(f"B2-CIS-11.{i}", cc._check_restrict_remote_sam, "boundary", f"RestrictRemoteSAM = {val!r}", exp,
             reg={(HKLM, "RestrictRemoteSAM"): val}, want=want)
cis_case("B2-CIS-12", cc._check_firewall_enabled, "invalid", 'PowerShell מחזיר אובייקט יחיד {"Name":"Public","Enabled":false}',
         "high/False עם 'Public'", ps={"Get-NetFirewallProfile": '{"Name":"Public","Enabled":false}'},
         want=lambda f: f.ok is False and f.severity == "high" and "Public" in f.message)
cis_case("B2-CIS-13", cc._check_firewall_enabled, "valid", "שלושה פרופילים מופעלים", "info/True",
         ps={"Get-NetFirewallProfile": json.dumps([{"Name": n, "Enabled": True} for n in ("Domain", "Private", "Public")])}, want=OKT)
cis_case("B2-CIS-14", cc._check_firewall_enabled, "invalid", "PowerShell נכשל (None)", "לא נספר כ'תקין' (לא ניתן לבדוק)", ps={}, want=NOT_PASS,
         note="PowerShell חסום במחשב מעלה את הציון במקום להוריד אותו")
cis_case("B2-CIS-15", cc._check_firewall_enabled, "invalid", "PowerShell מחזיר JSON לא צפוי ('[1]')", "לא נספר כ'תקין'",
         ps={"Get-NetFirewallProfile": "[1]"}, want=NOT_PASS)
for i, (val, want, exp, kind) in enumerate([("2,0", lambda f: f.ok is False and "1 מתוך 2" in f.message, "low/False '1 מתוך 2'", "invalid"),
                                            ("2,2", OKT, "ok=True", "valid"), ("", NOT_PASS, "לא נספר כ'תקין' (אין מתאמים או שהבדיקה נכשלה)", "ambiguous")], 1):  # NetBIOS
    cis_case(f"B2-CIS-16.{i}", cc._check_netbios_disabled, kind, f"TcpipNetbiosOptions = {val!r}", exp, ps={"TcpipNetbiosOptions": val} if val else {}, want=want)
for i, (val, want) in enumerate([("Off", OKF), ("off ", OKF), (None, OKT), ("Warn", OKT)], 1):  # SmartScreen
    cis_case(f"B2-CIS-17.{i}", cc._check_smartscreen_enabled, "boundary", f"SmartScreenEnabled = {val!r}", "ok=True" if want is OKT else "ok=False",
             reg={(HKCU, "SmartScreenEnabled"): val}, want=want)
cis_case("B2-CIS-18", cc._check_lsa_protection, "ambiguous", "RunAsPPL = 2",
         "ok=True: לפי תיעוד Microsoft הערך 2 = מופעל בלי נעילת UEFI (Windows 11 22H2 ומעלה)",
         reg={(HKLM, "RunAsPPL"): 2}, want=OKT, note="התיעוד לא נבדק ברשת בהרצה הזו (אין רשת); מבוסס על ידע קודם")
cis_case("B2-CIS-19", cc._check_smb1_disabled, "invalid", "PowerShell נכשל (אין הרשאת מנהל)", "לא נספר כ'תקין'", ps={}, want=NOT_PASS)
cis_case("B2-CIS-20", cc._check_bitlocker_enabled, "invalid", "PowerShell נכשל (אין הרשאת מנהל)", "לא נספר כ'תקין'", ps={}, want=NOT_PASS)


GOOD_REG = {(HKLM, "EnableMulticast"): 0, (HKLM, "EnableLUA"): 1, (HKLM, "NoDriveTypeAutoRun"): 255, (HKLM, "EnableScriptBlockLogging"): 1,
            (HKLM, "fDenyTSConnections"): 1, (HKLM, "InactivityTimeoutSecs"): 600, (HKLM, "UseLogonCredential"): 0, (HKLM, "RunAsPPL"): 1,
            (HKLM, "NoLMHash"): 1, (HKLM, "RestrictAnonymousSAM"): 1, (HKLM, "RequireSecuritySignature"): 1, (HKLM, "Enabled"): 0}  # מחשב מוקשח
GOOD_PS = {"Get-NetFirewallProfile": json.dumps([{"Name": "Domain", "Enabled": True}]), "SMB1Protocol": "Disabled",
           "TcpipNetbiosOptions": "2", "Get-LocalUser": "False", "Get-MpComputerStatus": "True", "wuauserv": "Running,Automatic",
           "Get-BitLockerVolume": "On"}  # פלטים תקינים
GOOD_SEC = "MinimumPasswordLength = 14\nPasswordComplexity = 1\nLockoutBadCount = 5\n"  # מדיניות תקינה


def full_good():  # L1+L2 במחשב מוקשח
    REG.clear(); REG.update(GOOD_REG); PS.clear(); PS.update(GOOD_PS); SECEDIT["text"] = GOOD_SEC  # מצב
    l1, l2 = cc.run_cis_l1_checks(), cc.run_cis_l2_checks()  # הרצה
    bad = [f.check for f in l1 + l2 if not f.ok]  # כשלים
    return {"L1": len(l1), "L2": len(l2), "not_ok": bad}, len(l1) == 14 and len(l2) == 11 and not bad  # 14+11, כולם תקינים


C.T("B2-CIS-21", P_CIS, "סריקה מלאה, מחשב מוקשח", "valid", "registry/PowerShell/secedit מזויפים במצב מוקשח", "14 ממצאי L1 + 11 ממצאי L2, כולם ok=True",
    full_good, C.src("cis_checks.py", "_L1_CHECKS = ("))


def full_run_crash():  # run_security_checks כשערך secedit לא מספרי
    REG.clear(); REG.update(GOOD_REG); PS.clear(); PS.update(GOOD_PS)  # מצב
    SECEDIT["text"] = "MinimumPasswordLength = abc\nPasswordComplexity = 1\nLockoutBadCount = 5\n"  # ערך פגום
    sc.psutil.net_connections = lambda kind="inet": []  # אין שרתים
    sc.requests.get = lambda *a, **k: (_ for _ in ()).throw(requests.exceptions.ConnectionError("down"))  # שרתים כבויים
    sc.subprocess.run = lambda *a, **k: (_ for _ in ()).throw(FileNotFoundError())  # pip-audit חסר
    sc._APK_PATH = __import__("pathlib").Path(TMPD) / "missing.apk"  # אין APK
    try:
        fs = sc.run_security_checks()  # כל הסריקה
        return {"findings": len(fs)}, len(fs) > 20  # הסריקה הושלמה
    except Exception as e:  # קריסה
        return f"EXCEPTION {type(e).__name__}: {e}", False  # הדשבורד יציג 'לא נמצאו ממצאים'
    finally:
        sc.subprocess.run = _guard  # חזרה לשומר


C.T("B2-DASH-19", P_SC, "עמידות הסריקה המלאה", "invalid", "run_security_checks כש-secedit מחזיר MinimumPasswordLength = abc",
    "הסריקה מסתיימת ומחזירה את כל הממצאים; הבדיקה הפגומה מסומנת 'לא ניתן לבדוק'", full_run_crash,
    C.src("security_checks.py", "def run_security_checks"), "main.py:201-202 בולע חריגה ומציג רשימה ריקה")


def consistency():  # עקביות הטיפול ב'לא ניתן לבדוק'
    a = bind(exc=psutil.AccessDenied())[0].ok  # אין הרשאה לחיבורים
    b = cis(cc._check_firewall_enabled, ps={})[0].ok  # PowerShell נכשל
    c = pip_with(lambda *x, **k: (_ for _ in ()).throw(FileNotFoundError()))[0].ok  # pip-audit חסר
    return {"bind_access_denied_ok": a, "firewall_cant_check_ok": b, "pip_audit_missing_ok": c}, a == b == c  # אותו ערך בכולם


C.T("B2-DASH-20", "דשבורד אבטחה: כללי", "עקביות 'לא ניתן לבדוק'", "ambiguous", "שלושה מצבים של 'לא ניתן לבדוק'",
    "אותו טיפול בשלושתם (כולם נספרים באותה צורה בציון)", consistency, C.src("security_checks.py", "except (psutil.AccessDenied, PermissionError)"))

C.T("B2-DASH-21", "דשבורד אבטחה: כללי", "שומר מוקים", "valid", "האם נקרא subprocess/winreg אמיתי במהלך הבדיקות", "אף קריאה",
    lambda: ({"guard_hits": GUARD_HITS}, not GUARD_HITS), "", "בקרה פנימית של הבדיקה")
__import__("shutil").rmtree(TMPD, ignore_errors=True)  # ניקוי
C.done("t4_dashboard")  # סיכום
