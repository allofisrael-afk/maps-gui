# פרק 4: ארכיטקטורה

**מה בפרק.** הפרק מתאר איך המערכת בנויה: שלוש הפלטפורמות (Desktop, Android, Web) ומה הקוד המשותף להן, מודל התהליכים של ה-Desktop (שלושה שרתים מקומיים, טוקן הפעלה, איתות מהדף לחלון ותורי חישוב), מבנה ה-Web שהוצא משימוש, השכבות של אפליקציית ה-Android, זרימת הנתונים והשירותים החיצוניים, איפה נשמר כל מידע, ומפת קבצים. הפרק מיועד לקורא טכני, ולכן מופיעות בו הפניות `קובץ:שורה` בגוף הטקסט. האלגוריתמים עצמם מוסברים ב-[פרק 8](08_algorithms.md), האבטחה ב-[פרק 10](10_security.md), וההתקנה ב-[פרק 3](03_install_config.md).

סימונים: **אומת בקוד** (קובץ:שורה), **אומת בהרצה** (מזהה בדיקה משלב 3), **הסקה**, **לא ידוע**. מספרי השורות לפי commit `17a097fa9` (29/11/2026), שנבדק ב-04–05/12/2026, גרסה 2.1.0 (`VERSION:1`).

---

## 4.1 תמונה כללית: שלוש פלטפורמות

| פלטפורמה | טכנולוגיה | ממשק | איפה רץ החישוב | מצב |
|---|---|---|---|---|
| Desktop | Python, ‏PyQt5 עם QtWebEngine (דפדפן מוטמע), Flask | חלון `main.py` + דף `map.html` בתוך החלון | שלושה שרתי Flask מקומיים על המחשב | פעיל. **לא מופץ** בגלל רישיון PyQt5 (החלטה D1 ב-`docs/DEPENDENCIES.md`) |
| Android | Flutter (שפת Dart) + Chaquopy (Python מוטמע באפליקציה) | מסכי Flutter מקוריים | Dart במכשיר, וחלק מהכלים ב-Python במכשיר | APK 2.1.0 נבנה ב-29/11/2026 |
| Web | Flask על Vercel (פלטפורמת אירוח של פונקציות שרת), ‏Redis | אותו דף `map.html`, שנבנה במצב `web` | פונקציית Vercel אחת | **הוצא משימוש**: האתר הורד ב-11/11/2026 (`.qa/findings_data.py:74`). הקוד נשאר בריפו |

(אומת בקוד: `main.py:2458-2462`, `maps-gui-android-src/pubspec.yaml`, `web/vercel.json:3-6`; מצב האתר: הסקה מהתיעוד.)

```mermaid
flowchart LR
  GEN["MAP.py מחולל הדף"] --> HTML["map.html"]
  HTML --> DESK["חלון Desktop QtWebEngine"]
  HTML --> WEB["אתר Web שהוסר"]
  DESK --> SRV["שלושה שרתי Flask מקומיים"]
  WEB --> VF["פונקציית Vercel אחת"]
  SRV --> ENG["מנועי Python משותפים"]
  VF --> ENG
  AND["אפליקציית Android Flutter"] --> CQ["Python במכשיר Chaquopy"]
  CQ --> ENG
  SRV --> EXT["שירותים חיצוניים"]
  VF --> EXT
  AND --> EXT
```
*תרשים 4.1: הרכיבים הראשיים. ה-Web משתמש במנועים המשותפים רק בכלי הבליסטי; שאר החישובים שלו הם עותק ישן של קוד השרת (סעיף 4.4).*

---

## 4.2 מה משותף בין הפלטפורמות

### 4.2.1 דף המפה: `MAP.py` מחולל את `map.html`

- `MAP.py` (7,674 שורות) הוא מחולל: פונקציה אחת, `create_map(target='desktop', api_base='', output_path=None)` (`MAP.py:176`), כותבת קובץ HTML שלם עם Leaflet (ספריית מפות ב-JavaScript), CSS וכל קוד ה-JavaScript של הכלים, כמחרוזות Python. **אומת בקוד**.
- **Desktop:** הכפתור "יצירת / איפוס מפה" קורא ל-`create_map()` וטוען את הפלט ב-`QWebEngineView` (`main.py:1613-1634`, `main.py:1675`). **אומת בקוד**. בדיקת ההרצה טענה את `map.html` מול `weather_server` בלי שגיאות קונסול (אומת בהרצה: D-E2E-01, D-E2E-08).
- **Web:** `web/build_web.py` קורא ל-`MAP.create_map(target='web', api_base='', output_path=...)` ומעתיק את הפלט ל-`web/public/index.html` (`web/build_web.py:40`). במצב `web` מתווספים פקדים ייעודיים (חיפוש עיר, מספר טיסה, GPS; `MAP.py:25-173`, `MAP.py:7611`), וכל הכתובות `http://localhost:5002` ו-`http://localhost:5003` מוחלפות ב-`api_base` (`MAP.py:7664`). **אומת בקוד**. בשלב 3 נבנה דף ה-Web לתיקייה זמנית בלבד (`build_web.py` לא הורץ כי הוא דורס קובץ מחויב) (אומת בהרצה: B3, ‏`tests/B3_web/SUMMARY.md`).
- **Android:** לא משתמש ב-`map.html`. הממשק נכתב מחדש ב-Flutter, עם עותקים ידניים של חלק מהלוגיקה והנתונים הסטטיים (למשל `lib/data/notam_categories.dart` מול `notam_categories.py`). **אומת בקוד** (קיום העותקים); סיכון לפיצול בין העותקים: **הסקה**.

### 4.2.2 מנועי Python המשותפים

| קובץ | שורות | תפקיד | Desktop | Android (Chaquopy) | Web |
|---|---|---|---|---|---|
| `radar_physics.py` | 166 | משוואת מכ"ם, דופלר, ריבוד, פרמטרים משותפים ותחומיהם | כן (`weather_server.py:656`) | כן | לא (עותק פנימי ב-`web/api/weather.py`) |
| `radar_track.py` | 697 | בדיקת מעקב מכ"ם לאורך מסלול | כן | כן | לא |
| `radar_service.py` | 329 | צינורות "בדיקה / פרופיל / הצעת מיקום", ספריית סוגי המכ"ם | כן (`weather_server.py:1746`) | כן | לא |
| `radar_placement.py` | 144 | הצעת מיקום (מפת חום) | כן (`weather_server.py:1838`) | כן | לא |
| `area_fire.py` | 779 | ירי מאזור לאזור | כן (`weather_server.py:2363`) | כן | לא |
| `area_track.py` | 136 | בדיקת מעקב לכל מסלולי מאזור לאזור | כן (`weather_server.py:475`) | כן | לא |
| `mpm_api.py` + `mpm/` | 515 + ~1,080 | מנוע הבליסטיקה (MPM) | כן (`weather_server.py:18`) | כן | כן (`web/api/ballistics.py:20-22`) |
| `rocket_model.py` | 112 | רקטה במודל דחיפה | כן | כן | לא |
| `srtm_dem.py` | 216 | גבהים מקומיים מקובצי SRTM | כן (`weather_server.py:474`) | כן | לא |
| `elev_cache.py` | 124 | מטמון גבהים קבוע (SQLite) | כן (`weather_server.py:1668`) | כן | לא |
| `met_cache.py` | 144 | מטמון תחזית מזג אוויר לבליסטיקה | כן (`weather_server.py:476`) | כן | לא |
| `radar_android.py` | 481 | נקודת הכניסה של כלי המכ"ם ב-Android, תור jobs | לא | כן | לא |

(אומת בקוד: ייבואים ב-`weather_server.py` בשורות המצוינות; רשימת 12 הקבצים ל-Android ב-`build_apk.ps1:240-241`; מספרי השורות לפי `wc -l`.)

ה-Android מקבל בנוסף את התיקיות `mpm/`, `data/` ו-`radar-profiles/` דרך junction (קישור תיקייה של Windows) לתוך `android_python/` (`build_apk.ps1:224-235`), ו-Chaquopy אורז את התיקייה הזו (`maps-gui-android-src/android_app_build.gradle.kts:52-63`, ‏Python 3.14). **אומת בקוד**. בתיקייה `radar-profiles/` יש 13 קובצי JSON של סוגי מכ"ם (אומת בקוד: רשימת הקבצים, 05/12/2026).

### 4.2.3 Android: מה רץ ב-Dart ומה ב-Python

| תחום | Dart (במכשיר) | Python במכשיר (Chaquopy) | מקור |
|---|---|---|---|
| קו ראייה, רדיוס ראייה, תצפית דופלר, הערכת מסלול | החישוב כולו, כולל נוסחאות המכ"ם (עותק ב-`api_service.dart:775-825`) | רק שליפת גבהים מקומיים (`radar_elevations`, `radar_dem_fetch`) | `api_service.dart:62-90`, ‏`:440-513`, ‏`:615-745` |
| מזג אוויר, טמפרטורות, חיפוש עיר, NOTAM, טיסות | קריאות HTTP ישירות | לא | `api_service.dart:109-143`, ‏`:234-311`, ‏`:1599` |
| מסלול בליסטי (MPM) | טופס ותצוגה | `mpm_api.dispatch_json` (trajectory, solve, table ועוד) | `mpm_api.py:485-516` |
| בדיקת מעקב מכ"ם, הצעת מיקום, רקטה | טופס, תצוגה, polling | `radar_android.py` (jobs ב-thread) | `radar_android.py:460-466`, ‏`radar_track_controller.dart:284-300` |
| ירי מאזור לאזור | ציור אזורים, צביעה | `radar_area_*` ב-`radar_android.py` | `area_fire_controller.dart:128-342` |
| ספריית סוגי מכ"ם | בורר | `radar_profiles_library` | `radar_track_controller.dart:613` |

**אומת בקוד** בכל השורות. כל הפעולות ב-Python חוזרות מיד, והעבודה הכבדה רצה ב-thread של Python; Dart שואל על המצב כל שנייה (`radar_android.py:469-481`, הערה ב-`radar_track_controller.dart:21-22`). **אומת בקוד**.

---

## 4.3 Desktop: מודל התהליכים

### 4.3.1 התהליכים

| תהליך | קובץ | פורט | מה עושה |
|---|---|---|---|
| חלון ראשי | `main.py` (`MapApp`, ‏PyQt5) | — | ממשק, דשבורד, לוג, מפעיל ועוצר את השרתים |
| GeoServer | `geo_server.py` | 5003 | NOTAM (`/uas_notams`), חיפוש Google (`/geo_data`: לפקד ה-Web ולבדיקת התקינות בדשבורד, `test_requests.py:144`) |
| WeatherServer | `weather_server.py` | 5002 | כמעט כל הכלים: גבהים, מזג אוויר, קו ראייה, רדיוס ראייה, דופלר, מעקב, בליסטיקה, מאזור לאזור, עמדות שמורות (~45 נתיבים) |
| FlightServer | `flight_server.py` | 5004 | מסלול טיסה מ-FR24 (`/flight_route`) |

(אומת בקוד: `ports.py:7-9`, `main.py:1714,1725,1735`.) הצילום של הדשבורד מראה את שלושת השרתים במצב "פעיל" עם PID לכל אחד (אומת בהרצה: `images/desktop/D91_dashboard_servers.png`).

- **הפעלה:** בעליית החלון, `_kill_zombie_servers` מריץ `netstat -ano` והורג ב-`taskkill /F` כל תהליך שמאזין על 5002–5004, בלי לבדוק שהוא שייך לאפליקציה (`main.py:819-832`). **אומת בקוד**. הכפתור "הפעל שרתים" מריץ `subprocess.Popen([sys.executable, "<server>.py"])` לכל שרת, עם נתיב יחסי, ולכן תיקיית העבודה חייבת להיות שורש הריפו (`main.py:1710-1754`). **אומת בקוד** (התלות בתיקייה: הסקה).
- **הצלחה לפי Popen בלבד:** הנורית הופכת ירוקה מיד אחרי יצירת התהליך, בלי בדיקה שהשרת מאזין (`main.py:1716-1728`). **אומת בקוד**.
- **כל שרת:** `app.run(port=..., debug=True, threaded=True)` בלי `host`, כלומר `127.0.0.1` (`weather_server.py:2634`, `geo_server.py:85`, `flight_server.py:336`). **אומת בקוד** (ה-host: הסקה מברירת המחדל של Flask). ההכנה המשותפת ב-`server_common.create_app` (`server_common.py:25-41`): טעינת `.env`, לוג לקובץ `app_combined.log`, גוף בקשה עד 8MB, CORS (שיתוף משאבים בין מקורות, Cross-Origin Resource Sharing) ובדיקת טוקן, ונתיב `/metrics`.
- **עצירה:** `_terminate_process_tree` (`main.py:1757-1783`) שולח terminate לכל עץ התהליך, ממתין 3 שניות והורג את מי שנשאר. סגירת החלון עוצרת את השרתים (`main.py:2450-2454`). **אומת בקוד**.

```mermaid
flowchart LR
  MAIN["main.py חלון PyQt5"] -->|"Popen"| GEO["GeoServer 5003"]
  MAIN -->|"Popen"| WS["WeatherServer 5002"]
  MAIN -->|"Popen"| FS["FlightServer 5004"]
  MAIN --> VIEW["QWebEngineView"]
  VIEW --> PAGE["map.html בתוך החלון"]
  PAGE -->|"fetch עם טוקן"| WS
  PAGE -->|"fetch עם טוקן"| GEO
  MAIN -->|"requests עם טוקן"| FS
  PAGE -.->|"שינוי כותרת"| MAIN
  MAIN -.->|"runJavaScript"| PAGE
```
*תרשים 4.2: תהליכי ה-Desktop וערוצי התקשורת ביניהם.*

### 4.3.2 טוקן ההפעלה (App Token)

1. בייבוא `main.py` נוצר טוקן אקראי (`secrets.token_urlsafe(32)`) ונשמר במשתנה הסביבה `MAPS_GUI_APP_TOKEN` (`main.py:20`, `app_token.py:22-27`). השרתים יורשים אותו כי הם נוצרים אחרי זה. **אומת בקוד**.
2. `install_requests_header()` מוסיף את הכותרת `X-App-Token` לכל קריאת `requests` של החלון לשרת מקומי (`main.py:21`, `app_token.py:38`). **אומת בקוד**.
3. `QWebEngineScript` מזריק לדף, לפני כל סקריפט אחר, עטיפה ל-`fetch` שמוסיפה את הכותרת (`main.py:798-804`, `app_token.fetch_wrapper_js` ב-`app_token.py:56`). הטוקן לא נכתב לקובץ `map.html`. **אומת בקוד**.
4. בכל שרת, `before_request` דוחה בקשה בלי טוקן תקין: HTTP 403 `{"error":"בקשה בלי טוקן הפעלה תקין"}` (`app_token.py:67-76`). בדיקת OPTIONS פטורה. **אומת בקוד**, ובהרצה: בלי כותרת → 403 (אומת בהרצה: B2-TOK-02), טוקן נכון → 200 (B2-TOK-01), שינוי תו אחד → 403 (B2-TOK-04).
5. CORS מתיר רק את המקורות `file://` ו-`null` (`server_common.py:38,46`). אתר זר לא מקבל כותרת היתר (אומת בהרצה: B2-CORS-03). המקור `null` מותר במכוון, וזה גם פתח לדף זר בתוך iframe מבודד (אומת בהרצה: B2-CORS-02, ראו [פרק 10](10_security.md)).
6. כששרת מורץ ידנית (`python weather_server.py`) אין טוקן במשתנה הסביבה, ולכן אין אכיפה (`app_token.py:69-70`; אומת בהרצה: B2-TOK-10).

### 4.3.3 תקשורת בין הדף לחלון

- **Python → JavaScript:** `self.map_view.page().runJavaScript(...)` לפונקציות כמו `resetMapState`, `toggleRuler`, `_setServersRunning`, `drawFlightRoute` (`main.py:950-2205`). **אומת בקוד**.
- **JavaScript → Python:** אין `QWebChannel`. הדף משנה את `document.title` לאיתות קבוע, למשל `__radial_los_loaded__`, והחלון קולט את `titleChanged` (`main.py:1633`). טבלת האיתותים ב-`_title_exact_handlers` (`main.py:1935-1957`) ואיתותים עם מטען (payload), כמו `__uas_notam_loaded__:<n>`, לפי קידומת (`main.py:1959-1982`). אחרי הטיפול הכותרת מוחזרת ל-`'מפת Leaflet משולבת'`. **אומת בקוד**.
- **שגיאות JavaScript:** `window.onerror` כותב `__jserror__:<הודעה>` לכותרת (`MAP.py:305-308`), והחלון רושם אותה ללוג; כל הודעת קונסול נרשמת ל-`app_combined.log` דרך `LoggingWebEnginePage` (`main.py:55-59`). **אומת בקוד**.
- **הורדות מהדף (CSV, JSON):** `downloadRequested` פותח חלון שמירה של Qt (`main.py:797`, `main.py:2234-2249`). **אומת בקוד**.

### 4.3.4 חישובים ארוכים: תור jobs ו-polling

כלים כבדים לא מחזירים תשובה בבקשה אחת. הדף מתחיל job (משימת רקע), מקבל מזהה, ושואל על המצב כל שנייה (polling).

| שלב | מה קורה | מקור |
|---|---|---|
| התחלה | `GET /los_radial/start` (וכן `/radar_doppler/start`, `/radar_track/start`, `/ballistics/area/start`…) בודק קלט ומחזיר `{job_id}` | `weather_server.py:826` |
| תקרה | 16 jobs פעילים לכל היותר; ה-17 מקבל 429 `"יש כבר 16 חישובים פעילים — המתן לסיום או בטל חישוב"` | `weather_server.py:959`; אומת בהרצה: B2-JOB-02 |
| תור | עד 4 jobs רצים בפועל (`BoundedSemaphore(4)`), השאר ממתינים במצב `running` | `weather_server.py:945-982`; אומת בהרצה: B2-JOB-01 |
| polling | הדף קורא ל-`/los_radial/status?job_id=` כל 1,000ms (`setInterval`) | `MAP.py:3014`, `MAP.py:3027-3060` |
| סיום | `status` = `done` / `error` / `cancelled`; התוצאה מצוירת, והדף שולח איתות כותרת לחלון | `MAP.py:3043-3058` |
| ביטול | `POST /los_radial/cancel` מחזיר תמיד `{ok:true}`; job שממתין בתור לא מתחיל | `weather_server.py:925`; אומת בהרצה: B2-JOB-05 |
| ניקוי | jobs ישנים נמחקים רק בתחילת job חדש (600 שניות לרדיוס ראייה) | `weather_server.py:677-687` |

**דוגמה אמיתית** (אומת בהרצה: D-E2E-04, `tests/results/D_e2e.log`): רדיוס ראייה מירושלים, טווח 10 ק"מ, צעד 30°.

```text
GET /los_radial/start?lat=31.77&lon=35.21&range_km=10&min_range_km=5&angle_step_deg=30&start_bearing_deg=315&end_bearing_deg=45&obs_h=11&tgt_h=0&tgt_ref=agl&...
  -> 200 {"job_id": "7fd58ebc-938c-4aa4-8d9b-49a4a8bf479d"}
GET /los_radial/status?job_id=7fd58ebc-...
  -> 200 {"status": "done", "batches_done": 2, "batches_total": 2,
          "result": {"n_bearings": 3, "clear_count": 0, "observer_elev": 752, "observer_h": 763, "range_km": 10, ...}}
```
הסבר: השרת החזיר מזהה job, החישוב רץ בשתי חבילות (batches), ובסיום נבדקו 3 כיוונים (315°, 345°, 15°) שאף אחד מהם לא פנוי לכל אורכו. הקרקע בנקודת הצופה 752 מ', והצופה 11 מ' מעליה (763 מ').

```mermaid
sequenceDiagram
  participant U as המשתמש
  participant P as דף המפה
  participant W as WeatherServer
  participant M as main.py
  U->>P: לחיצה על הפעל חישוב
  P->>W: GET /los_radial/start
  W-->>P: job_id
  W->>W: חישוב ברקע בתור של ארבעה
  loop כל שנייה
    P->>W: GET /los_radial/status
    W-->>P: running והתקדמות
  end
  W-->>P: done ותוצאה
  P->>P: ציור הקרניים על המפה
  P->>M: איתות כותרת radial_los_loaded
  M->>M: רישום הצלחה ביומן
```
*תרשים 4.3: רצף חישוב רדיוס ראייה ב-Desktop. האיתות הוא שינוי כותרת הדף ל-`__radial_los_loaded__` (`MAP.py:3045`, `main.py:2029-2031`).*

### 4.3.5 שליפת גבהים בשרת

- `_fetch_elevations` (`weather_server.py:479-491`): קודם SRTM מקומי (`srtm_dem.lookup`), ורק הנקודות החסרות נשלחות ל-Open-Meteo. **אומת בקוד**.
- בכלי מעקב המכ"ם ובמאזור לאזור הסדר הוא מטמון SQLite, אחר כך SRTM, אחר כך Open-Meteo בקצב מבוקר (`weather_server.py:1684-1743`). **אומת בקוד**.
- משבצת SRTM חסרה יורדת מ-AWS בתוך הבקשה עצמה, עד 60 שניות (`srtm_dem._download`). **אומת בקוד**; העיכוב בבקשה הראשונה באזור חדש: **הסקה**.

---

## 4.4 Web (הוצא משימוש)

- **מבנה:** אפליקציית Flask אחת, `web/app.py`, עם ארבעה blueprints (מודולי נתיבים של Flask): geo, weather, flight, ballistics (`web/app.py:39-42`). `GET /` מגיש את `public/index.html` (`web/app.py:46-53`). **אומת בקוד**.
- **Vercel:** `buildCommand: "python build_web.py"`, ‏`outputDirectory: "public"`, ופונקציה אחת עם `maxDuration: 35` שניות (`web/vercel.json:3-6`). **אומת בקוד**.
- **אחסון:** Redis של Upstash. jobs נשמרים כ-`job:<uuid>` עם תפוגה של 1,800 שניות (`web/lib/job_store.py:43-45`); עמדות שמורות כ-`stations:<tool>` בלי תפוגה ובלי הפרדה בין משתמשים (`web/lib/stations_store.py:14,41-48`); מטמון NOTAM כ-`notam_cache` ל-40 דקות (`web/lib/notam_drones.py:38,305-308`). בלי Redis, נתיבי ה-jobs מחזירים 503. **אומת בקוד**.
- **פיצול מול ה-Desktop:** `web/api/weather.py` הוא עותק של `weather_server.py` מ-14/11 בערך, בלי SRTM, בלי מטמונים, בלי בדיקת מעקב ובלי מאזור לאזור. רק `web/api/ballistics.py` מייבא את המנוע המשותף `mpm_api`. **אומת בקוד**. בהרצה: מתוך 38 נתיבים ש-`MAP.py` קורא להם, 12 לא קיימים ב-backend של ה-Web (אומת בהרצה: B3-01b), ושלושה סוגי עמדות שמורות נדחים ב-400 `"כלי לא מוכר"` (אומת בהרצה: B3-02-radar_sites, B3-02-radar_profile, B3-02-ballistics_areas).
- **מצב:** האתר הוסר ב-11/11/2026 ולא יוחזר (הסקה מהתיעוד: `.qa/findings_data.py:74`, `MAPS-GUI_SRS.md:627`). פריסה ל-Vercel לא הורצה בשלב 3: **לא נבדק בהרצה**. בדיקות B3 הריצו את הקוד מקומית דרך `app.test_client()` בלי רשת.

---

## 4.5 Android: שכבות

| שכבה | רכיבים | מקור |
|---|---|---|
| מסכים ופאנלים | `screens/map_screen.dart` (4,588 שורות), `widgets/*` (פאנלים, גיליונות תחתונים), `screens/user_guide_screen.dart` | `maps-gui-android-src/lib/` |
| מצב (state) | `MapState`, `RadarTrackController`, `AreaFireController` דרך `provider` | `lib/main.dart:16-25` |
| שירותים | `ApiService` (HTTP ישיר וחישובים ב-Dart), `MpmBridge`, `FileBridge` | `lib/services/` |
| גשר Kotlin | `MainActivity.kt`: ערוץ `.../mpm` (מתודה `dispatch`) וערוץ `.../files` (שמירה ופתיחה דרך Storage Access Framework, עד 20MB) | `android_MainActivity.kt:26,71,98-118` |
| Python | `mpm_api.dispatch_json` → MPM, או `radar_android.dispatch_json` לפעולות שמתחילות ב-`radar_` / `rocket_` | `mpm_api.py:485-492` |
| אחסון | SharedPreferences (הגדרות מקומיות של Android, לא מוצפנות); קבצי Python בתיקייה הפרטית של האפליקציה | ר' סעיף 4.7 |

(אומת בקוד בכל השורות.) לפי הערות בקוד, Python רץ על ה-thread של הממשק, ולכן כל עבודה ארוכה בנויה כ-job עם polling (`radar_track_controller.dart:21-22`). **אומת בקוד** (הערה); ההשפעה על חלקות הממשק: **הסקה**. באמולטור הופיעו חלונות מערכת "isn't responding" תחת עומס, שיוחסו לסביבת האמולטור ולא לאפליקציה (הסקה, ריצה E).

```mermaid
flowchart TD
  UI["מסכים ופאנלים Flutter"] --> ST["מצב Provider"]
  ST --> API["ApiService Dart"]
  API --> NET["שירותי רשת ישירים"]
  ST --> BR["MpmBridge MethodChannel"]
  API --> BR
  BR --> KT["MainActivity Kotlin"]
  KT --> PY["mpm_api dispatch_json"]
  PY --> MPM["מנוע בליסטי MPM"]
  PY --> RA["radar_android תור jobs"]
  RA --> ENG["מנועי מכ״ם ו-SRTM"]
  ST --> SP["SharedPreferences"]
  KT --> SAF["חלון קבצים של Android"]
```
*תרשים 4.4: שכבות אפליקציית ה-Android. החץ מ-ApiService לגשר הוא שליפת גבהים מקומיים לכלים שרצים ב-Dart.*

---

## 4.6 זרימת נתונים ושירותים חיצוניים

| שירות | כתובת | Desktop | Android | Web | מפתח | נבדק בשלב 3 |
|---|---|---|---|---|---|---|
| Open-Meteo Elevation | `api.open-meteo.com/v1/elevation` | WeatherServer, לנקודות ש-SRTM לא כיסה | Dart, לנקודות שחסרות במקומי | כן | אין | כן: C-EL-01..06 (למשל ירושלים 744 מ', C-EL-02) |
| Open-Meteo Forecast | `api.open-meteo.com/v1/forecast` | `/temp_grid`, מטאו בליסטי | מזג אוויר בנקודה, טמפרטורות (Dart); מטאו בליסטי (Python) | כן | אין | כן: C-MET-01 |
| AWS Terrain Tiles (SRTM) | `elevation-tiles-prod.s3.amazonaws.com/skadi/...` | `srtm_dem` | Python במכשיר | לא | אין | לא נבדק בנפרד (הסקה: הורד בריצה D) |
| Nominatim (OpenStreetMap) | `nominatim.openstreetmap.org/search` | `/weather?region=` | חיפוש עיר (Dart) | כן | אין, User-Agent בלבד | כן: C-GEO-01..03 |
| OpenWeather | `api.openweathermap.org/data/2.5/weather` | `/weather` | לא | כן | `OPENWEATHER_API_KEY` ב-`.env` | **לא נבדק בהרצה** (מפתח) |
| Google Geocoding | `maps.googleapis.com/maps/api/geocode/json` | `/geo_data` (לפקד ה-Web ולבדיקת התקינות בדשבורד) | לא | כן | `GOOGLE_API_KEY` | **לא נבדק בהרצה** (מפתח) |
| NOTAM, רשות שדות התעופה | `brin.iaa.gov.il/aeroinfo/AeroInfo.aspx?msgType=Notam` | GeoServer (`notam_drones.py`), מטמון 20 דק' | Dart | כן | אין | כן, תוצאה לא ברורה: 0 אזורים (C-NOTAM-01) |
| FlightRadar24 (לא רשמי) | `data-live.flightradar24.com`, `data-cloud.flightradar24.com` | FlightServer | Dart, גיבוי אחרי OpenSky | כן | טוקן אישי בקוד (מיקום בלבד: `api_service.dart:235`, ר' [פרק 10](10_security.md)) | **לא נבדק בהרצה** (החלטה, E-15) |
| OpenSky | `opensky-network.org/api/...` | לא | Dart | לא | אין | **לא נבדק בהרצה** |
| אריחי מפה | OpenTopoMap, OSM, Esri | הדף (`MAP.py:932-958`) | OSM, Esri, CARTO (`controls_panel.dart:668-670`) | כמו Desktop | אין | כן: D-SCR-02, E-02 (צילומים) |
| Leaflet מ-unpkg | `unpkg.com/leaflet@1.9.4`, `leaflet.heat@0.2.0` | הדף (`MAP.py:202,298,300`), בלי SRI | לא | כן | אין | כן (הדף נטען: D-E2E-01) |

(אומת בקוד: `_analysis/02_backend_servers.md` §2.4, `_analysis/04_android.md` §2.3, והשורות שצוינו.) CARTO קיים רק ב-Android; ב-`MAP.py` אין שכבת CARTO (אומת בקוד: חיפוש). ייחוסי המפה (OSM, OpenTopoMap, Esri, Open-Meteo, USGS/SRTM) גלויים בשני הממשקים (`MAP.py:935,945,955,964-965`; `map_screen.dart:663-665`) ונראו בצילומים (אומת בהרצה: D-SCR-02, `images/android/02_main_screen.png`).

---

## 4.7 אחסון

| מה | פלטפורמה | איפה | מי כותב | מקור |
|---|---|---|---|---|
| היסטוריית ערים (10) וטיסות (15) | Desktop | `QSettings("MapApp","MapGUI")`; ב-Windows כנראה ב-Registry ‏`HKCU\Software\MapApp\MapGUI` (הסקה) | `main.py` | `main.py:816,926-997` |
| לוג משותף | Desktop | `app_combined.log` בתיקיית ההרצה, בלי רוטציה | החלון ושלושת השרתים | `main.py:37`, `server_common.py:25-41` |
| קואורדינטות וערים שנשלחו | Desktop | `coordinates_log.txt`, `city_log.txt` בתיקיית ההרצה | `main.py` | `main.py:1835-1836,1880-1881` |
| עמדות, מכ"מים מוצבים, מסלולים, פרופילים, אזורים | Desktop | `saved_stations.json` ליד `weather_server.py` (או `MAPS_GUI_STATIONS_FILE`), גיבוי `.bak`, כתיבה אטומית, 20 לכל כלי | WeatherServer (`/stations/*`) | `weather_server.py:1990-2091` |
| מטמון גבהים | Desktop + Android | `elev_cache.sqlite` ב-`%LOCALAPPDATA%\maps-gui\` (Windows) או `~/.maps-gui/` (ב-Android זו התיקייה הפרטית של האפליקציה) | `elev_cache.py` | `elev_cache.py:11-33`, `radar_android.py:31` |
| משבצות SRTM | Desktop + Android | `<תיקיית המטמון>/srtm/*.hgt`, כ-26MB למשבצת | `srtm_dem.py` | `srtm_dem.py:44-49` |
| מטמון תחזית | Desktop + Android | `met_cache.sqlite` ליד מטמון הגבהים, עד 48 שעות | `met_cache.py` | `met_cache.py:30-38` |
| מצב "צופה נפרד" | Desktop | `localStorage` של QtWebEngine, מפתח `rs_detached` | הדף | `MAP.py:4480,4857,4866` |
| jobs, מטמון NOTAM, מדדים | Desktop | זיכרון התהליך בלבד, נמחק בכל הפעלה | השרתים | `weather_server.py:653,1013`, `notam_drones.py:88` |
| היסטוריות, עמדות, מכ"מים מוצבים, פרופילים, סטים של אזורים | Android | SharedPreferences, לא מוצפן (המסך מציג "המידע נשמר ללא הצפנה על המכשיר") | Dart | `map_state.dart:128-148,1071-1105`, `radar_track_controller.dart:508,592`, `area_fire_controller.dart:25` |
| jobs, עמדות, מטמון NOTAM | Web | Redis (Upstash) | הפונקציה | סעיף 4.4 |

```mermaid
flowchart LR
  MAINPY["main.py"] --> QS["QSettings היסטוריה"]
  MAINPY --> LOGS["קבצי לוג בתיקיית ההרצה"]
  WS["WeatherServer"] --> STJ["saved_stations.json"]
  WS --> LOGS
  WS --> CACHE["מטמוני גבהים מטאו ו-SRTM"]
  PAGE["דף המפה"] --> LS["localStorage של הדף"]
  PAGE --> WS
  DART["Flutter Dart"] --> SP["SharedPreferences"]
  DART --> PYA["Python במכשיר"]
  PYA --> PCACHE["מטמונים בתיקייה הפרטית"]
```
*תרשים 4.5: איפה כל רכיב שומר מידע. ה-Web (Redis) לא מופיע בתרשים כי הוא הוצא משימוש.*

בשלב 3 בדקה הריצה D שקובץ העמדות של המשתמש לא השתנה (אומת בהרצה: D-E2E-08, "saved_stations.json של המשתמש: לא השתנה"). כל המטמונים הופנו לתוך עותק מבודד (`docs/manual/tests/iso_env.sh`).

---

## 4.8 מפת מודולים וקבצים

| קובץ / תיקייה | שורות | פלטפורמה | תפקיד |
|---|---|---|---|
| `main.py` | 2,462 | Desktop | חלון PyQt5, דשבורד, workers, הפעלת שרתים, לוג |
| `MAP.py` | 7,674 | Desktop + Web | מחולל `map.html`: Leaflet, כל הכלים ב-JavaScript |
| `weather_server.py` | 2,633 | Desktop | שרת 5002, ~45 נתיבים, תור jobs |
| `geo_server.py` | 85 | Desktop | שרת 5003: NOTAM ו-Google |
| `flight_server.py` | 336 | Desktop | שרת 5004: FR24 |
| `server_common.py`, `metrics.py`, `app_token.py`, `ports.py` | 53, 52, 76, 9 | Desktop | הכנה משותפת לשרתים, מדדים, טוקן, פורטים |
| `notam_drones.py`, `notam_categories.py` | 290, 60 | Desktop | שליפת NOTAM וסיווג ל-7 קטגוריות |
| `uas_coordination_zones.py`, `airport_ctr_zones.py`, `icao_glossary.py` | 213, 86, 105 | Desktop | נתונים סטטיים: 18 אזורי תיאום, גבולות CTR, מילון |
| `radar_*.py`, `area_*.py`, `rocket_model.py`, `mpm_api.py`, `mpm/` | ר' 4.2.2 | Desktop + Android | מנועי החישוב המשותפים |
| `srtm_dem.py`, `elev_cache.py`, `met_cache.py` | 216, 124, 144 | Desktop + Android | גבהים מקומיים ומטמונים |
| `radar_android.py` | 481 | Android | כניסה ל-Python מה-Kotlin לכלי המכ"ם ולמאזור לאזור |
| `security_checks.py`, `cis_checks.py`, `test_requests.py` | 275, 517, 380 | Desktop | בדיקות האבטחה והתקינות שהדשבורד מריץ |
| `radar-profiles/` | 13 קבצים | Desktop + Android | ספריית סוגי מכ"ם מנתונים פומביים |
| `maps-gui-android-src/lib/` | ~13,000 | Android | קוד Flutter (המקור היחיד לעריכה) |
| `maps-gui-android-src/android_*` | — | Android | מניפסט, Gradle, `MainActivity.kt` (מועתקים בבנייה) |
| `build_apk.ps1` | 273 | Android | בניית APK בעותק `maps-gui-android/` |
| `web/` | — | Web | `app.py`, `api/*.py`, `lib/*.py`, `public/index.html`, `vercel.json` |
| `map.html`, `saved_stations.json` | — | Desktop | פלט מחולל ונתוני משתמש, שניהם שמורים ב-git |
| `qwebchannel.js`, `heatmap.html` | — | — | לא בשימוש בקוד; נשארו בהחלטת הבעלים (`docs/DEPENDENCIES.md:47,134-135`) |

(אומת בקוד: `wc -l` ורשימת קבצים, 05/12/2026.)

### 4.8.1 קבוצות קבצים נוספות

קבצים שלא מתוארים אחד-אחד במדריך, לפי קבוצה. הספירה לפי `git ls-files` ב-06/12/2026 (אומת בקוד).

| קבוצה | כמה קבצים | מה יש בה | הערה |
|---|---|---|---|
| `tests/` | 32 | חבילות הרגרסיה של הפרויקט (למשל `test_los_target_ref.py`, ‏`test_srtm_dem.py`, ‏`test_radar_physics.py`), שחזורי באגים `test_f011..f014`, ‏`test_requests_mocked.py` | הרשימה המלאה של מה שרץ: `tests/run_regression.py:23-59`. הרצה: סעיף 6.17 |
| `maps-gui-android-src/lib/models/` | 11 | מבני הנתונים של אפליקציית ה-Android (מכ"ם, עמדה, תוצאות כלים) | קוד Dart, נקרא בשלב 2 (`_analysis/04_android.md`) |
| `maps-gui-android-src/lib/services/`, ‏`lib/widgets/`, ‏`lib/data/` | 3, ‏6, ‏4 | גשרים לקוד ה-Python ולקבצים (`file_bridge.dart`, ‏`mpm_bridge.dart`), רכיבי מסך (`scroll_pane.dart`, ‏`radar_track_layers.dart`), ונתונים סטטיים (`airport_ctr_zones.dart`, ‏`uas_coordination_zones.dart`) | הנתונים הסטטיים זהים בתוכנם לקובצי ה-Python המקבילים (הסקה, לפי השמות והניתוח) |
| `maps-gui-android-src/android_*` | — | קובצי הבנייה של Android: ‏`android_build.gradle.kts`, ‏`android_settings.gradle.kts`, ‏`android_gradle-wrapper.properties` | מועתקים לתיקיית הבנייה על ידי `build_apk.ps1` |
| `radar-profiles/*.json` | 13 | פרופיל לכל סוג מכ"ם: תדר, הספק, טווחים | ספריית המכ"מים, סעיף 6.31 |
| `data/projectiles/` | 2 | נתוני פגז 155 מ"מ גנרי: `generic_155.json` וטבלת הגרר `generic_155_aero.csv` | משמשים את המנוע הבליסטי, פרק 8 |
| `icons/` | 4 | סמלי הנורות (ירוק, אדום, כבוי) וסמל שמירת היומן ב-Desktop | — |
| `wa-status/` | 5 | כלי העדכונים לוואטסאפ: הקוד, ‏README, דוגמת הגדרות (`config.example.json`), קטע הוראות (`CLAUDE_SNIPPET.md`) | סעיף 6.20. הקבצים `config.json` ו-`session/` לא נמצאים ב-git ולא נקראו |
| `.vscode/` | 2 | הגדרות עורך הקוד VS Code: הרחבות מומלצות וטעינת `.env` לחלון הפקודות | לא משפיע על האפליקציה |
| `.qa/` | 80 | דוחות QA ואבטחה קודמים, סקריפטים שבנו אותם, וצילומי השוואה | מקור עזר בלבד. טענות ממנו אומתו מול הקוד לפני שנכנסו למדריך |
| `maps-gui-secure/` | 13 | עותק ישן של קבצי ה-Desktop | לא מתוחזק ולא בשימוש (לפי `_coverage.md`). אין לערוך אותו במקום הקוד הפעיל |
| `מדריך-הפעלה-Android.pdf` | 1 | המדריך הקודם למשתמש Android | לא שונה במסגרת המדריך הזה. סתירות מולו: פרק 15 |

---

## 4.9 נקודות ארכיטקטוניות שכדאי לדעת

| נקודה | השלכה | מקור |
|---|---|---|
| קוד JavaScript של כל הכלים נכתב כמחרוזות Python בקובץ אחד | קשה לבדוק ולתחזק; אין בדיקות יחידה ל-JavaScript | `MAP.py` (אומת בקוד) |
| לוגיקה כפולה: Desktop (Python ו-JS), Android (Dart), Web (עותק ישן) | שינוי בנוסחה צריך להיעשות בכמה מקומות; ה-Web כבר נפרד בפועל | `api_service.dart:775-825` (הערה "זהות בדיוק"), B3-01b |
| "שרת פעיל" לפי יצירת תהליך בלבד | שרת שקרס ייראה ירוק | `main.py:1716-1728` |
| הריגת כל מאזין על 5002–5004 בעליית החלון | עלול להרוג תוכנה אחרת של המשתמש | `main.py:822-832` |
| Python ב-Android על ה-thread של הממשק | קריאה סינכרונית ארוכה עלולה לגרום לגמגום | `radar_track_controller.dart:21-22` (הערה); ההשפעה: הסקה |

פירוט הבאגים והחוב הטכני ב-[פרק 13](13_bugs_debt.md), והצעות השיפור ב-[פרק 12](12_improvements.md).
