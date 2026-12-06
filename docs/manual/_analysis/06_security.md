# 06 — אבטחת מידע (כל הריפו) — הערות ניתוח, שלב 2

> תחום: `security_checks.py`, `security_types.py`, `cis_checks.py`, `app_token.py`, `server_common.py` (CORS/טוקן), נקודות הקצה של שלושת השרתים (רק היבט ולידציה/אבטחה), `.gitignore`, `.claude/settings.json`, `.vscode/*`, `qodana.yaml`, `maps-gui-secure/`, קובצי תלויות, תוצרי QA קודמים ב-`.qa/`, היסטוריית git.
> כלל: סודות — מיקום וסוג בלבד. לא הודפס ולא הועתק שום ערך. `.env`, `wa-status/config.json`, `wa-status/session/` לא נקראו.
> תאריך הניתוח: 2026-12-04. HEAD: `17a097fa9`.


## 1. קבצים שנקראו

| קובץ | נקרא / נסרק | הערה |
|---|---|---|
| `security_checks.py` | נקרא (full, 275 שורות) | דשבורד האבטחה, 5 בדיקות + CIS |
| `security_types.py` | נקרא (full, 18) | `SecurityFinding` |
| `cis_checks.py` | נקרא (full, 517) | 14 בדיקות L1 + 11 בדיקות L2 |
| `app_token.py` | נקרא (full, 76) | טוקן הפעלה T5 |
| `server_common.py` | נקרא (full, 53) | CORS, `MAX_CONTENT_LENGTH`, `before_request` |
| `main.py` | נסרק: 10-25, 185-215, 510-560, 655-760, 785-810 | ייבוא הטוקן, `SecurityCheckWorker`, לשונית "אבטחה", הזרקת סקריפט הטוקן |
| `weather_server.py` | נסרק: 1-330, 533-575, 600-700, 900-935, 1990-2120, 2586-2634, grep על routes/`request.*` | ולידציה, טיפול בשגיאות, קובץ עמדות, CSV |
| `geo_server.py` | נקרא (full, 85) | Google Geocoding, NOTAM |
| `flight_server.py` | נסרק (grep על env/token/logging) | FR24 |
| `.gitignore`, `wa-status/.gitignore` | נקרא (full) | |
| `.claude/settings.json` | נקרא (full) | במעקב git |
| `.vscode/settings.json`, `.vscode/extensions.json` | נקרא (full) | |
| `qodana.yaml` | נקרא (full) | |
| `maps-gui-secure/*` (13 קבצים במעקב) | נסרק בסורק תבניות (ערכים מוסתרים); `settings.local.json` ו-`.env.example` — מבנה בלבד | עותק ישן |
| `requirements.txt`, `web/requirements.txt` | נקרא (full) | |
| `maps-gui-android-src/pubspec.lock` | נקרא (פוענח לרשימת חבילות/גרסאות) | |
| `maps-gui-android-src/lib/services/api_service.dart` | נסרק 225-260 (ערכים מוסתרים) | טוקן FR24 |
| `maps-gui-android-src/android_app_build.gradle.kts`, `android_manifest.xml` | grep | חתימה, cleartext |
| `.qa/STAGE5_FINAL_REPORT.md` | נקרא (full) | ריצה 4, 12/11/2026 |
| `.qa/fix-plan.md` | נקרא (full) | תוכנית ריצה 5 + סטטוס M1–M4 |
| `.qa/run5/QA_REPORT_RUN5.md` | נסרק (grep על F-0xx, שורות 12-15, 41-61, 88-254, 365-507) | |
| `.qa/secrets_scan.txt` | נסרק (ערך מוסתר) | **מכיל ערך טוקן אמיתי** — ר' §8 |
| `.qa/pip_audit_*_round4.json`, `.qa/run5/pip_audit_env.json`, `.qa/run5/pip_audit_req.json` | פוענחו | |
| `.venv/Lib/site-packages` (רשימת `*.dist-info` בלבד) | נסרק | אימות גרסאות מותקנות |
| `saved_stations.json` | נסרק (מבנה ומספר רשומות עם מיקום בלבד, בלי ערכים) | |
| היסטוריית git (80 commits, `--all`) | נסרקה ב-`git log -G/-S`, `--diff-filter=A` | ר' §8.3 |

## 2. רכיבים וקשרים

### 2.1 דשבורד האבטחה
- `main.py:16` מייבא `run_security_checks`, `summarize_findings`. לשונית `"אבטחה"` נבנית ב-`main.py:518-542`: כותרת `"בדיקת אבטחה (Security Scan)"`, כפתור `"🔒 הרץ סריקה"`, תווית `"לא הורצה סריקה עדיין"`, טבלה עם 5 עמודות `"בדיקה" | "חומרה" | "תוצאה" | "הודעה" | "המלצה לתיקון"`. **אומת בקוד**.
- `SecurityCheckWorker` (`main.py:190-202`) מריץ `run_security_checks(on_progress=...)` ב-`QThread`. חריגה כלשהי → `findings = []` בשקט (`main.py:201-202`). **אומת בקוד**.
- `security_checks.run_security_checks` (`security_checks.py:220-236`) מריץ ברצף: `_check_bind_exposure`, `_check_secrets_leak`, `_check_cors_policy`, `_check_dependency_vulnerabilities`, `_check_apk_secrets`, `run_cis_l1_checks`, `run_cis_l2_checks`. **אומת בקוד**.
- `security_checks.py` מייבא בזמן import את `test_requests` (`:30`), `cis_checks` (`:33`, שמייבא `winreg` ב-`cis_checks.py:19` — Windows בלבד), וקורא `load_dotenv()` (`:35`) — כלומר ערכי `.env` נטענים לתהליך ה-GUI. **אומת בקוד**.
- תלויות חיצוניות של הסריקה: `psutil.net_connections` (`:51`), HTTP ל-`/metrics` בשלושת השרתים (`:113`), `pip_audit` דרך `.venv\Scripts\python.exe` (`:43`, `:139-150`) שפונה לרשת למאגר CVE, קריאת ה-APK כ-ZIP (`:40`, `:196`), PowerShell/`secedit`/registry (`cis_checks.py:27-66`). **אומת בקוד**.
- CLI: `python security_checks.py` מדפיס דוח (`security_checks.py:250-275`). **אומת בקוד**. בהרצה כ-CLI אין `install_requests_header()`, ולכן אם השרתים הופעלו ע"י `main.py` (עם טוקן) — כל בקשות הסריקה יקבלו 403 (ר' §10). **הסקה**.

### 2.2 טוקן ההפעלה (T5, F-031)
- `main.py:19-21`: `APP_TOKEN = app_token.ensure_token()` → `secrets.token_urlsafe(32)` (`app_token.py:25`), נשמר במשתנה הסביבה `MAPS_GUI_APP_TOKEN` (`app_token.py:16,26`). השרתים מופעלים ב-`subprocess.Popen([sys.executable, "geo_server.py"])` וכו' (`main.py:1714,1725,1735`) בלי `env=` ⇒ יורשים את הטוקן. **אומת בקוד**.
- צד לקוח Python: `install_requests_header()` עוטף את `requests.Session.request` ומוסיף `X-App-Token` רק ל-`127.0.0.1`/`localhost` בפורטים 5002/5003/5004 (`app_token.py:18-19,30-33,38-53`). **אומת בקוד**.
- צד לקוח JS (המפה): `fetch_wrapper_js` (`app_token.py:56-64`) מוזרק כ-`QWebEngineScript` ב-`DocumentCreation`, `MainWorld`, רק למסגרת הראשית (`main.py:797-804`). עוטף את `window.fetch` ומוסיף את הכותרת לכתובות שתואמות `^http://(localhost|127.0.0.1):500[234]/` (`app_token.py:60`). **אומת בקוד**. לא עוטף `XMLHttpRequest` — אם יש קריאות XHR למפה הן לא יישאו טוקן. **לא ידוע** (לא נבדק ב-`MAP.py`).
- צד שרת: `server_common.create_app` רושם `before_request(_require_app_token)` (`server_common.py:39,49-53`) → `check_request` (`app_token.py:67-76`): אין משתנה סביבה ⇒ אין אכיפה; `OPTIONS` ⇒ מותר; השוואה ב-`hmac.compare_digest`; כשל ⇒ 403 `{"error": "בקשה בלי טוקן הפעלה תקין"}`. **אומת בקוד**.

### 2.3 CORS וגבולות בקשה
- `server_common.py:38`: `CORS(app, origins=["file://", "null"] + MAPS_GUI_CORS_ORIGINS, allow_headers=["Content-Type", "X-App-Token"])` (`:44-46`). **אומת בקוד**.
- `server_common.py:37`: `MAX_CONTENT_LENGTH = 8MB` ⇒ 413. **אומת בקוד**.
- שלושת השרתים: `app.run(port=..., debug=True, threaded=True)` בלי `host` (`weather_server.py:2634`, `geo_server.py:85`, `flight_server.py:336`) ⇒ ברירת המחדל של Flask היא `127.0.0.1`. **הסקה** (התנהגות Flask, לא קוד הפרויקט).

### 2.4 שירותים חיצוניים שנוגעים בסודות
| שירות | קובץ:שורה | אימות | איפה המפתח עובר |
|---|---|---|---|
| OpenWeather `https://api.openweathermap.org/data/2.5/weather` | `weather_server.py:140-141` | API key `OPENWEATHER_API_KEY` (`:24`) | query param `appid` (`:119-131`) |
| Google Geocoding `https://maps.googleapis.com/maps/api/geocode/json` | `geo_server.py:31-36` | `GOOGLE_API_KEY` (`:16`) | query param `key` |
| FlightRadar24 (לא רשמי) | `flight_server.py:100-118` | cookie `_frPl` מ-`FR24_TOKEN`, או `FR24_USER`/`FR24_PASS` | cookie / login |
| FlightRadar24 מאנדרואיד | `maps-gui-android-src/lib/services/api_service.dart:235-241` | טוקן קשיח בקוד (cookie `_frPl`) | כותרת `Cookie` |
| Nominatim, Open-Meteo | `weather_server.py:36-41`, `:231-232`, `:320` | ללא מפתח | — |
**אומת בקוד** לכל השורות.

### 2.5 קבצים על הדיסק עם מידע רגיש
| קובץ | תוכן | ב-git? |
|---|---|---|
| `.env` | מפתחות API ו-FR24 (לפי `security_checks.py:39`) | לא (`.gitignore:21`); לא נוסף מעולם להיסטוריה (ר' §8.3) |
| `app_combined.log` | לוג משותף לשלושת השרתים (`server_common.py:34`), כולל תשובות OpenWeather מלאות (`weather_server.py:146`) ושגיאות שעלולות לכלול URL עם מפתח (ר' §8 S-4) | לא (`.gitignore:25-26`) |
| `city_log.txt` | היסטוריית חיפושי ערים | לא (`.gitignore:27`) |
| `saved_stations.json` | עמדות שמורות, כולל רשומה אחת ב-`radar_doppler` ואחת ב-`radar_sites` עם קואורדינטות | **כן**, בכוונה (`.gitignore:30`, החלטת F-035) |
| `saved_stations.json.bak*` | גיבויים | לא (`.gitignore:55`) |
| `wa-status/config.json`, `wa-status/session/`, `wa-status/state/` | טלפון, נתוני חיבור WhatsApp, לוג | לא (`wa-status/.gitignore:2,4,6`); לא נוספו מעולם להיסטוריה |
| `%TEMP%\cis_secpol_export.cfg` | ייצוא מדיניות אבטחה מקומית, נמחק אחרי קריאה | — (`cis_checks.py:55-62`) |
**אומת בקוד** / `git check-ignore` / `git log --diff-filter=A`.

## 3. תהליכים

### 3.1 הרצת סריקת אבטחה מהדשבורד
- **מפעיל:** כפתור `"🔒 הרץ סריקה"` בלשונית `"אבטחה"` (`main.py:526-527`), או `run_all_checks` ("הרץ הכל" בלשונית הסקירה, `main.py:705-709`). **אומת בקוד**.
- **שלבים:** אם worker רץ — יציאה בשקט (`main.py:664-665`); הכפתור מושבת, התווית `"מריץ סריקה..."`, הטבלה מתרוקנת (`:666-673`); כל ממצא מתווסף כשורה מיד (`_append_security_row`, `:675-688`).
- **פלט בטבלה:** עמודת "חומרה" = `high/medium/low/info` בצבעים (`#f38ba8/#f9e2af/#89b4fa/#585b70`); "תוצאה" = `"✓ תקין"` או `"⚠ ממצא"`; "המלצה לתיקון" = `remediation` רק כש-`ok=False`, אחרת `"—"` (`:675-688`). **אומת בקוד**.
- **סיכום:** `summarize_findings` סופר רק `ok=False` (`security_checks.py:239-247`). 0 ⇒ `"לא נמצאו ממצאים"` בירוק; אחרת `"נמצאו {n} ממצאים:    ({x high | y medium ...})"` באדום אם יש `high`, אחרת צהוב (`main.py:690-703`). **אומת בקוד**.
- **שעוני אבטחה (3×3):** אחוז = (ממצאי השרת ה-ok + כל ממצאי ה-Global ה-ok) / (סה"כ שרת + סה"כ Global) (`main.py:711-741`). ממצאי CIS (25) הם `Global` ולכן שולטים בציון של כל שרת. **אומת בקוד**.
- **שגיאות:** כל חריגה ⇒ רשימה ריקה ⇒ `"לא נמצאו ממצאים"` בירוק (`main.py:199-202` + `:696-698`) — כשל שקט שנראה כהצלחה (ר' §10 B-1). **אומת בקוד**.
- **משך:** עד ~120 שנ' ל-pip-audit (`security_checks.py:149`), 15 שנ' לכל פקודת PowerShell (`cis_checks.py:24`). **אומת בקוד**.

### 3.2 אכיפת טוקן בבקשה לשרת
- בקשה בלי `X-App-Token` תקין כשהשרת הופעל ע"י `main.py` ⇒ HTTP 403, גוף `{"error": "בקשה בלי טוקן הפעלה תקין"}` (`server_common.py:51-52`, `app_token.py:76`). `OPTIONS` עובר בלי טוקן (`app_token.py:71-72`). **אומת בקוד**.
- שרת שהורץ ידנית (`python weather_server.py`) — אין משתנה סביבה ⇒ אין אכיפה כלל (`app_token.py:69-70`). **אומת בקוד**.

## 4. אלגוריתמיקה

### 4.1 יצירת טוקן והשוואה
- **מטרה:** לוודא שרק תהליך ה-GUI של ההפעלה הנוכחית (והמפה שלו) מדבר עם השרתים המקומיים.
- **עקרון:** `secrets.token_urlsafe(32)` = 32 בתים אקראיים (256 ביט) בקידוד base64url ⇒ מחרוזת של 43 תווים (`app_token.py:25`). **הסקה** (אורך — תכונת Python). השוואה `hmac.compare_digest` על bytes (`app_token.py:74`). **אומת בקוד**.
- **מגבלות:** טוקן אחד לכל ריצת `main.py`; אין תפוגה, אין סבב. אם `MAPS_GUI_APP_TOKEN` כבר קיים בסביבה (למשל הוגדר ידנית), `ensure_token` משתמש בו כמו שהוא — גם אם הוא קצר/צפוי (`app_token.py:23-24`). **אומת בקוד**.

### 4.2 סריקת סודות בתגובות (`_check_secrets_leak`)
- קורא את ערכי `OPENWEATHER_API_KEY, GOOGLE_API_KEY, FR24_TOKEN, FR24_USER, FR24_PASS, ANOTHER_API_KEY` (`security_checks.py:39,80`), מסנן ערכים ריקים או קצרים מ-8 תווים (`:81`), מריץ `run_health_checks(host, load_cases=[])` (`:87`) ובודק הכלה פשוטה `value in r.body` (`:96`). `r.body` חתוך ל-50,000 תווים (`test_requests.py:277`). **אומת בקוד**.
- **מקרי קצה:** סוד באורך 7 תווים לא נבדק; סוד שמופיע מקודד (URL-encoding, למשל `%40` בכתובת אימייל של `FR24_USER`) או אחרי התו ה-50,000 לא יימצא. **הסקה**.
- **דוגמה:** `FR24_PASS` באורך 6 ⇒ מסונן (`len < 8`) ⇒ אם הוא היחיד, הממצא `"לא נמצאו מפתחות ב-.env לבדיקה"` (info, ok). **הסקה** (נגזר ישירות מ-`:81-85`).

### 4.3 סריקת סודות ב-APK (`_check_apk_secrets`)
- סודות = ערכי `.env` (≥8 תווים) + קבועים מ-`api_service.dart` לפי regex `_(\w*[Tt]oken\w*)\s*=\s*'([^']{16,})'` (`security_checks.py:172`). סורק רק רשומות ZIP שמסתיימות ב-`.so` או מכילות `flutter_assets` (`:198`), חיפוש bytes גולמי (`:205`). **אומת בקוד**.
- **מגבלה:** מחרוזות ב-Dart AOT (`libapp.so`) עשויות להישמר בקידוד שונה; אז לא יימצאו. **לא ידוע**.

## 5. GUI
לשונית `"אבטחה"` בחלון הדשבורד — ר' §3.1 (כל הרכיבים, הטקסטים והצבעים). אין שדות קלט; רק כפתור `"🔒 הרץ סריקה"`. **אומת בקוד** (`main.py:518-542`).

## 6. קטגוריות וסיווגים

### 6.1 מודל הממצא (`SecurityFinding`, `security_types.py:9-18`)
| שדה | ערכים | משמעות |
|---|---|---|
| `check` | מחרוזת | שם הבדיקה (עם קידומת `"{server}: "` בבדיקות פר-שרת) |
| `severity` | `"info" \| "low" \| "medium" \| "high"` (הערה ב-`:12`) | חומרה. **אין אכיפה** — מחרוזת חופשית |
| `ok` | `True/False` | `True` = לא נמצאה בעיה; רק `False` נספר (`security_checks.py:244`) |
| `message` | טקסט | הודעה |
| `elapsed_ms` | float | זמן ריצה; ב-CIS מוגדר ע"י `_run_checks` (`cis_checks.py:470`) |
| `server` | `"GeoServer" \| "WeatherServer" \| "FlightServer" \| "Global"` (ברירת מחדל `"Global"`) | שיוך לשעון בדשבורד |
| `remediation` | טקסט | מוצג רק כש-`ok=False` (`main.py:688`) |
**אומת בקוד**.

**כלל משמעות בפועל:** `severity` מתאר את *חשיבות הבדיקה*, לא את התוצאה — יש ממצאים `ok=True` עם `severity="high"` (למשל `security_checks.py:66`) או `"medium"` (בדיקה שלא הצליחה לרוץ, `cis_checks.py:82,89,103`). `summarize_findings` מתעלם מ-`severity` של ממצאי `ok=True`, אבל הטבלה מציגה אותם בצבע החומרה (`main.py:680-683`). **אומת בקוד**. ⇒ ר' §6.5 (סתירה/עמימות).

**ערך `severity` לא מוכר:** `summarize_findings` מוסיף מפתח חדש (`severity_counts.get(f.severity, 0) + 1`, `security_checks.py:246`), הטבלה צובעת `#cdd6f4` (`main.py:681`). **אומת בקוד**.

### 6.2 בדיקות `security_checks.py` (5 קטגוריות)
| # | בדיקה (`check`) | מה נקרא | עובר (`ok=True`) | נכשל (`ok=False`) | חומרה | מצבים אחרים |
|---|---|---|---|---|---|---|
| 1 | `"{server}: חשיפת debug console לרשת"` (`:46-72`) | `psutil.net_connections(kind="inet")`, סטטוס LISTEN, פורט 5003/5002/5004 | IP = `127.0.0.1` או `::1` ⇒ `"מאזין רק על {ip} — לא נגיש מרשת חיצונית"`, high/True | כל IP אחר ⇒ `"מאזין על {ip} — נגיש מהרשת! ..."`, high/False | high | השרת לא מאזין ⇒ info/True `"השרת לא פעיל — לא ניתן לבדוק"`; `AccessDenied` ⇒ ממצא Global יחיד `"חשיפת debug console לרשת"`, **medium/False** `"אין הרשאה לקרוא חיבורי רשת (הרץ כמנהל לבדיקה מלאה)"` |
| 2 | `"סריקת סודות בתגובות שרת"` (`:75-105`) | ערכי 6 משתני `.env` + גופי תגובות `run_health_checks` | אין הכלה ⇒ info/True `"נבדקו {n} מפתחות מול {m} תגובות אמיתיות — לא נמצאה דליפה"` (פר שרת) | הכלה ⇒ high/False `"{test}: מכיל את {VAR}; ..."` (פר שרת) | high | אין סודות ≥8 תווים ⇒ Global info/True `"לא נמצאו מפתחות ב-.env לבדיקה"` |
| 3 | `"{server}: מדיניות CORS"` (`:108-133`) | `GET http://{host}:{port}/metrics`, כותרת `Access-Control-Allow-Origin` | כותרת אחרת ⇒ info/True `"Access-Control-Allow-Origin: {v}"`; אין כותרת ⇒ info/True `"אין כותרת CORS בתגובה"` | בדיוק `"*"` ⇒ **low**/False | low | כשל חיבור ⇒ info/True `"השרת לא פעיל — לא ניתן לבדוק"` |
| 4 | `"סריקת CVEs בתלויות (pip-audit)"` (`:136-162`) | `.venv\Scripts\python.exe -m pip_audit -r requirements.txt --format json` | 0 פגיעויות ⇒ info/True `"{n} חבילות נבדקו — לא נמצאו CVEs ידועים"` | ≥1 ⇒ high/False `"{name} {version} ({k} CVE), ..."` | high | pip-audit לא מותקן ⇒ info/True `"pip-audit אינו מותקן — הרץ: pip install pip-audit"`; חריגה ⇒ info/True `"הסריקה נכשלה: {e}"` |
| 5 | `"סודות קשיחים ב-APK"` (`:179-217`) | `maps-gui-android/build/app/outputs/flutter-apk/app-release.apk` + `api_service.dart` | לא נמצא ⇒ info/True `"נבדקו {n} סודות ידועים מול קבצי ה-APK — לא נמצאו"` | נמצא ⇒ **medium**/False `"{name} נמצא בתוך {entry} — ידוע/מתועד עבור FR24 Gold token; ..."` | medium | אין APK ⇒ info/True `"APK לא נמצא ({path}) — הרץ build_apk.ps1 קודם"`; ZIP פגום ⇒ info/True; אין סודות ⇒ info/True `"אין סודות ידועים לבדוק"` |
**אומת בקוד** (כל השורה מצוטטת מהקוד).

שיוך לשרת: בדיקות 1, 3 ופלט רגיל של 2 — פר שרת; 4, 5, וכל CIS — `Global`. **אומת בקוד**.

### 6.3 בדיקות CIS Level 1 (`cis_checks.py`, 14 בדיקות, סדר `_L1_CHECKS` `:477-492`)
עמודת "לא ניתן לבדוק" = ממצא `ok=True` עם החומרה הרשומה (לא נספר כממצא).

| # | `check` | מקור | תנאי עובר | נכשל: חומרה | לא ניתן לבדוק |
|---|---|---|---|---|---|
| 1 | `CIS L1: חומת אש (Windows Firewall) מופעלת בכל הפרופילים` (`:78-96`) | PowerShell `Get-NetFirewallProfile` | כל הפרופילים `Enabled` | high (רשימת הפרופילים הכבויים) | medium/True (פקודה נכשלה או JSON לא צפוי) |
| 2 | `CIS L1: פרוטוקול SMBv1 מבוטל` (`:99-109`) | `Get-WindowsOptionalFeature SMB1Protocol` (מנהל) | State ≠ `"Enabled"` | medium | medium/True |
| 3 | `CIS L1: LLMNR מבוטל` (`:112-124`) | HKLM `...\Windows NT\DNSClient\EnableMulticast` | `== 0` | low (גם כשהמפתח חסר) | — |
| 4 | `CIS L1: NetBIOS over TCP/IP מבוטל` (`:127-144`) | CIM `TcpipNetbiosOptions` לכל מתאם פעיל | כל הערכים `"2"` | low | low/True (פלט ריק) |
| 5 | `CIS L1: חשבון Guest מבוטל` (`:147-157`) | `Get-LocalUser Guest` | `Enabled` ≠ True | medium | info/True (אין חשבון/פלט ריק) |
| 6 | `CIS L1: User Account Control (UAC) מופעל` (`:160-170`) | HKLM `...\Policies\System\EnableLUA` | `== 1` | high (גם כשחסר) | — |
| 7 | `CIS L1: מדיניות סיסמאות (אורך מינימלי, מורכבות)` (`:173-190`) | `secedit /export` | `MinimumPasswordLength ≥ 14` **וגם** `PasswordComplexity == "1"` | medium | low/True |
| 8 | `CIS L1: מדיניות נעילת חשבון` (`:193-205`) | `secedit` `LockoutBadCount` | `1 ≤ n ≤ 5` | medium (`0`, חסר, או `> 5`) | low/True |
| 9 | `CIS L1: Microsoft Defender — הגנה בזמן אמת מופעלת` (`:208-220`) | `Get-MpComputerStatus` | `"true"` | high | low/True (AV אחר/לא זמין) |
| 10 | `CIS L1: שירות Windows Update פעיל` (`:223-234`) | `Get-Service wuauserv` | StartType ≠ `Disabled` | medium | low/True |
| 11 | `CIS L1: AutoPlay/AutoRun מבוטל בכל סוגי הכוננים` (`:237-250`) | HKLM `...\Policies\Explorer\NoDriveTypeAutoRun` | `== 255` | low | — |
| 12 | `CIS L1: PowerShell Script Block Logging מופעל` (`:253-266`) | HKLM `...\PowerShell\ScriptBlockLogging\EnableScriptBlockLogging` | `== 1` | low | — |
| 13 | `CIS L1: חיבורי Remote Desktop דורשים NLA` (`:269-285`) | HKLM `Terminal Server\fDenyTSConnections`, `RDP-Tcp\UserAuthentication` | `fDeny == 1` (לא רלוונטי) **או** `UserAuthentication == 1` | medium | — |
| 14 | `CIS L1: נעילת מסך אוטומטית לאחר חוסר פעילות` (`:288-300`) | HKLM `...\Policies\System\InactivityTimeoutSecs` | `0 < v ≤ 900` | low | — |

### 6.4 בדיקות CIS Level 2 (11 בדיקות, `_L2_CHECKS` `:494-506`)
| # | `check` | מקור | תנאי עובר | נכשל: חומרה | הערות |
|---|---|---|---|---|---|
| 1 | `CIS L2: WDigest Authentication מבוטל` (`:303-316`) | HKLM `SecurityProviders\WDigest\UseLogonCredential` | `== 0` | high (גם כשחסר — `"לא מוגדר במפורש"`) | |
| 2 | `CIS L2: LSA Protection (RunAsPPL) מופעל` (`:319-328`) | HKLM `Control\Lsa\RunAsPPL` | `== 1` | high | ערך 2 (מצב UEFI-lock) ייחשב כשל. **הסקה** |
| 3 | `CIS L2: אחסון LM hash מבוטל` (`:331-341`) | `Lsa\NoLMHash` | `== 1` | low | |
| 4 | `CIS L2: AlwaysInstallElevated מבוטל (HKLM + HKCU)` (`:344-358`) | HKLM+HKCU `Installer\AlwaysInstallElevated` | לא שניהם 1 | high (שניהם 1) | |
| 5 | `CIS L2: הגבלת מנייה אנונימית של חשבונות SAM` (`:361-370`) | `Lsa\RestrictAnonymousSAM` | חסר או `== 1` | medium (ערך אחר) | |
| 6 | `CIS L2: הגבלת גישה מרוחקת ל-SAM (RestrictRemoteSAM)` (`:373-385`) | `Lsa\RestrictRemoteSAM` (SDDL) | חסר, או ערך לא ריק | medium (מחרוזת ריקה) | כל SDDL לא-ריק עובר, גם מתירני. **הסקה** |
| 7 | `CIS L2: חתימת SMB נדרשת (Client + Server)` (`:388-404`) | `LanmanWorkstation/LanmanServer\Parameters\RequireSecuritySignature` | שניהם `== 1` | medium | |
| 8 | `CIS L2: Windows Script Host מבוטל` (`:407-415`) | HKLM `Windows Script Host\Settings\Enabled` | `== 0` | low | |
| 9 | `CIS L2: Remote Desktop מבוטל לחלוטין` (`:418-428`) | `fDenyTSConnections` | `== 1` | medium | חופף ל-L1 #13 (ר' §6.5) |
| 10 | `CIS L2: הצפנת כונן המערכת (BitLocker) מופעלת` (`:431-443`) | `Get-BitLockerVolume -MountPoint C:` | `"On"` | medium | low/True כשלא ניתן לבדוק |
| 11 | `CIS L2: Microsoft Defender SmartScreen מופעל (Explorer)` (`:446-459`) | HKCU `Explorer\SmartScreenEnabled` | חסר, או ≠ `"off"` | medium (`"Off"`) | |
**אומת בקוד** לכל השורות של §6.3–6.4. סה"כ 14+11 = 25, תואם ל-`MAPS-GUI_README.md:79` ול-`MAPS-GUI_SRS.md:1953`.

### 6.5 כללים סותרים / חופפים / לא מוגדרים
1. **חומרה על ממצא תקין:** `ok=True` עם `high`/`medium` (`security_checks.py:66`; `cis_checks.py:82,89,103`) — בטבלה נראה כמו חומרה אמיתית. "לא ניתן לבדוק" מסווג פעם `medium`, פעם `low`, פעם `info` בלי כלל אחיד (`cis_checks.py:82,103,134,151,177,212,228,435`). **אומת בקוד**.
2. **"לא ניתן לבדוק" נספר כהצלחה** בשעונים ובסיכום (`ok=True`), כך שמחשב שבו PowerShell חסום יקבל ציון גבוה יותר. **אומת בקוד** (`main.py:726-741`).
3. **חפיפה RDP:** L1 #13 עובר עם NLA, L2 #9 נכשל באותו מצב. שתי בדיקות קוראות אותו ערך `fDenyTSConnections` (`cis_checks.py:271,420`). מכוון לפי ההערה ב-`:420`, אבל מוצג כשתי שורות נפרדות. **אומת בקוד**.
4. **AccessDenied בבדיקה 1** מחזיר ממצא `medium/False` (נספר כממצא), בניגוד לכלל ב-`cis_checks.py:8-10` ("מחוסר הרשאה מדווח כ-info"). **אומת בקוד**.
5. **pip-audit לא מותקן/נכשל ⇒ `ok=True`** — היעדר סריקה נראה כ"אין CVE". בסביבה הנוכחית `pip_audit` **לא מותקן** ב-`.venv` (אין `pip_audit*` ב-`.venv/Lib/site-packages`) ⇒ הבדיקה תמיד מחזירה info/True. **אומת בקוד** + רשימת קבצים.
6. **CORS נבדק רק לערך `"*"`:** הבדיקה שולחת `GET /metrics` **בלי כותרת `Origin`** (`security_checks.py:113`), ולכן flask-cors לא אמור להחזיר כותרת כלל ⇒ תמיד `"אין כותרת CORS בתגובה"`. מקור `null` מותר בפועל (`server_common.py:46`) — לא נבדק. **הסקה** (התנהגות flask-cors).
7. **ערך שאינו מספר ב-secedit** (`int(min_len)`, `int(threshold)`, `cis_checks.py:181,199`) — `ValueError` לא נתפס ⇒ קורס את כל `run_security_checks` ⇒ הדשבורד מציג `"לא נמצאו ממצאים"`. **הסקה** (מסלול קוד; secedit מחזיר בדרך כלל מספר).

## 7. משתמשים והרשאות
- **אין משתמשים, אין חשבונות, אין login** באפליקציה. **אומת בקוד** (אין מנגנון אימות משתמש ב-`main.py`/`server_common.py`).
- **סוג "משתמש" יחיד בפועל:** מי שמריץ את `main.py` על המחשב. השרתים מזהים "לקוח מורשה" רק לפי טוקן ההפעלה (`X-App-Token`) — זו הרשאת תהליך, לא זהות משתמש (§2.2). **אומת בקוד**.
- **מצבי הרשאה של השרתים:**
  | מצב | איך נוצר | מי יכול לקרוא לשרת |
  |---|---|---|
  | עם טוקן | הופעל מתוך `main.py` (`main.py:20`, `:1714-1735`) | רק מי שמחזיק את הטוקן: תהליך ה-GUI, המפה (דרך עטיפת `fetch`), וכל תהליך מקומי שיכול לקרוא את סביבת התהליך. **הסקה** |
  | בלי טוקן | הרצה ידנית `python weather_server.py` / בדיקות | כל תהליך מקומי; מדפדפן — רק מקורות CORS מותרים (`file://`, `null`, + `MAPS_GUI_CORS_ORIGINS`) לגבי *קריאת* התשובה. בקשות GET "פשוטות" מכל אתר יגיעו לשרת ויבוצעו גם בלי CORS (רק התשובה חסומה לקריאה). **הסקה** |
- **ללא הפרדת הרשאות בין נקודות קצה:** כל מי שעובר את הטוקן יכול גם לקרוא, גם לשמור וגם למחוק עמדות (`/stations/*`), ולהפעיל jobs כבדים. **אומת בקוד**.
- **הרשאות מערכת:** בדיקות CIS מסוימות דורשות מנהל (SMBv1, BitLocker, secedit); בלי מנהל הן מחזירות "לא ניתן לבדוק" (§6.3). **אומת בקוד**.
- **אנדרואיד:** הרשאות `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` (`maps-gui-android-src/android_manifest.xml:3-6`). **אומת בקוד**.
- **Claude Code (כלי פיתוח):** `.claude/settings.json` (במעקב git, ריפו ציבורי) נותן הרשאות allow רחבות לכל מי שמשכפל את הריפו ופותח בו Claude Code — ר' §8 S-6. **אומת בקוד**.

## 8. אבטחת מידע — ממצאים מדורגים

> מקרא סטטוס מול ממצאי QA קודמים: "תוקן ואומת" = נבדק בקוד הנוכחי. כל ממצא כולל חומרה, מיקום, תיקון מוצע.

### 8.1 טבלת ממצאים (ממוינת לפי חומרה)

| מזהה | חומרה | ממצא | מיקום | תיקון מוצע | תווית |
|---|---|---|---|---|---|
| **S-1** | **קריטי** | **טוקן session של חשבון FlightRadar24 (cookie `_frPl`, "Gold") קשיח בקוד, בריפו ציבורי ובכל APK.** כל מי שקורא את GitHub או מוריד את ה-APK יכול להשתמש בחשבון. QA סימן F-001 והוחלט "להשאיר" — אבל הריפו ציבורי, כך שהחשיפה כבר מלאה. | `maps-gui-android-src/lib/services/api_service.dart:235` (+ שימוש ב-`:236-241`); עותק זהה ב-`maps-gui-android/lib/services/api_service.dart` (אותו ערך); היסטוריה: נוסף ב-commit `17ed99b2d` (2026-08-02) בשני הקבצים | (1) לבטל את ה-session מיד (logout מכל המכשירים / החלפת סיסמה ב-FR24) — זה הצעד היחיד שמבטל את החשיפה; (2) להסיר את הקבוע מהקוד; (3) אופציונלי: ניקוי היסטוריה — לא מבטל חשיפה שכבר קרתה; (4) לבחון מול תנאי השימוש של FR24 את השימוש ב-API לא רשמי (דרישת CLAUDE.md סעיף 5) | **אומת בקוד** + git |
| **S-2** | **קריטי** | **תוצר ה-QA `secrets_scan.txt` שומר את ערך טוקן FR24 בטקסט מלא** ונדחף ל-git — סורק הסודות עצמו הכפיל את הדליפה. | `.qa/secrets_scan.txt:2-3`; commit `9f5a990fc` (2026-11-12) | למחוק את הערך מהקובץ (להשאיר `file:line` + סוג בלבד); לתקן את כלי ה-QA כך שיסתיר ערכים; ביטול ה-session (S-1) מכסה גם את זה | **אומת בקוד** (בדיקת הכלה, הערך לא הודפס) |
| **S-3** | **גבוה** | **9 חבילות פגיעות ב-`.venv` בפועל** (F-034, עדיין פתוח): `urllib3 2.5.0`, `werkzeug 3.1.8`, `certifi 2025.10.5`, `idna 3.11`, `filelock 3.32.2`, `soupsieve 2.8.3`, `brotli 1.2.0`, `msgpack 1.2.1`, `pip 26.1.2`. `requirements.txt` מצמיד רק תלויות ישירות, ולכן `pip-audit -r requirements.txt` נקי (25 חבילות, 0 CVE) בעוד הסביבה בפועל פגיעה. בדשבורד זה לא ייראה כלל (S-9). | `.venv/Lib/site-packages/*.dist-info` (אומת: אותן גרסאות קיימות היום); `.qa/run5/pip_audit_env.json`; `requirements.txt:1-9` | עדכון הסביבה (`urllib3 ≥ 2.8.0`, `werkzeug ≥ 3.1.9`, `certifi ≥ 2026.10.18` וכו' לפי ה-fix versions ב-`pip_audit_env.json`); קובץ נעילה עם כל התלויות העקיפות (`pip-compile`/`pip freeze`); לשנות את בדיקת הדשבורד ל-`pip_audit --path`/סביבה בפועל. (ב-fix-plan F-034 סומן "לא לתקן (D1)" — לבקש אישור מחדש) | **אומת בקוד** (גרסאות מותקנות) / CVE — **לא ידוע** (לא אומתו מול מאגר, נלקחו מ-QA) |
| **S-4** | **בינוני** | **דליפת מפתחות API בהודעות שגיאה — לגוף התשובה וללוג.** `geo_server` מחזיר `str(e)` של `RequestException`; עבור `HTTPError` מ-`raise_for_status()` ההודעה כוללת את ה-URL המלא עם `key=<GOOGLE_API_KEY>`. `/weather` מחזיר `f"שגיאה בשרת: {e}"`; שגיאת חיבור של requests/urllib3 כוללת את נתיב הבקשה עם `appid=<OPENWEATHER_API_KEY>`. שני המקרים גם נרשמים ל-`app_combined.log`. בדיקת "סריקת סודות בתגובות שרת" לא תתפוס זאת, כי היא מריצה רק מסלולים רגילים. | `geo_server.py:58-60`; `weather_server.py:159-162`; לוג: `server_common.py:34` | להחזיר ללקוח הודעה כללית ולרשום ללוג רק `type(e).__name__` + קוד סטטוס; או לסנן `key=`/`appid=` מכל הודעה לפני רישום/החזרה; לשקול כותרת במקום query param כשהספק תומך | הסקה (מבנה הודעות השגיאה של requests/urllib3) על בסיס **אומת בקוד** |
| **S-5** | **בינוני** | **שרתים עם `debug=True`** (F-009, accepted-risk). חריגה לא מטופלת ⇒ דף Werkzeug עם traceback וקוד מקור; קונסולה אינטראקטיבית מוגנת ב-PIN. בשילוב עם S-3 (`werkzeug 3.1.8` פגיע) ועם מסלולים שעדיין זורקים 500 (§10 B-4, B-5). העותק הישן `maps-gui-secure` דווקא הריץ `debug=False` עם `host='127.0.0.1'` מפורש. | `weather_server.py:2634`, `geo_server.py:85`, `flight_server.py:336`; השוואה: `maps-gui-secure/weather_server.py:404`, `geo_server.py:68`, `flight_server.py:206` | `debug=False` כברירת מחדל, `debug` רק דרך משתנה סביבה; `host="127.0.0.1"` מפורש | **אומת בקוד** |
| **S-6** | **בינוני** | **`.claude/settings.json` במעקב בריפו ציבורי עם allow רחב:** `Read(//c//**)`, `Read(//d//**)`, `Read(//mnt/**)` (קריאת כל הכוננים בלי שאלה), `Bash(powershell -Command ' *)` (כל פקודת PowerShell דרך Bash — בפועל הרצת קוד שרירותית בלי אישור), `PowerShell(Stop-Process -Force)`, `Bash(rm -rf "/c/dev/android-sdk/ndk/" ...)`, `Bash(flutter build *)`; וגם חושף שם משתמש מקומי ונתיבים (F-047). הגדרות project-level חלות על כל מי שמשכפל ופותח את הריפו ב-Claude Code. | `.claude/settings.json:7,12,25,30,31,33,34,40` | להעביר את ההרשאות ל-`.claude/settings.local.json` (כבר מוחרג, `.gitignore:22`); להסיר את `Bash(powershell -Command ' *)` ואת `Read(//c//**)`/`Read(//d//**)`/`Read(//mnt/**)`; להשאיר בקובץ המשותף רק כללים מצומצמים | **אומת בקוד** |
| **S-7** | **בינוני** | **מקור CORS `null` מותר.** דפים ב-iframe עם `sandbox`, `data:` URLs ומסמכים מקומיים בכל דפדפן שולחים `Origin: null` ⇒ אתר זדוני יכול לקרוא תשובות מהשרת **כשאין אכיפת טוקן** (שרת שהורץ ידנית/בדיקות). עם טוקן — חסום (הטוקן לא ידוע לאתר). | `server_common.py:46` | להסיר `"null"` אם QtWebEngine שולח `file://` (ההערה ב-`:46` מציינת שזה מה שנמדד); או לאכוף טוקן תמיד (לייצר טוקן גם בהרצה ידנית ולהדפיס אותו) | הסקה (התנהגות דפדפנים/flask-cors) |
| **S-8** | **בינוני** | **פעולות במצב GET בלי טוקן (שרת ידני):** `/los_radial/start`, `/radar_doppler/start` מתחילים jobs כבדים שצורכים מכסת Open-Meteo, ב-GET פשוט — כל אתר יכול להפעיל אותם (CSRF; לא צריך לקרוא את התשובה). `/los_radial/cancel` ו-`/radar_doppler/cancel` הם POST שקוראים `job_id` מ-query (טופס HTML פשוט מספיק), אבל דורשים `job_id` שאינו ידוע. | `weather_server.py:826`, `:1222`, `:925-934`, `:1301-1308`; אכיפה: `app_token.py:69-70` | פעולות שמשנות מצב — POST עם JSON בלבד; אכיפת טוקן תמיד | הסקה |
| **S-9** | **בינוני** | **הדשבורד מציג "בסדר" כשהבדיקה לא רצה:** pip-audit לא מותקן ב-`.venv` ⇒ info/True; חריגה כלשהי ב-`run_security_checks` ⇒ רשימה ריקה ⇒ `"לא נמצאו ממצאים"` בירוק. משתמש יסיק שאין CVE בעוד S-3 קיים. | `security_checks.py:139-144,160-162`; `main.py:199-202,696-698` | `ok=False`/סטטוס "לא נבדק" נפרד; להציג שגיאה ב-GUI כשה-worker נכשל; להוסיף `pip-audit` ל-requirements של פיתוח | **אומת בקוד** |
| **S-10** | **בינוני** | **החתימה של ה-APK release היא מפתח debug** (F-038, החלטה "ב'"). | `maps-gui-android-src/android_app_build.gradle.kts:45` | keystore ייעודי מחוץ לריפו (`key.properties` מוחרג), חתימה דרך משתני סביבה | **אומת בקוד** |
| **S-11** | **בינוני** | **`usesCleartextTraffic="true"` גלובלי באנדרואיד, בלי `networkSecurityConfig`** (F-039, החלטה "לא לתקן"). בפועל הקריאה היחידה ב-http היא לשרת הטיסות בשולחן העבודה (`http://$flightServerHost:5004/...`), שבכל מקרה לא נגיש מהרשת (S-5: מאזין ל-127.0.0.1, ודורש טוקן) — ר' §12 C-3. | `maps-gui-android-src/android_manifest.xml:11`; `api_service.dart:253` | `network_security_config.xml` שמתיר cleartext רק לטווחי LAN/מארח מוגדר, או להסיר את מסלול ה-LAN | **אומת בקוד** |
| **S-12** | **נמוך** | **מיקום עמדות שמורות בריפו ציבורי** (F-035, הוחלט להשאיר). `saved_stations.json` כולל רשומה עם קואורדינטות ב-`radar_doppler` ורשומה ב-`radar_sites`; **אותן קואורדינטות מועתקות גם ל-fixture של בדיקה**. | `saved_stations.json` (מפתחות `radar_doppler`, `radar_sites`); `.qa/run5/tests/test_r5_wa_sanitize.py:42` (commit `cd44fb346`) | אם המיקום אמיתי — להחליף בקואורדינטות פיקטיביות לפחות ב-fixture; לשקול שוב את ההחלטה | **אומת בקוד** (הכלה בלבד) |
| **S-13** | **נמוך** | **סקריפטים מ-CDN (`unpkg.com`) בלי Subresource Integrity**, נטענים ב-`MainWorld` שבו עטיפת `fetch` מוסיפה את טוקן ההפעלה. CDN שנפרץ יכול לקרוא לשרתים המקומיים עם הטוקן. | `MAP.py:202`, `:298`, `:300` | להוסיף `integrity=` + `crossorigin` או לארוז את Leaflet מקומית | **אומת בקוד** (אין `integrity=` ב-`MAP.py`) |
| **S-14** | **נמוך** | **לוג מלא של תשובות OpenWeather** (`logging.info(... {data})`) ושל קלט משתמש (שמות ערים/מיקומים, מספרי טיסה) ל-`app_combined.log`, בלי rotation. לא סודות, אבל מידע מיקום/פעילות מצטבר. | `weather_server.py:99,146`; `geo_server.py:51`; `flight_server.py:182,190,204,270`; `server_common.py:34` | `RotatingFileHandler`; רמת DEBUG לתוכן תשובות | **אומת בקוד** |
| **S-15** | **נמוך** | **`_kill_zombie_servers` הורג כל תהליך שמאזין על 5002-5004** (`taskkill /F`), גם אם אינו שרת של האפליקציה. | `main.py:822-832` | לבדוק את שם/שורת הפקודה של התהליך (`psutil`) לפני הריגה | **אומת בקוד** |
| **S-16** | **נמוך** | **הפעלת שרתים לפי שם יחסי** (`"geo_server.py"`), תלוי בתיקיית העבודה. אם `main.py` מורץ מתיקייה אחרת — ירוץ קובץ אחר בשם זה, אם קיים. | `main.py:1714,1725,1735` | נתיב מוחלט מ-`os.path.dirname(__file__)` | **אומת בקוד** |
| **S-17** | **נמוך** | **קובץ secedit זמני בנתיב צפוי** `%TEMP%\cis_secpol_export.cfg`; אם הקריאה נכשלת אחרי שנוצר, הקובץ נשאר; אם secedit נכשל וקובץ ישן קיים — ייקרא קובץ ישן. | `cis_checks.py:55-66` | `tempfile.mkstemp` + `finally: os.remove` | **אומת בקוד** |
| **S-18** | **נמוך** | **עותק ישן `maps-gui-secure/` במעקב:** בלי סודות אמיתיים (6 ערכי `.env.example` נראים placeholder), אבל כולל OpenWeather דרך `http://` (מפתח בטקסט גלוי ברשת), `http://ip-api.com/json/` (מיקום המשתמש בלי TLS), ו-`settings.local.json` במעקב עם `Bash(pip install *)`. | `maps-gui-secure/weather_server.py:121`; `maps-gui-secure/main.py:83`; `maps-gui-secure/.claude/settings.local.json:3-6`; `maps-gui-secure/.env.example:4-9` | למחוק את התיקייה מהריפו או להעביר לארכיון; לפחות להוציא את `settings.local.json` מהמעקב | **אומת בקוד** |
| **S-19** | **נמוך** | **ולידציה חלקית בנקודות קצה** (שאריות): `/los` לא בודק סופיות/טווח של `lat1..lon2`; `/temp_grid` ניגש ל-`sw["lat"]` בלי בדיקת סוג; `/stations/save` מניח `name` מחרוזת ו-`body` dict. כל אלה ⇒ 500 (עם debug — דף traceback) במקום 400. | `weather_server.py:540-543,571-572`; `:280-290`; `:2068-2070` | פונקציית פענוח משותפת: `float` + `isfinite` + טווח, `isinstance` לגוף | הסקה (מסלול קוד) |
| **S-20** | **נמוך** | **`qodana.yaml` לא מוגדר** — `linter: jetbrains/qodana-<linter>:2024.3` הוא placeholder; ניתוח סטטי ב-CI לא ירוץ. | `qodana.yaml:29` | להגדיר linter אמיתי (`qodana-python-community`) או למחוק | **אומת בקוד** |
| **S-21** | **נמוך** | **אין `beautifulsoup4` ב-`requirements.txt` של Desktop** בעוד `web/requirements.txt:8` מציין שהיא תלות-אמת של FlightRadarAPI; ב-`.venv` מותקנת גרסה 4.14.3 (שונה מ-4.15.0 ב-web). התקנה נקייה מ-`requirements.txt` עלולה להיכשל, והסריקה לא תכסה אותה. בנוסף, `curl_cffi==0.16.1` מופיע ב-`requirements.txt:8` אך **לא מותקן** ב-`.venv` (אין `curl_cffi*` ב-site-packages) — הסביבה לא תואמת לקובץ, והקוד נופל ל-fallback (`flight_server.py:85`). | `requirements.txt`; `web/requirements.txt:8`; `.venv` | להוסיף `beautifulsoup4==...` ל-`requirements.txt` | **אומת בקוד** |

### 8.2 ממצאי QA קודמים — אימות מול הקוד הנוכחי
| ממצא QA | מצב היום | ראיה |
|---|---|---|
| F-001 טוקן FR24 באנדרואיד | **פתוח** ⇒ S-1/S-2 | `api_service.dart:235` |
| F-009 `debug=True` | **פתוח** (accepted-risk) ⇒ S-5 | §8.1 |
| F-014 `ANOTHER_API_KEY` חסר בסריקה | **תוקן ואומת** | `security_checks.py:39` |
| F-031 CORS פתוח לכל מקור | **תוקן ואומת** (רשימת מקורות + טוקן); שארית: S-7 | `server_common.py:38,46`; `app_token.py:67-76` |
| F-032 NaN בפרמטרי מעקב מכ"ם | **תוקן** (isfinite בצמידה) | `radar_physics.py:124` |
| F-033 שמירה לא אטומית | **תוקן ואומת** (tmp + fsync + `os.replace` + `.bak`) | `weather_server.py:2031-2051` |
| F-034 חבילות פגיעות ב-`.venv` | **פתוח** ⇒ S-3 | dist-info |
| F-035 `saved_stations.json` ב-git | **פתוח** (החלטה: להשאיר) ⇒ S-12 | `.gitignore:30` |
| F-037 מסנן wa-status | לא נבדק מחדש (wa-status מנותק לפי הערות הפרויקט) | — |
| F-038 חתימת debug | **פתוח** ⇒ S-10 | gradle `:45` |
| F-039 cleartext | **פתוח** ⇒ S-11 | manifest `:11` |
| F-042 גודל בקשה | **תוקן ואומת** | `server_common.py:37`; `weather_server.py:1994-1995,2078-2081` |
| F-043 thread לכל job | **תוקן** (תור, `_start_job`) | `weather_server.py:904-908,965` |
| F-047 נתיבים/שם משתמש בקבצים במעקב | **חלקי**: `.dart_tool` כבר לא במעקב; `.claude/settings.json` עדיין ⇒ S-6 | `git ls-files` |
| F-052 NaN ב-`/los` (`obs_h/tgt_h`) | **תוקן ואומת** לשדות האלה; קואורדינטות עדיין לא ⇒ S-19 | `weather_server.py:555-558` |

### 8.3 סריקת היסטוריית git לסודות (80 commits, `--all`)
| בדיקה | תוצאה |
|---|---|
| קבצים רגישים שנוספו אי-פעם (`--diff-filter=A`): `.env`, `wa-status/config.json`, `wa-status/session/*`, `*.log`, `*.pem/*.key/*.jks/*.keystore`, `key.properties`, `google-services.json` | **אף אחד לא נוסף מעולם.** נוספו: `maps-gui-secure/.env.example` (placeholder), `maps-gui-secure/.claude/settings.local.json` (הרשאות, לא סוד), `maps-gui-android-src/.dart_tool/package_config.json` (נתיבים מקומיים, F-047) |
| Google API key (`AIza...`), OpenAI (`sk-...`), `BEGIN PRIVATE KEY`, GitHub token, Slack token | **0 התאמות** |
| AWS Access Key ID, JWT | commit `cd44fb346`, `.qa/run5/tests/test_r5_wa_sanitize.py` — **fixtures מזויפים** (מזהה AWS מכיל `EXAMPLE`; JWT עם `sub` בלבד) |
| השמה ליטרלית של `OPENWEATHER_API_KEY/GOOGLE_API_KEY/FR24_*/ANOTHER_API_KEY` | `17ed99b2d` `maps-gui-secure/.env.example` (placeholder); `cd44fb346` fixture (מזויף) |
| ליטרל `_fr24Token` / `password|secret|api_key|token = '<16+ תווים>'` | **`17ed99b2d`** — `maps-gui-android-src/lib/services/api_service.dart`, `maps-gui-android/lib/services/api_service.dart` — **טוקן session אמיתי של FR24** (S-1); **`9f5a990fc`** — `.qa/secrets_scan.txt` — אותו טוקן (S-2) |
| הריפו ציבורי | לפי הערות הפרויקט (`fix-plan.md` נספח: "Q-R5-3 ה-repo ציבורי"); remotes: `origin` ו-`aknvtt` ב-GitHub. **לא אומת** מול GitHub (אין רשת בשלב זה) |
**הסקה** לגבי סיווג "אמיתי/מזויף" (לפי מבנה ותוכן מסביב, בלי להדפיס ערכים); **אומת בקוד** לגבי מיקום.

### 8.4 אחסון והעברה — סיכום
- **מנוחה:** אין הצפנה לשום קובץ של האפליקציה (`.env`, `saved_stations.json`, לוגים) — נשען על BitLocker (בדיקת CIS L2 #10). **אומת בקוד** (אין קוד הצפנה).
- **העברה:** כל השירותים החיצוניים ב-HTTPS בקוד הנוכחי (OpenWeather תוקן מ-http, `weather_server.py:140`). התקשורת המקומית 127.0.0.1 ב-HTTP — מקובל. אנדרואיד: http רק ל-LAN (S-11). **אומת בקוד**.
- **ולידציה:** גבולות כלליים: 8MB לגוף (`server_common.py:37`), שם עמדה ≤100 (`weather_server.py:1994`), params ≤256KB (`:1995`), ≤20 עמדות לכלי (`:1993`), רשימת כלים סגורה (`:1996-2015`), עד 100 נקודות ב-`/elevation` (`:216`), עד 500 נקודות ב-`/temp_grid`. CSV: הגנה מהזרקת נוסחאות `_csv_safe` (`:2586-2588`). **אומת בקוד**.

## 9. התקנה ותפעול (היבטי אבטחה)
- **סודות (שמות בלבד):** `OPENWEATHER_API_KEY`, `GOOGLE_API_KEY`, `FR24_TOKEN`, `FR24_USER`, `FR24_PASS`, `ANOTHER_API_KEY` ב-`.env` בשורש (`security_checks.py:39`; תבנית: `maps-gui-secure/.env.example`). **אומת בקוד**. אין `.env.example` בשורש הריפו הנוכחי. **אומת** (`git ls-files`).
- **משתני סביבה נוספים:** `MAPS_GUI_APP_TOKEN` (נוצר אוטומטית; לא להגדיר ידנית), `MAPS_GUI_CORS_ORIGINS` (רשימה מופרדת בפסיקים, לפיתוח בלבד), `MAPS_GUI_STATIONS_FILE` (נתיב חלופי לקובץ העמדות, לבדיקות). **אומת בקוד** (`app_token.py:16`, `server_common.py:45`, `weather_server.py:1990`).
- **תלויות:** `requirements.txt` (9 חבילות ישירות, מוצמדות), `web/requirements.txt` (8; ה-Web ירד לפי `.qa/STAGE5_FINAL_REPORT.md:24`), `maps-gui-android-src/pubspec.lock` (71 חבילות; ישירות: `flutter_map 7.0.2`, `geolocator 13.0.4`, `http 1.6.0`, `latlong2 0.9.1`, `material_symbols_icons 4.2960.0`, `provider 6.1.5+1`, `shared_preferences 2.5.5`; SDK `dart >=3.10.0`, `flutter >=3.38.0`). **אומת בקוד**. לא נבדקו CVE לחבילות Dart. **לא ידוע**.
- **הרצת סריקה:** מהדשבורד (§3.1), או `.venv\Scripts\python.exe security_checks.py` (CLI). ל-CVE צריך `pip install pip-audit` ב-`.venv`. לבדיקות CIS מלאות — הרצה כמנהל. **אומת בקוד**.
- **פקודות QA קודמות (לשחזור, דורשות רשת לחלק):** `.qa/STAGE5_FINAL_REPORT.md:126-134`.

## 10. באגים, חוב טכני, פערי בדיקות
| מזהה | חומרה | תיאור | מיקום | תיקון מוצע |
|---|---|---|---|---|
| B-1 | בינוני | חריגה בסריקה נבלעת ⇒ "לא נמצאו ממצאים" בירוק (ר' S-9) | `main.py:199-202` | להעביר הודעת שגיאה לסיגנל ולהציג באדום |
| B-2 | בינוני | בדיקת CORS לא שולחת `Origin`, ולכן אינה מסוגלת לזהות מדיניות שגויה פרט ל-`*`; לא בודקת `null` או מקור זר | `security_checks.py:113-128` | לשלוח `Origin: https://evil.example` ו-`Origin: null` ולבדוק החזר של `Access-Control-Allow-Origin` |
| B-3 | בינוני | בהרצת CLI מול שרתים שהופעלו מ-`main.py`, כל הבקשות יקבלו 403 (אין `install_requests_header`) ⇒ סריקת הסודות סורקת גופי 403 ומדווחת "לא נמצאה דליפה" בטעות; README מזהיר על `test_requests.py` בלבד | `security_checks.py:271-275`; `MAPS-GUI_README.md:451` | ב-CLI לזהות 403 ולדווח "לא נבדק"; או לקרוא את הטוקן מסביבה אם הועבר | 
| B-4 | נמוך | `/los` עם `lat1=nan` (או `inf`): `_haversine_m` ⇒ NaN, `min(nan, max_m)` מחזיר NaN, `int(nan/5000)` ⇒ `ValueError` לא נתפס ⇒ 500 / דף debugger | `weather_server.py:540-543,571-572` | `isfinite` + טווח `[-90,90]/[-180,180]` ⇒ 400 |
| B-5 | נמוך | `/temp_grid` עם `southwest.lat` מחרוזת ⇒ `TypeError` ⇒ 500; `mid_lat=90` ⇒ `cos=0` ⇒ `ZeroDivisionError` ב-`lon_step` | `weather_server.py:280-295` | ולידציה מספרית וטווח, דחיית קוטב |
| B-6 | נמוך | `/stations/save` עם גוף JSON שהוא מערך ⇒ `AttributeError` ⇒ 500; `name` לא-מחרוזת ⇒ `AttributeError` | `weather_server.py:2068-2070` | `isinstance(body, dict)`, `isinstance(name, str)` |
| B-7 | נמוך | `int()` על ערכי secedit בלי try (ר' §6.5 #7) | `cis_checks.py:181,199` | try/except ⇒ "לא ניתן לבדוק" |
| B-8 | נמוך | `cis_checks` מייבא `winreg` ברמת המודול ⇒ `security_checks` (ולכן `main.py:16`) לא נטען כלל מחוץ ל-Windows | `cis_checks.py:19`; `security_checks.py:33` | ייבוא מותנה / דילוג על CIS בפלטפורמה אחרת |
| B-9 | נמוך | `secedit /export` רץ פעמיים בכל סריקה (סיסמאות + נעילה) | `cis_checks.py:175,195` | לייצא פעם אחת ולשתף |
| B-10 | נמוך | `security_checks.py` קורא `load_dotenv()` בזמן import ⇒ כל הסודות נטענים לתהליך ה-GUI גם בלי סריקה | `security_checks.py:35` | לטעון רק בתוך פונקציות הסריקה |
| T-1 | — | פער בדיקות: אין בדיקה אוטומטית ל-`app_token` (403 בלי טוקן / טוקן שגוי / OPTIONS) מחוץ ל-`tests/e2e_all_tools.py` (שדורש QtWebEngine) | `tests/` | בדיקת Flask test client (ר' §14) |
| T-2 | — | פער: אין בדיקה לסיווג ה-CIS (mock של `_read_registry_value`/`_run_powershell`) | `cis_checks.py` | ר' §14.4 |
| T-3 | — | פער: מלבד `tests/test_f014_secret_env_vars_coverage.py`, אין בדיקות ל-`security_checks` | `tests/` | ר' §14.3 |

## 11. רעיונות לשיפור
| רעיון | תועלת | מאמץ | סיכון | עדיפות |
|---|---|---|---|---|
| ביטול ה-session של FR24 והסרת הקבוע (S-1/S-2) | סוגר חשיפה פעילה של חשבון בתשלום | קטן (פעולה בחשבון + מחיקת שורה) | פיצ'ר FR24 באנדרואיד יפסיק לעבוד עד חלופה | 1 |
| קובץ נעילה מלא + סריקת `.venv` בפועל בדשבורד (S-3, S-9) | הדשבורד ישקף את הסביבה האמיתית | קטן | עדכון urllib3/werkzeug עשוי לשבור — להריץ רגרסיה | 1 |
| העברת `.claude/settings.json` ל-`settings.local.json` (S-6) | מונע מתן הרשאות רחבות לכל משכפל | קטן | אין | 1 |
| סינון מפתחות מהודעות שגיאה (S-4) | מונע דליפת מפתח ללוג/לממשק | קטן | אין | 2 |
| `debug=False` כברירת מחדל (S-5) | מסיר traceback/קונסולה | קטן | אובדן reloader בפיתוח — אפשר דרך משתנה סביבה | 2 |
| אכיפת טוקן תמיד + הסרת `null` (S-7, S-8) | סוגר CSRF/CORS גם בהרצה ידנית | בינוני | בדיקות ידניות יצטרכו טוקן | 2 |
| סטטוס "לא נבדק" נפרד ב-`SecurityFinding` | דשבורד אמין | קטן | שינוי ציון השעונים | 2 |
| SRI ל-Leaflet (S-13) | הגנת שרשרת אספקה | קטן | אין | 3 |
| `RotatingFileHandler` (S-14) | מגביל צבירת מידע | קטן | אין | 3 |

## 12. סתירות תיעוד מול קוד
| # | תיעוד | קוד | הערה |
|---|---|---|---|
| C-1 | `security_checks.py:12-13` (docstring) ו-`:119-121` (הודעת הממצא): `"*"` "נדרש כדי ש-map.html שנטען מ-file:// יעבוד" | `server_common.py:38,46`: CORS מוגבל ל-`file://`, `null` | התיעוד בתוך הקוד מיושן מאז T4 |
| C-2 | `MAPS-GUI_SRS.md:1981`: "`flask-cors` (CORS גלובלי)" | `server_common.py:38` — רשימת מקורות | SRS מיושן |
| C-3 | `MAPS-GUI_README.md:278`: cleartext "דרוש לחיבור לשרת desktop"; `api_service.dart:250-253` מנסה `http://$flightServerHost:5004` | שרתי Desktop מאזינים ל-127.0.0.1 (ברירת מחדל Flask, `flight_server.py:336`) ודורשים `X-App-Token` כשהופעלו מהאפליקציה (`app_token.py:67-76`) | המסלול לא יכול לעבוד; `MAPS-GUI_README.md:277` עצמו מציין "לא פעיל בפועל". **הסקה** |
| C-4 | `MAPS-GUI_README.md:134` ו-`security_checks.py:6`: כפתור `"🔒 בדיקת אבטחה"` | `main.py:526`: `"🔒 הרץ סריקה"` | שם הכפתור |
| C-5 | `MAPS-GUI_README.md:449`: "אתרים אחרים בדפדפן כבר לא יכולים לקרוא מהשרתים או לכתוב אליהם" | `server_common.py:46` מתיר `null`; בלי טוקן (`app_token.py:69-70`) — בקשות GET פשוטות מבוצעות | נכון רק כשהטוקן נאכף. **הסקה** |
| C-6 | `MAPS-GUI_SRS.md:2179`: הטוקן "ייחשף בכל APK מבוזר" | הטוקן גם בקוד המקור בריפו הציבורי (`api_service.dart:235`) וב-`.qa/secrets_scan.txt` | התיעוד מקטין את היקף החשיפה |
| C-7 | `cis_checks.py:8-10`: חוסר הרשאה ⇒ "info" | בפועל `medium`/`low` עם `ok=True` (`:82,103,177,197`), וב-`security_checks.py:55` `medium/False` | §6.5 |
| C-8 | `maps-gui-secure/*`: `debug=False`, `host='127.0.0.1'` | הקוד הנוכחי `debug=True` | לא סתירה פורמלית (עותק ישן), אבל רגרסיה אבטחתית מול העותק |

## 13. שאלות פתוחות / לא אומת
1. האם ה-session של FR24 (S-1) עדיין תקף? לא נבדק (אין רשת, ואסור להשתמש בו). **לא ידוע**.
2. האם הריפו ב-GitHub אכן ציבורי כרגע (שני ה-remotes)? מבוסס על הערות הפרויקט בלבד. **לא ידוע**.
3. האם הקואורדינטות ב-`saved_stations.json` אמיתיות (S-12)? **לא ידוע** — החלטת משתמש.
4. איזה `Origin` שולח QtWebEngine בפועל (`file://` לפי `server_common.py:46`) — האם אפשר להסיר `null`? **לא אומת בהרצה**.
5. האם `MAP.py` משתמש ב-`XMLHttpRequest` לשרתים המקומיים (שלא נעטף בטוקן)? לא נבדק בתחום זה. **לא ידוע**.
6. פרטי ה-CVE של `werkzeug 3.1.8` (PYSEC-2026-4312) ו-urllib3 — האם רלוונטיים לשימוש בפרויקט. נלקחו מ-`.qa/run5/pip_audit_env.json`, לא אומתו מול מאגר. **לא ידוע**.
7. האם מחרוזת הטוקן נשמרת ב-APK בצורה שבדיקה 5 מזהה (bytes גולמיים ב-`libapp.so`)? **לא ידוע**.
8. תנאי השימוש של FR24 לשימוש ב-API לא רשמי ועקיפת Cloudflare (`flight_server.py:71-90`, `curl_cffi`) — דרישת CLAUDE.md סעיף 5. **לא נבדק**.
9. היסטוריית git: 80 commits בלבד (`git rev-list --all --count`) — ייתכן שהיסטוריה קודמת לא נמצאת בשכפול הזה. **לא ידוע**.

## 14. הצעות לבדיקות שלב 3 (אופליין, בלי רשת אלא אם צוין)

### 14.1 טוקן הפעלה (`app_token.check_request` דרך Flask test client)
הכנה: `os.environ["MAPS_GUI_APP_TOKEN"]="t"*43`; לייבא `geo_server.app` (או `create_app("x")` + route דמה) ולהשתמש ב-`app.test_client()`. `/metrics` לא דורש רשת.
| # | בקשה | צפוי (לפי המשמעות) |
|---|---|---|
| 1 | `GET /metrics` עם `X-App-Token` נכון | 200 |
| 2 | בלי כותרת | 403, `{"error": "בקשה בלי טוקן הפעלה תקין"}` |
| 3 | כותרת ריקה `""` | 403 |
| 4 | טוקן באורך נכון עם תו אחרון שונה | 403 |
| 5 | טוקן + רווח בסוף | 403 |
| 6 | טוקן בקידוד שונה (`X-App-Token` בשם כותרת באותיות קטנות `x-app-token`) | 200 (כותרות HTTP לא תלויות רישיות) |
| 7 | `OPTIONS /stations/save` בלי טוקן, `Origin: file://`, `Access-Control-Request-Method: POST`, `Access-Control-Request-Headers: X-App-Token, Content-Type` | 200, `Access-Control-Allow-Origin: file://`, `X-App-Token` ב-`Allow-Headers` |
| 8 | בלי משתנה סביבה, בקשה בלי טוקן | 200 (מצב "ללא אכיפה" — לתעד כהתנהגות מכוונת) |
| 9 | `ensure_token()` פעמיים | אותו ערך; אורך 43; ערך שונה בתהליך חדש |
| 10 | `is_local_server_url`: `http://127.0.0.1:5002/x` ⇒ True; `http://localhost:5004` ⇒ True; `http://127.0.0.1:5005/` ⇒ False; `https://evil.example:5002/` ⇒ False; `http://127.0.0.1.evil.example:5002/` ⇒ False; `"::bad"` ⇒ False | כמפורט |
| 11 | `install_requests_header()` פעמיים ⇒ עטיפה אחת (`_app_token_wrapped`), ובקשה ל-`https://api.example` לא נושאת כותרת (mock של `Session.request` המקורי) | כמפורט |

### 14.2 CORS (`server_common._cors_origins` + flask-cors)
| # | בקשה ל-`/metrics` (עם טוקן) | צפוי |
|---|---|---|
| 1 | `Origin: file://` | `Access-Control-Allow-Origin: file://` |
| 2 | `Origin: null` | הקוד הנוכחי: `null` מוחזר (מתועד כסיכון S-7). לפי המשמעות ("רק הממשק"): לא אמור להיות מותר — לסמן כממצא אם מוחזר |
| 3 | `Origin: https://evil.example` | אין `Access-Control-Allow-Origin` |
| 4 | `Origin: file://evil` / `Origin: FILE://` | אין כותרת (בדיקת התאמה מדויקת) |
| 5 | `MAPS_GUI_CORS_ORIGINS=" http://localhost:8000 , ,"` ⇒ `_cors_origins()` | `["file://", "null", "http://localhost:8000"]` |
| 6 | בלי טוקן מוגדר + `GET /stations/list?tool=radar_doppler` עם `Origin: https://evil.example` | 200 אבל בלי `Access-Control-Allow-Origin` (הדפדפן יחסום קריאה; הבקשה בוצעה) |

### 14.3 ולידציה בשרתים (Flask test client; מסלולים שלא פונים לרשת)
| # | נקודת קצה | קלט | צפוי לפי המשמעות | הערה |
|---|---|---|---|---|
| 1 | `POST /stations/save` | שם באורך 100 בדיוק | 200 | גבול |
| 2 | " | שם 101 | 400 `"השם ארוך מדי (עד 100 תווים)"` | |
| 3 | " | `params` בגודל 256KB בדיוק / 256KB+1 | 200 / 413 | גבול; `MAPS_GUI_STATIONS_FILE` לקובץ זמני |
| 4 | " | `tool="evil"` | 400 `"כלי לא מוכר"` | |
| 5 | " | `name="   "` | 400 `"חסר שם לעמדה"` | |
| 6 | " | `params=[]` | 400 `"חסרים פרמטרים"` | |
| 7 | " | גוף `[]` (מערך) | צפוי 400; הקוד הנוכחי — 500 (B-6) | |
| 8 | " | `name=123` | צפוי 400; הקוד — 500 | |
| 9 | " | 21 שמירות בשמות שונים | 20 נשמרות, הוותיקה נמחקת | |
| 10 | " | אותו שם פעמיים | רשומה אחת | כפילות |
| 11 | " | `Content-Type: text/plain` | 415 (Flask) — מאשר שאין CSRF בטופס פשוט | |
| 12 | כל POST | גוף 8MB+1 | 413 | `MAX_CONTENT_LENGTH` |
| 13 | `GET /los` | `lat1=nan` (שאר תקינים) | צפוי 400; הקוד — 500 (B-4) | **ללא רשת** — הכשל לפני שליפת גבהים |
| 14 | `GET /los` | `lat1=abc` | 400 `"פרמטרים חסרים"` | |
| 15 | `GET /los` | `obs_h=nan`, `tgt_h=inf` | 200 עם JSON תקני (F-052). **דורש רשת** (Open-Meteo, חינמי ללא מפתח) או mock / SRTM מקומי | |
| 16 | `POST /temp_grid` | `{"southwest":{"lat":"a","lng":1},"northeast":{...}}` | צפוי 400; הקוד — 500 (B-5) | ללא רשת |
| 17 | `POST /temp_grid` | `{}` / בלי `northeast` | 400 `"חסר גוף הבקשה"` / `"חסרים southwest/northeast"` | |
| 18 | `POST /elevation` | `{"locations": []}` | 400 `"חסרות נקודות"` | |
| 19 | `GET /stations/list` | `tool` חסר | 400 `"כלי לא מוכר"` | |
| 20 | `GET /los_radial/status` | `job_id` לא קיים | 404 | |
| 21 | `_csv_safe` | `"=1+1"`⇒`"'=1+1"`; `"-5.5"`⇒`"-5.5"`; `"@x"`⇒`"'@x"`; `"-1+cmd"`⇒`"'-1+cmd"`; `"\t"`⇒`"'\t"`; `None`⇒`""` | כמפורט | יחידה |
| 22 | `GET /weather` | בלי פרמטרים | 400 `"חסר 'region' או קואורדינטות"` | |
| 23 | `GET /geo_data` | בלי `location` | 400 `"יש לספק פרמטר 'location'"` | |

### 14.4 דליפת מפתח בשגיאות (S-4) — mock, בלי רשת
- `monkeypatch` ל-`requests.get` ב-`geo_server` שזורק `requests.HTTPError("400 Client Error: Bad Request for url: https://maps.googleapis.com/...&key=SENTINEL123456")`; `GET /geo_data?location=x` (עם `GOOGLE_API_KEY=SENTINEL123456`). **צפוי לפי המשמעות:** `SENTINEL123456` לא מופיע בגוף התשובה ולא ב-`app_combined.log`. הקוד הנוכחי — יופיע.
- אותו דבר ל-`/weather?lat=1&lon=1` עם `requests.ConnectionError` שמכיל `appid=SENTINEL...`.

### 14.5 סיווג הדשבורד (`security_checks`/`cis_checks`) — mock, בלי רשת
| # | פונקציה | mock | צפוי |
|---|---|---|---|
| 1 | `_check_bind_exposure` | `psutil.net_connections` מחזיר LISTEN על `127.0.0.1:5002`, `0.0.0.0:5003`, כלום ל-5004 | Weather high/True; Geo high/**False**; Flight info/True "השרת לא פעיל" |
| 2 | " | `::1` | high/True |
| 3 | " | `AccessDenied` | ממצא Global אחד, medium/False |
| 4 | `_check_secrets_leak` | `.env` עם ערך 7 תווים בלבד | info/True "לא נמצאו מפתחות..." (גבול 8) |
| 5 | " | ערך 8 תווים שמופיע בגוף תגובה מדומה של WeatherServer | high/False ל-WeatherServer בלבד |
| 6 | `_check_cors_policy` | `requests.get` מחזיר `ACAO: *` / `file://` / בלי כותרת / `ConnectionError` | low/False / info/True / info/True / info/True |
| 7 | `_check_dependency_vulnerabilities` | `subprocess.run` זורק `FileNotFoundError` | info/True "pip-audit אינו מותקן" — **לפי המשמעות זה "לא נבדק", לא "תקין"** (S-9) |
| 8 | " | stdout JSON עם חבילה אחת עם 2 vulns | high/False `"x 1.0 (2 CVE)"` |
| 9 | `_check_apk_secrets` | APK זמני (ZIP) עם `lib/x.so` שמכיל סוד; וסוד בתוך `assets/other.txt` | נמצא ב-`.so` (medium/False); לא נמצא ב-`assets/other.txt` (מסונן) |
| 10 | `summarize_findings` | `[ok high, notok high, notok low, notok "weird"]` | `(3, {"high":1,"medium":0,"low":1,"info":0,"weird":1})` |
| 11 | `_check_password_policy` | `_run_secedit_export` ⇒ טקסט `MinimumPasswordLength = 14\nPasswordComplexity = 1` | info/True |
| 12 | " | `= 13` | medium/False (גבול) |
| 13 | " | `= abc` | צפוי "לא ניתן לבדוק"; הקוד — `ValueError` (B-7) |
| 14 | `_check_account_lockout_policy` | `LockoutBadCount` = 0 / 1 / 5 / 6 / חסר | False / True / True / False / False |
| 15 | `_check_inactivity_lock` | `InactivityTimeoutSecs` = 0 / 1 / 900 / 901 / None | False / True / True / False / False |
| 16 | `_check_autorun_disabled` | 255 / 145 / None | True / False / False |
| 17 | `_check_always_install_elevated_disabled` | (1,1) / (1,0) / (None,1) | high/False / True / True |
| 18 | `_check_rdp_nla` + `_check_rdp_disabled_entirely` | `fDeny=0, NLA=1` | L1 True, L2 False (חפיפה מתועדת) |
| 19 | `_check_restrict_remote_sam` | None / `""` / `"O:BAG:..."` | True / medium False / True |
| 20 | `_check_firewall_enabled` | PowerShell מחזיר אובייקט יחיד (dict) עם `Enabled:false` | high/False עם שם הפרופיל |
| 21 | `_check_netbios_disabled` | `"2,0"` / `"2,2"` / `""` | low False "1 מתוך 2" / True / low True |
| 22 | `_check_smartscreen_enabled` | `"Off"` / `"off "` / None / `"Warn"` | False / False / True / True |

### 14.6 בדיקות שדורשות רשת או מכונה אמיתית
- הרצת `security_checks.py` מלאה: pip-audit (רשת, PyPI/OSV — חינמי, בלי מפתח); CIS — מכונת Windows אמיתית, עדיף פעם כמשתמש רגיל ופעם כמנהל, ולהשוות את המעבר "לא ניתן לבדוק" ⇒ תוצאה.
- `pip-audit --path .venv/Lib/site-packages` (רשת) — לאמת שוב את S-3.
- **אין להריץ** שום בדיקה שמשתמשת בטוקן FR24 הקשיח.
