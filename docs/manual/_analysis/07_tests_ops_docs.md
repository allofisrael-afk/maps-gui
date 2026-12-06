# 07: בדיקות, התקנה ותפעול, ותיעוד קיים

תחום: `tests/`, `.qa/run5/tests/`, קבצי התקנה ורישוי, התיעוד הקיים (README, SRS, מדריכים, תוכניות), `.qa/*.md` והיסטוריית git.
נכתב: 04/12/2026, שלב 2 (ניתוח, קריאה בלבד). שום דבר לא הורץ (חוץ מ-`git log` ו-grep). מקרא תוויות: **אומת בקוד** / **הסקה** / **לא ידוע**.

---

## 1. קבצים שנקראו

| קובץ | נקרא / נסרק | הערה |
|---|---|---|
| `tests/README.md` | נקרא | |
| `tests/run_regression.py` | נקרא | הרץ הראשי |
| `tests/self_test.py` | נקרא | |
| `tests/test_ballistics_api.py` | נקרא | |
| `tests/test_f011_radar_cancel_return.py`, `test_f012_no_stray_webmap.py`, `test_f013_osm_attribution.py`, `test_f014_secret_env_vars_coverage.py` | נקראו | |
| `tests/fuzz_r5_nan_params.py` | נקרא | |
| `tests/test_radar_physics.py` | נקרא | |
| `tests/test_radar_track.py`, `test_rocket_model.py`, `test_radar_placement.py` | נסרקו | כותרות, fixtures, רשימת `check(...)` |
| `tests/test_area_fire.py`, `test_area_fire_server.py`, `test_area_fire_android.py`, `test_area_track.py`, `test_doppler_heights.py`, `test_elev_cache.py`, `test_los_target_ref.py` | נסרקו | כותרות + כל שמות ה-`check` |
| `tests/test_met_cache.py`, `test_radar_physics_oracle.py`, `test_radar_service.py`, `test_srtm_dem.py`, `test_radar_android.py`, `test_radar_compare.py`, `test_r5_radar_algorithmic.py`, `test_r5_server_security.py` | נסרקו | כותרות, משתני סביבה, שמות `check` |
| `tests/test_requests_mocked.py` | נסרק | כותרת + `run_mocked_health_checks` + main |
| `tests/ui_area_multi_runs.py`, `tests/e2e_all_tools.py` | נסרקו | שורות 1-110 + מבנה הפונקציות |
| `tests/golden/radar_scenario_golden.json` | נסרק | 600 תווים ראשונים |
| `test_requests.py` (שורש) | נסרק | כותרת, ספירת `TestCase` |
| `.qa/run5/tests/README.md` | נקרא | |
| `.qa/run5/tests/test_r5_wa_sanitize.py`, `ui_r5_visual_and_controls.py` | נסרקו | 30 שורות ראשונות |
| `maps-gui-android-src/test/logic_test.dart` | נסרק | רשימת `group`/`test` בלבד |
| `.qa/regression_run.log`, `.qa/run5/flaky_runs.log`, `.qa/run5/perf_baseline.json` | נקראו | נתוני זמן ריצה |
| `requirements.txt`, `VERSION`, `LICENSE`, `.gitignore` | נקראו | |
| `.venv/pyvenv.cfg` | נקרא | גרסת Python |
| `docs/DEPENDENCIES.md` | נקרא | שורות ארוכות נחתכו ב-400 תווים; 2 תאים נקראו במלואם |
| `THIRD_PARTY_NOTICES.md` | נסרק | שורות 1-164 ו-481-489 (בלי טקסטי הרישיונות המלאים 164-480) |
| `docs/PLAN_BALLISTICS_AREA_FIRE.md` | נסרק | שורות 1-12, 26-46, 116-146 |
| `CLAUDE.md` | נקרא | (מופיע בהקשר) |
| `CLAUDE_PROMPT_NEW_CONVERSATION.md` | נסרק | כותרות, 133-157, grep |
| `MAPS-GUI_README.md` | נקרא 1-589; נסרק 590-732 | 590-732 היסטוריה ישנה (08-11/2026): כותרות + grep בלבד. הקובץ ארוך מדי לקריאה מלאה בהקשר הזמין |
| `MAPS-GUI_SRS.md` | נקרא 1-140 ו-2087-2244; נסרק השאר | 385KB. נקראו המבוא, הסביבה, ממשקים, התמדה, NFR, פערים, build. פרקי ה-FR-D (141-2086) נסרקו לפי כותרות בלבד — שייכים לתחומים אחרים |
| `מדריך-הפעלה-Desktop.md` | נסרק | כותרות, 1-50, 295-338 |
| `מדריך-הפעלה-Android.md` | נסרק | כותרות, 1-84, 334-374 |
| `.qa/progress.md` | נסרק | כותרות + 98-108 |
| `.qa/stage0_desktop.md` | נסרק | כותרות + 153-204 |
| `.qa/stage0_android.md`, `.qa/stage0_web.md` | נסרקו | כותרות בלבד |
| `.qa/asvs_l1_desktop_compliance.md` | נסרק | כותרות + 66-100 |
| `.qa/f028_fr24_licensing.md` | נקרא | |
| `mongodb-intro.html` | לא נקרא | ר' סעיף 13 |
| `__init__.py.txt` | נבדק | קובץ ריק (0 בתים, `ls -la`) |
| קוד תומך (לאימות טענות) | נסרק | `main.py` 776-836, 1706-1800, 2458-2462, grep; `server_common.py` 25-55; `app_token.py` 16-80; `elev_cache.py` 20-50; `met_cache.py` 25-40; `srtm_dem.py` 35-55; `weather_server.py` 1985-2050 grep; `ports.py`; `build_apk.ps1` grep; `geo_server.py` grep; `MAP.py` grep 95-115; `area_fire.py` 33-43 |
| git | `git log` | 80 commits, ר' סעיף 9.8 |

---

## 9. התקנה ותפעול

### 9.1 דרישות מערכת — Desktop

| רכיב | ערך | מקור | תווית |
|---|---|---|---|
| מערכת הפעלה | Windows בלבד בפועל | `main.py:826-830` משתמש ב-`netstat -ano` וב-`taskkill` ; `elev_cache.py:30` משתמש ב-`LOCALAPPDATA` (יש fallback ל-`~/.maps-gui`) | אומת בקוד (netstat/taskkill הם פקודות Windows; על מערכת אחרת החריגה נבלעת ב-`except Exception: pass`, שורה 832) |
| Python | 3.14 (ה-venv הקיים: 3.14.6) | `.venv/pyvenv.cfg:1-3`; `MAPS-GUI_SRS.md:125` | אומת בקוד |
| חבילות | `requests==2.33.0`, `PyQt5==5.15.11`, `PyQtWebEngine==5.15.7`, `python-dotenv==1.2.2`, `Flask==3.1.3`, `flask-cors==6.0.2`, `FlightRadarAPI==1.4.0`, `curl_cffi==0.16.1`, `psutil==7.2.2` | `requirements.txt:1-9` | אומת בקוד |
| אינטרנט | נדרש: Leaflet ו-Leaflet.heat נטענים מ-unpkg.com בכל פתיחת מפה; אריחי מפה; Open-Meteo; OpenWeather; NOTAM; FR24; הורדת משבצות SRTM מ-AWS | `MAP.py:202,298,300`; `THIRD_PARTY_NOTICES.md:133-157` | אומת בקוד (CDN); השאר הסקה מהתיעוד |
| מפתחות | קובץ `.env` בשורש: `OPENWEATHER_API_KEY`, `GOOGLE_API_KEY`, `FR24_USER`, `FR24_PASS`, `FR24_TOKEN` (ו-`ANOTHER_API_KEY` לא בשימוש) | `weather_server.py:24`, `geo_server.py:16`, `flight_server.py:101-103`, `server_common.py:32` (`load_dotenv()`) | אומת בקוד (שמות בלבד; התוכן לא נקרא) |
| מקום בדיסק | משבצת SRTM: ~7MB דחוס, ~26MB פתוח, לכל 1°×1° | `docs/DEPENDENCIES.md` שורת SRTM | הסקה (מהתיעוד) |
| Node.js | לא נדרש ל-Desktop. לא נמצא שימוש | — | הסקה |
| קובץ wheel מקומי `PyQt5-5.15.11-cp38-abi3-win_amd64.whl` בשורש | קיים בדיסק, מוחרג מ-git (`.gitignore`: `*.whl`) | `ls`; `.gitignore` | אומת בקוד. לא ידוע לשם מה (כנראה התקנה לא מקוונת) |

### 9.2 דרישות — Android (בנייה)

| רכיב | ערך | מקור | תווית |
|---|---|---|---|
| Flutter | 3.41.9-stable (מורד אוטומטית) | `build_apk.ps1:24` | אומת בקוד |
| Java | 17, מותקן דרך winget אם חסר | `build_apk.ps1:51-90` | אומת בקוד |
| Android SDK | `platform-tools`, `build-tools;35.0.0`, `platforms;android-35` | `build_apk.ps1:143-147` | אומת בקוד |
| רישיונות Android SDK | הסקריפט **מקבל אותם אוטומטית** בכתיבת קבצי hash לתיקיית `licenses` | `build_apk.ps1:132-139` | אומת בקוד. למדריך: מי שמריץ את הסקריפט מקבל בפועל את תנאי Android SDK בלי לראות אותם |
| Dart SDK | `>=3.3.0 <4.0.0`, Flutter `>=3.19.0` | `maps-gui-android-src/pubspec.yaml:8-9` | אומת בקוד |
| Python בתוך ה-APK | Chaquopy 17.2.0, CPython 3.14 | `docs/DEPENDENCIES.md` טבלת Android | הסקה (מהתיעוד) |
| שער רישוי | הבנייה נעצרת אם חבילה ב-`pubspec.lock` לא רשומה ב-`docs/DEPENDENCIES.md` או `THIRD_PARTY_NOTICES.md` | `build_apk.ps1:205-216` | אומת בקוד |
| חתימה | release נחתם במפתח debug | `maps-gui-android-src/android_app_build.gradle.kts:45` | אומת בקוד |
| פלט | `maps-gui-android\build\app\outputs\flutter-apk\app-release.apk` | `MAPS-GUI_README.md:263` | הסקה |

### 9.3 דרישות — Android (משתמש קצה)
- התקנת `app-release.apk` (חתום debug, ר' למעלה) — המדריך הקיים לא מסביר איך מתירים התקנה ממקור לא ידוע. `מדריך-הפעלה-Android.md:64-69`. **אומת בקוד** (היעדר ההסבר).
- הרשאות: `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `usesCleartextTraffic="true"`. `MAPS-GUI_README.md:183-187`. **הסקה** (לא אומת מול `AndroidManifest.xml` בתחום הזה).
- גרסה נוכחית: `2.1.0+3` (versionCode 3). ר' `CLAUDE_PROMPT_NEW_CONVERSATION.md:144`. **הסקה**. עדכון APK מעל גרסה קודמת דורש versionCode גבוה יותר וחתימה זהה (אותו מפתח debug של מכונת הבנייה). **הסקה** — אם הבנייה תעבור למכונה אחרת עם מפתח debug אחר, התקנה מעל גרסה קיימת תיכשל. **לא ידוע** אם המפתח מגובה.

### 9.4 התקנה — Desktop (מה שהקוד מחייב)
1. Python 3.14 על Windows. יצירת venv ב-`.venv` (`run_regression.py:19` מחפש בדיוק `.venv\Scripts\python.exe`). **אומת בקוד**.
2. `pip install -r requirements.txt`. **אומת בקוד** (הקובץ); `MAPS-GUI_README.md:119-122`.
3. יצירת `.env` בשורש עם המפתחות (ר' 9.1). **אין `.env.example` בשורש** (קיים רק `maps-gui-secure/.env.example`, `git ls-files`). **אומת בקוד**.
4. הרצה **מתוך שורש הריפו**: `python main.py`. הסיבה: השרתים מופעלים בנתיב יחסי `subprocess.Popen([sys.executable, "geo_server.py"])` (`main.py:1714,1725,1735`), המפה נטענת מ-`os.path.abspath("map.html")` (`main.py:805`), והלוג נכתב ל-`app_combined.log` יחסי (`main.py:37`). **אומת בקוד**.
5. בחלון: "הפעל שרתים" ואז "יצירת / איפוס מפה" (`מדריך-הפעלה-Desktop.md:37-44`). **הסקה** (מהמדריך; ה-GUI שייך לתחום אחר).

### 9.5 פורטים ותהליכים
- 5002 `weather_server.py`, 5003 `geo_server.py`, 5004 `flight_server.py` (`ports.py`). **אומת בקוד**.
- כל שרת רץ עם `debug=True, threaded=True` (`geo_server.py:85`, `weather_server.py:2634`, `flight_server.py:336`). **אומת בקוד**.
- בפתיחה `main.py` **הורג כל תהליך** שמאזין על 5002/5003/5004, גם אם אינו שייך לאפליקציה (`main.py:822-832`). **אומת בקוד**. חשוב למדריך: אפליקציה אחרת על הפורטים האלה תיסגר בכוח.
- טוקן הפעלה: `main.py:20` יוצר טוקן (`MAPS_GUI_APP_TOKEN`) שהשרתים יורשים; כל בקשה בלי כותרת `X-App-Token` נדחית ב-403 (`server_common.py:41,50-54`, `app_token.py:67-77`). שרת שמופעל ידנית בלי המשתנה לא אוכף טוקן (`app_token.py:69-70`). **אומת בקוד**.
- CORS: רק `file://` ו-`null`, ועוד מקורות מ-`MAPS_GUI_CORS_ORIGINS` (`server_common.py:45-47`). **אומת בקוד**.

### 9.6 מפתחות תצורה (משתני סביבה; שמות בלבד)

| משתנה | משמעות | ברירת מחדל | מקור |
|---|---|---|---|
| `MAPS_GUI_ELEV_CACHE` | נתיב מטמון הגבהים (`:memory:` = בלי קובץ) | `%LOCALAPPDATA%\maps-gui\elev_cache.sqlite`, אחרת `~/.maps-gui/elev_cache.sqlite` | `elev_cache.py:26-32` |
| `MAPS_GUI_MET_CACHE` | נתיב מטמון התחזית | `met_cache.sqlite` ליד מטמון הגבהים | `met_cache.py:30-38` |
| `MAPS_GUI_DEM` | הפעלת SRTM מקומי; `off`/`0`/`false`/`no` מכבים | `on` | `srtm_dem.py:40-41` |
| `MAPS_GUI_DEM_DIR` | תיקיית משבצות SRTM | `<תיקיית המטמון>\srtm` | `srtm_dem.py:44-48` |
| `MAPS_GUI_STATIONS_FILE` | קובץ העמדות השמורות | `saved_stations.json` ליד `weather_server.py` | `weather_server.py:1990-1991` |
| `MAPS_GUI_APP_TOKEN` | טוקן הפעלה (נוצר אוטומטית ב-`main.py`) | — | `app_token.py:16` |
| `MAPS_GUI_CORS_ORIGINS` | מקורות CORS נוספים, מופרדים בפסיק | ריק | `server_common.py:45` |
| `OPENWEATHER_API_KEY`, `GOOGLE_API_KEY`, `FR24_USER`, `FR24_PASS`, `FR24_TOKEN` | מפתחות שירותים (מ-`.env`) | — | ר' 9.1 |
| `ALLOWED_ORIGIN`, `KV_REST_API_URL/TOKEN`, `UPSTASH_REDIS_REST_URL/TOKEN` | Web בלבד (הוצא משימוש) | — | `web/lib/server_common.py:38`, `web/lib/job_store.py:31-32` |
| `QA_MUT_ROOT` | בדיקות מוטציה בלבד | — | `tests/test_r5_radar_algorithmic.py:20-21` |

כל השורה **אומת בקוד**.

### 9.7 נתוני משתמש, לוגים וגיבוי (Desktop)

| נתון | מיקום | הערה | תווית |
|---|---|---|---|
| עמדות שמורות ומכ"מים מוצבים | `saved_stations.json` בשורש הריפו | כתיבה אטומית (קובץ זמני + `fsync` + `os.replace`) וגיבוי `saved_stations.json.bak` לפני כל החלפה; בקריאה נופל לגיבוי אם הראשי פגום (`weather_server.py:2017,2033-2048`). תקרה 20 עמדות לכלי, שם עד 100 תווים, params עד 256KB (`weather_server.py:1993-1995`). **הקובץ במעקב git** (`.gitignore` הערה ליד `saved_stations.json`) | אומת בקוד |
| מטמון גבהים | `%LOCALAPPDATA%\maps-gui\elev_cache.sqlite` | שורד הפעלה מחדש; קובץ פגום מועבר הצידה כ-`.corrupt-*` ונוצר חדש (`tests/test_elev_cache.py:46-47`) | אומת בקוד |
| מטמון תחזית | `%LOCALAPPDATA%\maps-gui\met_cache.sqlite` | שעה טרייה; עד 48 שעות בכשל (`MAPS-GUI_README.md:377-378`) | אומת בקוד (נתיב); הסקה (זמנים) |
| משבצות SRTM | `%LOCALAPPDATA%\maps-gui\srtm\` | מורדות לפי צורך | אומת בקוד |
| לוג | `app_combined.log` בתיקיית העבודה | ארבעה תהליכים (main + 3 שרתים) כותבים לאותו קובץ דרך `logging.basicConfig` (`main.py:37`, `server_common.py:34`). **אין רוטציה** — הקובץ הנוכחי 4.7MB (`ls -la`). מוחרג מ-git | אומת בקוד |
| היסטוריית קלט | `coordinates_log.txt` (פורמט repr של Python), `city_log.txt` | append ללא הגבלה (`main.py:1835,1880`) | אומת בקוד |
| היסטוריית ערים/טיסות | `QSettings("MapApp","MapGUI")` = Registry של Windows | `main.py:818` | אומת בקוד |
| יומן בזיכרון | 500 שורות אחרונות | `main.py:39,841-842` | אומת בקוד |

**גיבוי מומלץ למדריך (הסקה):** להעתיק `saved_stations.json` (ו-`.bak`), ואת התיקייה `%LOCALAPPDATA%\maps-gui\` (מטמונים ומשבצות — אפשר לבנות מחדש, אבל זה צורך מכסה וזמן). אין כלי גיבוי מובנה. ייצוא/ייבוא JSON של מכ"מים קיים בממשק (`MAPS-GUI_README.md:477`).

**שדרוג (הסקה):** אין מנגנון שדרוג. Desktop רץ מהמקור: `git pull` + `pip install -r requirements.txt`. מבנה העמדות נושא `_schema_version` (`weather_server.py:2086`) לצורך הגירה עתידית. **שימו לב:** כי `saved_stations.json` במעקב git, `git pull` עלול להתנגש עם עמדות מקומיות או לדרוס אותן. **הסקה**.

### 9.8 היסטוריית גרסאות (git)
- 80 commits, כולם של המשתמש `allofisrael-afk`, מ-02/08/2026 עד 29/11/2026. התפלגות: 08/2026 — 26, 09 — 2, 10 — 6, 11 — 46. אין tags. **אומת בקוד** (`git log`).
- ציוני דרך: 06/08 `shared_preferences` + הקשחת `build_apk.ps1` (`68ae07fcd`); 23/08 "NEWVERSION" (`d3665f9c5`); 25/10 גרסת Web (`a6988576c`) ותיקוני דיפלוי; 10/11 כלי בליסטי (`c1abf7a99`, גם ה-commit הראשון של `tests/`); 14/11 Stage 7 (`2f693f7df`) ו-1.0.3 (`0be29cbf4`); 26/11 1.0.4 + כלי מעקב באנדרואיד (`bfdd312da`); 27/11 2.0.0 (`b27de3e65`, APK `5046cdcb3`, בנייה מחדש `3d3c26ea6`, `5707880ac`); 29/11 2.1.0 (`19de13267`, APK `54364fc1b`, `17a097fa9`). **אומת בקוד**.
- `VERSION` = `2.1.0`. **אומת בקוד**.
- `.env` מעולם לא נכנס ל-git (`git log --all -- .env` ריק). **אומת בקוד**.

---

## 2. רכיבים וקשרים (חבילת הבדיקות)

- **מבנה:** אין pytest. כל קובץ הוא סקריפט עצמאי עם פונקציית `check(name, cond)` שמדפיסה `[OK]`/`[FAIL]` ויוצא ב-`sys.exit(0/1)` (למשל `tests/self_test.py:24-26,80`). `.qa/stage0_desktop.md:186` מאשר: "pytest לא בשימוש". **אומת בקוד**.
- **הרץ:** `tests/run_regression.py` מריץ כל קובץ כתהליך נפרד עם `.venv\Scripts\python.exe` קבוע (`run_regression.py:19,67`), מתיקיית השורש, עם timeout ברירת מחדל 120 שנ' (`:62`), 300 ל-`ui_area_multi_runs.py` (`:39`), 400 ל-`test_area_fire.py` (`:40`), ו-900 לחבילות `--full` (`:99`). לכל חבילה מטמון גבהים זמני חדש ו-`MAPS_GUI_DEM=off` (`:66`). קוד היציאה תלוי רק ברגרסיה (`:105`). **אומת בקוד**.
- **שלוש קבוצות:** `REGRESSION_SUITES` (22 חבילות, `:23-46`), `BUG_REPRO_TESTS` (4, `:54-59`), `OPTIONAL_SUITES` (fuzz, `:49-51`). **אומת בקוד**.
- **בידוד מנתוני המשתמש:** כל בדיקה שמזריקה גבהים מזויפים מגדירה `MAPS_GUI_ELEV_CACHE` זמני לפני הייבוא; בדיקות שרת מפנות את קובץ העמדות לקובץ זמני (`MAPS_GUI_STATIONS_FILE` או השמה ל-`ws._STATIONS_FILE`), למשל `test_r5_server_security.py:27-28`, `test_radar_service.py:152-166`, `test_doppler_heights.py:15-18`. **אומת בקוד**.
- **החלפת רשת:** שליפות הגבהים מוחלפות בפונקציות (`ws._fetch_elevations = lambda ...`, `ra._http_elevations = ...`), `requests.get` ו-`urlopen` מוחלפים (`test_met_cache.py:91,108`), ו-`test_requests_mocked.py:38-49` חוסם כל `socket.connect` אמיתי. **אומת בקוד**.
- **Golden Master:** `tests/golden/radar_scenario_golden.json` (1,654 בתים) — ערכי ייחוס לתרחיש המכ"ם בשלושה מצבי סריקה. אם הקובץ חסר, הבדיקה **כותבת אותו מחדש ועוברת** (`test_r5_radar_algorithmic.py:230-234`). **אומת בקוד**.
- **תוצרי בדיקה בתוך הריפו:** `fuzz_r5_nan_params.py:53` כותב תמיד `.qa/run5/fuzz_nan_results.json`; `test_r5_radar_algorithmic.py --update-perf` כותב `.qa/run5/perf_baseline.json` (`:237-239`); `ui_r5_visual_and_controls.py` כותב ל-`.qa/run5/visual/`. **אומת בקוד**.

---

## 14א. מלאי חבילת הבדיקות (בסיס לתוכנית ההרצה בשלב 3)

הרצה מהשורש: `.venv\Scripts\python.exe tests\run_regression.py` (או `--full`). כל קובץ אפשר להריץ גם לבד: `.venv\Scripts\python.exe tests\<file>`.
זמנים: מדידות מ-26/11 (`.qa/run5/flaky_runs.log`, 4 ריצות) — **הסקה** לגבי הקוד הנוכחי, שהשתנה מאז. "לא ידוע" = אין מדידה.

| # | קובץ | מה בודק | ברגרסיה? | רשת | GUI | נוגע בנתוני משתמש | זמן משוער |
|---|---|---|---|---|---|---|---|
| 1 | `self_test.py` | מנוע `mpm/`: התכנסות dt, סחיפה, קוריוליס, אטווש, solve, calibrate, גאודזיה הלוך-חזור, solve_mv, גבולות qe | כן | לא | לא | לא | שניות (הסקה) |
| 2 | `test_ballistics_api.py` | `mpm_api`: trajectory/solve/solve_mv/table/calibrate/terrain_check/min_qe_for_crest, רכס סינתטי | כן | לא (`met: standard`, fetcher מזויף) | לא | לא | 13-16 שנ' |
| 3 | `test_radar_track.py` | `radar_track`: טווח, אזור עיוור, שטח, שדה אנכי, סקטור, תקרה, דופלר, מעקב | כן | לא | לא | לא | 0.2-0.4 שנ' |
| 4 | `test_rocket_model.py` | `rocket_model`: אנכי בוואקום מול ציולקובסקי (<0.5%), 45° אוויר מול ואקום | כן | לא | לא | לא | 0.2-0.3 שנ' |
| 5 | `test_radar_placement.py` | `radar_placement`: רשת מועמדים (13 במעגל 1 ק"מ/500 מ'), DemGrid, תרחיש רכס | כן | לא | לא | לא | 2-3 שנ' |
| 6 | `test_radar_physics.py` | חור דופלר ±MDV, n=20, MDV=0, שבר עיוור ≈2·MDV/v_b, אותה פונקציה בשרת, צמידת פרמטרים | כן | לא | לא | מייבא `weather_server` בלי מטמון זמני כשמורץ לבד (הסקה: לא כותב ערכים) | 0.4 שנ' |
| 7 | `test_radar_physics_oracle.py` | ערכי ייחוס מוחלטים: משוואת המכ"ם (יחסי חזקות), ריבוד, דופלר, טווח חד-משמעי, הפסד סריקה, קליטת פרמטרים כולל NaN/Inf | כן | לא | לא | לא | לא ידוע |
| 8 | `test_radar_service.py` | `radar_service`: parse_all, run_check, ray_profile, ביטול, run_placement; השרת דרך test client; ספריית פרופילים; radar_sites round-trip | כן | לא | לא | לא (קובץ עמדות זמני) | 0.5-0.8 שנ' |
| 9 | `test_radar_android.py` | `radar_android` דרך `mpm_api.dispatch_json`: בדיקה, מטמון, פרופיל, הצעת מיקום, רקטה, ביטול, פעולה לא מוכרת | כן | לא | לא | לא | 0.8-0.9 שנ' |
| 10 | `test_los_target_ref.py` | `/los` ו-`/los_radial` עם AGL/MSL, מרווח רכס, NaN | כן | לא (`requests.get` מזויף) | לא | לא | לא ידוע |
| 11 | `test_r5_radar_algorithmic.py` | תרחיש מייצג ב-3 מצבי סריקה, metamorphic, אנליטי, דטרמיניזם, convergence, Golden Master | כן | לא | לא | כותב golden אם חסר | 2-3.5 שנ' |
| 12 | `test_r5_server_security.py` | CORS, קלט לא-JSON, שמות HTML, NaN בפרמטרים, תקרת jobs (16 פעילים / 4 במקביל), גבולות placement; שורות `[REPRO-...]` לא מכשילות | כן | לא | לא | לא (קובץ זמני) | 1.3-1.6 שנ' |
| 13 | `test_elev_cache.py` | `elev_cache`: יצירה, שרידות, עיגול מפתח, עדכון, קובץ פגום, `:memory:`, בלי sqlite3, נתיב מחוץ לריפו | כן | לא | לא | לא | לא ידוע |
| 14 | `test_srtm_dem.py` | `srtm_dem`: שם משבצת, אינטרפולציה, ים=0, חור −32768, בקעת ים המלח −415, כיבוי, השלמה מ-Open-Meteo, `/elevation`, tile_status, radar_dem_fetch | כן | לא (משבצות סינתטיות בתיקייה זמנית) | לא | לא | לא ידוע |
| 15 | `test_met_cache.py` | `met_cache`: בחירת השעה, שימוש חוזר, מכסה (429) עם/בלי שמור, 48 שעות; דרך Desktop, Android ומאזור לאזור | כן | לא (מזויף) | לא | לא | לא ידוע |
| 16 | `ui_area_multi_runs.py` | ממשק Desktop אמיתי (QtWebEngine): חישובים במקביל במאזור לאזור, רדיאלי, דופלר, דופלר בגבהים, בדיקת מעקב, מכ"מים מוצבים | כן (timeout 300) | **כן, הסקה:** המפה טוענת Leaflet מ-unpkg (`MAP.py:202,298`); השרת מדומה בתוך הדף | **כן** — חלון Qt אמיתי מחוץ למסך (`:15-16`, לא offscreen) | לא (map.html זמני) | לא ידוע (עד 300 שנ') |
| 17 | `test_area_fire.py` | `area_fire`: רשתות, קלט שגוי, ביטול, גובה חסר, ספירות, דיוק (≤10 מ', ≤0.3 מיל), סינונים, רכס, מדרון, נראות מכ"ם | כן (timeout 400) | לא | לא | לא | ~3 דק' (`tests/README.md`) |
| 18 | `test_area_track.py` | `area_track`: משיק = עיוור דופלר, רדיאלי מזוהה, זהות למסלול בודד, שני מכ"מים, בלי גובה, ביטול | כן | לא | לא | לא | לא ידוע |
| 19 | `test_doppler_heights.py` | `/radar_doppler/start` עם `tgt_h/tgt_ref`, `/radar_doppler/evaluate_route/start` עם `alt_override_m` | כן | לא | לא | לא | לא ידוע |
| 20 | `test_area_fire_server.py` | נקודות הקצה `/ballistics/area/*`: estimate/start/status/visibility/csv/cancel, רזולוציה, מדגם, CSV מוגן מהזרקת נוסחה, ProcessPoolExecutor | כן | לא | לא | לא | לא ידוע (תהליכים מרובים) |
| 21 | `test_area_fire_android.py` | שכבת האנדרואיד של מאזור לאזור דרך `dispatch_json` | כן | לא | לא | לא | לא ידוע |
| 22 | `test_radar_compare.py` | `compare_sites` ו-`/radar_track/compare` | כן | לא | לא | לא | לא ידוע |
| 23-26 | `test_f011..f014` | שחזור ממצאים סגורים: cancel ב-Web מחזיר 200; `web/map.html` לא קיים; ייחוס OSM ב-MAP.py; `ANOTHER_API_KEY` בסריקה | כן, כ-repro (לא משפיעים על קוד היציאה) | לא | לא | לא | שניות |
| 27 | `fuzz_r5_nan_params.py` | NaN/±Inf בכל 29 פרמטרים × 3 מצבי סריקה = 261 צירופים, תהליך נפרד, timeout 8 שנ' לכל אחד; יוצא 1 כל עוד יש צירוף לא נקי (F-032) | רק `--full` | לא | לא | כותב `.qa/run5/fuzz_nan_results.json` | "כמה דקות" (`tests/README.md`); עד 261×8 שנ' במקרה הגרוע |
| 28 | `test_requests_mocked.py` | 37 בדיקות התקינות של `test_requests.py` מול קוד ה-routes של 3 השרתים, הכול ממוקה, socket חסום | **לא** (לא ברשימות של `run_regression.py`) | לא | לא | לא | 3.8-4.6 שנ' |
| 29 | `e2e_all_tools.py` | כל הכלים ב-`map.html` מול שרת בדיקה אמיתי על 5002, עם עותק זמני של העמדות ופרופיל דפדפן בזיכרון; בודק שה-hash של `saved_stations.json` לא השתנה | לא (אופציונלי) | **כן**: Open-Meteo (גבהים, צורך מכסה), CDN, אריחים | **כן** | לא (מבודד, ובודק זאת) | "כמה דקות" (`e2e_all_tools.py:12`). נעצר (יציאה 2) אם 5002 תפוס או אין `map.html` |
| 30 | `test_requests.py` (שורש) | 37 בדיקות תקינות + 4 בדיקות עומס מול שרתים חיים | לא | **כן**: שירותים חיצוניים אמיתיים, כולל עם מפתחות | לא | לא | לא ידוע. מול שרת שהופעל מהאפליקציה יקבל 403 בגלל הטוקן (`MAPS-GUI_README.md:451`) |
| 31 | `.qa/run5/tests/test_r5_wa_sanitize.py` | מסנן הפרטיות של wa-status (hypothesis) | לא | לא | לא | לא | לא ידוע. דורש `.qa\.venv` עם hypothesis |
| 32 | `.qa/run5/tests/ui_r5_visual_and_controls.py` | צילומי ייחוס (סף 1%), מלאי כפתורים | לא | כן (אריחים/CDN; שרת 5002 לרשימות) | כן | כותב ל-`.qa/run5/visual/` | לא ידוע. **נתיב קשיח** `D:\PY-IS\maps-gui\map.html` (`:20`) |
| 33 | `maps-gui-android-src/test/logic_test.dart` | 24 בדיקות: מפענח המדריך, מגבלות LOS וגזרה, AreaFireController, דופלר בגבהים, חישובים במקביל, "מה חדש", פס גלילה, גזרות | לא (Flutter) | לא | לא | לא | לא ידוע. הרצה: `flutter test test/logic_test.dart` מתוך `maps-gui-android-src`, **אחרי העתקת** `מדריך-הפעלה-Android.md` ל-`assets/user_guide.md` (`tests/README.md`) |

כל העמודות "מה בודק", "ברגרסיה", "GUI" ו"נוגע בנתוני משתמש" — **אומת בקוד** (קבצים ושורות בסעיף 2). זמנים — **הסקה** ממדידות ישנות.

**סיכום לתוכנית ההרצה (הסקה):**
- `run_regression.py` הרגיל: 22 חבילות + 4 repro. דורש `.venv` עם PyQt5/QtWebEngine (בגלל #16), סשן Windows עם תצוגה, ואינטרנט ל-CDN (בגלל #16). זמן כולל משוער 5-10 דקות (שולט: `test_area_fire.py` ~3 דק', `ui_area_multi_runs.py` עד 5 דק'). קודם לכן (26/11, 10 חבילות) כל החבילות יחד לקחו ~30 שנ'.
- `--full`: עוד עד 15 דקות (תקרת 900 שנ'), ויציאה 1 צפויה כל עוד F-032 פתוח.
- בלי GUI/אינטרנט: להריץ כל קובץ לבד, בלי #16, #29, #30, #32.
- `test_requests_mocked.py` כדאי להוסיף ידנית — הוא לא ברגרסיה.

---

## 3. תהליכים (תפעוליים)

### 3.1 הרצת הרגרסיה
- **מפעיל:** המפתח, ידנית. אין CI (לא נמצא `.github/workflows` או קובץ CI אחר בתחום שנסרק — **לא ידוע** אם קיים במקום אחר).
- **קלט:** `--full` אופציונלי.
- **שלבים:** 22 חבילות לפי הסדר → 4 repro → (עם `--full`) fuzz. `run_regression.py:76-105`.
- **פלט:** שורות `[OK]`/`[FAIL]` לכל חבילה עם `exit=`; `[CLOSED - נסגר]`/`[OPEN - עדיין משוחזר]` ל-repro; סיכום "רגרסיה: X/22 עברו". בכשל מודפסים 2,000 התווים האחרונים של stdout/stderr. **אומת בקוד**.
- **שגיאות:** חריגת זמן מוצגת כ-`[TIMEOUT] חרג מ-N שניות - נבדק כ-FAIL` (`:72`). **אומת בקוד**.
- **הצלחה:** קוד יציאה 0 (`:105`).

### 3.2 עדכון ייחוס (Golden / perf / visual)
- `tests/test_r5_radar_algorithmic.py --update-golden` כותב מחדש את `tests/golden/radar_scenario_golden.json`; `--update-perf` כותב `.qa/run5/perf_baseline.json`. `ui_r5_visual_and_controls.py --update-baseline`. לפי `tests/README.md` — רק באישור. **אומת בקוד**.

### 3.3 e2e מבודד
- **תנאים:** `map.html` קיים (נוצר בהפעלת האפליקציה) ופורט 5002 פנוי; אחרת יציאה 2 עם הודעה: "map.html לא קיים. הפעל את האפליקציה פעם אחת (יצירת מפה) ונסה שוב." / "פורט 5002 תפוס (כנראה האפליקציה פתוחה). סגור את השרתים והרץ שוב, כדי שהבדיקה לא תיגע בנתונים שלך." / "שרת הבדיקה לא עלה." (`e2e_all_tools.py:54-79`). **אומת בקוד**.
- **שלבים:** hash לקובץ העמדות → עותק זמני → שרת בדיקה עם טוקן אקראי → דפדפן off-the-record מחוץ למסך → כל הכלים → השוואת hash. **אומת בקוד**.

### 3.4 בניית APK
ר' 9.2. רק דרך `build_apk.ps1` ורק באישור מפורש (`CLAUDE.md`, `MAPS-GUI_README.md:265`). המדריך לא צריך להורות למשתמש קצה לבנות.

---

## 4. אלגוריתמיקה
לא רלוונטי לתחום (האלגוריתמים עצמם בתחומים אחרים). ערכי ייחוס שימושיים לאימות, מתוך הבדיקות:
- רקטה אנכית בוואקום: m0=100 ק"ג, דלק 40, בעירה 10 שנ', דחף 5,000 N → ṁ=4 ק"ג/ש', ve=1,250 מ'/ש', v_burnout = 1250·ln(100/60) − 9.80665·10 ≈ 638.5 − 98.1 ≈ 540.4 מ'/ש'. `tests/test_rocket_model.py:39-50`. **הסקה** (חישוב ידני מהנוסחה בקוד).
- מהירות עיוורת בסיסית: λ=0.1 מ', PRF=1000 → v_b = λ·PRF/2 = 50 מ'/ש'; עם MDV=5 שבר המהירויות העיוורות ≈ 2·5/50 = 20%. `tests/test_radar_physics.py:31-46`. **אומת בקוד**.
- רשת מועמדים: רדיוס 1,000 מ', מרווח 500 → 13 נקודות. `tests/test_radar_placement.py:35-36`. **אומת בקוד**.
- רשת מאזור לאזור: ריבוע 2×2 ק"מ, 500 מ' → 16 נקודות; 200 מ' → 100. `tests/test_area_fire.py:41-42`. **אומת בקוד**.

## 5. GUI
לא רלוונטי לתחום (ממשק הבדיקות הוא קונסולה). ה-GUI של "דשבורד תהליכים" → "בדיקת תקינות" מריץ את `test_requests.run_health_checks` עם הטוקן (`main.py:15,21,184`). **אומת בקוד**.

## 6. קטגוריות וסיווגים (בחבילת הבדיקות)
- **חבילות:** רגרסיה (חובה) / repro (לא משפיע על יציאה) / אופציונלי `--full`. `run_regression.py:23-59`. **אומת בקוד**.
- **שורות REPRO בבדיקת האבטחה:** `REPRO-CONFIRMED` = הממצא קיים, `REPRO-NOT-REPRODUCED` = לא קיים; לא מכשילות. `test_r5_server_security.py:37-39`. **אומת בקוד**.
- **fuzz:** `ok` / `EXC:<סוג>` / `HANG` (מעל 8 שנ') / `exit<N>`. `fuzz_r5_nan_params.py:31-48`. **אומת בקוד**.
- **סתירה קלה:** הכותרת `BUG_REPRO_TESTS` והתגובה "צפויות להיכשל כרגע" (`run_regression.py:53`, `:84`) — בפועל כל הארבע עוברות ומסומנות סגורות (`tests/README.md`). **אומת בקוד**.

## 7. משתמשים והרשאות
משתמש יחיד, אין התחברות (`MAPS-GUI_SRS.md:119`). ההגנה היחידה על השרתים המקומיים: טוקן הפעלה לכל ריצה + CORS מוגבל (ר' 9.5). **אומת בקוד**.

---

## 8. אבטחת מידע (בתחום התפעול והתיעוד)

| # | ממצא | חומרה | מיקום | הצעה |
|---|---|---|---|---|
| S1 | טוקן FR24 (מחרוזת cookie `_frPl`) קשיח בקוד האנדרואיד, במעקב git, ונארז בכל APK. מתועד כסיכון מקובל (D2) | גבוה | `maps-gui-android-src/lib/services/api_service.dart:235` וגם העותק `maps-gui-android/lib/services/api_service.dart` | להחליף טוקן (rotation) ולהוציא מהקוד; לפחות לציין במדריך שה-APK מכיל אישור גישה |
| S2 | שלושת השרתים רצים עם `debug=True` (Werkzeug debugger ו-reloader). **הסקה:** ה-debugger הוא middleware שעוטף את האפליקציה, ולכן ייתכן שבקשות ה-debugger לא עוברות דרך `before_request` של הטוקן; הקונסולה מוגנת ב-PIN | בינוני | `geo_server.py:85`, `weather_server.py:2634`, `flight_server.py:336`; גם `MAPS-GUI_SRS.md` NFR-031 | `debug=False` בהפעלה מ-`main.py` |
| S3 | `saved_stations.json` (מיקומי מכ"מים ועמדות שהמשתמש שמר) במעקב git לפי החלטת המשתמש; 9 commits נגעו בו. לפי זיכרון הפרויקט הריפו ציבורי (לא אומת כאן) | בינוני | `.gitignore` (הערה ליד `saved_stations.json`), `git log -- saved_stations.json` | לשקול שוב החרגה; לציין במדריך שהקובץ משותף דרך git |
| S4 | `main.py` הורג בכוח כל תהליך שמאזין על 5002-5004, גם תהליך זר | נמוך (זמינות) | `main.py:822-832` | לבדוק שם תהליך לפני הריגה |
| S5 | מיקומים וחיפושים נשמרים בטקסט גלוי ובלי הגבלת גודל: `app_combined.log` (ללא רוטציה, 4.7MB כרגע), `coordinates_log.txt`, `city_log.txt` | נמוך | `main.py:37,1835,1880`; `server_common.py:34` | `RotatingFileHandler`; לציין במדריך איפה הקבצים ואיך מוחקים |
| S6 | APK release חתום במפתח debug | בינוני | `maps-gui-android-src/android_app_build.gradle.kts:45` | מפתח חתימה ייעודי ומגובה |
| S7 | `build_apk.ps1` מקבל אוטומטית את רישיונות Android SDK | נמוך (משפטי) | `build_apk.ps1:132-139` | לציין זאת למי שמריץ את הסקריפט |
| S8 | שרת שמורץ ידנית (בלי `MAPS_GUI_APP_TOKEN`) לא אוכף טוקן | נמוך | `app_token.py:69-70` | לציין במדריך; להריץ שרתים רק דרך האפליקציה |

לא נמצא סוד ב-`tests/` או ב-`.qa/run5/tests/`. ב-`e2e_all_tools.py:38` נוצר טוקן אקראי לכל ריצה (לא סוד קבוע). `.env` לא בהיסטוריית git. **אומת בקוד**.

---

## 10. באגים, חוב טכני ופערי בדיקות

### 10.1 פערי בדיקות (תהליכים ואלגוריתמים בלי בדיקה אוטומטית)

| # | מה לא נבדק | מיקום | חומרה | הצעה |
|---|---|---|---|---|
| G1 | `main.py` כולו (חלון ראשי, הפעלה/עצירה של שרתים, הריגת "זומבים", דשבורדים, מזג אוויר לעיר/נ.צ, טיסות) | אין בדיקה שמייבאת את `main.py` | גבוה | בדיקת עשן ל-`start_servers`/`stop_servers` עם mock ל-`subprocess` |
| G2 | שכבות NOTAM: `notam_drones.py` (scraping + פרסור), `notam_categories.py`, `icao_glossary.py`, ו-`/uas_notams` | 0 בדיקות מייבאות אותם; `/uas_notams` לא מופיע באף בדיקה | גבוה | בדיקת פרסור מול HTML שמור (fixture) |
| G3 | שכבות סטטיות: `uas_coordination_zones.py`, `airport_ctr_zones.py` | 0 בדיקות | בינוני | בדיקת תקינות גיאומטריה (מצולע סגור, קואורדינטות בתחום) |
| G4 | `security_checks.py` (רק בדיקת רשימה אחת, F-014), `cis_checks.py` (0) | | בינוני | |
| G5 | `metrics.py`, `server_common.py`, `app_token.py` — אין בדיקת יחידה; הטוקן נבדק רק ב-e2e האופציונלי | | בינוני | בדיקת test client: בלי טוקן → 403, עם טוקן → 200, OPTIONS → מותר |
| G6 | נקודות קצה HTTP בלי אזכור בשום בדיקה: `/ballistics/calibrate`, `/ballistics/min_qe_for_crest`, `/ballistics/rocket`, `/ballistics/solve_mv`, `/ballistics/table`, `/ballistics/terrain_check`, `/radar_doppler/profile`, `/uas_notams` (מנוע הבליסטיקה עצמו נבדק דרך `mpm_api`) | grep מול 39 הנתיבים ב-3 השרתים | בינוני | |
| G7 | `geo_server.py`, `flight_server.py`, `/weather`, `/temp_grid`, `/heatmap_data` נבדקים רק ב-`test_requests_mocked.py`, **שלא נמצא ב-`run_regression.py`** | `run_regression.py:23-59` | בינוני | להוסיף לרשימת הרגרסיה |
| G8 | Android: רק `logic_test.dart` (לוגיקת state). אין בדיקות ל-`api_service.dart` (LOS במכשיר, fallback טיסות, NOTAM), אין בדיקות widget/אינטגרציה | `maps-gui-android-src/test/` | בינוני | |
| G9 | `web/` (מוצא משימוש) — רק F-011 | | נמוך | |
| G10 | `build_apk.ps1` (כולל שער הרישוי) ו-`wa-status` (רק המסנן, ב-`.qa/.venv`) | | נמוך | |
| G11 | מצבי קצה של קבצים: `saved_stations.json` פגום + `.bak` פגום, דיסק מלא, הרשאת כתיבה. חלקית ב-`test_r5_server_security.py` (שמירה אטומית) | | נמוך | |
| G12 | אין בדיקה שה-repo לא מכיל סודות (ה-FR24 token ב-S1 הוא דוגמה) | | בינוני | סריקת secrets ברגרסיה |

### 10.2 חוב טכני בחבילת הבדיקות

| # | ממצא | מיקום | חומרה | הצעה |
|---|---|---|---|---|
| T1 | בדיקה עם תנאי ריק: `mqc["qe_min"]["mils"] > mils_to_rad(452.05) * 0` תמיד נכון כש-qe חיובי. הבדיקה הבאה (שורה 90) מכסה את הכוונה | `tests/test_ballistics_api.py:86` | נמוך | להסיר את `* 0` או את התנאי |
| T2 | Golden Master נכתב מחדש ועובר אם הקובץ חסר — מחיקה בטעות מסתירה רגרסיה | `tests/test_r5_radar_algorithmic.py:230-234` | בינוני | להיכשל כשאין קובץ, ולכתוב רק עם `--update-golden` |
| T3 | חבילה בכותרת "רגרסיה, 0 רשת" (`run_regression.py:6-7`) כוללת את `ui_area_multi_runs.py`, שתלויה ב-GUI אמיתי ו(הסקה) ב-CDN של unpkg | `run_regression.py:39`; `MAP.py:202,298` | בינוני | להעביר ל-`--full` או לאפשר דילוג כשאין תצוגה/רשת |
| T4 | נתיב Python קבוע `.venv\Scripts\python.exe` — לא עובד בלי venv בשם הזה ולא בלינוקס | `run_regression.py:19` | נמוך | `sys.executable` |
| T5 | נתיב קשיח `D:\PY-IS\maps-gui\map.html` | `.qa/run5/tests/ui_r5_visual_and_controls.py:20` | נמוך | נתיב יחסי |
| T6 | `fuzz_r5_nan_params.py` כותב לקובץ במעקב git בכל ריצה | `tests/fuzz_r5_nan_params.py:53` | נמוך | לכתוב לתיקייה זמנית |
| T7 | `test_radar_physics.py` מייבא `weather_server` בלי `MAPS_GUI_ELEV_CACHE`/`MAPS_GUI_DEM` משלו; כשמורץ לבד (לא דרך הרגרסיה) הוא פותח את המטמון האמיתי. **הסקה:** לא כותב אליו ערכים | `tests/test_radar_physics.py:15` | נמוך | להגדיר משתנים כמו בשאר הקבצים |
| T8 | `pytest` לא בשימוש; אין דיווח מכונה (JUnit/JSON) | כל `tests/` | נמוך | |
| T9 | זמן הריצה האחרון שתועד (26/11) ישן; אין מדידה של 22 החבילות הנוכחיות | `.qa/run5/flaky_runs.log` | נמוך | למדוד בשלב 3 |

### 10.3 באגים / חוב תפעולי
- O1: `app_combined.log` גדל ללא הגבלה; 4 תהליכים כותבים לאותו קובץ בלי נעילה (`main.py:37`, `server_common.py:34`). נמוך. **אומת בקוד**.
- O2: האפליקציה חייבת לרוץ מתוך שורש הריפו (נתיבים יחסיים, 9.4). הפעלה מקיצור דרך עם תיקיית עבודה אחרת תיכשל או תיצור `map.html`/לוג במקום אחר. בינוני. **אומת בקוד** (הנתיבים); ההשלכה **הסקה**.
- O3: אין `.env.example` בשורש, ולכן אין תבנית למפתחות. נמוך. **אומת בקוד**.
- O4: `_kill_zombie_servers` (S4).

---

## 11. רעיונות לשיפור

| רעיון | תועלת | מאמץ | סיכון | עדיפות |
|---|---|---|---|---|
| להוסיף `test_requests_mocked.py` לרגרסיה | כיסוי 3 השרתים בכל ריצה | קטן (שורה אחת) | נמוך | גבוהה |
| דגל `--no-gui` / דילוג אוטומטי על `ui_area_multi_runs.py` כשאין תצוגה | רגרסיה שרצה בכל מקום | קטן | נמוך | בינונית |
| `.env.example` בשורש עם שמות המפתחות בלבד | התקנה ראשונה ברורה | קטן | נמוך | גבוהה |
| `RotatingFileHandler` ללוג | מונע גדילה | קטן | נמוך | בינונית |
| להפעיל את השרתים עם `cwd` מפורש = תיקיית `main.py` | הפעלה מכל מקום | קטן | נמוך | בינונית |
| פרק "גיבוי ושחזור" במדריך + כפתור "ייצוא כל הנתונים" | הגנה על עמדות | בינוני | נמוך | בינונית |
| בדיקות fixture ל-NOTAM | הכלי השביר ביותר (scraping) | בינוני | נמוך | בינונית |
| `debug=False` | אבטחה | קטן | נמוך (צריך לוודא שעצירה עדיין עובדת, `main.py:1756-1783`, `_terminate_process_tree`) | גבוהה |

---

## 12. סתירות תיעוד מול קוד

| # | התיעוד אומר | הקוד | תיעוד | קוד |
|---|---|---|---|---|
| C1 | `MAP.py` הוא f-string של ~1750 שורות | 7,674 שורות | `MAPS-GUI_README.md:65,284`; `MAPS-GUI_SRS.md` §9 #16; `CLAUDE_PROMPT_NEW_CONVERSATION.md:33` | `wc -l MAP.py` |
| C2 | `.venv` נוצר עם `virtualenv`, לא `venv` | נוצר עם `python -m venv --upgrade` | `MAPS-GUI_README.md:287`; `CLAUDE_PROMPT_NEW_CONVERSATION.md:49` | `.venv/pyvenv.cfg:5` |
| C3 | קיים `.env.example` בשורש | אין; רק `maps-gui-secure/.env.example` | `MAPS-GUI_README.md:83`; `tests/test_f014_secret_env_vars_coverage.py:3` | `git ls-files` |
| C4 | מזג אוויר לעיר ב-Desktop: OpenWeather + Google Geocoding | חיפוש העיר ב-`weather_server` דרך Nominatim; Google רק ב-`/geo_data`, שנקרא רק מבקרת ה-Web | `MAPS-GUI_README.md:39`; `MAPS-GUI_SRS.md:99,2094` (Google גם ב-`weather_server.py`) | `weather_server.py:26-36,113`; `MAP.py:25,109` (בתוך `_build_web_controls_js`) |
| C5 | Nominatim — Android בלבד | גם Desktop | `MAPS-GUI_SRS.md:2097` | `weather_server.py:36` |
| C6 | אין שום מנגנון אימות; כל שרת חשוף ללא הגנה | טוקן הפעלה + CORS מוגבל | `MAPS-GUI_SRS.md:131` | `server_common.py:41-54`; `app_token.py` |
| C7 | שתי הפלטפורמות לא משתפות קוד | האנדרואיד מריץ את `mpm_api.py`, `radar_*.py`, `area_fire.py` דרך Chaquopy | `MAPS-GUI_SRS.md:37` | `tests/test_radar_android.py:4-5`; `tests/test_area_fire_android.py:3` |
| C8 | ללא מסד נתונים | שני מטמוני SQLite | `MAPS-GUI_SRS.md:130` | `elev_cache.py`, `met_cache.py` |
| C9 | גרסת אפליקציה Android `1.0.0+1` | `2.1.0+3` | `MAPS-GUI_SRS.md:2132` | `maps-gui-android-src/pubspec.yaml:5` |
| C10 | התמדה Desktop: QSettings, לוגים, `weather_data.csv`/`heatmap.html` | חסרים `saved_stations.json`(+`.bak`), `elev_cache.sqlite`, `met_cache.sqlite`, `srtm/` | `MAPS-GUI_SRS.md:2121-2123` | 9.7 למעלה |
| C11 | רשימת נתיבי השרתים (8 נתיבים) | 39 נתיבים ב-3 השרתים | `MAPS-GUI_SRS.md:2106`; `MAPS-GUI_README.md:198-214` | grep `route(` |
| C12 | `map_state.dart` 460 שורות | 1,304 שורות | `MAPS-GUI_README.md:168` | `wc -l` |
| C13 | תאריך עדכון 14/11/2026 | התוכן מעודכן עד 29/11 (FR-D-314) | `MAPS-GUI_README.md:2`; `MAPS-GUI_SRS.md:3,2244` | `git log` |
| C14 | תוכנית מאזור לאזור: "טיוטה, עוד לא בוצע קוד"; רזולוציה קבועה 500/200 (החלטה 9); דילול מעל ~2,000 קווים (החלטה 15) | ממומש; רזולוציה לבחירה 50-5,000 מ'; מדגם למפה מעל 20,000; תקרת אימות 2,000 | `docs/PLAN_BALLISTICS_AREA_FIRE.md:3,37,43` | `area_fire.py:33-36`; `CLAUDE_PROMPT_NEW_CONVERSATION.md:149` |
| C15 | "רגרסיה (חייבת לעבור)": `self_test.py` ו-`test_ballistics_api.py` | 22 חבילות | `tests/README.md` (פסקה ראשונה) | `run_regression.py:23-46` |
| C16 | `run_regression.py` מדפיס "CLOSED - תוקן" | מדפיס `[CLOSED - נסגר]` | `tests/README.md` | `run_regression.py:87` |
| C17 | כל חבילות הרגרסיה 0 רשת חיצונית | `ui_area_multi_runs.py` טוען את `map.html` שמושך Leaflet מ-unpkg (הסקה) | `run_regression.py:6-7`; `tests/README.md` | `MAP.py:202,298`; `ui_area_multi_runs.py:284` |
| C18 | `requirements.txt` כולל "FlightRadar24" | שם החבילה `FlightRadarAPI` (המודול `FlightRadar24`) | `MAPS-GUI_README.md:126` | `requirements.txt:7` |
| C19 | ההיסטוריה "פרויקט לא תחת git" (עם הסתייגות פנימית) | ב-git | `MAPS-GUI_SRS.md:131` | `git log` |
| C20 | כותרת "מצב נוכחי (27/11/2026)" | מכילה אירועי 29/11 | `CLAUDE_PROMPT_NEW_CONVERSATION.md:143-144` | — |

### 12.1 המדריכים הקיימים: מבנה ופערים
- **`מדריך-הפעלה-Desktop.md`** (338 שורות, עודכן 29/11, 2.1.0): 0 שלושה דברים לדעת · 1 הפעלה ראשונה · 2 מכ"מים מוצבים · 3 קו ראייה · 4 רדיוס ראייה · 5 דופלר (5א הערכת מסלול) · 6 מסלול מותאם · 7 בליסטי (7א מעקב, 7ב הצעת מיקום, 7ג מאזור לאזור) · 8 שכבות · 9 כלי בקרה · 10 כשמשהו לא עובד.
  - **חסר (אומת בקוד, היעדר):** דרישות מערכת, התקנת Python וחבילות, קובץ `.env` ומפתחות, תיקיית העבודה (O2), פורטים והריגת תהליכים (S4), מיקום הנתונים והלוגים, גיבוי ושדרוג, ייחוסים ורישיונות (רק "אודות" בשורה אחת, `:315`), העובדה שה-Desktop לא מופץ (D1).
  - **שלב 1 "מריצים את `main.py`"** (`:39`) בלי תיקייה, בלי venv. **אומת בקוד**.
- **`מדריך-הפעלה-Android.md`** (374 שורות, 29/11, 2.1.0, מוטמע ב-APK): מה חדש · 0 · 1 התקנה והרשאות · 2 פריסה · 3 מכ"מים מוצבים · 4 סרגל עליון · 5 קו ראייה · 6 רדיוס ראייה · 7 דופלר (7א) · 8 מסלול מותאם · 9 בליסטי (9א מאזור לאזור) · 10 מעקב (10א) · 11 תפריט תחתון · 12 עמדות שמורות · 13 כשמשהו לא עובד · 14 מגבלות ידועות.
  - **חסר:** התקנה ממקור לא ידוע ועדכון מעל גרסה קודמת (9.3), מקום אחסון וגיבוי של עמדות (רק "נשמר במכשיר, עד 20", `:340`), נפח משבצות SRTM במכשיר, ייחוסים.
  - `מדריך-הפעלה-Android.pdf` — ארכיון ישן לפי המדריך עצמו (`:3`).
- לא נמצא תוכן מיושן בולט בחלקים שנסרקו של שני המדריכים מול הקוד שנבדק בתחום הזה. **הסקה** (נסרקו חלקית).

---

## 13. שאלות פתוחות / לא אומת

1. `mongodb-intro.html` — לא נקרא. לפי `docs/DEPENDENCIES.md` (שורת "Unused files") הוא קובץ לא בשימוש שנשאר לפי החלטת הבעלים. **לא ידוע** אם הוא קשור לפרויקט בכלל. כדאי להחריג מהמדריך.
2. `__init__.py.txt` — קובץ ריק בשורש. **לא ידוע** מה ייעודו.
3. האם הריפו ב-GitHub ציבורי (משמעות ל-S1, S3)? לא אומת כאן.
4. האם `ui_area_multi_runs.py` באמת נכשל בלי אינטרנט (Leaflet מ-CDN)? **הסקה**, לאמת בשלב 3.
5. זמן הריצה הנוכחי של 22 החבילות — **לא ידוע**.
6. האם מפתח ה-debug ששימש לחתימת ה-APK מגובה? (משפיע על עדכון גרסה אצל משתמשים).
7. האם יש CI כלשהו? לא נמצא בתחום שנסרק.
8. `MAPS-GUI_README.md` 590-732 ו-`MAPS-GUI_SRS.md` 141-2086 לא נקראו שורה-שורה (היקף). סתירות בתוכן ה-FR-D הן בתחום של סוכנים אחרים.
9. רישוי למדריך: האם ה-Desktop יחולק עם המדריך? לפי D1 הוא לא מופץ. אם המדריך כולל פרק Desktop ויחולק לאחרים — צריך החלטה של הבעלים.

### 13.1 חובות רישוי וייחוס שהמדריך צריך להזכיר (אומת בקוד/בתיעוד)
- **זכויות יוצרים:** "Copyright (c) 2024-2026 Israel Alalouf. All rights reserved." אסור להעתיק/להפיץ/לשנות בלי אישור בכתב (`LICENSE:1-9`). אין אחריות (`LICENSE:13-15`).
- **ייחוסי מפה ונתונים שחייבים להישאר גלויים** (`CLAUDE.md`; `MAP.py:935,945,955,964-965`):
  - OpenStreetMap contributors (ODbL); OpenTopoMap (CC-BY-SA) + SRTM; Esri, Vantor, Earthstar Geographics, and the GIS User Community; CARTO (אנדרואיד).
  - "Elevation & weather data by Open-Meteo.com" (CC BY 4.0, **שימוש לא-מסחרי בלבד**, D3).
  - "SRTM data courtesy of the U.S. Geological Survey".
  - "Weather data (c) OpenWeather".
  - "Recommendation ITU-R P.838-3 (ITU)" במודל הגשם (`MAP.py:4004,6970-6973`; D8).
  - The OpenSky Network; Israel Airports Authority (NOTAM); Israel eAIP (CTR) — תנאים **לא אומתו** (`THIRD_PARTY_NOTICES.md:152-155`).
- **צילומי מסך במדריך** יכללו אריחי מפה — יש לשמור את שורת הייחוס גלויה בצילום (הסקה מתנאי OSMF/Esri).
- **FlightRadar24:** השימוש מפר את תנאי השירות (סעיפים 2.3, 10.3), סיכון מקובל D2 (`.qa/f028_fr24_licensing.md`). המדריך לא צריך להציג את הכלי כשימוש מורשה.
- **Desktop לא מופץ** (PyQt5 GPL-3.0, D1). **Android מופץ**, וכל הרישיונות מוצגים באפליקציה: אודות → View licenses (`THIRD_PARTY_NOTICES.md:5,10-11`).
- Google Geocoding: לפי `THIRD_PARTY_NOTICES.md:150` רק בבקרת ה-Web שהוצאה משימוש.
- Leaflet (BSD-2-Clause) — קידומת "Leaflet" בשורת הייחוס צריכה להישאר (`docs/DEPENDENCIES.md`, טבלת Browser libraries).

---

## 14. הצעות לבדיקות שלב 3

| # | בדיקה | פקודה / קריאה | צפוי | רשת |
|---|---|---|---|---|
| R1 | רגרסיה מלאה | `.venv\Scripts\python.exe tests\run_regression.py` | "רגרסיה: 22/22 עברו", "ממצאים-פתוחים: 0/4", יציאה 0. למדוד זמן כולל ולכל חבילה | CDN בלבד (הסקה, #16) |
| R2 | `--full` | `... run_regression.py --full` | fuzz: כנראה `[OPEN - ממצא פתוח]` כל עוד F-032 פתוח; לרשום את מספר ה-non-ok מתוך 261 | לא |
| R3 | mocked health | `.venv\Scripts\python.exe tests\test_requests_mocked.py` | "סה"כ: 37/37 עברו", 0 חיבורי socket | לא (socket חסום) |
| R4 | רגרסיה בלי אינטרנט (לאמת C17) | R1 עם רשת מנותקת | צפי לפי ההסקה: `ui_area_multi_runs.py` נכשל או מגיע ל-timeout, כל השאר עוברים | לא |
| R5 | Golden חסר (T2) | בעותק מבודד: למחוק את ה-golden ולהריץ `test_r5_radar_algorithmic.py` | לפי הקוד: "golden written" ועובר. לפי משמעות הבדיקה: היה צריך להיכשל | לא |
| R6 | Dart | העתקת המדריך ל-`assets/user_guide.md` בעותק מבודד, `flutter test test/logic_test.dart` | 24 בדיקות עוברות | pub get (רשת ל-pub.dev) |
| R7 | e2e | `.venv\Scripts\python.exe tests\e2e_all_tools.py` כשהאפליקציה סגורה | יציאה 0, hash העמדות זהה. כשהאפליקציה פתוחה: יציאה 2 והודעת "פורט 5002 תפוס..." | **כן**: Open-Meteo (חינמי, בלי מפתח, צורך מכסה), CDN, אריחים. מותר לפי D-M2 |
| R8 | בלי `map.html` | e2e בתיקייה שאין בה `map.html` (עותק) | יציאה 2: "map.html לא קיים..." | לא |
| R9 | טוקן (G5) | test client של `weather_server` עם `MAPS_GUI_APP_TOKEN=x`: בלי כותרת / כותרת שגויה / נכונה / OPTIONS | 403 + "בקשה בלי טוקן הפעלה תקין" / 403 / 200 / לא 403 | לא |
| R10 | CORS | בקשה עם `Origin: https://evil.example` ועם `Origin: file://` | בלי `Access-Control-Allow-Origin` לזר; עם הכותרת ל-`file://` | לא |
| R11 | עמדות: גבולות | `/stations/save` עם שם באורך 100 / 101, params 256KB / 256KB+1, העמדה ה-20 / ה-21 לכלי, כלי לא מוכר, גוף ריק | 100 ו-256KB ו-20 מתקבלים; 101, מעבר ל-256KB ו-21 נדחים או נחתכים (לאמת מה הקוד עושה ולהשוות למשמעות "תקרה"); כלי לא מוכר → 400 | לא (קובץ זמני) |
| R12 | עמדות: שחזור | קובץ ראשי פגום + `.bak` תקין; שניהם פגומים | נטען מה-`.bak`; שניהם פגומים → רשימה ריקה בלי קריסה (לאמת) | לא |
| R13 | מטמון גבהים: נתיב | `elev_cache.default_path()` עם/בלי `MAPS_GUI_ELEV_CACHE`, בלי `LOCALAPPDATA` | env; `%LOCALAPPDATA%\maps-gui\elev_cache.sqlite`; `~/.maps-gui/...` | לא |
| R14 | `MAPS_GUI_DEM` | ערכים `off`, `OFF`, `0`, `false`, `no`, `` (ריק), `yes` → `srtm_dem.enabled()` | False ×4 לראשונים; ריק → True (הקוד: רק ערכים מפורשים מכבים); `yes` → True | לא |
| R15 | תיקיית עבודה (O2) | הפעלת `main.py` מתיקייה אחרת (עותק מבודד, בלי לגעת ב-5002 של המשתמש) | לפי הקוד: השרתים לא עולים (`geo_server.py` לא נמצא) — לתעד את ההודעה ביומן | תלוי |
| R16 | ייחוסים | `MAP.create_map(output_path=<temp>)` וחיפוש מחרוזות הייחוס ב-HTML | כל מחרוזות 13.1 קיימות; `attributionControl` לא מבוטל | לא |
| R17 | שער הרישוי | בעותק מבודד: להוסיף חבילה בדויה ל-`pubspec.lock` ולהריץ רק את בלוק השער | `License gate: packages not registered...` ועצירה | לא |

הערה: R7 ו-R1 (CDN) נוגעים בשירותים ציבוריים חינמיים בלבד. שום בדיקה ברשימה לא דורשת את המפתחות מ-`.env`; `test_requests.py` המקורי (#30) **לא** להריץ, כי הוא פונה לשירותים עם מפתחות (D-M2).

