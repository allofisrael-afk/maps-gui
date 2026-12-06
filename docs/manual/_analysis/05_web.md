# 05 — גרסת ה-Web (Vercel) — הערות ניתוח, שלב 2

תחום: כל מה שתחת `web/` (`app.py`, `api/*.py`, `lib/*.py`, `public/index.html`, `build_web.py`, `vercel.json`, `requirements.txt`), השוואה מול המקבילים בשורש, ומקורות משניים (`MAPS-GUI_SRS.md` §3.24–3.28, `docs/DEPENDENCIES.md`, `.qa/findings_data.py`).

> **עובדת-מפתח לפני הכול:** לפי התיעוד, האתר הציבורי (`map.yechielalaluf.com`) **הורד לגמרי ב-11/11/2026 ולא יוחזר** (`.qa/findings_data.py:74`, `:85`, `:103`; `.qa/build_executive_html.py:60`), וה-SRS כותב בכמה מקומות "המראה ב-Web לא עודכן, כי ה-Web הוצא משימוש" (`MAPS-GUI_SRS.md:627`, `:772`, `:1854`). `docs/DEPENDENCIES.md:103` מסמן "Web version (retired)". הקוד עצמו עדיין בריפו, ללא שום סימון retired בתוכו. **לכן כל מה שכתוב כאן מתאר קוד רדום. ההשפעה בפועל קיימת רק אם מישהו יפרוס אותו שוב.** (הסקה, על סמך התיעוד. מצב חשבון ה-Vercel עצמו: **לא ידוע**.)

---

## 1. קבצים שנקראו

| קובץ | נקרא / נסרק | הערה |
|---|---|---|
| `web/app.py` | נקרא | נקודת כניסה יחידה ל-Vercel |
| `web/build_web.py` | נקרא | שלב ה-build |
| `web/vercel.json` | נקרא | |
| `web/requirements.txt` | נקרא | |
| `web/lib/job_store.py` | נקרא | Redis ל-jobs |
| `web/lib/stations_store.py` | נקרא | Redis לעמדות שמורות |
| `web/lib/server_common.py` | נקרא | + diff מול השורש |
| `web/lib/ports.py` | נקרא | זהה לשורש |
| `web/lib/notam_drones.py` | נסרק (diff מלא מול השורש + שורות URL/TTL) | |
| `web/lib/notam_categories.py`, `uas_coordination_zones.py`, `airport_ctr_zones.py`, `icao_glossary.py` | נסרקו (`diff -q`, זהים byte-for-byte לשורש) | |
| `web/api/geo.py` | נקרא | + diff מול `geo_server.py` |
| `web/api/flight.py` | נקרא | + diff מול `flight_server.py` |
| `web/api/ballistics.py` | נקרא | |
| `web/api/weather.py` (1721 שורות) | נקרא חלקית: 1–860, 863–1069, 1120–1349, 1540–1721; נסרק (grep) 1350–1540 | + diff מבני מול `weather_server.py` |
| `web/public/index.html` (4960 שורות) | נסרק (grep לבקרות, `serversRunning`, `localhost`, `innerHTML`, popups, attribution) | עותק build מחויב, מ-10/11 |
| `MAP.py` | נסרק: 1–200 (בקרות Web), 7585–7674 (הזרקות Web), grep לכל `localhost:500x` ולבקרות | חלק ה-frontend המשותף |
| `mpm_api.py` | נסרק: imports, 100–300 | גבולות קלט של הבליסטיקה |
| `mpm/engine.py` | נסרק (grep ל-`dt`/`max_time`/`while`) | |
| `weather_server.py` | נסרק: routes, 1993–2016, 2100–2240, diff 460–830 | השוואת drift |
| `server_common.py`, `app_token.py` (שורש) | נסרקו (diff / 1–40) | |
| `MAPS-GUI_SRS.md` | נקרא: 292–320, 415–432; נסרק: 435–492, 620–630, 765–775, 1850–1856 | מקור משני |
| `docs/DEPENDENCIES.md` | נסרק 100–125 | |
| `.qa/findings_data.py` | נסרק 60–140 (F-004..F-007) | |
| `tests/test_f011_radar_cancel_return.py`, `tests/test_f012_no_stray_webmap.py` | נקראו (ראש הקובץ) | הבדיקות היחידות שנוגעות ב-`web/` |
| `.gitignore` | grep | `web/_generated_map.html`, `.env` מוחרגים |
| git: `git log -- web`, `git remote -v` | | |

לא נקראו בכוונה: `.env` (קיים בשורש, מוחרג ב-`.gitignore:21`), כל קובץ credentials.

---

## 2. רכיבים וקשרים

### 2.1 מבנה ותהליך טעינה
- **`web/app.py`** הוא ה-Flask app היחיד. הוא מוסיף את `web/lib` ו-`web/api` ל-`sys.path` (`web/app.py:25-28`), קורא ל-`create_app(__name__)` (`:32`), ורק אחר כך מייבא ורושם 4 blueprints: `geo_bp`, `weather_bp`, `flight_bp`, `ballistics_bp` (`:34-42`). **אומת בקוד**. הסדר חשוב כי `flight.py` קורא את `FR24_*` ברמת המודול (`web/api/flight.py:105-107`).
- `GET /` מגיש את `public/index.html` דרך `send_from_directory` (`web/app.py:45-53`). **אומת בקוד**.
- הרצה מקומית: `python web/app.py` → פורט 5011, `debug=True` (`web/app.py:56-59`). לכל blueprint יש גם `__main__` משלו: geo 5013 (`web/api/geo.py:94`), weather 5012 (`web/api/weather.py:1722`), flight 5014 (`web/api/flight.py:344`). **אומת בקוד**.
- `ballistics.py` מוסיף ל-`sys.path` את **שורש הפרויקט** (`web/api/ballistics.py:20-22`) ומייבא את `mpm_api` (ומשם `mpm/*` ו-`load_projectile()` ברמת המודול, `mpm_api.py:33`). הוא גם מייבא `_fetch_elevations` ו-`_RADIAL_BATCH_PAUSE_SEC` מ-`weather.py` (`web/api/ballistics.py:26`). **אומת בקוד**.

### 2.2 טבלת endpoints (כולם בפונקציית Vercel אחת, `maxDuration: 35`)

| נתיב | שיטה | קובץ:שורה | שירות חיצוני | אחסון |
|---|---|---|---|---|
| `/` | GET | `web/app.py:45` | — | `public/index.html` |
| `/geo_data?location=` | GET | `web/api/geo.py:25` | Google Geocoding (`maps.googleapis.com`, מפתח ב-query) | — |
| `/uas_notams?force=1` | GET | `web/api/geo.py:69` | `brin.iaa.gov.il` (scrape, UA `Mozilla/5.0`, `web/lib/notam_drones.py:36,223`) | cache: Redis `notam_cache` אם מוגדר, אחרת זיכרון התהליך |
| `/weather?region=|lat&lon` | GET | `web/api/weather.py:93` | Nominatim (`nominatim.openstreetmap.org`, UA `maps-gui-desktop/1.0`, `:37-39`) + OpenWeather (`api.openweathermap.org`, `appid` ב-query, `:141`) | — |
| `/heatmap_data` | GET | `:165` | — | קורא `weather_data.csv` יחסית ל-cwd, אחרת 3 נקודות קבועות (`:173-201`) |
| `/elevation` | POST | `:204` | Open-Meteo elevation | — |
| `/temp_grid` | POST | `:259` | Open-Meteo forecast | — |
| `/los` | GET | `:496` | Open-Meteo elevation | — |
| `/los_radial/start|status|cancel` | GET/GET/POST | `:730`, `:828`, `:851` | Open-Meteo elevation | Redis `job:<uuid>` (TTL 1800 ש') |
| `/radar_doppler/start|status|cancel` | GET/GET/POST | `:1225`, `:1287`, `:1310` | Open-Meteo elevation | Redis `job:<uuid>` |
| `/radar_doppler/profile` | GET | `:1323` | Open-Meteo elevation | — (סינכרוני) |
| `/radar_doppler/evaluate_route/start` | POST | `:1617` | Open-Meteo elevation | **dict בזיכרון + thread** (`_radar_jobs`, `:981-982`, `:1636-1647`) |
| `/stations/list|save|delete` | GET/POST/POST | `:1669`, `:1681`, `:1701` | — | Redis `stations:<tool>` (ללא TTL) |
| `/flight_route?flight=` | GET | `web/api/flight.py:125` | FlightRadar24 (ספריית `FlightRadarAPI` + `curl_cffi` עם `impersonate="chrome"`, `:92`) | — |
| `/flight_search?q=` | GET | `web/api/flight.py:298` | FlightRadar24 | — |
| `/ballistics/trajectory|solve|solve_mv|table|calibrate|min_qe_for_crest` | POST | `web/api/ballistics.py:110,127,144,161,177,203` | Open-Meteo forecast (רק אם `met.source` הוא live) | — |
| `/ballistics/terrain_check` | POST | `web/api/ballistics.py:192` | Open-Meteo elevation | — |

**אומת בקוד** לכל השורות. בשום endpoint אין אימות או הגבלת קצב (ר' §7).

### 2.3 Job store (Redis / זיכרון)
- `job_store.py`: client עצל (lazy). קורא `UPSTASH_REDIS_REST_URL` או `KV_REST_API_URL`, ו-`UPSTASH_REDIS_REST_TOKEN` או `KV_REST_API_TOKEN` (`web/lib/job_store.py:31-32`). אם חסרים, נזרק `RuntimeError` עם הודעה בעברית (`:34-37`), וה-routes מחזירים **503** (`web/api/weather.py:823-824`, `:835-836`). `set_job` שומר JSON שלם עם `ex=1800` (`job_store.py:43-45`). **אומת בקוד**.
- מצב job (radial): `status, batches_done, batches_total, result, error, all_points[], elevations[], bearings, samples_per_ray, observer_elev, h_obs, span, angle_step_deg, n_bearings, params{}` (`web/api/weather.py:803-816`). ב-radar יש עוד `wavelength_m, radar_clean_range_m, unambig_range_m, radar_ceiling_m, mdv_ms` (`:1264-1275`). עד 4000 נקודות (`_RADIAL_MAX_TOTAL_POINTS`, `:592`) נשמרות ונטענות **בכל** קריאת status. **אומת בקוד**. גודל הערך המשוער: כ-300KB. מגבלות הגודל וכמות הפקודות של Upstash: **לא ידוע**.
- `stations_store.py`: מפתח `stations:<tool>`, רשימת `{name, params}`, עד 20 לכל כלי. החדשה מחליפה כפילות בשם, והישנה ביותר נחתכת (`web/lib/stations_store.py:14`, `:41-48`). **ללא TTL** וללא בידוד בין משתמשים (רשימה אחת לכל העולם, החלטה מפורשת לפי `web/api/weather.py:1651-1654` ו-SRS FR-D-220). **אומת בקוד**.
- NOTAM cache: מפתח `notam_cache`, `ex = 2 × 20 דק'` (`web/lib/notam_drones.py:38`, `:305-308`). בלי Redis יש fallback ל-`_cache` בזיכרון, ולא נזרקת שגיאה (`:277-288`). **אומת בקוד**. הערה: בכל קריאה נוצר client חדש של Redis (`_redis_client_if_configured` לא שומר אותו), בשונה מ-`job_store`. **אומת בקוד**.

### 2.4 משתני סביבה (שמות בלבד)
`GOOGLE_API_KEY` (`web/api/geo.py:23`), `OPENWEATHER_API_KEY` (`web/api/weather.py:25`), `FR24_TOKEN`, `FR24_USER`, `FR24_PASS` (`web/api/flight.py:105-107`), `ALLOWED_ORIGIN` (`web/lib/server_common.py:38`), `UPSTASH_REDIS_REST_URL`, `UPSTASH_REDIS_REST_TOKEN`, `KV_REST_API_URL`, `KV_REST_API_TOKEN` (`job_store.py:31-32`, `stations_store.py:23-24`, `notam_drones.py:283-284`). `load_dotenv()` נקרא ב-`create_app` (`web/lib/server_common.py:33`). **אומת בקוד**. ה-SRS מזכיר גם `VERCEL=1` (FR-D-220, `MAPS-GUI_SRS.md:300`), אבל בקוד הנוכחי של `web/` אין שום קריאה אליו (grep). זו סתירה, ר' §12.

### 2.5 Copy drift — `web/lib/*` מול השורש

| קובץ | מצב | פירוט |
|---|---|---|
| `notam_categories.py`, `uas_coordination_zones.py`, `airport_ctr_zones.py`, `icao_glossary.py`, `ports.py` | **זהים** (`diff -q` ריק) | `ports.py` לא בשימוש ב-web בכלל (הערות ב-`geo.py:15`, `flight.py:19`) |
| `notam_drones.py` | שונה **בכוונה** | ב-web נוספו `import json`, `_redis_client_if_configured`, `_load_cache_state`, `_save_cache_state` (`web/lib/notam_drones.py:27`, `:277-308`), ו-`get_uas_notams` עובר דרכם (`:310-327`). שאר הלוגיקה (פרסור, WAF, regex) זהה. |
| `server_common.py` | שונה, וחלק מהשוני הוא **drift אמיתי** | בכוונה: CORS ל-`ALLOWED_ORIGIN` עם fallback פתוח (`web/lib/server_common.py:38-43`), logging ל-stdout (`:35`), בלי `/metrics`. **חסר ב-web, וקיים בשורש:** `MAX_CONTENT_LENGTH = 8MB` (`server_common.py:37`, T8/F-042), טוקן הפעלה `X-App-Token` דרך `before_request` (`server_common.py:39`, T5/F-031; ממילא לא רלוונטי ב-web לפי `app_token.py:9`), ו-CORS עם `allow_headers`. |

### 2.6 Copy drift — `web/api/*` מול השרתים בשורש (backend עצר ב-14/11, השורש וה-`MAP.py` המשיכו עד 28/11 ואילך)
- **`geo.py` מול `geo_server.py`:** הבדלים רק ב-Blueprint/bootstrap. הלוגיקה זהה. **אומת בקוד** (diff).
- **`flight.py` מול `flight_server.py`:** ב-web **חסר שדה `ts`** (זמן הנקודה) ב-`_normalize_trail_point` (השורש: `flight_server.py:60,67`; web: `web/api/flight.py:53-74`). ה-SRS מאשר שהמראה לא עודכן (`MAPS-GUI_SRS.md:772`). **אומת בקוד**.
- **`weather.py` מול `weather_server.py`:** endpoints שקיימים רק ב-Desktop: `/radar_profiles/library`, `/radar_track/profile|placement/start|start|compare`, `/ballistics/rocket`, `/ballistics/area/estimate|start|visibility|status|cancel|csv` (`weather_server.py:1807-2054`, `:2236`, `:2486-2591`). חסרים ב-web גם: גבהים מקומיים SRTM (`srtm_dem`), `met_cache` (FR-D-299), `area_track`, הודעות רשת אחידות (T16), סינון NaN/Inf (T7/F-052), `tgt_ref`/`ridge_margin_deg` ב-`/los` (FR-D-290), תיקון `_doppler_detectable` (שלב א5, `MAPS-GUI_SRS.md:1850-1854`), ומגבלות T8 על עמדות (`weather_server.py:1993-1995`, `:2078-2081`). `_STATIONS_VALID_TOOLS` ב-web (`web/api/weather.py:1658-1666`) חסר את `radar_profile`, `radar_sites`, `ballistics_areas` (`weather_server.py:2007-2011`). **אומת בקוד**.
- **`ballistics.py` מול `weather_server.py` (חלק הבליסטיקה):** ב-web `_fetch_met_profile_live` לוקח תמיד את **השעה הראשונה** (`i = 0`, `web/api/ballistics.py:64`). ב-Desktop זה תוקן ל"שעה הקרובה לעכשיו", עם הערה מפורשת שהקודם החזיר מטאו של 00:00 UTC (`weather_server.py`, סביב ההערה FR-D-299 בפונקציה `_fetch_met_profile_live`). **אומת בקוד**. אין `/ballistics/rocket` ואין `/ballistics/area/*`.
- **ה-frontend (`MAP.py`, שנבנה מחדש בכל deploy) קורא ל-endpoints שלא קיימים ב-backend של web.** grep ב-`MAP.py` מצא קריאות ל-`/radar_track/*` (`MAP.py:3740,3930,4920,5057`), `/radar_profiles/library` (`:4636`), `/ballistics/rocket` (`:5014`), `/ballistics/area/*` (`:6389-6695`), ו-`/stations/*` עם `tool=radar_sites|radar_profile|ballistics_areas` (`:4379,4649,6337`). deploy חדש היה מגיש UI שחלק מהכלים בו מקבלים 404 (Flask) או 400 "כלי לא מוכר". **אומת בקוד** (הקריאה קיימת והנתיב חסר). ההתנהגות בדפדפן: הסקה.

### 2.7 שירותים חיצוניים, תנאים ומגבלות (מתוך הקוד ו-`docs/DEPENDENCIES.md:111-124`)
- **Open-Meteo:** חינמי לשימוש **לא-מסחרי** בלבד, 600/דקה ו-5000/שעה, וכל קואורדינטה נספרת כקריאה (`docs/DEPENDENCIES.md:116`). הקוד מטפל ב-429 בלי retry (`web/api/weather.py:230-233`, `:479-481`). **אומת בקוד** (מגבלות: לפי המסמך).
- **Nominatim:** עד 1 בקשה בשנייה, User-Agent מזהה ו-**caching נדרש** (`docs/DEPENDENCIES.md:118`). ב-web אין cache, ו-UA מצהיר `maps-gui-desktop/1.0` (`web/api/weather.py:39`). **אומת בקוד**.
- **Google Geocoding:** אין מפתח ב-UI. המפתח נשלח בשרת ב-query param (`web/api/geo.py:39`). התנאי "non-Google map" לא אומת (`docs/DEPENDENCIES.md:119`).
- **FlightRadar24:** ToS אוסר scraping. נשמר לפי החלטה D2 (`docs/DEPENDENCIES.md:120`). ב-web, ה-cookie האישי `FR24_TOKEN` של הבעלים משמש את **כל** המבקרים, ו-`curl_cffi` מתחזה לטביעת TLS של Chrome (`web/api/flight.py:92`, `:109-113`). **אומת בקוד**.
- **brin.iaa.gov.il:** scraping עם UA של דפדפן "כדי לעבור את ה-WAF" (`web/lib/notam_drones.py:223`). עד 27 בקשות POST נוספות לכל רענון (הערה ב-`notam_drones.py:39-40`). **אומת בקוד**.

---

## 3. תהליכים

### 3.1 Deploy (Build)
- **מה מפעיל:** push ל-repo שמחובר ל-Vercel. לפי SRS/זיכרון הפרויקט מדובר ב-repo נפרד (`aknvtt/...`) שאינו מסונכרן אוטומטית. `git remote -v` מראה remote בשם `aknvtt` → `github.com/aknvtt/maps-gui.git`, ואין ref מקומי `aknvtt/main`. מצב הסנכרון: **לא ידוע**.
- **Root Directory = `web/`:** מוגדר בדשבורד ולא בקוד (SRS `MAPS-GUI_SRS.md:309`, `:427`). **לא ידוע** מהקוד.
- **שלבים:**
  1. Vercel מתקין את `web/requirements.txt`: requests 2.33.0, python-dotenv 1.2.2, Flask 3.1.3, flask-cors 6.0.2, FlightRadarAPI 1.4.0, beautifulsoup4 4.15.0, curl_cffi 0.16.1, upstash-redis 1.8.0 (`web/requirements.txt:1-8`). **אומת בקוד**. גרסת Python לא מוצמדת (אין קובץ runtime ב-`web/`): **לא ידוע**.
  2. `buildCommand: python build_web.py` (`web/vercel.json:3`).
  3. `build_web.py` מוסיף את שורש הפרויקט ל-`sys.path` ומייבא את `MAP` (`web/build_web.py:15-18`). הוא קורא ל-`MAP.create_map(target='web', api_base='', output_path=web/_generated_map.html)` (`:37-40`) ומעתיק ל-`web/public/index.html` (`:41-42`). **אומת בקוד**.
  4. בתוך `create_map(target='web')`:
     - מזריק CSS למובייל (`MAP.py:13-22`, `:289`).
     - מגדיר `serversRunning = true` (`:1996`) וקורא ל-`_setServersRunning(true)` (`:7592`).
     - מוסיף בקרות web (`:7611`, `:25-173`).
     - מחליף `http://localhost:5002` ו-`:5003` ב-`api_base` הריק (`:7659-7664`). **אומת בקוד**.
     - `MAP.py` מייבא `dotenv` ושלושה מודולי נתונים מ**שורש** הפרויקט (`MAP.py:5-8`), כך שה-build דורש שהשורש יהיה זמין בזמן ה-build. **הסקה** (SRS טוען שכן, `web/build_web.py:13-14`).
  5. `outputDirectory: "public"` (`web/vercel.json:4`) ו-`functions: {"app.py": {"maxDuration": 35}}` (`:5-7`).
- **איך מגישים את האתר:** Vercel מנתב כל בקשה לפונקציית ה-Flask, ו-`/` מוגש במפורש מ-Flask (`web/app.py:45-53`, FR-D-229). האם ה-CDN מגיש את `public/index.html` לפני Flask: **לא ידוע** (ה-SRS עצמו מציין שזה לא ודאי, `MAPS-GUI_SRS.md:318`).
- **סיכון runtime שלא נבדק:** `ballistics.py` מייבא את `mpm_api`/`mpm/` ואת קובץ הפגז מ**מחוץ** ל-`web/` בזמן ריצה (`web/api/ballistics.py:20-22`; `mpm_api.py:33`). אם Vercel לא כולל את קבצי השורש ב-bundle של הפונקציה, `import ballistics` ב-`web/app.py:37` ייכשל ו**כל** האתר יחזיר 500. **לא ידוע** (תלוי בהגדרת Vercel; ה-SRS מתעד בדיקה מקומית בלבד, `MAPS-GUI_SRS.md:427`).
- **איך יודעים שהצליח:** `GET /` מחזיר 200 עם HTML שמכיל `WebNotamControl` ו-`serversRunning = true` (כך נבדק ב-SRS §3.28). אין health endpoint ייעודי ב-web (`/metrics` הוסר). **אומת בקוד**.
- **שגיאות build ידועות מההיסטוריה:** `FLASK_ENTRYPOINT_NOT_FOUND`, גרסת pin לא קיימת, `bs4` חסר, ו-404 על `/` (SRS FR-D-225..229).

### 3.2 עותק `web/public/index.html` המחויב
- מחויב ב-git (`git ls-files`), ושונה לאחרונה ב-commit `c1abf7a99` (10/11/2026). בכל build הוא נדרס. העותק המחויב **מיושן**: יש בו ייחוס Esri ישן ("Maxar") ואין בו ייחוס Open-Meteo/SRTM שקיים היום ב-`MAP.py:955-965` (השוואה: `web/public/index.html:627-647` מול `MAP.py:935-965`). **אומת בקוד**. כיוון שהריפו ציבורי (לפי זיכרון הפרויקט), הקובץ עצמו מופץ עם ייחוס חסר. **הסקה**.
- `web/_generated_map.html` מוחרג ב-`.gitignore:38`. **אומת בקוד**.

### 3.3 משימות רדיוס-ראייה ודופלר (chunked-per-request)
- **מה מפעיל:** הלקוח קורא `GET /los_radial/start?lat&lon&...` (או `/radar_doppler/start`).
- **קלט ל-radial** (`web/api/weather.py:735-792`). כל ערך מחוץ לטווח **נצמד (clamp)** לגבול ולא נדחה:
  - `lat`, `lon`: חובה. חסר או לא מספר → 400 `"פרמטרים חסרים"`.
  - `range_km`: ברירת מחדל 5, טווח 0.5–300.
  - `min_range_km`: ברירת מחדל 5, טווח 0..`range_km`.
  - `angle_step_deg`: ברירת מחדל 10, טווח 3–45.
  - `ridge_margin_deg`: ברירת מחדל 0, טווח 0–10.
  - `start_bearing_deg` / `end_bearing_deg`: ברירות מחדל 0 / 360, מנורמלים ב-mod 360.
  - `obs_h`: ברירת מחדל 11 מ'. `tgt_h`: ברירת מחדל 0. שניהם **ללא clamp**.
  - `vertical_center_deg`: ברירת מחדל 0, טווח ±45.
  - `vertical_width_deg`: ברירת מחדל 4, טווח 1–90.
- **קלט ל-radar:** `_parse_radar_common_params` (`:1171-1222`) עם ברירות המחדל והגבולות שב-`:867-898`. ערך enum לא מוכר (`reflectivity`, `antenna_type`) נופל לברירת המחדל בשקט.
- **שלבים:**
  1. `start` מריץ setup: שליפת גובה המשקיף ובניית כל הנקודות (`:604-639`).
  2. `start` מריץ גם batch 0 (30 נקודות, `:642-662`) ושומר ל-Redis (`:817-822`).
  3. כל `status` טוען את ה-job, מריץ batch **אחד** (עם השהיה של 0.5 ש') ושומר (`:839-844`).
  4. אחרי ה-batch האחרון רץ finalize (`:665-724`), ו-`status='done'`.
  5. `cancel` מוחק את המפתח (`:851-860`).
- **פלט ל-status:** `{status, batches_done, batches_total, result, error}`.
- **שגיאות:**
  - 400 `"פרמטרים חסרים"`.
  - 502 עם הודעה מ-Open-Meteo, או `"לא ניתן לשלוף את גובה המשקיף"`.
  - 503 עם `"Redis לא מוגדר (חסר UPSTASH_REDIS_REST_URL/TOKEN) — התקן את אינטגרציית Upstash ..."`.
  - 404 `"job לא נמצא (אולי נוקה, או job_id שגוי)"`.
  - 429 מ-Open-Meteo נשמר כ-`status='error'` עם הסיבה.
  - שגיאה שאינה 429 ב-batch **לא** עוצרת את ה-job: הנקודות נשארות `None`, והקרן מסומנת `ok:false` (`:652-659`, `:693-697`).
  - **אומת בקוד**.

### 3.4 הערכת מסלול טיסה מול מכ"ם (`/radar_doppler/evaluate_route/start`): **שבור ב-web באופן דטרמיניסטי**
- ה-start שומר את ה-job ב-dict בזיכרון ומפעיל thread (`web/api/weather.py:1635-1648`).
- אבל ה-polling עובר ל-`/radar_doppler/status`, ש**קורא רק מ-Redis** (`:1291-1297`). ה-frontend אכן עושה polling לנתיב הזה (`MAP.py:3560` ואילך).
- **התוצאה:** status תמיד מחזיר 404 "job לא נמצא" (או 503 אם Redis לא מוגדר), גם על אותו instance. **אומת בקוד**.
- זה חמור יותר מהניסוח ב-F-006 ("סביר-מאוד שבור, לא נבדק", `.qa/findings_data.py:111-113`) ומ-FR-D-223 ("state לא מובטח"). בפועל זה לא "לא מובטח" אלא **אף פעם לא נמצא**.

### 3.5 עמדות שמורות
- `list?tool=`, `save {tool,name,params}`, `delete {tool,name}` (`web/api/weather.py:1669-1713`).
- **ולידציה:** `tool` ברשימה הלבנה, אחרת 400 `"כלי לא מוכר"`. `name` לא ריק, אחרת 400 `"חסר שם לעמדה"`. `params` חייב להיות dict, אחרת 400 `"חסרים פרמטרים"`.
- **אין** מגבלת אורך שם ו**אין** מגבלת גודל `params` (ב-Desktop: 100 תווים ו-256KB, `weather_server.py:1994-1995`).
- `save` ו-`delete` עושים read-modify-write לא אטומי (`web/lib/stations_store.py:41-51`), כך ששתי שמירות מקבילות עלולות לאבד אחת מהן. **אומת בקוד**.

### 3.6 חיפוש עיר וטיסה (בקרת web, `MAP.py:91-147`)
- **עיר:** `fetch('/geo_data?location=...')`.
  - בשגיאה: `alert(data.error)`.
  - בהצלחה: `map.setView(..., 11)`.
  - בכשל רשת: `alert('שגיאה בחיפוש מיקום')`.
- **טיסה:** `fetch('/flight_route?flight=...')`.
  - בהצלחה: `drawFlightRoute(data)`.
  - בכשל רשת: `alert('שגיאה בחיפוש טיסה')`.
- **הודעות שרת:**
  - geo, חסר פרמטר: 400 `"יש לספק פרמטר 'location'"`.
  - geo, לא נמצא: 404 `"מיקום לא נמצא"`. זו גם התשובה כש-Google מחזיר REQUEST_DENIED, למשל כשאין מפתח (`web/api/geo.py:49-59`).
  - geo, timeout: 408 `"שגיאה: הזמן שהוקצב לחיבור פג"`.
  - geo, שגיאת רשת: 500 `"שגיאה בחיבור ל-Google API: <e>"`.
  - flight, חסר פרמטר: 400 `"יש לספק מספר טיסה (פרמטר 'flight')"`.
  - flight, לא נמצא: 404 `"לא נמצאה טיסה פעילה עם מספר X. ייתכן שהטיסה נחתה או טרם המריאה."`.
  - flight, חריגה: 500 `"שגיאה פנימית: <e>"`.
  - **אומת בקוד**.

### 3.7 בליסטיקה (`web/api/ballistics.py`)
- גוף JSON. `gun` נדרש בכל הפעולות חוץ מ-terrain_check.
- `KeyError`, `ValueError` או `TypeError` → 400 `{"ok":false,"error":"קלט לא תקין: <e>"}`.
- כשל מטאו live → 502 עם dict שגיאה (`:110-216`). **אומת בקוד**.
- ברירות מחדל: `angle_unit="mils"`, `coriolis=True`, `earth_curvature=True`, `dt=0.02`, `path_step=10`. ב-terrain_check: `resolution_m=75`. ב-min_qe: `resolution_m=100`. **אף פרמטר מספרי לא נבדק לטווח** ברמת ה-route. `table` מוגבל ב-mpm_api ל-400 שורות (`mpm_api.py:210-213`). **אומת בקוד**.

### 3.8 NOTAM
- `GET /uas_notams` מחזיר `{zones, text_only_count, fetched_at, error}`. ה-cache הוא 20 דקות, ו-`force=1` עוקף אותו (`web/api/geo.py:77`).
- בכשל מוחזר ה-cache הישן עם `error` (`web/lib/notam_drones.py:324-327`). **אומת בקוד**.

---

## 4. אלגוריתמיקה

הפיזיקה (horizon ratchet, משוואת מכ"ם, דופלר, lobing, MPM) משותפת עם ה-Desktop ומנותחת בתחומים אחרים. כאן מתוארים רק החלקים הייחודיים ל-web, או אלה שסטו מה-Desktop.

### 4.1 פיצול job ל-batches (ייחודי ל-web)
- **מטרה:** לעבוד בתוך `maxDuration=35` בלי thread רקע.
- **עקרון:** `batches_total = ceil(N_points / 30)` (`web/api/weather.py:801`). בכל קריאה רץ batch אחד, עם `sleep(0.5)` לפני כל batch שאינו הראשון (`:646-648`).
- **מספר הנקודות** (`:625-629`):
  - `budget = min(20, max(8, 720 // n_bearings))`
  - `spacing = round((range_km − min_range_km)/2) + 1`
  - `samples = clamp(max(budget, spacing), 8, 150)`
  - אם `n_bearings × samples > 4000`, אז `samples = max(8, 4000 // n_bearings)`
- **דוגמה (הסקה, חישוב ידני):** range 50 ק"מ, min 1, צעד 10° → 36 קרניים. budget = min(20, max(8, 20)) = 20. spacing = round(49/2)+1 = 25. samples = 25. סה"כ 900 נקודות → 30 batches. כלומר הלקוח צריך 29 קריאות status נוספות, כל אחת ≥ 0.5 ש'.
- **מקרה קצה בברירת המחדל (אומת בקוד, משותף גם ל-Desktop `weather_server.py:673,837`):** אם לא שולחים `range_km` ו-`min_range_km`, שניהם 5 ק"מ. אז `min_range_km` נצמד ל-`range_km` (`:751`), וכל 20 הדגימות בכל קרן יושבות על אותו מרחק 5000 מ' (`:635`). קרן באורך אפס. ה-UI ככל הנראה שולח ערכים משלו (הסקה).
- **FR-D-222 טוען ש"אף invocation לא רץ יותר מ-1-2 שניות":** בפועל `_fetch_elevations` עושה עד 3 ניסיונות עם `timeout=30` (`:472-490`). זמן גרוע של יותר מ-35 ש' אפשרי, ואז Vercel קוטע את הקריאה. ה-batch לא נשמר, אבל ה-job נשאר עקבי כי `set_job` רץ רק בסוף. **הסקה**.

### 4.2 דופלר ב-web (גרסה ישנה, drift)
- **הנוסחה ב-web** (`web/api/weather.py:930-943`):
  - `v_blind = λ·PRF/2`, ו-`n = round(v_r / v_blind)`.
  - "עיוור" אם `n≥1` וגם `|v_r − n·v_blind| ≤ 0.05·n·v_blind`.
  - הסבולת **גדלה עם n**. ב-Desktop זה תוקן לחור קבוע של ±MDV סביב כל כפולה (`MAPS-GUI_SRS.md:1850-1853`).
- **דוגמה (חושב ב-python offline מהקבועים):** f = 3000 MHz → λ = 0.0999 מ'. PRF = 1000 → v_blind = 49.97 מ'/ש'. מטרה 250 kt רדיאלית = 128.61 מ'/ש', n = 3. |128.61 − 149.90| = 21.29 > 7.49, ולכן **נגלה**.
- **משוואת מכ"ם בברירות המחדל** (100kW, 30dBi, 3GHz, σ=2 מ"ר, −100dBm, הפסדים 6dB): R_max ≈ **39.9 ק"מ** (`:901-915`). `R_unambig = c/(2·PRF)` = 149.9 ק"מ, והתקרה היא הקטן מביניהם: 39.9 ק"מ (`web/api/weather.py:1013-1015`). **אומת בקוד**, והחישוב עצמו נעשה ב-python offline.

### 4.3 מטאו live לבליסטיקה (drift)
- **ב-web** נבחרת תמיד שעה 0 של סדרת Open-Meteo (`web/api/ballistics.py:64`), ומעבר לזה אין cache. התאמת הקרקע לגובה הלוע (`:82-87`):
  - `P = P0·exp(−g·dz / (Rd·(T − 0.00325·dz)))`
  - `T = T0 − 0.0065·dz`
  - זהה ל-Desktop.
- **ההשלכה:** בקשה בלי `time_utc` מקבלת מטאו של 00:00 UTC של היום ולא של השעה הנוכחית. **הסקה**, על סמך ההערה ב-Desktop ש-Open-Meteo מתחיל ב-00:00.

### 4.4 מנוע MPM: גבולות קלט
- `simulate` רץ בלולאה `while t < max_time (400s)` עם צעד `h = fp.dt` (`mpm/engine.py:55`, `:158`, `:174`). `dt` מגיע ישירות מהלקוח (`mpm_api.py:69`).
- `dt` קטן מאוד, למשל `1e-6`, נותן כ-4·10⁸ צעדים, ו-`record=True` אוגר את כל הנקודות.
- `dt ≤ 0`: מה שיקרה בפועל **לא ידוע** (תלוי ב-`simulate`), אבל לולאה שלא מתקדמת סבירה (הסקה).

---

## 5. GUI (גרסת ה-web)

ה-UI הוא אותו `map.html` של ה-Desktop (`MAP.create_map`) עם תוספות web בלבד. כל הכלים הגדולים (LOS, רדיוס ראייה, מכ"ם דופלר, מסלול מותאם, בליסטי, Undo/Redo, VLOS, שכבות) זהים ל-Desktop ומתועדים בתחום ה-Desktop/MAP. כאן מפורטים רק ההבדלים.

### 5.1 בקרות שקיימות רק ב-web (`MAP.py:25-173`)
כולן מוצבות ב-`topleft`. ה-CSS מוגבל ל-`max-width: calc(100vw - 20px)`.

| בקרה | תווית על המסך | מה עושה | הודעות |
|---|---|---|---|
| `WebNotamControl` (`MAP.py:35-58`) | `NOTAM רחפנים` + checkbox לכל קטגוריה מ-`NOTAM_CATEGORIES` | `toggleNotamCategory(cat.id)` | — |
| `_webHeatmapControl` ×2 (`:61-89`) | `מצב גבהים`, `מצב טמפרטורה`, כפתורים `heat` / `grid` / `dots` | `setElevMode(mode)` / `setTempMode(mode)` | — |
| `WebSearchControl` (`:91-147`) | שדה `חיפוש עיר/אזור` + 🔍, שדה `מספר טיסה` + ✈ (Enter עובד) | `/geo_data` → `setView` zoom 11; `/flight_route` → `drawFlightRoute` | `alert(data.error)`, `שגיאה בחיפוש מיקום`, `שגיאה בחיפוש טיסה` |
| `WebGpsControl` (`:149-172`) | 📍, title `מיקום עצמי (GPS)` | `navigator.geolocation.getCurrentPosition` (`enableHighAccuracy`, timeout 10 ש'), zoom 13, נקודה כחולה | `הדפדפן לא תומך באיתור מיקום`, `שגיאה באיתור מיקום: <msg>` |
| CSS למובייל (`:13-22`) | — | ב-`max-width:600px`: גופן 11px לבקרות ול-`#status` | — |

**אומת בקוד**.

### 5.2 הבדלים מול ה-Desktop
- **אין** "הפעלת שרתים". `serversRunning = true` כבר בטעינה (`MAP.py:1996`, `:7592`). **אומת בקוד**.
- **אין** את ה-widgets של Qt מ-`main.py`: דשבורד תהליכים, בדיקות אבטחה ובריאות, מטריקות, כפתור load map. במקומם יש את 4 הבקרות שלמעלה (SRS FR-D-219). **אומת בקוד**: אין `/metrics` ב-web.
- חיפוש העיר ב-web עובר דרך **Google** (`/geo_data`). כפתורי המזג-אוויר ב-Desktop עוברים דרך `/weather` (Nominatim ו-OpenWeather). אלה שני מנגנוני geocoding שונים. **אומת בקוד**.
- **כלים שה-UI מציג אבל ה-backend של web לא תומך בהם** (ר' §2.6): מעקב מכ"ם (radar_track), ספריית פרופילי מכ"ם, אתרי מכ"ם (`radar_sites`), רקטה, ירי מאזור לאזור (`ballistics/area/*` ו-`ballistics_areas`), והערכת מסלול טיסה (§3.4). **אומת בקוד** (קריאה בלי נתיב). התגובה ב-UI (הודעה או שקט): **לא ידוע**.
- `/flight_search` (autocomplete) קיים ב-backend, אבל ה-UI של web לא קורא לו (grep ב-`MAP.py`: אין התאמה). זה endpoint חשוף ללא שימוש. **אומת בקוד**.
- **ייחוס מפות:** ב-build עדכני מגיע מ-`MAP.py:935-965`, כולל Open-Meteo ו-SRTM. בעותק המחויב `web/public/index.html:627-647` הוא ישן (Esri "Maxar", ואין Open-Meteo). **אומת בקוד**.
- `aria-label`: 0 מופעים בעותק המחויב (grep). התיקונים מ-Stage 7 נכנסו ל-`MAP.py` אחרי ה-build הזה. **אומת בקוד**.

---

## 6. קטגוריות וסיווגים (ייחודיים ל-web)

- **`_STATIONS_VALID_TOOLS` ב-web** (`web/api/weather.py:1658-1666`): `los`, `radial_los`, `radar_doppler`, `radial_los_settings`, `radar_doppler_settings`, `custom_route`. כל ערך אחר מקבל 400 `"כלי לא מוכר"`.
  - **סתירה מול ה-frontend:** ה-UI שולח גם `radar_sites`, `radar_profile`, `ballistics_areas`, שקיימים רק ב-Desktop (`weather_server.py:2007-2011`).
  - **אומת בקוד**.
- **סטטוס job:** `running` → `finalizing` (פנימי, באותה קריאה) → `done` / `error`. ב-evaluate_route יש גם `cancelled`, אבל הוא בזיכרון בלבד (`web/api/weather.py:1514-1515`). אין סטטוס `cancelled` ב-Redis: cancel פשוט מוחק את ה-job, ו-status מחזיר 404. **אומת בקוד**.
- **סטטוס נקודה ב-evaluate_route** (`:1576-1583`): `blocked/terrain`, `blocked/radar_range`, `doppler_blind/doppler`, `detected/ok`, `out_of_range`, `blocked/no_elevation_data`. כפי שהוסבר ב-§3.4, הלקוח לא מגיע אליהם ב-web. **אומת בקוד**.
- **`reflectivity`:** `land` = 0.5, `sea` = 0.9. ערך לא מוכר הופך בשקט ל-`land` (`:887-888`, `:1203-1205`). **`antenna_type`:** `generic` או `phased_array`. ערך לא מוכר הופך ל-`generic`. **אומת בקוד**.
- **`force` ב-`/uas_notams`:** רק המחרוזת `"1"` נחשבת True (`web/api/geo.py:77`). **אומת בקוד**.

---

## 7. משתמשים והרשאות

- **אין משתמשים, אין אימות ואין הרשאות** בשום endpoint של web. אין `before_request`. בשורש קיים מנגנון `X-App-Token`, והוא מכוון במפורש **לא** לפעול ב-web (`app_token.py:9`). **אומת בקוד**.
- **אין הגבלת קצב (rate limiting)** בשום מקום. זהו F-004, שסומן "לא רלוונטי — Web ירד" (`.qa/findings_data.py:68-86`). **אומת בקוד**.
- **CORS** (`ALLOWED_ORIGIN`) מגביל רק **קריאת תשובה מדפדפן** של אתר זר. הוא לא מגביל `curl` או סקריפטים, ובלי המשתנה ה-CORS פתוח לכולם (`web/lib/server_common.py:38-43`). **אומת בקוד**.
- **עמדות שמורות** משותפות לכל העולם: כל מבקר יכול לקרוא, לדרוס ולמחוק עמדות של אחרים. זו החלטה מפורשת (FR-D-220) שהתקבלה כשהיה מדובר ב"כלי אישי". **אומת בקוד**.
- **FR24:** כל המבקרים משתמשים ב-cookie האישי של בעל החשבון (`web/api/flight.py:109-113`). **אומת בקוד**.

---

## 8. אבטחת מידע (רלוונטי רק אם ה-web יפורס שוב)

| # | ממצא | חומרה | מיקום | תיקון מוצע |
|---|---|---|---|---|
| S1 | **אין auth ואין rate limit בפריסה ציבורית.** "Denial-of-wallet" על מפתחות Google ו-OpenWeather, ניצול מכסת Open-Meteo, וסיכון חסימה או החרמת חשבון FR24 ו-WAF של רשות שדות התעופה. (F-004) | גבוה | `web/lib/server_common.py:25-44`, כל `web/api/*` | rate limit לפי IP (Upstash ratelimit או WAF של Vercel/Cloudflare), או אימות בסיסי. **הסקה** לגבי ההשפעה, **אומת בקוד** לגבי ההיעדר |
| S2 | **דליפת מפתח API אפשרית בהודעת שגיאה.** `/geo_data` מחזיר ללקוח `str(e)` של `requests` (`web/api/geo.py:65-67`). בהודעות של `HTTPError` ו-`ConnectionError` מופיע בדרך כלל ה-URL המלא, כולל `key=`. כנ"ל ב-`/weather` (`appid`, `web/api/weather.py:160-163`), וב-log דרך `logging.error`. | גבוה | `web/api/geo.py:65-67`, `web/api/weather.py:160-163` | להחזיר הודעה גנרית, לרשום ל-log בלי URL, ולהעביר מפתח ב-header כשהשירות תומך בזה. **הסקה** (תלוי בפורמט ההודעות של requests). לאמת בשלב 3 עם mock |
| S3 | **DoS ו-עלות דרך הבליסטיקה:** `dt` ו-`resolution_m` ו-`path` לא מוגבלים. `dt` זעיר מחזיק את הפונקציה 35 ש'. `resolution_m` זעיר עם `path` ארוך יוצר אלפי שליפות גובה מ-Open-Meteo. | גבוה (עלות) | `web/api/ballistics.py:110-216`; `mpm_api.py:69,242-276`; `mpm/engine.py:158-174` | clamp: `dt` בטווח [0.005, 0.1], `resolution_m ≥ 25`, `len(path) ≤ N`, `MAX_CONTENT_LENGTH` |
| S4 | **אין `MAX_CONTENT_LENGTH`** (בשורש: 8MB) ואין מגבלות גודל לעמדות (בשורש: 100 תווים ו-256KB). אפשר להציף את Redis ולשבור את הרשימה המשותפת. | בינוני | `web/lib/server_common.py` (חסר), `web/api/weather.py:1681-1698` | להעתיק את תיקוני T8 מהשורש |
| S5 | **השחתת עמדות שמורות:** כל אחד יכול לדרוס או למחוק עמדות. | בינוני | `web/api/weather.py:1669-1713` | מפתח לפי משתמש/דפדפן, או קריאה בלבד |
| S6 | **`/uas_notams?force=1` פתוח לציבור:** כל קריאה עוקפת cache ושולחת עד כ-28 בקשות ל-`brin.iaa.gov.il` עם UA מוסווה. עלול להיחשב התקפה על אתר ממשלתי. | גבוה (משפטי/מוניטין) | `web/api/geo.py:77`, `web/lib/notam_drones.py:211-224` | להסיר את `force` מהציבור, או להגביל לפעם בכמה דקות גלובלית דרך Redis |
| S7 | **XSS מנתוני צד שלישי:** popup הטיסה בונה HTML משמות חברה, מטוס ונמלים של FR24 בלי escape. | נמוך–בינוני | `MAP.py:1261` ואילך (`web/public/index.html:941-955`) | להשתמש ב-`_escHtml` שכבר קיים (`MAP.py:1333`). **הסקה** לגבי ניצול |
| S8 | **הודעות 500 חושפות פרטים פנימיים** (`"שגיאה פנימית: <e>"`, `str(e)` מ-Open-Meteo). | נמוך | `web/api/flight.py:295`, `web/api/weather.py:253,256,348,351,543` | הודעה גנרית ופירוט ל-log בלבד |
| S9 | **CORS פתוח כש-`ALLOWED_ORIGIN` חסר.** רק אזהרה ב-log. | נמוך (CORS אינו בקרת גישה) | `web/lib/server_common.py:41-43` | fail-closed בפרודקשן |
| S10 | **שימוש בטוקן אישי של FR24 ועקיפת זיהוי בוטים** (`impersonate="chrome"`) בשירות ציבורי. הפרת ToS (D2 אושר כסיכון ל-Desktop אישי, לא לשירות ציבורי). | גבוה (ToS) | `web/api/flight.py:92,109-113` | לא לחשוף בשירות ציבורי, או לעבור ל-API רשמי |
| S11 | **Nominatim בלי cache ועם UA לא נכון** (`maps-gui-desktop/1.0`) בשירות ציבורי. הפרת מדיניות השימוש (1 בקשה בשנייה, cache חובה). | בינוני | `web/api/weather.py:37-42` | cache ב-Redis ו-UA נכון עם אמצעי קשר |
| S12 | **`debug=True`** רק ב-`__main__` המקומי. ב-Vercel לא רץ. | נמוך | `web/app.py:59`, `web/api/*.py` (`__main__`) | — |

- **סודות:** לא נמצא ערך סודי בקבצי `web/` (grep ל-`getenv` בלבד). `.env` קיים בשורש, מוחרג (`.gitignore:21`), ולא הופיע ב-`git log --all -- .env web/.env`. **אומת בקוד**. היסטוריית git מלאה לא נסרקה לסודות: **לא ידוע**.
- **תעבורה:** כל הקריאות היוצאות ב-HTTPS (OpenWeather תוקן מ-`http`, `web/api/weather.py:141`). **אומת בקוד**.
- **רישיונות:** `upstash-redis` מסומן UNVERIFIED ב-`docs/DEPENDENCIES.md:108`. `curl_cffi` ו-`FlightRadarAPI` לא מופיעים בטבלת ה-web שם. לפי CLAUDE.md צריך לאמת לפני כל פריסה מחדש. **לא ידוע**.

---

## 9. התקנה ותפעול

- **הרצה מקומית לבדיקה:** `pip install -r web/requirements.txt` ואז `python web/app.py`, שעולה על `http://localhost:5011` (`web/app.py:56-59`). את `public/index.html` מייצרים קודם עם `cd web` ואז `python build_web.py`. ה-SRS מתאר הרצה עם cwd=`web/` כמו ב-Vercel (`MAPS-GUI_SRS.md:431`). **אומת בקוד** (הפקודות), לא הורץ.
- **בלי Redis מקומי:** `/los_radial/*`, `/radar_doppler/*` ו-`/stations/*` מחזירים 503. NOTAM עובד עם cache בזיכרון. **אומת בקוד**.
- **פריסה ב-Vercel** (לפי SRS, `MAPS-GUI_SRS.md:309`):
  - Root Directory = `web/`.
  - אינטגרציית Upstash מה-Marketplace, שמזריקה את `UPSTASH_*` או `KV_*`.
  - משתני סביבה: `OPENWEATHER_API_KEY`, `GOOGLE_API_KEY`, `FR24_TOKEN`, `FR24_USER`, `FR24_PASS`, `ALLOWED_ORIGIN`.
  - דומיין דרך CNAME.
  - **לא ידוע** אם אחת מההגדרות האלה עדיין קיימת.
- **גיבוי:** הנתונים היחידים שנשמרים לאורך זמן הם העמדות ב-Redis (`stations:*`). אין מנגנון גיבוי או ייצוא בקוד. **אומת בקוד**.
- **שדרוג:** כל שינוי ב-`MAP.py` עובר אוטומטית ל-web ב-build הבא. כל שינוי ב-`weather_server.py`, `flight_server.py` או `geo_server.py` דורש העתקה **ידנית** ל-`web/api/*`, ואין שום בדיקה שמזהה drift. **אומת בקוד**.
- **לפי CLAUDE.md:** לפני פריסה ציבורית צריך להריץ מחדש את ביקורת הרישוי.
- **בדיקות קיימות:**
  - `tests/test_f011_radar_cancel_return.py` מייבא את `web/app.py` דרך `test_client` (אין רשת).
  - `tests/test_f012_no_stray_webmap.py` בודק רק שקובץ לא קיים.
  - שניהם רשומים ב-`tests/run_regression.py:56`.
  - **אומת בקוד**.

---

## 10. באגים, חוב טכני, פערי בדיקות

| # | תיאור | מיקום | חומרה | תיקון מוצע |
|---|---|---|---|---|
| B1 | **evaluate_route שבור תמיד:** ה-job נשמר ב-dict וה-status קורא מ-Redis | `web/api/weather.py:1617-1648` מול `:1287-1297` | גבוה (פיצ'ר מת) | להמיר ל-chunked+Redis, או להסיר מה-UI של web |
| B2 | **ה-frontend קורא ל-~15 endpoints שלא קיימים ב-web**, ול-3 ערכי `tool` שנדחים | §2.6, `MAP.py:3740-6695` | גבוה (אם יפורס) | סנכרון backend, או דגל `target=='web'` שמסתיר כלים לא נתמכים |
| B3 | **Copy drift בלי מנגנון:** `web/api/weather.py` חסר תיקוני T7, T8, T16, FR-D-290, FR-D-299, תיקון הדופלר, SRTM; `flight.py` חסר `ts` | §2.5–2.6 | בינוני | לייבא את הלוגיקה מהשורש במקום להעתיק (כמו `ballistics.py`→`mpm_api`), או בדיקת diff ב-CI |
| B4 | **מטאו live בבליסטיקה לוקח שעה 0 (00:00 UTC)** | `web/api/ballistics.py:64` | בינוני (דיוק) | לבחור את השעה הקרובה, כמו ב-Desktop |
| B5 | **NaN בקלט:** `range_km=nan` או `angle_step_deg=nan` שורדים את ה-clamp (`max(nan, x)` מחזיר nan), ו-`round(nan)` זורק `ValueError` לא מטופל, כלומר 500. `obs_h=nan` ב-`/los` מוציא `NaN` ב-JSON | `web/api/weather.py:741-757`, `:625-627`, `:510-517` | בינוני | `math.isfinite` כמו T7 בשורש. **הסקה**, לאמת בבדיקה |
| B6 | **`KeyError` לא מטופל:** `/elevation` בלי `latitude` בנקודה, `/temp_grid` בלי `lat` ב-sw | `web/api/weather.py:220-221`, `:274` | נמוך (500) | ולידציה ו-400 |
| B7 | **`/geo_data` מחזיר "מיקום לא נמצא" (404)** גם כשהמפתח חסר או נדחה (REQUEST_DENIED) | `web/api/geo.py:49-59` | נמוך (אבחון מטעה) | להבחין בין סטטוסים של Google |
| B8 | **`ballistics` מייבא קוד מחוץ ל-`web/` בזמן ריצה.** אם הוא לא ב-bundle, כל האפליקציה נופלת | `web/api/ballistics.py:20-22`, `web/app.py:37` | גבוה אם קורה (**לא ידוע**) | import עצל בתוך ה-route, או העתקת `mpm/` ל-`web/` בזמן build |
| B9 | **read-modify-write לא אטומי בעמדות.** שמירות מקבילות מאבדות נתונים | `web/lib/stations_store.py:41-51` | נמוך | Redis hash, `HSET` לפי שם |
| B10 | **status מקבילי לאותו job** מריץ את אותו batch פעמיים (last-writer-wins). ההנחה בהערה היא שזה לא קורה | `web/lib/job_store.py:9-12`, `web/api/weather.py:839-844` | נמוך | נעילה (`SET NX`) או גרסה |
| B11 | **קוד וקבועים מתים:** `_RADIAL_JOB_TTL_SEC` לא בשימוש (`:595`); `import json` עם הערה ישנה על `saved_stations.json` (`:9`); `/flight_search` בלי צרכן ב-UI; `ports.py` לא בשימוש | `web/api/weather.py:9,595`; `web/lib/ports.py` | נמוך | ניקוי |
| B12 | **`heatmap_data` קורא `weather_data.csv` יחסית ל-cwd.** ב-Vercel הקובץ לא קיים, ותמיד חוזרות 3 נקודות קבועות ("תל אביב 28°") שנראות כמו נתונים אמיתיים | `web/api/weather.py:173-201` | נמוך–בינוני (נתון מטעה) | לסמן fallback בתשובה, או להסיר |
| B13 | **העותק המחויב `web/public/index.html` מיושן** (ייחוס, נגישות) ומופץ בריפו | `web/public/index.html:627-647` | נמוך | להסיר מ-git (כמו `_generated_map.html`) |
| B14 | **ברירות מחדל `range_km=5` ו-`min_range_km=5` יוצרות קרניים באורך 0** (משותף ל-Desktop) | `web/api/weather.py:586-600,742-751` | נמוך | `min_range` כברירת מחדל צריך להיות קטן מ-`range` |
| B15 | **Redis client חדש בכל קריאת NOTAM** | `web/lib/notam_drones.py:277-288` | נמוך (ביצועים) | client גלובלי עצל |
| T1 | **פערי בדיקות:** אין בדיקה ל-chunked jobs, ל-stations, ל-evaluate_route, לבליסטיקה של web, ל-build_web, ל-drift | `tests/` | בינוני | ר' §14 |

---

## 11. רעיונות לשיפור

| רעיון | תועלת | מאמץ | סיכון | עדיפות |
|---|---|---|---|---|
| **להחליט רשמית:** למחוק את `web/` או לסמן אותו כ-archived (README בתוך `web/` ודגל ב-build) | מסיר בלבול ו-drift, ומונע פריסה בטעות של קוד שבור | קטן | נמוך | גבוהה |
| אם יוחזר: שכבת הגנה (rate limit ו-auth) לפני כל דבר אחר | חוסם S1, S3, S6 | בינוני | נמוך | גבוהה (רק אם מחזירים) |
| לייבא את לוגיקת השרתים מהשורש במקום העתקה (Blueprint factory משותף) | מבטל את B3 | גדול | בינוני (נגיעה ב-Desktop; המשתמש נוטה להימנע מ-refactor) | בינונית |
| בדיקת drift ב-CI: השוואה בין רשימת ה-routes שב-`MAP.py` לבין `app.url_map` של web | תופס את B2 אוטומטית | קטן | נמוך | בינונית |
| להעביר את כל ה-jobs ל-Redis (כולל evaluate_route) | מתקן את B1 | בינוני | נמוך | נמוכה כל עוד ה-web לא פעיל |

---

## 12. סתירות תיעוד מול קוד

1. **FR-D-223 ו-F-006** אומרים ש-evaluate_route "לא מובטח" או "סביר שבור". הקוד מראה שהוא **תמיד** נכשל, כי ה-status קורא רק מ-Redis (`web/api/weather.py:1291-1297` מול `:1636-1641`; `MAPS-GUI_SRS.md:306`; `.qa/findings_data.py:111-113`). גם ה-docstring של ה-route טוען "משתמש חוזר ב-/radar_doppler/status ... אותו _radar_jobs" (`web/api/weather.py:1620-1622`), וזה לא נכון.
2. **FR-D-222** אומר ש"אף invocation בודד לא רץ יותר מ-1-2 שניות". הקוד מאפשר timeout של 30 ש' × 3 ניסיונות לכל batch (`web/api/weather.py:472-490`; `MAPS-GUI_SRS.md:305`).
3. **FR-D-219 והערה ב-`MAP.py:7662`** מדברים על "21 המופעים" של `localhost:5002/5003`. בקוד היום יש עשרות (`MAP.py`, grep מעל 70 שורות).
4. **FR-D-220** מזכיר `VERCEL=1` והעברת `_STATIONS_FILE` ל-`/tmp`. בקוד הנוכחי של `web/` אין שום שימוש ב-`VERCEL` (העמדות עברו ל-Redis ב-FR-D-221). ההערה ב-`web/api/weather.py:9` עדיין מדברת על `saved_stations.json`.
5. **FR-D-226** אומר שהקוד נדחף ל-`allofisrael-afk/maps-gui`, "מסונכרן אוטומטית ל-`aknvtt/map-gui`". `git remote` מראה `aknvtt/maps-gui` (שם שונה), וזיכרון הפרויקט מתעד שאין סנכרון אוטומטי (`MAPS-GUI_SRS.md:316`).
6. **FR-D-217** אומר ש-`web/api/*` הם "עותקים כמעט-מדויקים, שינוי יחיד הוא bootstrap של sys.path". היום יש drift מהותי (§2.6), וה-SRS עצמו מודה בזה בהמשך (`MAPS-GUI_SRS.md:627,772,1854`).
7. **`web/app.py:57`** אומר "כל שלושת הכלים יחד". בפועל נרשמים 4 blueprints (`:39-42`).
8. **`web/api/weather.py:15`** מסביר את `threading` כ"ריצת חישוב רדיוס-ראייה ברקע". בפועל radial כבר לא משתמש ב-thread. רק evaluate_route משתמש (`:1642`).
9. **`MAPS-GUI_README.md`** לא מזכיר את ה-web כפלטפורמה פעילה (`:28-36`). **`docs/DEPENDENCIES.md:103`** קורא לו retired. הקוד ב-`web/` לא מסומן כ-retired, ו-`tests/run_regression.py` עדיין מריץ עליו בדיקה (F-011). זו לא סתירה ממש, אלא חוסר עקביות.

---

## 13. שאלות פתוחות / לא אומת

- האם פרויקט ה-Vercel, אינטגרציית Upstash והדומיין עדיין קיימים או מחויבים בתשלום? (F-007, **לא ידוע**)
- האם Vercel כולל את קבצי השורש (`mpm/`, `mpm_api.py`, `data/`) ב-bundle של הפונקציה כש-Root Directory = `web/`? (B8)
- גרסת ה-Python ב-Vercel (לא מוצמדת).
- מגבלות Upstash (גודל ערך וכמות פקודות) מול job של כ-300KB שנטען ונשמר כ-134 פעמים.
- האם ה-CDN מגיש את `public/index.html` לפני Flask ב-`/`?
- האם `str(e)` של requests בגרסה 2.33.0 אכן כולל את ה-query string עם המפתח (S2)?
- התנהגות `simulate` עם `dt ≤ 0`.
- האם היסטוריית git מכילה סודות שקשורים ל-web? (לא נסרקה)
- רישיונות `upstash-redis`, `curl_cffi`, `FlightRadarAPI` (UNVERIFIED או לא רשומים בטבלת ה-web).
- **החלטה ש-Israel צריך לקבל:** להשאיר את `web/` כקוד רדום, למחוק אותו, או לתחזק אותו. (לא להחליט עבורו.)

---

## 14. הצעות לבדיקות שלב 3

כל הבדיקות שלמטה אופליין דרך `web_app.app.test_client()`, באותה תבנית bootstrap כמו `tests/test_f011_radar_cancel_return.py`. את `requests.get` ואת `job_store` מחליפים ב-mock / fakeredis, אלא אם נכתב אחרת.

### 14.1 מבנה ו-drift (ללא רשת)
1. **רשימת routes:** `app.url_map` מכיל בדיוק את 26 הנתיבים שב-§2.2. כל נתיב שמופיע ב-`fetch(` בתוך `MAP.py` (אחרי הסרת `http://localhost:500x`) חייב להופיע ב-`url_map`. **צפוי היום: כישלון** עם רשימת החסרים (B2). זו הבדיקה החשובה ביותר.
2. **`_STATIONS_VALID_TOOLS` של web ⊇ של Desktop.** צפוי כישלון: חסרים `radar_profile`, `radar_sites`, `ballistics_areas`.
3. **build:** הרצת `web/build_web.py` עם cwd=`web/` (מקומית, ללא רשת):
   - `public/index.html` מכיל `WebNotamControl`, `serversRunning = true`, `_setServersRunning(true);` ו-0 מופעים של `localhost:5002` או `localhost:5003`.
   - `map.html` בשורש **לא** השתנה (regression ל-FR-D-240).
4. **`GET /`:** מחזיר 200, `text/html`.

### 14.2 radial ודופלר (mock ל-Open-Meteo, fakeredis)
5. **תקין:** `start?lat=31.7&lon=35.2&range_km=10&min_range_km=1&angle_step_deg=45`. צפוי `job_id`. אחר כך poll ל-status עד `done`. `result.n_bearings == 8`, ו-`batches_total == ceil(8·samples/30)`.
6. **גבולות `range_km`:** 0.5, 0.49, 0.51, 300, 300.1. צפוי clamp ל-[0.5, 300] (בתוצאה `range_km`).
7. **גבולות `angle_step_deg`:** 2.9 → 3, 45.1 → 45. **`ridge_margin_deg`:** −1 → 0, 10.1 → 10.
8. **חסר `lat`:** 400 `"פרמטרים חסרים"`. **`lat=abc`:** 400.
9. **`range_km=nan`, `angle_step_deg=nan`:** לפי המשמעות צפוי 400 או ברירת מחדל. היום צפוי 500 (B5).
10. **ברירות מחדל בלבד** (בלי range/min_range): לבדוק שכל `dist_m` שווים ל-5000 (B14). לפי המשמעות זו קרן באורך אפס, כלומר באג.
11. **בלי משתני Redis:** `start` → 503 עם הטקסט `"Redis לא מוגדר"`. `cancel` → 200 `{ok:true}`.
12. **`status?job_id=` לא קיים, וגם בלי `job_id`:** 404 `"job לא נמצא ..."`.
13. **mock שמחזיר 429 ב-batch 2:** `status='error'`, ו-`error` = ה-reason.
14. **evaluate_route:** POST עם `trail` של 3 נקודות, ואז poll ל-`/radar_doppler/status?job_id=`. לפי המשמעות צפוי `done`. **היום צפוי 404** (B1).
15. **evaluate_route בלי `trail`, או עם `trail=[]`:** 400 `"מסלול טיסה חסר או ריק"`.

### 14.3 עמדות שמורות (fakeredis)
16. **save, list, delete** עבור `tool=los`.
17. **שם כפול:** מחליף ולא מוסיף.
18. **21 שמירות:** נשארות 20, והראשונה נחתכה.
19. **ולידציה:** `tool=xyz` → 400 `"כלי לא מוכר"`. `name=" "` → 400 `"חסר שם לעמדה"`. `params="str"` → 400 `"חסרים פרמטרים"`.
20. **שם של 10,000 תווים, `params` של 1MB:** לפי המשמעות (T8 בשורש) צפוי 400/413. **היום: 200** (S4).

### 14.4 geo, weather, flight (mock)
21. **`/geo_data` בלי `location`:** 400.
22. **`/geo_data` עם mock של `status=REQUEST_DENIED`:** היום 404 "מיקום לא נמצא" (B7).
23. **`/geo_data` עם mock שזורק `HTTPError("... url: ...&key=SECRET")`:** לבדוק ש-`SECRET` **לא** מופיע בתשובה. **היום צפוי כישלון** (S2).
24. **`/weather` בלי פרמטרים:** 400 `"חסר 'region' או קואורדינטות"`. **`lat` בלי `lon`:** 400.
25. **`/uas_notams` פעמיים בתוך 20 דק'** (mock של fetch): שליפה אחת. **עם `force=1`:** שליפה נוספת. **עם `force=true`:** אין שליפה.
26. **`/flight_route` בלי `flight`:** 400. **`/flight_search?q=L`:** `[]` בלי קריאה ל-FR24.
27. **trail מ-FR24 עם `ts`:** ב-web השדה לא מוחזר (drift מול Desktop).

### 14.5 בליסטיקה (ללא רשת, `met={"source":"standard"}`)
28. **`/ballistics/trajectory`** עם `gun{lat,lon,alt_m}`, `qe=800`, `azimuth=0`, `mv=800`: `ok:true` ו-`impact` קיים. **בלי `gun`:** 400 `"קלט לא תקין: 'gun'"`.
29. **`/ballistics/table`:** `qe_step=0` → `ok:false` `"טווח זוויות לא תקין"`. 401 שורות → `"יותר מ-400 שורות"`. 400 שורות בדיוק → מותר. כדאי לבדוק גם 399.
30. **`dt=0.0001` ו-`dt=-0.02`:** לבדוק עם timeout חיצוני של 5 ש'. לפי המשמעות צפוי 400. היום צפוי זמן ריצה ארוך או תקיעה (S3). להריץ בתהליך נפרד.
31. **`/ballistics/terrain_check`** עם `path` של 1000 נקודות ו-`resolution_m=0.01`: לספור קריאות ל-`_fetch_elevations` (mock). לפי המשמעות צפוי חסם. היום כ-10 קריאות או יותר.
32. **met live** (mock ל-Open-Meteo עם 24 שעות): לבדוק איזו שעה נבחרה. היום תמיד `times[0]` (B4).

### 14.6 בדיקות שדורשות רשת (לא להריץ בלי אישור)
- **Open-Meteo:** חינמי, בלי מפתח. אפשר בהיקף קטן (בדיקות 5 ו-28 עם `source:"live"`).
- **Nominatim:** חינמי. לכבד את המגבלה של בקשה אחת בשנייה.
- **OpenWeather:** דורש מפתח.
- **Google Geocoding:** דורש מפתח.
- **FR24:** דורש טוקן, ויש בעיית ToS (D2).
- **brin.iaa.gov.il:** ציבורי, אבל עם WAF. לא להריץ `force=1` בלולאה.
- **פריסת Vercel אמיתית:** דורשת חשבון. בודקת את B8 ואת S1.
