# 02 — שרתי Backend של ה-Desktop, מקורות נתונים וממשקים חיצוניים

תחום: `weather_server.py`, `geo_server.py`, `flight_server.py`, `server_common.py`, `metrics.py`, `ports.py`, `app_token.py`, `met_cache.py`, `elev_cache.py`, `srtm_dem.py` (צד I/O ומטמון), `notam_drones.py`, `notam_categories.py`, `uas_coordination_zones.py`, `airport_ctr_zones.py`, `icao_glossary.py`, `radar_service.py` (צד HTTP), `test_requests.py`, `requirements.txt`.

תוויות: **אומת בקוד** = נקרא ישירות בשורה המצוטטת. **הסקה** = נגזר מקריאת הקוד או מהתנהגות ידועה של ספרייה, בלי הרצה. **לא ידוע** = אי אפשר לקבוע מהקוד.
בשלב הזה לא הורץ כלום.

---

## 1. קבצים שנקראו

| קובץ | נקרא / נסרק | הערה |
|---|---|---|
| `weather_server.py` (2633 שורות) | נקרא כמעט כולו. ב-`_radar_route_eval_worker` (1413-1613) נסרקו שורות 1440-1500 ו-1560-1613, בלי אמצע הפיזיקה | השרת המרכזי, ~45 נתיבים |
| `geo_server.py` | נקרא | 85 שורות |
| `flight_server.py` | נקרא | 336 שורות |
| `server_common.py` | נקרא | |
| `metrics.py` | נקרא | |
| `ports.py` | נקרא | |
| `app_token.py` | נקרא | |
| `met_cache.py` | נקרא | |
| `elev_cache.py` | נקרא | |
| `srtm_dem.py` | נקרא | |
| `notam_drones.py` | נקרא | |
| `notam_categories.py` | נקרא | |
| `uas_coordination_zones.py` | נקרא | 18 אזורים |
| `airport_ctr_zones.py` | נקרא | 4 רשומות |
| `icao_glossary.py` | נקרא | |
| `radar_service.py` | נקרא | |
| `test_requests.py` | נקרא | |
| `requirements.txt` | נקרא | |
| `radar_physics.py` | נסרק: קבועים 16-43 ו-`_parse_radar_common_params` 114-163 | לטווחי הפרמטרים של ה-endpoints |
| `mpm_api.py` | נסרק: `terrain_check` 242-289 | לבדוק אם `resolution_m` מוגבל |
| `main.py` | נסרק: 17-37, 220-260, 345-350, 795-835, 1700-1810 | הפעלה ועצירה של השרתים, טוקן, לקוחות HTTP |
| `MAP.py` | נסרק: grep לכל `localhost:500x`, שורות 95-131, 1465 | מי צורך איזה endpoint |
| `MAPS-GUI_README.md` | נסרק: 180-240, 286, 605 | השוואה לקוד |
| `MAPS-GUI_SRS.md` | נסרק ב-grep (474, 1500-1540, 1647-1677, 1779, 1981, 2158, 2177) | השוואה לקוד |
| `מדריך-הפעלה-Desktop.md` | נסרק ב-grep (40, 299, 324, 335) | |
| `docs/DEPENDENCIES.md` | נסרק: 19-49, 75-81, 115-130 | תנאי שימוש בשירותים |
| `.gitignore` | נקרא | |
| `tests/` | נסרק: רשימת קבצים, כותרת `test_r5_server_security.py` | פערי בדיקות |
| `.venv/.../FlightRadar24/core.py` | נסרק: שורות 11-52 (כתובות URL) | כתובות FR24 |
| `maps-gui-android-src/lib/data/notam_categories.dart` | נסרק (grep) | עותק Android של הסיווג |
| `saved_stations.json` | רק מבנה: המפתחות ומספר הרשומות, בלי ערכים | נמצא ב-git |

---

## 2. רכיבים וקשרים

### 2.1 שלושה תהליכי Flask
- הפורטים: `GEO_PORT=5003`, `WEATHER_PORT=5002`, `FLIGHT_PORT=5004` (`ports.py:7-9`). **אומת בקוד**
- `main.py` מפעיל כל שרת בתהליך נפרד: `subprocess.Popen([sys.executable, "geo_server.py"])` וכן הלאה (`main.py:1714,1725,1735`). הנתיב יחסי, ולכן ה-CWD חייב להיות שורש הריפו. **אומת בקוד** (התלות ב-CWD היא **הסקה**)
- כל שרת רץ עם `app.run(port=..., debug=True, threaded=True)` (`geo_server.py:85`, `weather_server.py:2634`, `flight_server.py:336`). אין `host`, ולכן ברירת המחדל של Flask היא `127.0.0.1` בלבד. **אומת בקוד** (ה-host הוא **הסקה** מברירת המחדל של Flask)
- `server_common.create_app` (`server_common.py:25-41`) עושה את ההכנה המשותפת: `load_dotenv()`, ‏`logging.basicConfig(filename='app_combined.log', INFO)` פעם אחת לכל תהליך, ‏`MAX_CONTENT_LENGTH=8MB`, ‏CORS מוגבל, ‏`before_request` לבדיקת הטוקן, ו-`/metrics`. **אומת בקוד**
- `/metrics` (`metrics.py:38-52`) מחזיר `{uptime_sec, endpoints:{path:{count, errors, avg_ms, last_status, last_call}}}`. קריאות ל-`/metrics` עצמו לא נספרות, וסטטוס ≥400 נספר כשגיאה. **אומת בקוד**
  - **הסקה:** כש-`before_request` של הטוקן מחזיר 403, ה-`before_request` של המטריקות עשוי לא לרוץ (הוא נרשם אחריו, `server_common.py:39-40`). אז `_metrics_end` משתמש ב-`getattr(..., perf_counter())`, ‏`elapsed≈0`, והבקשה נספרת כשגיאה.

### 2.2 טבלת כל ה-endpoints

שגיאות קלט מוחזרות כ-JSON ‏`{"error": "..."}` אלא אם צוין אחרת. כל הנתיבים בכל השרתים מחזירים **403** `{"error":"בקשה בלי טוקן הפעלה תקין"}` כש-`MAPS_GUI_APP_TOKEN` מוגדר והכותרת `X-App-Token` חסרה או שגויה (`app_token.py:67-76`). בקשת OPTIONS פטורה. גוף מעל 8MB מקבל 413 (`server_common.py:37`). **אומת בקוד**

#### GeoServer (5003)
| מתודה ונתיב | פרמטרים | תשובה | קודי שגיאה | מקור |
|---|---|---|---|---|
| GET `/geo_data` | `location` (חובה, טקסט חופשי) | `{address, latitude, longitude}`, התוצאה הראשונה של Google | 400 `"יש לספק פרמטר 'location'"`; ‏404 `"מיקום לא נמצא"` (כל `status` שאינו OK, כולל REQUEST_DENIED כשאין מפתח); ‏408 `"שגיאה: הזמן שהוקצב לחיבור פג"` (timeout 5 שניות); ‏500 `"שגיאה בחיבור ל-Google API: {e}"` | `geo_server.py:18-60` **אומת בקוד**. בממשק ה-Desktop הנוכחי אין לו צרכן: רק בקוד ה-web שהוצא משימוש (`MAP.py:109`, בתוך `_build_web_controls_js`). **הסקה** |
| GET `/uas_notams` | `force` (רק `"1"` עוקף את המטמון) | `{zones:[...], text_only_count, fetched_at (epoch), error (null או מחרוזת)}` | תמיד 200. בכשל מוחזר המטמון הישן עם `error` מלא | `geo_server.py:62-77`, ‏`notam_drones.py:276-290` **אומת בקוד**. הצרכן: `MAP.py:1465`, בלי `force` |
| GET `/metrics` | — | ראה 2.1 | — | `metrics.py` |

המבנה של `zone` (`notam_drones.py:263-272`): `{id, icao, text, altitude_text, geometry, categories[], hebrew_gloss, altitude_gloss}`. ‏`geometry` הוא אחד מאלה: `{type:"circle", center:[lat,lon], radius_m, source:"text"|"q_line_approx"}` או `{type:"polygon", points:[[lat,lon],...], source:"text"}`. **אומת בקוד**

#### WeatherServer (5002): נתיבים סינכרוניים
| מתודה ונתיב | פרמטרים (יחידות, ברירת מחדל, טווח) | תשובה | קודי שגיאה | מקור |
|---|---|---|---|---|
| GET `/weather` | `region` (טקסט) **או** `lat`+`lon` (מחרוזות, בלי בדיקת טווח) | `{region, weather (תיאור בעברית), temperature (°C), latitude, longitude, boundary}`. ‏`boundary` הוא `{northeast, southwest, rings?}` או null | 400 `"חסר 'region' או קואורדינטות"`; קוד הסטטוס של OpenWeather עם `message` שלו; ‏500 `"שגיאה בשרת: {e}"` | `weather_server.py:92-162` **אומת בקוד** |
| GET `/heatmap_data` | — | `[{latitude, longitude, temperature}]` מ-`weather_data.csv` (נתיב יחסי ל-CWD). אם אין קובץ: 3 נקודות קבועות (תל אביב 28, ירושלים 30, אילת 25) | אין. שורה פגומה מדולגת | `weather_server.py:164-200` **אומת בקוד** |
| POST `/elevation` | JSON ‏`{locations:[{latitude, longitude}]}`, נחתך ל-100 ראשונות | `{results:[{latitude, longitude, elevation}]}`. אם כל הנקודות מכוסות ב-SRTM נוסף `"source":"srtm"` | 400 `"חסרות נקודות"`; ‏429 `{error: reason, rate_limited:true}`; ‏500 `{error: str(e)}` אחרי 3 ניסיונות; נקודה בלי `latitude` נותנת 500 לא מטופל (KeyError בשורה 226, מחוץ ל-try) | `weather_server.py:203-262` **אומת בקוד** |
| POST `/temp_grid` | JSON ‏`{southwest:{lat,lng}, northeast:{lat,lng}}` | `[{lat, lng, temperature}]`. רשת של 5 ק"מ שמוגדלת כך שיהיו כ-500 נקודות לכל היותר | 400 `"חסר גוף הבקשה"`, ‏`"חסרים southwest/northeast"`, ‏`"אזור קטן מדי"`; ‏429; ‏500 | `weather_server.py:265-359` **אומת בקוד** |
| GET `/los` | `lat1,lon1,lat2,lon2` (חובה); ‏`obs_h` מ' (11); ‏`tgt_h` מ' (0); ‏`tgt_ref` `agl`/`msl` (agl); ‏`ridge_margin_deg` (0, נצמד ל-0..10) | `{points:[{lat,lon,dist_km,elevation,los_h,visible}], total_km, observer_elev, observer_h, target_elev, target_h, tgt_ref, ridge_margin_deg, first_block_km, all_visible}` | 400 `"פרמטרים חסרים"`; ‏429 `"מכסת נתוני הגובה של Open-Meteo נוצלה — נסה שוב {מחר/בעוד שעה/בעוד דקה}"`; ‏500 `str(e)` / `"נתוני גובה חסרים"` | `weather_server.py:533-646` **אומת בקוד** |
| GET `/radar_doppler/profile` | `lat, lon, bearing_deg` (חובה) + כל הפרמטרים המשותפים (טבלה 2.3) | `{points (בפורמט של /los), total_km, bearing_deg, first_block_km, radar_dist_km, blocked, doppler_ok}` | 400 `"פרמטרים חסרים"`; ‏502 `"לא ניתן לשלוף את גובה המשקיף"` / שגיאת שליפה / `"נתוני גובה חסרים לאורך הקרן"` | `weather_server.py:1311-1403` **אומת בקוד** |
| GET `/radar_profiles/library` | — | `{profiles:[{name, file, params, notes}]}` מתוך `radar-profiles/*.json` | — | `weather_server.py:1807-1811`, ‏`radar_service.py:34-56` **אומת בקוד** |
| POST `/radar_track/profile` | JSON ‏`{lat, lon, point:{lat,lon,alt}}` + פרמטרים משותפים | `{radar_h_msl, dist_m, target_alt, dists[], elevs[], drops[], visible, block_dist_m}` | 400 `"פרמטרים חסרים"`; ‏502 `str(ValueError)` (מיקום לא תקין, שליפה) | `weather_server.py:1814-1835`, ‏`radar_service.py:221-247` **אומת בקוד** |
| POST `/stations/save` | JSON ‏`{tool, name (≤100 תווים, אחרי strip), params (dict, ≤256KB ב-JSON)}` | `{ok:true}`. שם קיים מוחלף. מעל 20 לכלי, הוותיקה נמחקת | 400 `"כלי לא מוכר"`, ‏`"חסר שם לעמדה"`, ‏`"חסרים פרמטרים"`, ‏`"השם ארוך מדי (עד 100 תווים)"`; ‏413 `"הנתונים גדולים מדי לעמדה אחת (עד 256KB)"` | `weather_server.py:2065-2091` **אומת בקוד** |
| GET `/stations/list` | `tool` | `{stations:[{name, _schema_version, params}]}` | 400 `"כלי לא מוכר"` | `weather_server.py:2054-2062` |
| POST `/stations/delete` | JSON ‏`{tool, name}` | `{ok:true}`, גם כשאין שם כזה | 400 `"כלי לא מוכר"` | `weather_server.py:2094-2107` |
| POST `/ballistics/trajectory` | JSON: ‏`gun{lat,lon,alt_m}`, ‏`qe`, ‏`azimuth`, ‏`mv` חובה; ‏`met` (`standard`), ‏`target_alt`, ‏`fitting`, ‏`angle_unit` (`mils`), ‏`coriolis` (true), ‏`earth_curvature` (true), ‏`dt` (0.02), ‏`include_path` (true), ‏`path_step` (10) | פלט `mpm_api.trajectory` | 400 `{ok:false, error:"קלט לא תקין: {e}"}`; ‏502 שגיאת מטאו חי | `weather_server.py:2218-2233` |
| POST `/ballistics/rocket` | JSON ‏`gun`, ‏`elev_deg`, ‏`azimuth_deg`, ‏`rocket{mass_kg, prop_kg, burn_s, thrust_n, diam_m, cd}`, ‏`met`, ‏`target_alt` | פלט `rocket_model.simulate` + `met_used` | 400 / 502 כמו למעלה | `weather_server.py:2236-2255` |
| POST `/ballistics/solve` | `gun`, ‏`target`, ‏`mv` חובה; ‏`group` (`low`), ‏`qe_min`, ‏`qe_max` + האופציות הנ"ל | פלט `mpm_api.solve` | 400/502 | `weather_server.py:2258-2273` |
| POST `/ballistics/solve_mv` | `gun`, ‏`target`, ‏`qe`, ‏`mv_min`, ‏`mv_max` | | 400/502 | `weather_server.py:2276-2291` |
| POST `/ballistics/table` | `gun`, ‏`azimuth`, ‏`qe_start`, ‏`qe_end`, ‏`qe_step`, ‏`mv` | | 400/502 | `weather_server.py:2294-2308` |
| POST `/ballistics/calibrate` | `gun`, ‏`mv`, ‏`points` | | 400/502 | `weather_server.py:2311-2324` |
| POST `/ballistics/terrain_check` | `path` (חובה), ‏`safety_margin_m` (0), ‏`resolution_m` (75, **בלי צמידה**) | `{ok, clear, min_margin_m, first_collision, profile[]}` | 400 | `weather_server.py:2327-2336`, ‏`mpm_api.py:242-289` |
| POST `/ballistics/min_qe_for_crest` | `gun`, ‏`target`, ‏`mv`, ‏`safety_margin_m` (0), ‏`resolution_m` (100) | | 400/502 | `weather_server.py:2339-2355` |
| POST `/ballistics/area/estimate` | גוף בקשת "מאזור לאזור" | פלט `area_fire.estimate` (ספירות וזמן משוער, בלי רשת) | 400 `str(e)` | `weather_server.py:2486-2491` |
| GET `/ballistics/area/csv` | `job_id` (חובה), ‏`vis_job` (רשות) | קובץ `text/csv; charset=utf-8` עם BOM, ‏`attachment; filename="area_fire.csv"`, ‏22 עמודות | 404 `"אין תוצאה לייצוא"` | `weather_server.py:2591-2628` |

הערות על נקודות קצה מסוג POST: ‏`/elevation`, ‏`/stations/*` ו-`/ballistics/*` (חוץ מ-rocket) משתמשים ב-`request.json`/`get_json()` בלי `silent`. **הסקה:** ב-Flask 3, גוף שאינו JSON או Content-Type שגוי מחזירים 400 או 415 כדף HTML ולא כ-JSON.

#### WeatherServer (5002): jobs ברקע (מתחילים, ואז polling)
| מתודה ונתיב | קלט | תשובה מיידית | ה-status וה-cancel שלו | מקור |
|---|---|---|---|---|
| GET `/los_radial/start` | `lat, lon` חובה; ‏`range_km` (5, צמוד 0.5-300); ‏`min_range_km` (5.0, צמוד 0..range_km); ‏`angle_step_deg` (10, צמוד 3-45); ‏`ridge_margin_deg` (0, ‏0-10); ‏`start_bearing_deg` (0), ‏`end_bearing_deg` (360) בלי צמידה (mod 360); ‏`obs_h` (11); ‏`tgt_h` (0); ‏`tgt_ref` (agl); ‏`vertical_center_deg` (0, ‏‎-45..45); ‏`vertical_width_deg` (4, ‏1-90) | `{job_id}`; ‏400 `"פרמטרים חסרים"`; ‏429 תקרת jobs | GET `/los_radial/status?job_id=` נותן `{status, batches_done, batches_total, result, error}` או 404 `"job לא נמצא (אולי נוקה, או job_id שגוי)"`; ‏POST `/los_radial/cancel?job_id=` נותן תמיד `{ok:true}` | `weather_server.py:826-932` |
| GET `/radar_doppler/start` | `lat, lon` + פרמטרים משותפים + `start/end_bearing_deg`, ‏`angle_step_deg` (10, ‏3-45), ‏`tgt_h` (0, צמוד ‎-500..30000 מ'), ‏`tgt_ref` | `{job_id}` | GET `/radar_doppler/status` מוסיף `note`, ‏`eta_s`; ‏POST `/radar_doppler/cancel` | `weather_server.py:1222-1308` |
| POST `/radar_doppler/evaluate_route/start` | JSON ‏`lat, lon, trail:[{lat,lng,alt (רגל), spd (קשר), hd}]` (לא ריק, **בלי תקרת אורך**), פרמטרים משותפים, ‏`alt_override_m` (null, צמוד ‎-500..30000), ‏`alt_ref` (`msl`) | `{job_id}`; ‏400 `"פרמטרים חסרים"` / `"מסלול טיסה חסר או ריק"` | דרך `/radar_doppler/status` ו-`/cancel` | `weather_server.py:1615-1653` |
| POST `/radar_track/start` | JSON ‏`lat, lon` (בדיקת טווח), ‏`trajectory` 2..6000 נקודות `{t, lat, lon, alt_msl}`, ‏`alt_ref` (msl; ‏agl עד 600 נקודות), פרמטרים משותפים + פרמטרי סריקה, סביבה ומעקב (`radar_service.parse_*`) | `{job_id}`; ‏400 `"מיקום המכ\"ם חסר"` / הודעת המיקום / `"מסלול חסר או קצר מדי"` / `"מסלול ארוך מדי (מעל 6000 נקודות)"` / `"גובה 'מעל הקרקע' נתמך עד 600 נקודות"` | דרך `/radar_doppler/*` | `weather_server.py:1904-1934` |
| POST `/radar_track/placement/start` | `lat, lon` (מרכז), ‏`trajectory` 2..6000, ‏`radius_km` (3, ‏0.2-30), ‏`step_m` (500, ‏50-10000), ‏`metric` (`warning`/`coverage`) | `{job_id, candidates}`; ‏400 `"מרכז החיפוש חסר"` / `"מסלול חסר, קצר או ארוך מדי"` / `"רדיוס/מרווח לא תקינים"` / `"יותר מדי מיקומים ({n})..."` | דרך `/radar_doppler/*` | `weather_server.py:1870-1901` |
| POST `/radar_track/compare` | `trajectory` 2..6000, ‏`alt_ref`. המכ"מים נלקחים מ-`saved_stations.json` (`radar_sites`) | `{job_id, radars}`; ‏400 `"אין מכ\"מים מוצבים — הוסף מכ\"ם בבורר המכ\"מים בראש המפה"` | דרך `/radar_doppler/*` | `weather_server.py:1963-1983` |
| POST `/ballistics/area/start` | גוף "מאזור לאזור" (מאומת ב-`area_fire.parse_request`) | `{job_id}`; ‏400 | GET `/ballistics/area/status` נותן `{status, stage, note, eta_s, batches_done, batches_total, error, result}`; התוצאה מוחזרת רק בסיום, ונדגמת עד 20000 שורות; ‏POST `/ballistics/area/cancel` (‏`job_id` ב-query או ב-JSON) נותן 404 `"job לא נמצא"` | `weather_server.py:2494-2583` |
| POST `/ballistics/area/visibility` | `{job_id, mode ('full'/אחר), radars (רק ב-full)}` | `{job_id, radars:[names]}`; ‏404 `"אין תוצאת חישוב מאזור לאזור (אולי נוקתה) — הרץ שוב"` | דרך `/ballistics/area/status` | `weather_server.py:2509-2529` |

ערכי `status` של job: ‏`running` (כולל המתנה בתור), ‏`done`, ‏`error`, ‏`cancelled`. **אומת בקוד**

#### FlightServer (5004)
| מתודה ונתיב | פרמטרים | תשובה | קודי שגיאה | מקור |
|---|---|---|---|---|
| GET `/flight_route` | `flight` (strip + upper) | `{callsign, origin_iata, origin_name, dest_iata, dest_name, aircraft, aircraft_icao, airline, altitude, speed, heading, lat, lng, trail:[{lat,lng,alt,spd,hd,ts}] (≤400 אחרונות)}` | 400 `"יש לספק מספר טיסה (פרמטר 'flight')"`; ‏404 `"לא נמצאה טיסה פעילה עם מספר {X}. ייתכן שהטיסה נחתה או טרם המריאה."`; ‏500 `"שגיאה פנימית: {e}"` | `flight_server.py:121-291` **אומת בקוד**. הצרכן: `main.py:255`, שם המספר נכנס ל-URL **בלי קידוד** |
| GET `/flight_search` | `q` (פחות מ-2 תווים מחזיר `[]`) | `[{callsign, origin, dest}]` (≤20) | בשגיאה: `[]` עם 200 | `flight_server.py:294-331`. לא נמצא צרכן ב-`main.py`/`MAP.py` (**הסקה** מ-grep) |

### 2.3 פרמטרים משותפים לכלי המכ"ם (`radar_physics._parse_radar_common_params`, ‏`radar_physics.py:114-163`)
ערך לא מספרי, NaN או Inf מקבל את ברירת המחדל. ערך מחוץ לטווח **נצמד** לגבול ולא נדחה. **אומת בקוד**

| פרמטר | ברירת מחדל | טווח |
|---|---|---|
| `range_km` | 50 | 0.5-300 |
| `min_range_km` | 1.0 | 0..range_km |
| `ridge_margin_deg` | 0 | 0-10 |
| `h_antenna` (מ') | 15 | **בלי צמידה** (רק סופי) |
| `vertical_center_deg` | 0 | ‎-45..45 |
| `vertical_width_deg` | 10 | 1-90 |
| `power_kw` | 100 | 0.1-5000 |
| `gain_dbi` | 30 | 0-50 |
| `freq_mhz` | 3000 | 100-20000 |
| `rcs_m2` | 2.0 | 0.001-1000 |
| `sensitivity_dbm` | ‎-100 | ‎-140..-60 |
| `prf_hz` | 1000 | 50-20000 |
| `mdv_kt` | 20 | 0-200 |
| `target_speed_kt` | 250 | 0-1500 |
| `target_heading_deg` | 0 | mod 360 |
| `lobing_enabled` | false | `str(v).lower()=='true'` |
| `reflectivity` | `land` | `land`/`sea`; ערך אחר הופך ל-land |
| `antenna_type` | `generic` | `generic`/`phased_array` |
| `boresight_deg` | 0 | mod 360 |
| `max_scan_deg` | 60 | 5-180 |

פרמטרים נוספים של `/radar_track/*` (`radar_service.py:72-108`): ‏`track_mode` (`track`/`detection`, ברירת מחדל track); ‏`scan_mode` (‏`rt.SCAN_ROTATING`/`PHASED`/`TRACKER`); ‏`rot_period_s` 4 (‏0.2-60); ‏`scan_phase_deg` 0 (0-360); ‏`revisit_s` 0.5 (0.02-30); ‏`track_rate_hz` 10 (0.5-100); ‏`max_ang_rate_dps` 30 (0.1-360); ‏`cue_delay_s` 1 (0-30); ‏`track_m` 2 (1-10); ‏`track_n` 3 (≥M, ≤10); ‏`coast_s` 8 (0.1-120); ‏`polarization` h/v/c (0/90/45°); ‏`rcs_mode` fixed/aspect; ‏`rcs_nose` 0.01, ‏`rcs_side` 0.05, ‏`rcs_tail` 0.02 (0.0001-10000); ‏`rain_rate_mmh` 0 (0-200); ‏`rain_top_m` 3000 (100-10000); ‏`alt_ref` msl/agl. **אומת בקוד**

### 2.4 שירותים חיצוניים
| שירות | Host | מפתח | שימוש בקוד | Timeout / ניסיונות חוזרים | תנאים, מגבלות קצב, ייחוס (לפי `docs/DEPENDENCIES.md`) |
|---|---|---|---|---|---|
| OpenWeather Current Weather 2.5 | `api.openweathermap.org/data/2.5/weather` (https) | `OPENWEATHER_API_KEY` כפרמטר `appid` ב-query | `/weather` (`weather_server.py:140`) | 15 שניות, בלי ניסיון חוזר | ODbL, ייחוס "Weather data (c) OpenWeather" (`DEPENDENCIES.md:120`) |
| Nominatim (OSM) | `nominatim.openstreetmap.org/search` | אין. ‏`User-Agent: maps-gui-desktop/1.0` | `/weather` לפי שם (`weather_server.py:36-41`) | 15 שניות | 1 בקשה בשנייה, UA מזהה, **חובת caching**, ODbL (`DEPENDENCIES.md:121`). בקוד **אין caching ואין הגבלת קצב**. **אומת בקוד** |
| Google Geocoding | `maps.googleapis.com/maps/api/geocode/json` | `GOOGLE_API_KEY` ב-query `key` | `/geo_data` | 5 שניות | "Used only by the retired Web search control" (`DEPENDENCIES.md:122`) |
| Open-Meteo Elevation | `api.open-meteo.com/v1/elevation` | אין | `/elevation`, ‏`/los`, ‏`_fetch_elevations_remote` | 30 שניות, ‏3 ניסיונות (0.5 ו-1 שניות) על timeout או ניתוק. על 429 אין ניסיון חוזר | חינמי, לא מסחרי, CC BY 4.0. ‏600 לדקה, 5000 לשעה, 10000 ליום. כל קואורדינטה נספרת כקריאה (`DEPENDENCIES.md:119`, ‏`srtm_dem.py:5`, ‏`weather_server.py:1662`) |
| Open-Meteo Forecast | `api.open-meteo.com/v1/forecast` | אין | `/temp_grid` (`current=temperature_2m`), מטאו בליסטי (`hourly` × 19 רמות לחץ × 4 משתנים + 4 משתני קרקע) | 30 שניות, ‏3 ניסיונות (2 ו-4 שניות) | כמו למעלה. בקשה עם ~80 משתנים נספרת כ-~8 קריאות |
| AWS Terrain Tiles (SRTM skadi) | `elevation-tiles-prod.s3.amazonaws.com/skadi/{N31}/{N31E034}.hgt.gz` | אין (אנונימי) | `srtm_dem._download` | 60 שניות. אחרי כשל, לא מנסים שוב את אותה משבצת 10 דקות | נחלת הכלל (USGS). ייחוס "SRTM data courtesy of the U.S. Geological Survey" (`srtm_dem.py:8-12`, ‏`DEPENDENCIES.md:27`) |
| רשות שדות התעופה, NOTAM | `brin.iaa.gov.il/aeroinfo/AeroInfo.aspx?msgType=Notam` | אין. ‏UA `"Mozilla/5.0"` כדי לעבור WAF | `notam_drones` | GET ‏20 שניות, POST הרחבה 8 שניות, ‏0.3 שניות בין POSTs. מטמון 20 דקות | תנאי האתר **לא אומתו** (`DEPENDENCIES.md:127`) |
| FlightRadar24 (דרך ספריית FlightRadarAPI ו-curl_cffi) | `data-live.flightradar24.com/clickhandler/?flight=`, ‏`data-cloud.flightradar24.com/zones/fcgi/feed.js`, ‏`www.flightradar24.com/v1/search/web/find`, ‏`/user/login` (`.venv/.../FlightRadar24/core.py:11-26`) | `FR24_TOKEN` (cookie ‏`_frPl`) או `FR24_USER`+`FR24_PASS`. אפשר גם בלי כלום | `flight_server` | פרטי טיסה: 15 שניות | ToS של FR24 אוסר גישה אוטומטית. סיכון שהבעלים קיבל בהחלטה D2 (`DEPENDENCIES.md:40,123`). ‏curl_cffi מתחזה לטביעת TLS של Chrome (`flight_server.py:71-93`) |

### 2.5 קבצים ומטמונים על הדיסק
| קובץ | מיקום | נכתב על ידי | מבנה | ב-git? |
|---|---|---|---|---|
| `app_combined.log` | CWD (יחסי) | שלושת השרתים ו-`main.py` (`main.py:37`) | טקסט `asctime - message`, ‏INFO. ארבעה תהליכים כותבים לאותו קובץ, בלי רוטציה | לא (`.gitignore`) |
| `saved_stations.json` | ליד `weather_server.py`, או `MAPS_GUI_STATIONS_FILE` (`weather_server.py:1990-1991`) | `/stations/*` | `{tool: [{name, _schema_version:1, params}]}`. ‏10 כלים חוקיים (`:1996-2012`) | **כן, נמצא ב-git** (נבדק ב-`git ls-files`). ‏`.gitignore` מציין שזו הוראת המשתמש |
| `saved_stations.json.bak` | אותה תיקייה | `_save_stations` לפני כל החלפה, רק אם הקובץ הקודם JSON תקין | | לא (`saved_stations.json.bak*`) |
| `saved_stations.json.tmp-<pid>-<tid>` | אותה תיקייה | זמני, נמחק ב-`finally` | | — |
| `elev_cache.sqlite` | `MAPS_GUI_ELEV_CACHE`, אחרת `%LOCALAPPDATA%\maps-gui\`, אחרת `~/.maps-gui/` (`elev_cache.py:26-33`) | `_ELEV_STORE` (`weather_server.py:1669`) | טבלה `elev(k TEXT PK "lat6,lon6", e REAL, ts INT)`. קובץ פגום מועבר ל-`.corrupt-<epoch>` | מחוץ לריפו |
| `met_cache.sqlite` | `MAPS_GUI_MET_CACHE`, אחרת ליד `elev_cache.sqlite` (`met_cache.py:30-38`) | `_fetch_met_profile_live` | `met(k TEXT PK "lat1,lon1", data TEXT JSON, ts INT)`. רשומות מעל 48 שעות נמחקות בכל `put` | מחוץ לריפו |
| `srtm/*.hgt`, ‏`*.none` | `MAPS_GUI_DEM_DIR`, אחרת `<תיקיית elev_cache>/srtm` (`srtm_dem.py:44-49`) | `srtm_dem._download` | int16 big-endian, ‏3601² או 1201² דגימות, ‏~26MB למשבצת. ‏`.none` מסמן שאין משבצת (ים) | מחוץ לריפו |
| `weather_data.csv` | CWD | לא נכתב בתחום הזה (רק נקרא) | עמודות `latitude, longitude, temperature` | לא |
| `radar-profiles/*.json` | ליד `radar_service.py` | קריאה בלבד | `{format:'maps-gui-radar-profile', name, params, source_notes}` | כן (10 קבצים) |

מצב בזיכרון התהליך (נמחק בכל הפעלה מחדש): ‏`_radial_jobs`, ‏`_radar_jobs` (`weather_server.py:653,1013`), מטמון NOTAM ‏`_cache` (`notam_drones.py:88`), ‏`_stats` של המטריקות, ‏`srtm_dem._open/_failed`. **אומת בקוד**

### 2.6 מי קורא למי, ואיך זורמים הנתונים
- `MAP.py` (QtWebEngine, ‏`file://`) עושה `fetch` ל-`http://localhost:5002/...` ול-`5003/uas_notams`. הכותרת `X-App-Token` מתווספת על ידי סקריפט שמוזרק לפני כל קוד אחר (`app_token.fetch_wrapper_js`, ‏`main.py:800`). **אומת בקוד**
- `main.py` קורא ל-`/weather`, ‏`/elevation`, ‏`/flight_route` דרך `requests`, עטוף ב-`install_requests_header` (`main.py:21,228-255,2345,2434`). **אומת בקוד**
- גבהים: ‏`srtm_dem.lookup` מקומי קודם. מה שחסר עובר ל-Open-Meteo (`weather_server.py:479-491`). בכלי מעקב המכ"ם ובמאזור לאזור הסדר הוא `_ELEV_STORE` (SQLite) ואז SRTM ואז Open-Meteo, עם קצב מבוקר (`weather_server.py:1684-1743`). ב-`/los`, ‏`/elevation`, ‏`/los_radial`, ‏`/radar_doppler` ו-`/ballistics/terrain_check` **אין** שימוש במטמון ה-SQLite: רק SRTM ואז Open-Meteo. **אומת בקוד**
- `radar_service` מקבל את שליפת הגבהים מבחוץ (`fetch_cells`). השרת מזריק `_job_fetch(job_id)`, ושם ביטול או מכסה זורקים `Aborted` (`weather_server.py:1751-1759`). **אומת בקוד**
- הסיווגים הסטטיים (`NOTAM_CATEGORIES`, ‏`UAS_COORDINATION_ZONES`, ‏`AIRPORT_CTR_ZONES`) מוזרקים ל-HTML ב-`MAP.py:6-8,192` ובתפריט של `main.py:1347`. לא עוברים דרך שרת. **אומת בקוד**
- ל-Android יש עותקים נפרדים: `maps-gui-android-src/lib/data/notam_categories.dart` ו-`airport_ctr_zones.dart`, ולכן יש סיכון שיתפצלו. **אומת בקוד** (קיום הקבצים)

---

## 3. תהליכים

### 3.1 הפעלה ועצירה של השרתים
- **מה מפעיל:** הכפתור "הפעל שרתים" / "עצור שרתים" ב-`main.py` (`main.py:1700-1708`). **אומת בקוד**
- **שלבים בהפעלה:**
  1. בטעינת `main.py` נוצר טוקן אקראי (`secrets.token_urlsafe(32)`) ונשמר ב-`os.environ["MAPS_GUI_APP_TOKEN"]` (`main.py:20`, ‏`app_token.py:22-27`).
  2. בעליית החלון, `_kill_zombie_servers` מריץ `netstat -ano` והורג ב-`taskkill /F` **כל תהליך** שמאזין על 5002, 5003 או 5004, גם אם אינו שייך לאפליקציה (`main.py:822-832`).
  3. `Popen` לכל שרת (`main.py:1714-1735`). השרתים יורשים את הטוקן.
  4. בכל שרת, `create_app` טוען את `.env` (בלי לדרוס את הטוקן, **הסקה**: `load_dotenv` לא דורס משתנים קיימים כברירת מחדל), מגדיר לוג, CORS וטוקן.
  5. ‏`flight_server` מתחבר ל-FR24 **בזמן import** (`flight_server.py:105-118`). זו קריאת רשת אם יש `FR24_USER`/`FR24_PASS` ואין `FR24_TOKEN`.
  6. ב-JS נקרא `_setServersRunning(true)` (`main.py:1745-1748`).
- **איך יודעים שהצליח:** הנורית של GeoServer ו-WeatherServer הופכת ירוקה מיד אחרי `Popen` ולא אחרי בדיקת זמינות. כלומר "הצלחה" פירושה שהתהליך נוצר, לא שהשרת מאזין (`main.py:1716-1728`). אימות אמיתי: הדשבורד או `test_requests`. **אומת בקוד**
- **עצירה:** ‏`_terminate_process_tree` עם psutil: ‏terminate לכל הצאצאים, המתנה של 3 שניות, ואז kill. הצאצאים קיימים בגלל ה-launcher של ה-venv וה-reloader של `debug=True` (`main.py:1756-1783`). **אומת בקוד**
- **הרצה ידנית בלי `main.py`:** ‏`python weather_server.py` וכו'. אין טוקן ולכן אין אכיפה (`app_token.py:69-70`). **אומת בקוד**

### 3.2 שכבת NOTAM (`GET /uas_notams`)
- **מה מפעיל:** טעינת השכבה במפה (`MAP.py:1465`).
- **שלבים** (`notam_drones.py:219-290`):
  1. אם יש מטמון בן פחות מ-20 דקות ואין `force=1`, מוחזר המטמון עם `error=None`.
  2. אחרת: ‏GET לדף (UA `Mozilla/5.0`), פיצול לפי `<div id="divMainInfo_`, וחילוץ `NotamID`, ‏`Location`, ‏`msg_num` ו-`MsgText`. בלוק שחסר בו אחד מהשלושה הראשונים מדולג.
  3. סיווג על **הטקסט המקוצר** (`classify_notam`). אם אין קטגוריה, הרשומה מדולגת לגמרי.
  4. לכל רשומה מסווגת: ‏POST "הרחבה" (ASP.NET async postback) עם ה-ViewState מה-GET. בכשל נשאר הטקסט המקוצר. בין רשומות יש השהיה של 0.3 שניות.
  5. גיאומטריה: מעגל מתוך ה-E) עדיף, אחר כך פוליגון (3 קואורדינטות ומעלה), אחר כך מעגל משורת Q). אם אין כלום: ‏`text_only_count += 1` והרשומה **לא מוחזרת**.
  6. גובה: המשפט `FM (GND|n FT) UP TO ...`. תרגום גס לעברית לטקסט ולגובה.
- **טיפול בשגיאות:** ‏`RequestException` או `re.error` מחזירים את המטמון הישן (גם ריק) ו-`error=str(e)`, עם HTTP 200. **אומת בקוד**
- **זמן:** ~22 שניות לרענון לפי `MAPS-GUI_README.md:605`. **לא אומת** (הסתמכות על התיעוד).

### 3.3 מזג אוויר לפי שם או נקודה (`GET /weather`)
1. אם יש `region`: ‏Nominatim (`limit=1`, ‏`polygon_geojson=1`). אם נמצא, ה-lat/lon שלו מחליפים את הקלט, ומתקבל `boundary` (bbox וטבעות).
2. OpenWeather לפי lat/lon. אם Nominatim לא מצא: לפי `q=region`.
3. סטטוס 200 מחזיר תיאור וטמפרטורה. סטטוס אחר מחזיר את `message` של OpenWeather עם אותו קוד.
- כשאין `OPENWEATHER_API_KEY`, ‏`appid=None`, ו-requests משמיט פרמטר שערכו None. **הסקה:** OpenWeather יחזיר 401, והשרת יעביר 401 עם ההודעה של OpenWeather.

### 3.4 שליפת גבהים (משותף לכלים)
- `_fetch_elevations` (`weather_server.py:479-491`): ‏SRTM לכל הנקודות; אם חסר משהו, שולחים ל-Open-Meteo **רק את החסרות**. כשל ב-Open-Meteo מכשיל את כל הקריאה (`None, err`), גם כשרוב הנקודות הגיעו מ-SRTM.
- סוגי השגיאות (`_fetch_elevations_remote`, ‏`:494-524`): ‏`{error, rate_limited:True}` ב-429; ‏`{error: NET_ERROR_MSG, network:True}` אחרי 3 כשלי רשת (`'אין חיבור לשירות הגבהים (Open-Meteo) — בדוק את חיבור האינטרנט ונסה שוב'`); ‏`{error:'שירות הגבהים (Open-Meteo) החזיר תשובה לא תקינה — נסה שוב בעוד רגע'}` כשהתשובה לא תקינה. **אומת בקוד**
- `/elevation` הוא **הכול או כלום** מבחינת SRTM: אם נקודה אחת חסרה, כל 100 הנקודות נשלחות ל-Open-Meteo (`weather_server.py:217-227`). **אומת בקוד**
- מסלול המטמון המבוקר (`_radar_track_fetch_cells`, ‏`:1684-1743`): ‏SQLite, אחר כך SRTM, אחר כך batches של 100 עם השהיה של `len(batch)*60/500` שניות (12 שניות ל-100). על מכסה דקתית (`'inutely'` בהודעה) ממתינים 61 שניות, עד פעמיים. מכסה שעתית או יומית: ‏job ‏`error` עם `'מכסת Open-Meteo נוצלה: ' + msg`. ‏`note='ממתין דקה למכסת Open-Meteo…'`. ‏`eta_s` לפי 13.5 שניות ל-batch. ערכי SRTM **לא נשמרים** ב-SQLite, רק תוצאות Open-Meteo (`:1736`). **אומת בקוד**

### 3.5 מחזור החיים של job (start, status, cancel)
1. ‏`start` בודק קלט. ‏`_jobs_full_response` נותן 429 `'יש כבר 16 חישובים פעילים — המתן לסיום או בטל חישוב'` כשיש 16 jobs ומעלה בסטטוס `running` בשני המאגרים יחד (`weather_server.py:945-962`).
2. נוצר `job_id` (UUID4) ורשומה `status='running'`. לפני כן מתבצע ניקוי jobs ישנים.
3. ‏`_start_job` פותח thread daemon קל: מציב `note='ממתין בתור — חישובים אחרים רצים…'`, ממתין ל-`BoundedSemaphore(4)`, ואם בוטל בינתיים מסמן `cancelled` ולא מתחיל (`:965-982`).
4. ה-worker מעדכן את `batches_done/total`, ‏`note`, ‏`eta_s` ובודק את `cancelled` בין batches.
5. הלקוח עושה polling ל-`status`. ‏`result` מלא רק כש-`done`.
6. ניקוי: ‏`_radial_jobs` אחרי 600 שניות **מרגע היצירה** (`:677-687`). ‏`_radar_jobs` אחרי `ttl_sec` (600, או 6 שעות ל-area) מרגע `finished` אם קיים, אחרת מרגע היצירה (`:1017-1027`). הניקוי מתבצע **רק בתחילת job חדש**. **אומת בקוד**
- ‏`/radar_doppler/status` מחזיר כל job ב-`_radar_jobs`, כולל jobs של area, בלי סינון `kind` ובלי דגימת 20000 השורות. **אומת בקוד**

### 3.6 עמדות שמורות (`/stations/*`)
- שמירה: ‏load (הראשי; אם פגום, ‏`.bak`), החלפה לפי שם, append עם `_schema_version:1`, חיתוך ל-20 לכלי, ואז `_save_stations`: כתיבה ל-tmp, ‏fsync, גיבוי `.bak` של הקודם (רק אם הוא JSON תקין), ו-`os.replace` (`weather_server.py:2015-2051`). **אומת בקוד**
- ‏`_save_stations` לא תופס חריגות. כשל דיסק יגיע כ-500 לא מטופל. **הסקה**

### 3.7 מטאו חי לבליסטיקה (`met.source in live/open-meteo/openmeteo`)
- `met_cache.fetch` (`met_cache.py:110-135`): מטמון טרי (≤3600 שניות) **וגם** השעה המבוקשת בסדרה, ואז רשת, ואז מטמון ישן (≤48 שעות), ואז שגיאה.
- הודעות השגיאה: `"{err} — אין תחזית שמורה לאזור הזה. בחר 'אטמוספרה תקנית' בהגדרות הכלי הבליסטי, או נסה שוב מחר"` (כש-`rate_limited`), או `"... בדוק את החיבור לרשת, או בחר 'אטמוספרה תקנית' ..."`. מוחזר כ-HTTP 502 (`weather_server.py:2224-2225`). **אומת בקוד**
- תיאור המקור שמוצג (`met_cache.describe`): ‏`"Open-Meteo {time} UTC"`, ‏`"(שמורה, N דק')"` או `"(תחזית שמורה מלפני N דק' — שליפה חדשה נכשלה)"`. **אומת בקוד**
- אם הרשת הצליחה אבל השעה המבוקשת לא בסדרה, ‏`idx=0` **והתשובה לא נשמרת** (`met_cache.py:121-124`). **אומת בקוד**

### 3.8 הורדת משבצות SRTM
- הורדה עצלה בפעם הראשונה שנקודה נופלת במשבצת (`srtm_dem._tile`). ‏~7MB דחוס, נפרס ל-`.hgt` דרך `.part` והחלפה אטומית. 403 או 404 יוצרים `.none`. כשל רשת: אין ניסיון חוזר 10 דקות (בזיכרון). קובץ בגודל לא צפוי נמחק. **אומת בקוד**
- כיבוי: ‏`MAPS_GUI_DEM` ∈ {off, 0, false, no} (בלי תלות ברישיות). **אומת בקוד**
- ההורדה **סינכרונית בתוך בקשת HTTP**, למשל `/los` או `/elevation`, עם timeout של 60 שניות. **הסקה:** הבקשה הראשונה באזור חדש עלולה להיתקע עד דקה.

### 3.9 בדיקות תקינות (`test_requests.py`)
- מופעל מהדשבורד ב-`main.py` (‏`run_health_checks` ב-thread, ‏`main.py:622`) או כ-CLI ‏`python test_requests.py`.
- 37 בדיקות פונקציונליות ו-4 בדיקות עומס (30 בקשות, 10 במקביל, ל-`/metrics` ו-`/heatmap_data`).
- **הסקה:** בהרצה כ-CLI לא נקרא `install_requests_header`. אם השרתים הופעלו מ-`main.py` (עם טוקן), כל הבדיקות יקבלו 403. בדיקות שמקבלות כל קוד מתחת ל-500 (`_default_validate`) "יעברו" בכל זאת, ושאר הבדיקות ייכשלו.

---

## 4. אלגוריתמיקה (צד ה-I/O; הפיזיקה של המכ"ם והבליסטיקה שייכת לסוכנים אחרים)

### 4.1 רשת טמפרטורות (`/temp_grid`, ‏`weather_server.py:280-305`)
- 1° רוחב ≈ 111 ק"מ. ‏1° אורך ≈ ‏`111·cos(mid_lat)` ק"מ. רזולוציה התחלתית 5 ק"מ. אם `n_lat·n_lng > 500`, מכפילים ב-`sqrt(n_lat·n_lng/500)`. הסריקה כוללת את הקצה (סבילות של 1%).
- **דוגמה (הסקה):** ‏sw=(32.05, 34.75), ne=(32.10, 34.80). ‏cos(32.075°)≈0.847. ‏lat_step≈0.04505°, ‏lon_step≈0.0532°. שורות: 32.05 ו-32.095. עמודות: 34.75 בלבד, כי 34.803 גדול מ-34.8005. סה"כ 2 נקודות.
- **מקרי קצה:** ‏ne<sw אין נקודות ומוחזר 400 `"אזור קטן מדי"`. ‏mid_lat=±90 נותן cos=0, חלוקה באפס ו-500 לא מטופל (**הסקה**). ערכים לא מספריים נותנים TypeError ו-500.

### 4.2 קו ראייה (`/los`, ‏`_horizon_ratchet`, ‏`weather_server.py:431-468, 568-646`)
- דגימה כל 5 ק"מ, לכל היותר 100 נקודות, מרחק מרבי 500 ק"מ. ירידת עקמומיות ושבירה: `drop = d²/(2R)·(1−k)`, עם ‏R=6371000 מ' ו-k=0.13.
- גובה העין: `h_obs = elev[0] + obs_h`. נקודה גלויה אם `(elev+h_off−drop−h_obs)/d ≥ max_angle + tan(ridge_margin)`. ‏`max_angle` נבנה **מהקרקע הגולמית בלבד**.
- **דוגמה (הסקה):** ‏d=10 ק"מ נותן ‏drop = 10⁸/12,742,000·0.87 ≈ 6.83 מ'.
- **באג אפשרי (הסקה):** כשהמרחק גדול מ-500 ק"מ, `total_m` נחתך ל-500 ק"מ, אבל הנקודות עדיין מאונטרפלות לאורך **כל** הקו עד היעד (`_interpolate_gc(...lat2, lon2, frac)`), ו-`dist_m = total_m·frac` מתויג לפי 500 ק"מ. המרחקים והעקמומיות שגויים ליעד רחוק (`weather_server.py:571-579`).
- NaN או Inf ב-lat/lon לא מסוננים (רק `obs_h`, ‏`tgt_h` ו-`ridge` מסוננים). **הסקה:** ‏`int(nan)` נותן ValueError ו-500.

### 4.3 צפיפות הדגימה בסריקות (`/los_radial`, ‏`/radar_doppler`, ‏`weather_server.py:709-722`)
- `n_bearings = max(1, round(span/step))`. ‏`budget = min(20, max(8, 720//n_bearings))`. ‏`spacing = round((range−min_range)/2)+1`. ‏`samples = max(8, min(150, max(budget, spacing)))`. אם `n_bearings·samples > 4000`, אז `samples = max(8, 4000//n_bearings)`. ‏batches של 30 נקודות עם 0.5 שניות ביניהם.
- **דוגמה (הסקה):** צעד 10° ומעגל מלא נותנים 36 קרניים, ‏budget=20. עם ‏range=50 ו-min=1: ‏spacing=round(24.5)+1=25 (עיגול בנקאי בפייתון: round(24.5)=24). לכן 25 דגימות, 900 נקודות, 30 batches, ולפחות 14.5 שניות של השהיות.
- **מקרה קצה, ברירות המחדל ב-`/los_radial/start` (הסקה):** ‏`range_km=5` ו-`min_range_km=5.0` כברירת מחדל (`:673,837,843`). ‏min נצמד ל-range ויוצא 5, ולכן **כל הדגימות על כל קרן באותו מרחק (5 ק"מ)**. גם בדיקת התקינות (`range_km=3`, ‏`test_requests.py:191`) נופלת למקרה הזה: ‏min נצמד ל-3, וכל הדגימות ב-3 ק"מ.

### 4.4 מטמון גבהים (`elev_cache`)
- מפתח: `f"{lat:.6f},{lon:.6f}"`. שתי שכבות: מילון בזיכרון עד 200,000 רשומות (כשמגיעים לתקרה הוא **מתרוקן כולו**), ואחריו SQLite. שאילתת `IN` בחלקים של 500. ‏None לא נשמר. **אומת בקוד**

### 4.5 מטמון מטאו (`met_cache`)
- מפתח אזור: עיגול ל-0.1°. **דוגמה:** ‏(31.76, 35.21) נותן `"31.8,35.2"`. **אומת בקוד** (חישוב טריוויאלי)
- בחירת שעה: ‏now UTC + 30 דקות, ואז קיטוע לשעה. **דוגמה:** ‏10:40 UTC נותן `"...T11"`. ‏10:29 נותן `"...T10"`. **אומת בקוד**
- כשיש `when_iso`, נלקחים 13 התווים הראשונים בלי נרמול אזור זמן. **הסקה:** מחרוזת עם `+03:00` תושווה ישירות לשעה ב-UTC.

### 4.6 SRTM (`srtm_dem.elevation`)
- שם משבצת לפי הפינה הדרום-מערבית: ‏(31.77, 35.21) נותן `N31E035`. שורה: `y=(la0+1−lat)·(n−1)`. עמודה: `x=(lon−lo0)·(n−1)`. אינטרפולציה בילינארית, עיגול ל-0.1 מ'. **אומת בקוד**
- **דוגמה (הסקה):** ‏n=3601: ‏y=(32−31.77)·3600=828.0, ‏x=0.21·3600=756.0.
- חור (‎-32768) בפינה כלשהי מחזיר None, ואז עוברים ל-Open-Meteo. ערך שלילי מחוץ לקופסת השקע (רוחב 30.8-33.0, אורך 35.25-35.75, רצפה ‎-440 מ') מוחלף ב-0 (פני הים). כיסוי: רוחב ‎-56 עד 60 (לא כולל 60). **אומת בקוד**

### 4.7 חילוץ גיאומטריה ב-NOTAM (`notam_drones.py`)
- קואורדינטה DMS בשני סדרים: `DDMMSS(.s)N DDDMMSS(.s)E` או `N DDMMSS E DDDMMSS`. **דוגמה:** ‏`314643N0350539E` נותן ‏lat=31+46/60+43/3600=31.778611, ‏lon=35+5/60+39/3600=35.094167. **אומת בקוד** (חישוב ידני)
- מעגל: ‏`n (NM|KM|M) RADIUS [עד 4 מילים] CENTERED ON PSN <coord>`. **דוגמה:** ‏`0.3NM` נותן 555.6 מ'.
- שורת Q: ‏`.../lower/upper/DDMM N DDDMM E RRR`. **דוגמה:** ‏`3143N03450E002` נותן ‏(31.716667, 34.833333) ו-2NM = 3704 מ'. רדיוס 000 מחזיר None. **אומת בקוד**
- **מגבלות (הסקה):** ‏`_ALT_SENTENCE_RE` לא תופס `SFC` או `FL`. ‏`_RADIUS_RE` דורש `PSN`. פוליגון נבנה מ**כל** הקואורדינטות בטקסט, כולל קואורדינטות שאינן חלק מהגבול (למשל מיקום עגורן לצד אזור).

### 4.8 התאמה לפי מטאו חי בבליסטיקה (`weather_server.py:2182-2189`)
- `P = P0·exp(−9.80665·dz/(287.05·(T−0.00325·dz)))`, עם T בקלווין. ‏`t = t0 − 0.0065·dz`. רמות לחץ שגובהן ≤ גובה המודל + 10 מ' מדולגות. **אומת בקוד**

### 4.9 זיהוי טיסה (`flight_server.py:139-224`)
- הקידומת: 2-4 אותיות ראשונות. IATA בן 2 אותיות מומר ל-ICAO לפי מילון של 68 חברות. ‏`_normalize_flight_num` מסיר אפסים מובילים (`LY001` הופך ל-`LY1`). ראה 6.4.

---

## 5. GUI

לא רלוונטי לשרתים עצמם. הם חושפים רק HTTP. הטקסטים שמגיעים למסך הם הודעות `error` שמובאות בסעיף 2.2 ובסעיף 3. הכפתור "הפעל שרתים" / "עצור שרתים" נמצא ב-`main.py:1700-1708` (בתחום של סוכן ה-GUI).

---

## 6. קטגוריות וסיווגים

### 6.1 שבע קטגוריות NOTAM (`notam_categories.py:23-60`) **אומת בקוד**
| סדר | id | תווית | צבע | מילות מפתח (מילה שלמה, בלי תלות ברישיות) |
|---|---|---|---|---|
| 1 | `prohibited` | אזורים אסורים לטיסה | `#e63946` | PROHIBITED |
| 2 | `restricted` | אזורים מוגבלים לטיסה | `#f4a261` | RESTRICTED (+ משתמע מ-airport_control) |
| 3 | `danger` | אזורים מסוכנים לטיסה | `#e9c46a` | DANGER |
| 4 | `uas` | אזורי כלי טיס בלתי מאויש | `#9b5de5` | UAS, UAV |
| 5 | `heliport_control` | אזורי פיקוח מנחתים | `#00b4d8` | HELIPORT, HELIPAD |
| 6 | `helicopter` | אזורי מסוקים | `#2a9d8f` | HELICOPTER |
| 7 | `airport_control` | אזורי פיקוח שדות תעופה | `#4361ee` | AERODROME, AIRPORT, CTR, ATZ |

- **כללי ההתאמה:** regex ‏`\b(?:k1|k2)\b`, ‏IGNORECASE, ‏`search` על כל הטקסט. **אין קדימות:** הסיווג מרובה תוויות, וכל קטגוריה שתואמת נכנסת לרשימה. הסדר ברשימה הוא הסדר ב-`NOTAM_CATEGORIES` (משמש גם לתפריט). אחר כך מתווסף `restricted` אם `airport_control` תאם.
- **נתונים שלא תאמו אף קטגוריה:** נזרקים בשקט. לא נספרים, לא מוחזרים ולא נרשמים בלוג (`notam_drones.py:243-244`).
- **תאמו אבל אין גיאומטריה:** נספרים רק ב-`text_only_count` (`:259-261`).
- **בעיות שעלו (הסקה):**
  - הסיווג רץ על **הטקסט המקוצר** בלבד (`:242`). מילת מפתח שמופיעה רק בחלק החתוך לא תסווג, והרשומה לא תורחב בכלל. גם ה-`categories` שנשמרים מחושבים מהטקסט המקוצר ולא מ-`full_text`.
  - אין התאמה לצורות רבים או נגזרות: `UAVS`, ‏`HELICOPTERS`, ‏`AIRPORTS`, ‏`RESTRICTION`, ‏`PROHIBITION`, ‏`DANGEROUS`.
  - אין התאמה לקיצורים ICAO נפוצים: ‏`AD` (שדה תעופה), ‏`HEL`, ‏`RPAS`, או לשמות אזורים מסוג `LLR../LLD../LLP..` (מוגבל, מסוכן, אסור).
  - `CTR`/`ATZ` מסווגים אוטומטית גם כ-`restricted`, אבל NOTAM שמכיל `HELIPORT` (פיקוח מנחת) לא מקבל `restricted`. זו הנחה רגולטורית לא סימטרית שמוסברת רק עבור airport_control (`notam_categories.py:42-47`).
  - הקטגוריה "אזורי פיקוח שדות תעופה" (NOTAM) נפרדת משכבת ה-CTR הסטטית (`airport_ctr_zones.py:13-16`). שתי השכבות יכולות להופיע על אותו שטח.

### 6.2 מקור הגיאומטריה ב-NOTAM (`source`) **אומת בקוד**
- הסדר: `text` (מעגל) לפני `text` (פוליגון), ואז `q_line_approx` (מעגל גס). לפי ההערה בקוד, הלקוח מצייר את `q_line_approx` בקו מקווקו (`notam_drones.py:151-153`). **לא אומת** בצד הלקוח.

### 6.3 סטטוס נקודה בהערכת מסלול טיסה (`_radar_route_eval_worker`, ‏`weather_server.py:1524-1590`) **אומת בקוד**
| status | reason | תנאי, לפי סדר הקדימות |
|---|---|---|
| `out_of_range` | `out_of_range` | מרחק המשקיף מעל `1.1·range_km` (נבדק לפני כל השאר, בלי שליפת גובה) |
| `blocked` | `no_elevation_data` | אין מספיק גבהים לקרן |
| `blocked` | `terrain` | חסום בשטח |
| `blocked` | `radar_range` | הטווח (קרקעי, או אלכסוני כשיש דריסת גובה) גדול מתקרת משוואת המכ"ם × lobing × scan loss |
| `doppler_blind` | `doppler` | מהירות רדיאלית לא ניתנת לגילוי |
| `detected` | `ok` | כל השאר |
- נקודות בטווח שלא נבחרו ב-resample (במרווח של 2 ק"מ, עד 100 נקודות) **לא מופיעות** בתוצאה. ‏`points_total` לעומת `points_evaluated`. **אומת בקוד**

### 6.4 התאמת טיסה (`flight_server._find_in_list`, ‏`:154-160`) **אומת בקוד**
- התאמה אם `flight_number in callsign.upper()` (**הכלה חלקית**) או `normalized == number.upper()` (שוויון מדויק). נבחרת `matching[0]`.
- הסדר: קודם `get_flights(airline=ICAO)`, אם ריק אז `get_flights()` הגלובלי, ואם עדיין ריק אז `search()`, שגם בו ההתאמה היא הכלה בתוך ה-label.
- **עמימות (הסקה):** הקלט `LY1` מוכל ב-callsign ‏`ELY12` ו-`ELY1xx`. אם הראשונה ברשימה היא `ELY12`, תוחזר טיסה שגויה בלי אזהרה. אין דירוג לפי התאמה מדויקת.
- המרת IATA ל-ICAO: רק לקידומת של 2 תווים שקיימת במילון. ‏`9W`, ‏`U2`, ‏`B6` וכו' לא נתפסים, כי `^([A-Z]{2,4})` דורש אותיות בלבד. **הסקה:** הקידומת `9W001` לא נמצאת ב-regex, ולכן גם ההמרה לא מתבצעת.

### 6.5 שגיאות גבהים ומכסה **אומת בקוד**
- ‏`/los` ב-429: לפי `reason`: ‏`'Daily'` נותן "מחר", ‏`'Hourly'` נותן "בעוד שעה", כל דבר אחר נותן "בעוד דקה" (`weather_server.py:597`).
- כלי המעקב: ‏`'inutely'` בהודעה נחשב מכסה דקתית ומקבל המתנה וניסיון חוזר. כל דבר אחר הוא שגיאה סופית (`:1719`).
- met_cache: ‏`rate_limited` מקבל את `NO_CACHE_HINT`, וכל דבר אחר מקבל את `NET_HINT`.

### 6.6 מצב משבצת SRTM (`tile_status`) **אומת בקוד**
- `bad` (השם לא תואם `^[NS]\d{2}[EW]\d{3}$`), ‏`have`, ‏`none`, ‏`missing`.

### 6.7 כלים חוקיים בעמדות (`_STATIONS_VALID_TOOLS`) **אומת בקוד**
- `los`, ‏`radial_los`, ‏`radar_doppler`, ‏`radial_los_settings`, ‏`radar_doppler_settings`, ‏`custom_route`, ‏`radar_profile`, ‏`radar_sites`, ‏`ballistics_areas`. כל כלי אחר מקבל 400 `"כלי לא מוכר"`. מבנה ה-`params` לא נבדק (מלבד dict וגודל).

### 6.8 נתונים סטטיים
- **אזורי תיאום כטב"ם** (`uas_coordination_zones.py`): ‏18 רשומות (302, 305, אשכול, אשקלון, אשקלון (מעגל), טייבה, כוכב יאיר, כרמל מרכז/מערב/מזרח/צפון, מיני לכיש, מנחת גבולות, נטף, עפולה מזרח/מערב, קרן צפון/דרום). שדות: `name`, ‏`geometry`, ‏`max_altitude_ft`, ‏`altitude_label` ("מעפ"י" = AMSL), ‏`notes`. המקור: פמ"ת פרק ב'-09, נספח ב'-1, עדכון 1/26. חמישה אזורים מקורבים (אשכול, קרן צפון, קרן דרום כמלבן; כוכב יאיר ונטף כמעגל). **אומת בקוד**
  - **סתירה פנימית קלה (הסקה):** באשכול `max_altitude_ft=2000`, אבל לפי `altitude_label` הגובה 1,500 או 2,000 לפי צד הקו. השדה המספרי לוקח את הערך הגבוה.
- **CTR** (`airport_ctr_zones.py`): ‏LLBG (SFC-2000ft), ‏LLHA (SFC-3000ft, ‏3500 בסוף שבוע), ‏LLER צפון (SFC-4000ft), ‏LLER דרום (SFC-6000ft). קטעי הגבול מקורבים כקו ישר. **אומת בקוד**

### 6.9 מילון ICAO לעברית (`icao_glossary.py`) **אומת בקוד**
- 49 ביטויים, ממוינים מהארוך לקצר. ‏`\b...\b`, ‏IGNORECASE. ההחלפה לפי `upper()`.
- **מקרי קצה (הסקה):** ‏`250FT` ו-`0.3NM` **לא מתורגמים**, כי אין גבול מילה בין ספרה לאות. ‏`FM` ו-`WEF` שניהם מתורגמים ל-"החל מ". ‏`UP TO` ו-`TIL` שניהם ל-"עד". ‏`MSL` ו-`AMSL` שניהם ל-"מעל פני הים". ‏`SR`/`SS` עלולים להחליף מילים זהות שאינן זריחה/שקיעה. ההוראה בקוד היא להציג תמיד את המקור לצד התרגום (`:11-13`).

---

## 7. משתמשים והרשאות
- אין משתמשים, תפקידים או הזדהות של משתמש. ההנחה היא משתמש יחיד על מחשב מקומי. **אומת בקוד** (אין קוד משתמשים)
- ההגנה היחידה היא **טוקן הפעלה** משותף: 256 ביט אקראיים, נוצר בכל הפעלה של `main.py`, ונשלח בכותרת `X-App-Token`. ההשוואה בזמן קבוע (`hmac.compare_digest`). כשהמשתנה לא מוגדר (הרצה ידנית או בדיקות), **אין אכיפה בכלל** (`app_token.py:67-76`). **אומת בקוד**
- הטוקן מגיע ל-JS בהזרקה בזמן ריצה ולא נשמר בקובץ (`app_token.py:7`, ‏`main.py:800`). **אומת בקוד**
- גם `/metrics` דורש טוקן. **אומת בקוד** (ה-`before_request` גלובלי)
- לא נמצא בקוד מנגנון שמאפשר ל-Android להתחבר לשרתים, כי הם מאזינים ל-127.0.0.1 בלבד. ‏`MAPS-GUI_README.md:224` מאשר שאין דרך להגדיר את `flightServerHost`. **הסקה**

---

## 8. אבטחת מידע

| # | ממצא | חומרה | מיקום | הצעת תיקון | תווית |
|---|---|---|---|---|---|
| S1 | **מפתח API עלול לדלוף בהודעת שגיאה.** ‏`str(e)` של `requests` (‏ConnectionError, ‏ConnectTimeout, ‏HTTPError מ-`raise_for_status`) כולל את ה-URL המלא עם ה-query, כלומר `key=` או `appid=`. ההודעה מוחזרת ללקוח ונרשמת ב-`app_combined.log` | בינוני (מקומי, אבל הלוג נשאר על הדיסק וגוף התשובה נסרק ב-`security_checks`) | `geo_server.py:58-60`; ‏`weather_server.py:159-162` | לשלוח את המפתח בכותרת אם השירות תומך בזה, או למסך את `key=`/`appid=` לפני הלוג והתשובה, ולהחזיר ללקוח הודעה כללית | הסקה (מהתנהגות ידועה של urllib3, לא הורץ) |
| S2 | `debug=True` בכל שלושת השרתים: ‏Werkzeug debugger אינטראקטיבי ו-traceback מלא בשגיאה לא מטופלת. ה-middleware של ה-debugger עוטף את האפליקציה, ולכן **הסקה:** נתיבי ה-debugger לא עוברים דרך `before_request` של הטוקן (מוגנים ב-PIN) | בינוני (127.0.0.1 בלבד; הוחלט כסיכון מקובל, FR-D-251) | `geo_server.py:85`, ‏`weather_server.py:2634`, ‏`flight_server.py:336` | `debug=False` (או לפי משתנה סביבה), ‏`use_reloader=False` | אומת בקוד (ה-debug); הסקה (העקיפה) |
| S3 | CORS מתיר את המקור `null`. גם iframe עם sandbox בכל אתר שולח `Origin: null`. כשהטוקן פעיל, זה לא מנוצל, כי האתר לא יודע את הטוקן. כשהשרת רץ בלי טוקן (ידנית), אתר זדוני יכול לקרוא תשובות, למשל `/stations/list`, ולכתוב (`/stations/save`) | נמוך-בינוני | `server_common.py:44-46` | להסיר את `null` אם QtWebEngine שולח רק `file://` (לפי SRS:1662 נמדד `file://`) | אומת בקוד (הרשימה); הסקה (התרחיש) |
| S4 | `saved_stations.json` נמצא ב-git, והריפו ציבורי לפי הזיכרון של הפרויקט. הקובץ מכיל עמדת `radar_doppler` אחת ו-`radar_sites` אחד, כנראה עם קואורדינטות | בינוני (מידע מיקום) | `saved_stations.json` (ב-git; הקומיט האחרון `1e8f6e764`) | לשקול שוב את ההחלטה (`.gitignore:31` מציין שזו הוראת המשתמש), או לשמור רק נתוני דמה | אומת (git ls-files ומבנה המפתחות; הערכים לא נקראו) |
| S5 | טוקן FR24 קבוע בקוד Android (מחוץ לתחום; לרישום בלבד) | גבוה (לפי `DEPENDENCIES.md:40`, ‏D2, סיכון שהבעלים קיבל) | `maps-gui-android-src/lib/services/api_service.dart:235` (סוג: ערך cookie ‏`_frPl`) | העברה לשרת, או הסרה לפני הפצה רחבה | אומת בקוד (המיקום בלבד) |
| S6 | עקיפת Cloudflare של FR24 בהתחזות TLS (curl_cffi) והזרקת cookie לשדה פרטי של הספרייה (`_FlightRadar24API__login_data`) | גבוה (משפטי, ToS; הוחלט כסיכון מקובל D2) | `flight_server.py:71-93,105-110` | API רשמי של FR24 או ספק אחר | אומת בקוד |
| S7 | גריפת NOTAM עם UA מזויף כדי לעבור WAF; תנאי האתר לא אומתו | בינוני (משפטי) | `notam_drones.py:222` | בירור תנאי השימוש מול רשות שדות התעופה | אומת בקוד |
| S8 | Nominatim בלי מטמון ובלי הגבלת קצב, בניגוד למדיניות השימוש (חובת caching, ‏1 בקשה בשנייה) | בינוני (ציות) | `weather_server.py:26-68` | מטמון LRU או SQLite לשאילתות, ו-throttle של בקשה לשנייה | אומת בקוד; המדיניות לפי `DEPENDENCIES.md:121` |
| S9 | אימות קלט חלקי שמוביל ל-500 עם traceback (במצב debug): NaN/Inf ב-`/los`; ‏`locations` בלי `latitude` ב-`/elevation`; ‏`southwest` בלי `lat` או לא מספרי ב-`/temp_grid`; ‏body שהוא רשימה; ‏`trail` בלי `lat`/`lng` (מכשיל את ה-job) | נמוך | `weather_server.py:540-545,226,280,1444` | בדיקת סוג וטווח (`check_latlon`) והחזרת 400 | הסקה |
| S10 | אין תקרה על `trail` ב-`evaluate_route` ועל `path` ב-`terrain_check` (רק 8MB). ‏`terrain_check` סינכרוני ועוקף את מטמון ה-SQLite, ולכן מסלול ארוך עם `resolution_m` קטן שורף מכסת Open-Meteo וחוסם thread | נמוך-בינוני | `weather_server.py:1628-1630,2327-2336`; ‏`mpm_api.py:253-259` | תקרת נקודות, צמידת `resolution_m`, ושימוש ב-`_ELEV_STORE` | אומת בקוד |
| S11 | `_kill_zombie_servers` הורג בכוח כל תהליך שמאזין על 5002, 5003 או 5004 | נמוך (זמינות של אפליקציות אחרות) | `main.py:822-832` | לוודא ששם התהליך הוא python וה-cmdline מכיל את שם השרת | אומת בקוד |
| S12 | בלוג נרשמים מיקומים ושאילתות של המשתמש (`Region/Lat/Lon`, מספרי טיסה, ותשובת OpenWeather המלאה), בלי רוטציה, בנתיב יחסי ל-CWD | נמוך (פרטיות מקומית) | `weather_server.py:99,146`; ‏`server_common.py:34` | `RotatingFileHandler` בתיקיית נתוני המשתמש, ורמת DEBUG לתשובות מלאות | אומת בקוד |
| S13 | פרמטרים נכנסים ל-URL בלי קידוד ב-`main.py` (‏`flight=` ו-`region=`). ‏`&` בקלט יכול להוסיף פרמטרים | נמוך | `main.py:255,2434` | `urllib.parse.quote` או `params=` | אומת בקוד |
| S14 | תלויות transitive לא מוצמדות (Werkzeug, Jinja2, urllib3, itsdangerous, click). אין hashes | נמוך | `requirements.txt` | constraints או lock file עם hashes | אומת בקוד |
| S15 | `curl_cffi` כולל ספריות native שהרישיון שלהן לא אומת | נמוך (רישוי) | `requirements.txt:8`; ‏`DEPENDENCIES.md:81` | אימות לפני הפצה | אומת (לפי DEPENDENCIES) |

**נקודות חיוביות (אומת בקוד):** ‏SQL עם פרמטרים (`elev_cache.py:93`, ‏`met_cache.py:67,88`); הגנה מ-path traversal בשם משבצת (`srtm_dem.py:138-155`); הגנה מהזרקת נוסחאות ב-CSV (`weather_server.py:2586-2588`); כתיבה אטומית עם `.bak` לעמדות; תקרות על גוף הבקשה, שם ו-params; ‏NaN/Inf הופכים לברירת מחדל בפרמטרי המכ"ם; כל הקריאות החיצוניות ב-HTTPS (OpenWeather תוקן מ-http, `weather_server.py:140`); ‏`https://` נאכף בהורדת SRTM (`srtm_dem.py:59-60`).

---

## 9. התקנה ותפעול
- **Python:** ב-`.venv/pyvenv.cfg` הגרסה היא 3.14.6. **אומת** (הקובץ). גרסה מינימלית לא מוגדרת בשום מקום. **לא ידוע**
- **התקנה:** `pip install -r requirements.txt`, שמכיל requests 2.33.0, ‏PyQt5 5.15.11, ‏PyQtWebEngine 5.15.7, ‏python-dotenv 1.2.2, ‏Flask 3.1.3, ‏flask-cors 6.0.2, ‏FlightRadarAPI 1.4.0, ‏curl_cffi 0.16.1, ‏psutil 7.2.2 (`requirements.txt:1-9`). **אומת בקוד**
- **הגדרות `.env`** (שמות בלבד): ‏`OPENWEATHER_API_KEY`, ‏`GOOGLE_API_KEY`, ‏`FR24_TOKEN`, ‏`FR24_USER`, ‏`FR24_PASS`. ב-`maps-gui-secure/.env.example` מופיע גם `ANOTHER_API_KEY`, שאינו בשימוש בקוד שנבדק. **אומת בקוד**
- **משתני סביבה תפעוליים:** ‏`MAPS_GUI_APP_TOKEN` (נקבע אוטומטית על ידי main), ‏`MAPS_GUI_CORS_ORIGINS` (רשימה מופרדת בפסיקים, לפיתוח), ‏`MAPS_GUI_STATIONS_FILE`, ‏`MAPS_GUI_ELEV_CACHE` (‏`:memory:` = בלי קובץ), ‏`MAPS_GUI_MET_CACHE`, ‏`MAPS_GUI_DEM` (off/0/false/no), ‏`MAPS_GUI_DEM_DIR`, ‏`LOCALAPPDATA` (קובע את תיקיית ברירת המחדל). **אומת בקוד**
- **פורטים:** 5002 (מזג אוויר וכלים), 5003 (גיאו ו-NOTAM), 5004 (טיסות), כולם על 127.0.0.1.
- **הרצה:** `python main.py`, ואז "הפעל שרתים". בהרצה ידנית: `python weather_server.py` (וכן הלאה) **משורש הריפו**, בגלל הנתיבים היחסיים של `app_combined.log` ו-`weather_data.csv`. **הסקה**
- **בדיקת תקינות:** `python test_requests.py`, מול שרתים שרצים **בלי טוקן** (ראה 3.9).
- **לוגים:** `app_combined.log` ב-CWD, בלי רוטציה.
- **גיבוי (המלצה, הסקה):**
  - `saved_stations.json` ו-`.bak`: נתוני משתמש, חובה לגבות.
  - `elev_cache.sqlite` ו-`met_cache.sqlite`: אפשר לבנות מחדש, אבל הבנייה עולה במכסת Open-Meteo.
  - `srtm\*.hgt`: אפשר להוריד מחדש, ~26MB למשבצת.
  - קבצי `*.corrupt-<epoch>` לא נמחקים אוטומטית.
- **שדרוג:** כל שינוי ב-`requirements.txt` דורש בדיקת רישיון חוזרת (CLAUDE.md). קבצי ה-SQLite יוצרים טבלה אם אינה קיימת, ואין מנגנון migration (**אומת בקוד**). לעמדות יש `_schema_version:1` (`weather_server.py:2087`).

---

## 10. באגים, חוב טכני ופערי בדיקות

| # | תיאור | חומרה | מיקום | הצעה | תווית |
|---|---|---|---|---|---|
| B1 | `/los` מעל 500 ק"מ: הנקודות מאונטרפלות עד היעד האמיתי, אבל המרחקים מתויגים כאילו הקו 500 ק"מ | בינוני | `weather_server.py:571-579` | לאנטרפל עד `total_m` (נקודת יעד חתוכה) או לדחות מעל 500 ק"מ | הסקה |
| B2 | ברירות המחדל של `/los_radial/start` (`range=5`, ‏`min_range=5`) יוצרות קרניים מנוונות שבהן כל הדגימות באותו מרחק. גם בדיקת התקינות משתמשת במקרה הזה | נמוך (הממשק כנראה שולח ערכים) | `weather_server.py:673,837-846`; ‏`test_requests.py:191` | ברירת מחדל `min_range_km=0` או `min(range/2, 5)` | הסקה |
| B3 | ניקוי jobs לפי זמן היצירה: job ארוך שהסתיים (radial, או radar_track/placement/compare בלי `finished`) יכול להימחק מיד כשמתחיל job אחר, וה-polling יקבל 404 | בינוני | `weather_server.py:682-685,1024` | לסמן `finished` בכל ה-workers ולנקות לפיו | הסקה |
| B4 | סיווג NOTAM רק על הטקסט המקוצר | בינוני | `notam_drones.py:242` | להרחיב את כולם (עלות) או לסווג מחדש את `full_text` אחרי ההרחבה | אומת בקוד |
| B5 | התאמת טיסה בהכלה חלקית מחזירה את הראשונה, שעלולה להיות טיסה שגויה | בינוני | `flight_server.py:154-160,224` | לתעדף התאמה מדויקת של callsign או מספר | הסקה |
| B6 | המפתחות `U2`, ‏`B6`, ‏`9W`, ‏`F9`, ‏`G3`, ‏`G9`, ‏`S7` במילון IATA לא ייתפסו לעולם (ה-regex דורש אותיות) | נמוך | `flight_server.py:18-28,139` | `^([A-Z0-9]{2})(?=\d)` | הסקה |
| B7 | `hiddenLocalUtcDiff: "3"` קבוע. בחורף ישראל ב-UTC+2 | נמוך / לא ידוע (תלוי במה שהאתר עושה בו) | `notam_drones.py:236` | חישוב דינמי | לא ידוע |
| B8 | `/elevation` שולח הכול ל-Open-Meteo כשחסרה נקודה SRTM אחת | נמוך (מכסה) | `weather_server.py:217-227` | להשתמש ב-`srtm_dem.merge` | אומת בקוד |
| B9 | מסלולי `/los`, ‏`/los_radial`, ‏`/radar_doppler` ו-`terrain_check` לא משתמשים ב-`_ELEV_STORE` | נמוך (מכסה) | `weather_server.py:479-491` | לאחד מסלול שליפה עם מטמון | אומת בקוד |
| B10 | הנורית של שרת הופכת ירוקה לפני שהשרת מאזין | נמוך | `main.py:1716-1728` | בדיקת `/metrics` עם ניסיונות חוזרים | אומת בקוד |
| B11 | `flight_server` מתחבר לרשת בזמן import. כשל או המתנה ארוכה עוכבים את עליית השרת | נמוך | `flight_server.py:111-116` | התחברות עצלה | אומת בקוד |
| B12 | `test_requests.py` כ-CLI לא שולח טוקן | נמוך | `test_requests.py:375-380` | לקרוא ל-`app_token.install_requests_header()` | הסקה |
| B13 | ‏`_ElevCache.mem_max`: מעל 200,000 רשומות כל המילון מתרוקן (ביצועים) | נמוך | `elev_cache.py:106-107` | LRU | אומת בקוד |
| B14 | ב-`search()` של flight_route, ‏`altitude/speed/heading` נלקחים מה-trail הגולמי (`alt`) ולא מהמנורמל. מפתח `Alt` גדול לא ייתפס | נמוך | `flight_server.py:210-212` | `norm_trail[-1]` | אומת בקוד |
| B15 | קוד כפול או ישן: `maps-gui-secure/` (עותק ישן של השרתים ו-`.env.example`), ‏`web/api/geo.py` (עותק של `/uas_notams`) | נמוך (תחזוקה) | התיקיות | מחיקה או ארכוב | אומת (קיום הקבצים; התוכן לא נותח) |
| B16 | ארבעה תהליכים כותבים ל-`app_combined.log` בלי תיאום | נמוך | `server_common.py:34`, ‏`main.py:37` | לוג נפרד לכל תהליך, או QueueHandler | הסקה |
| T1 | **פערי בדיקות:** אין בדיקות יחידה ל-`notam_categories`, ‏`notam_drones` (פרסור, קואורדינטות, Q-line), ‏`icao_glossary`, ‏`geo_server`, ‏`flight_server` (התאמה, נרמול), ‏`app_token`, ‏`server_common` (CORS) | בינוני | `tests/` (grep `notam`/`icao`/`classify` לא מצא כלום) | ראה סעיף 14 | אומת (grep) |

---

## 11. רעיונות לשיפור
| רעיון | תועלת | מאמץ | סיכון | עדיפות |
|---|---|---|---|---|
| מטמון ו-throttle ל-Nominatim | ציות למדיניות, מהירות | נמוך | נמוך | גבוהה |
| מיסוך סודות בהודעות שגיאה ובלוג (S1) | אבטחה | נמוך | נמוך | גבוהה |
| `debug` לפי משתנה סביבה | אבטחה, פחות תהליכי בן | נמוך | נמוך (צריך לוודא שהעצירה עדיין עובדת) | בינונית |
| מסלול שליפת גבהים אחד (SQLite ו-SRTM) לכל הכלים | חיסכון במכסה | בינוני | בינוני (שינוי מבני; המשתמש נזהר מ-refactor) | בינונית |
| endpoint ‏`/health` ובדיקת עלייה אמיתית ב-`main.py` | אמינות | נמוך | נמוך | בינונית |
| סיווג NOTAM על הטקסט המלא, ומילות מפתח בצורת רבים | דיוק השכבה | נמוך | נמוך | בינונית |
| שמירת `finished` בכל ה-jobs | מונע 404 אחרי חישוב ארוך | נמוך | נמוך | בינונית |
| חשיפת `rows_dropped` (לא מסווגים) ב-`/uas_notams` | שקיפות | נמוך | נמוך | נמוכה |
| קבצי לוג לפי תהליך, עם רוטציה, ב-LOCALAPPDATA | תפעול | נמוך | נמוך | נמוכה |

---

## 12. סתירות תיעוד מול קוד
| נושא | תיעוד | קוד (הקוד קובע) |
|---|---|---|
| סינון NOTAM | `MAPS-GUI_README.md:200`: "מסונן UAS/UAV" | שבע קטגוריות (`notam_drones.py:242`, ‏`notam_categories.py:23-31`) |
| רשימת ה-endpoints של weather_server | `MAPS-GUI_README.md:203-209`: שבעה נתיבים בלבד | יותר מ-40 נתיבים (`/los_radial/*`, ‏`/radar_doppler/*`, ‏`/radar_track/*`, ‏`/stations/*`, ‏`/ballistics/*`, ‏`/radar_profiles/library`) |
| API חיצוני ב-Desktop | `MAPS-GUI_README.md:230-236`: חסרים Nominatim ו-AWS SRTM | `weather_server.py:36`, ‏`srtm_dem.py:28` |
| CORS | `MAPS-GUI_SRS.md:1981`: "CORS גלובלי" | מוגבל ל-`file://`, ‏`null` ו-`MAPS_GUI_CORS_ORIGINS` (`server_common.py:44-46`); מתועד נכון ב-`SRS:1662` |
| `debug=True` | `MAPS-GUI_SRS.md:2158` NFR-031 "לא יורצו ב-debug" ו-`:2177` כממצא פתוח, מול `:474` FR-D-251 "accepted-risk, אין פעולה" | `debug=True` בשלושת השרתים. סתירה פנימית ב-SRS |
| שימוש ב-Google Geocoding | `DEPENDENCIES.md:122`: "Used only by the retired Web search control" | הנתיב `/geo_data` עדיין פעיל ב-`geo_server.py`, ונבדק ב-`test_requests.py:144-149` (קורא בפועל ל-Google עם המפתח) |
| `/flight_search` | `README:213` "לא בשימוש מה-UI" | נכון. אבל `test_requests.py:227` קורא לו, כלומר יש קריאה ל-FR24 בכל בדיקת תקינות |
| תיעוד `/los` | docstring ב-`weather_server.py:536-537`: "גובה מצפה: קרקע + 11 מ'" | ‏`obs_h` ניתן לשינוי, ויש גם `tgt_h`, ‏`tgt_ref` ו-`ridge_margin_deg` |
| כמות עמדות | ההערה ב-`.gitignore:31` ("נכנסים ל-git") | עקבי עם הקוד; צוין כסיכון פרטיות ב-S4 |

---

## 13. שאלות פתוחות / לא אומת
1. האם QtWebEngine שולח `Origin: null` במצב כלשהו? אם לא, אפשר להסיר את `null` מ-CORS. ‏(SRS:1662 טוען ש-`file://` נמדד.)
2. האם ה-UI תמיד שולח `min_range_km` ל-`/los_radial/start`? (אם לא, B2 משפיע על המשתמש.)
3. האם `hiddenLocalUtcDiff` משפיע על התוכן או על הסינון של ה-NOTAM שמוחזר?
4. כמה זמן נמשך בפועל רענון NOTAM, ומה קורה כשה-WAF חוסם את ה-POST-ים? (נדרשת הרצה.)
5. האם הנתיבים של ה-Werkzeug debugger עוקפים בפועל את בדיקת הטוקן? (נדרשת הרצה.)
6. האם הודעות השגיאה של requests בגרסה 2.33.0 כוללות את ה-query המלא? (S1, נדרשת הרצה עם רשת חסומה.)
7. תנאי השימוש של brin.iaa.gov.il ושל ה-eAIP: לא אומתו (`DEPENDENCIES.md:127-128`).
8. האם `area_fire.parse_request` מגביל את גודל הבקשה (מספר אזורים ומסלולים)? מחוץ לתחום הזה.
9. מה מכיל `saved_stations.json` שבריפו: מיקום אמיתי או נתוני דמה? (לא נקרא בכוונה.)
10. האם ההזרקה של `_FlightRadar24API__login_data` עדיין עובדת עם FlightRadarAPI 1.4.0? (תלוי במבנה פנימי.)

---

## 14. הצעות לבדיקות שלב 3

מקרא לרשת: **[אופליין]** = ‏Flask `test_client()` עם `_fetch_elevations` מזויף, ‏`MAPS_GUI_DEM=off` ו-`MAPS_GUI_ELEV_CACHE` זמני (כמו ב-`tests/test_r5_server_security.py:19-28`). **[רשת-חינם]** = שירות ציבורי בלי מפתח (Open-Meteo, Nominatim, AWS S3, brin.iaa.gov.il). צריך לשמור על המכסות ועל קצב של בקשה לשנייה ב-Nominatim. **[רשת-מפתח]** = OpenWeather או Google (צריך `.env`). **[רשת-FR24]** = ‏FR24, עם הסתייגויות ה-ToS (D2).

### 14.1 סיווג NOTAM: ‏`notam_categories.classify_notam(text)` [אופליין]
| קלט | צפוי לפי משמעות הקטגוריה | הערה |
|---|---|---|
| `"UAS ACT WILL TAKE PLACE"` | `['uas']` | תקין |
| `"UAV PROHIBITED AREA"` | `['prohibited','uas']` | מרובה תוויות, הסדר לפי הרשימה |
| `"CRANE WI CTR LLBG"` | `['airport_control','restricted']` | קטגוריה משתמעת |
| `"ATZ ACTIVE"` | `['airport_control','restricted']` | |
| `"HELIPAD CLSD"` | `['heliport_control']` בלבד, בלי restricted | אסימטריה לעומת CTR (לתיעוד) |
| `"DANGEROUS GOODS"` | `[]` | גבול מילה; לפי המשמעות נכון שלא יסווג |
| `"UAVS ACT"` / `"HELICOPTERS"` / `"RESTRICTION"` | `[]` בקוד, אבל לפי המשמעות צפוי uas, ‏helicopter, ‏restricted | מקרה גבול שמתועד כפער |
| `"SEAPORT"` | `[]` | גבול מילה |
| `"uas"` (אותיות קטנות) | `['uas']` | IGNORECASE |
| `""` | `[]` | ריק |
| `"AD CLSD"` | `[]` בקוד, לפי המשמעות airport_control | פער |
| `"LLR27 ACT"` | `[]` בקוד, לפי המשמעות restricted | פער |

### 14.2 פרסור NOTAM: ‏`notam_drones` [אופליין, עם HTML סינתטי]
- `_coord_to_latlon("314643N0350539E")` צריך להחזיר `(31.778611…, 35.094166…)`. ‏`"N314643E0350539"` צריך להחזיר אותו ערך. ‏`"315907.32N0345601.24E"` עם שניות עשרוניות. ‏`"314643S0350539W"` צריך להחזיר ערכים שליליים. ‏`"31464N0350539E"` צריך להחזיר `None`.
- `_extract_geometry`:
  - `"0.3NM RADIUS CENTERED ON PSN 314643N0350539E"` נותן circle עם 555.6 מ'. אותו הדבר עם `KM`, ‏`M`, ‏`0NM`.
  - `"1NM RADIUS SEMI-CIRCLE TO EAST CENTERED ON PSN ..."` (‏4 מילים בין RADIUS ל-CENTERED) צריך לתת מעגל.
  - חמש מילים שם צריכות לתת לא-מעגל.
  - 2 קואורדינטות נותנות None. ‏3 קואורדינטות נותנות polygon.
- `_geometry_from_q_line`: ‏`"Q) LLLL/QWULW/IV/BO/W/000/014/3143N03450E002"` נותן circle עם 3704 מ' ו-`q_line_approx`. רדיוס `000` נותן None. בלי Q) נותן None.
- `_extract_altitude_text`: ‏`"CLSD FM GND UP TO 400FT AGL."` נותן `"FM GND UP TO 400FT AGL"`. ‏`"FM 1,000 FT UP TO 2000FT"` נתפס. ‏`"SFC-400FT"` נותן `""` (פער).
- `_parse_notam_blocks`: בלוק בלי `NotamID` מדולג. כמה `MsgText` מתחברים ברווח.
- `get_uas_notams` עם `_fetch_and_parse` מזויף:
  - הקריאה השנייה בתוך 20 דקות לא קוראת לרשת.
  - `force_refresh=True` כן קורא.
  - חריגת `RequestException` מחזירה את המטמון הישן ו-`error` לא ריק.
  - בדיקת גבול זמן ב-`_CACHE_TTL_SEC`: גיל של 1199 שניות מחזיר מהמטמון; גיל של 1200 שניות מחייב שליפה (התנאי `age < TTL`).
- [רשת-חינם] קריאה אחת ל-`/uas_notams` חי. מצופה: `error=None`, ולכל zone יש `categories` לא ריק ו-`geometry.type ∈ {circle, polygon}`.

### 14.3 מילון ICAO: ‏`render_hebrew_gloss` [אופליין]
- `"UAS ACT CLSD FM GND UP TO 400FT"`: ‏`UP TO` מתורגם כביטוי אחד, ו-`400FT` **לא** מתורגם.
- `"RADIUS CENTERED ON"` מתורגם כביטוי אחד ולא כשלוש מילים.
- `"u/s"` מתורגם ל-"לא תקין". ‏`""` נותן `""`. ‏`None` נותן `""`.

### 14.4 טוקן ו-CORS: ‏`app_token`, ‏`server_common` [אופליין]
- עם `MAPS_GUI_APP_TOKEN` מוגדר: בקשה בלי כותרת מקבלת 403 וגוף `{"error":"בקשה בלי טוקן הפעלה תקין"}`. טוקן שגוי מקבל 403. טוקן נכון מקבל 200. ‏OPTIONS בלי טוקן עובר. בלי משתנה הסביבה: 200 בלי כותרת.
- `is_local_server_url`: ‏`http://127.0.0.1:5002/x` נותן True. ‏`http://localhost:5005/` נותן False. ‏`http://evil.com:5002/` נותן False. ‏`"::bad"` נותן False.
- CORS: ‏`Origin: file://` מקבל ACAO. ‏`Origin: https://evil.com` לא מקבל ACAO. ‏`Origin: null` מקבל ACAO (לתיעוד S3).
- גוף של 8MB ועוד בית אחד מקבל 413.

### 14.5 נתיבי weather_server [אופליין, אלא אם צוין]
- `/los`:
  - חסר `lat2`: 400 `"פרמטרים חסרים"`.
  - `lat1=nan`: צפוי לפי המשמעות 400. בפועל, **הסקה**: 500.
  - `ridge_margin_deg=10.0001`: נצמד ל-10. ‏`ridge_margin_deg=-1`: נצמד ל-0.
  - `tgt_ref=msl` עם `tgt_h` נמוך מהקרקע ביעד: היעד `visible=False`.
  - מרחק של 499 או 501 ק"מ (בדיקת B1): ב-501 ק"מ, ה-`dist_km` של הנקודה האחרונה הוא 500 אבל ה-lat/lon הם של היעד האמיתי.
- `/elevation`:
  - `{}`: 400. ‏100 נקודות לעומת 101: התשובה מכילה ≤100 תוצאות.
  - נקודה בלי `latitude`: צפוי 400, בפועל 500.
  - Open-Meteo מזויף שמחזיר 429: התשובה 429 עם `rate_limited:true`.
- `/temp_grid`:
  - ne<sw: 400 `"אזור קטן מדי"`.
  - `southwest` בלי `lat`: צפוי 400, בפועל 500.
  - ‏ne=sw: נקודה אחת.
  - אזור 2°×2°: ≤~500 נקודות.
- `/stations/save`:
  - שם של 100 תווים: 200. ‏101 תווים: 400.
  - `params` של 256KB: 200. מעל 256KB: 413.
  - `tool="x"`: 400. שם של רווחים בלבד: 400.
  - שמירה כפולה באותו שם: רשומה אחת.
  - 21 שמירות: 20 נשארות, והראשונה נמחקת.
  - קובץ ראשי פגום עם `.bak` תקין: `list` מחזיר מה-`.bak`.
- jobs:
  - 16 jobs של `running` (בעזרת worker חסום): ה-start ה-17 מקבל 429 עם ההודעה. ‏15 jobs: 200.
  - ביטול job בתור: `cancelled` בלי שהחישוב מתחיל.
  - `/los_radial/status` עם job_id לא קיים: 404.
  - B3: job שנוצר לפני 601 שניות והסתיים עכשיו, ואחריו start חדש: ה-status הקודם מקבל 404.
- `/radar_track/start`:
  - מסלול של נקודה אחת: 400. ‏2 נקודות: 200.
  - 6000 נקודות: 200. ‏6001 נקודות: 400.
  - `alt_ref=agl` עם 600 נקודות: 200. ‏601 נקודות: 400.
  - `lat=91`: 400 עם הודעת המיקום. ‏`lat=90`: 200.
- `/radar_track/placement/start`:
  - `radius_km=0.1` נצמד ל-0.2. ‏`radius_km=31` נצמד ל-30. ‏`step_m=49` נצמד ל-50.
  - צירוף שנותן יותר מ-`MAX_CANDIDATES`: 400.
- `/radar_track/compare` בלי `radar_sites`: 400 עם ההודעה.
- `_parse_radar_common_params`:
  - `power_kw=0.09` נצמד ל-0.1. ‏`power_kw=5000.1` נצמד ל-5000.
  - `freq_mhz=abc` מקבל 3000.
  - `reflectivity=ice` מקבל land.
  - `h_antenna=-1000` מתקבל כמו שהוא (אין צמידה; לתיעוד).
- `/ballistics/area/csv`: שם אזור שמתחיל ב-`=SUM(1)` נשמר כ-`'=SUM(1)`. ‏`-12.5` נשאר כמו שהוא.
- `/heatmap_data` בלי `weather_data.csv`: שלוש נקודות קבועות. עם CSV שיש בו שורה פגומה: השורה מדולגת.
- `met_cache`:
  - `pick_index` ב-10:29 נותן T10, וב-10:30 נותן T11.
  - `fetch` עם מטמון בן 3599 שניות לא קורא לרשת. בן 3601 שניות קורא.
  - כשל רשת עם מטמון בן 47:59 שעות: `stale`. בן 48:01 שעות: שגיאה עם `NO_CACHE_HINT` (rate_limited) או `NET_HINT`.
- `srtm_dem`:
  - `tile_name(-0.5, -0.5)` נותן `S01W001`.
  - `tile_status("../x")` נותן `bad`.
  - `elevation(60.0, 35)` נותן None (גבול הכיסוי). ‏`elevation(59.99, 35)` מנסה.
  - קובץ `.hgt` סינתטי בגודל 1201²·2 עם ערך שלילי: מחוץ לקופסת השקע נותן 0; בתוך הקופסה עם ‎-430 נותן ‎-430; עם ‎-441 נותן 0.
- [רשת-חינם] `/los` אמיתי ירושלים–תל אביב: `points` מכיל ≤100 נקודות ו-`total_km≈54`.
- [רשת-חינם] `/weather?region=שטח A`: ‏`boundary.rings` לא ריק (צריך גם מפתח OpenWeather כדי לקבל 200).

### 14.6 flight_server [אופליין עם `fr_api` מזויף]
- `_normalize_flight_num`: ‏`LY001` נותן `LY1`, ‏`ELY006` נותן `ELY6`, ‏`LY0` נותן `LY0`, ‏`9W001` נשאר `9W001`.
- `_resolve_icao`: ‏`LY` נותן `ELY`, ‏`ZZ` נשאר `ZZ`, ‏`ELY` נשאר `ELY`.
- `_normalize_trail_point`: ‏`{Lat,Lng}` מנורמל. ‏`hd=0` נשאר 0 ולא None. בלי `lat` מוחזר None.
- התאמה (B5): רשימה `[ELY12, ELY1]` עם הקלט `LY1`. צפוי לפי המשמעות ELY1, בפועל ELY12.
- `/flight_search?q=L`: ‏`[]`. ‏`q=LY` מחזיר עד 20.
- `/flight_route` בלי `flight`: 400. ‏`<script>`: לא 500.
- [רשת-FR24] קריאה אמיתית אחת ל-`/flight_route?flight=LY001`: 200 או 404 תקינים.

### 14.7 בדיקות שדורשות רשת: סיכום
- **חינם בלי מפתח:** Open-Meteo (‏`/elevation`, ‏`/temp_grid`, ‏`/los`, מטאו חי), ‏Nominatim (בקשה לשנייה, UA מזהה), ‏AWS S3 SRTM (משבצת של ~7MB), ‏brin.iaa.gov.il (רענון אחד, ~27 בקשות).
- **מפתח:** OpenWeather (`OPENWEATHER_API_KEY`), ‏Google (`GOOGLE_API_KEY`).
- **FR24:** בלי מפתח זה עובד חלקית, אבל בניגוד ל-ToS (D2). להריץ רק באישור.
- **מכסה:** ‏`test_requests.py` המלא קורא ל-Google, ל-OpenWeather, ל-Open-Meteo ול-FR24 בכל הרצה. לא להריץ אותו בלולאה.
