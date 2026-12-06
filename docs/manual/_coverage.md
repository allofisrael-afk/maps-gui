# כיסוי קבצים: מדריך ההפעלה של maps-gui

קובץ מעקב: כל קובץ שנמצא ב-git, והסטטוס שלו. הקובץ מתעדכן לאורך העבודה, כדי שאפשר יהיה להמשיך אם השיחה נקטעת.

**מקרא סטטוס:**
- **נקרא**: הקובץ נקרא במלואו.
- **נסרק**: נקראו חלקים (כותרות, מבנה, פונקציות), לא כל שורה.
- **הוחרג**: לא ייקרא, והסיבה מצוינת.
- **ממתין (שלב 2)**: עוד לא טופל.

**נוצר:** 04/12/2026, שלב 1 (מיפוי). **עודכן:** 04/12/2026, סוף שלב 2 (ניתוח מעמיק; פירוט הקריאה בכל קובץ הערות ב-`_analysis/`, סעיף 1). **סה"כ קבצים ב-git:** 442.

**קבצים שאינם ב-git אך רלוונטיים (לא נקראו):** `.env` בשורש: מפתחות API. רק מיקומו מצוין, התוכן לא נקרא ולא יועתק. `wa-status/config.json` ו-`wa-status/session/`: לא נקראים לפי ההוראות.

## סיכום לפי תחום

| תחום | קבצים | נקרא | נסרק | הוחרג | ממתין |
|---|---|---|---|---|---|
| Desktop ושרתים (שורש) | 40 | 29 | 9 | 2 | 0 |
| מנוע בליסטי MPM | 7 | 7 | 0 | 0 | 0 |
| פרופילי מכ"ם (נתונים) | 13 | 1 | 12 | 0 | 0 |
| נתוני קליע | 2 | 1 | 1 | 0 | 0 |
| Android – קוד מקור (Flutter) | 48 | 24 | 18 | 6 | 0 |
| Web (Vercel) | 18 | 11 | 7 | 0 | 0 |
| בדיקות | 32 | 11 | 21 | 0 | 0 |
| תצורה ומטא-נתונים | 10 | 9 | 1 | 0 | 0 |
| תיעוד קיים | 6 | 3 | 3 | 0 | 0 |
| אייקונים | 4 | 0 | 0 | 4 | 0 |
| תוצרי QA קודמים | 80 | 4 | 62 | 14 | 0 |
| maps-gui-secure (עותק ישן) | 13 | 0 | 13 | 0 | 0 |
| כלי עזר wa-status | 5 | 0 | 0 | 5 | 0 |
| Android – תיקיית Build | 164 | 0 | 0 | 164 | 0 |

## Desktop ושרתים (שורש)

| קובץ | סטטוס | הערה |
|---|---|---|
| `CLAUDE_PROMPT_NEW_CONVERSATION.md` | נסרק | תיעוד |
| `MAP.py` | נסרק | נסרק בטווחי שורות (ר' _analysis/01) |
| `THIRD_PARTY_NOTICES.md` | נסרק | תיעוד |
| `airport_ctr_zones.py` | נקרא |  |
| `app_token.py` | נקרא |  |
| `area_fire.py` | נקרא |  |
| `area_track.py` | נקרא |  |
| `build_apk.ps1` | נקרא |  |
| `cis_checks.py` | נקרא |  |
| `elev_cache.py` | נקרא |  |
| `flight_server.py` | נקרא |  |
| `geo_server.py` | נקרא |  |
| `heatmap.html` | נסרק |  |
| `icao_glossary.py` | נקרא |  |
| `main.py` | נקרא |  |
| `map.html` | נסרק | קובץ שנוצר ע"י MAP.py; אומת כפלט בלבד |
| `met_cache.py` | נקרא |  |
| `metrics.py` | נקרא |  |
| `mongodb-intro.html` | נסרק | דף לימוד "מבוא ל-MongoDB" (commit e65df8c4a, "add trainer"); אין לו קשר לקוד המערכת (0 אזכורים של maps-gui/Leaflet/Flask). לא ייכלל במדריך |
| `mpm_api.py` | נסרק |  |
| `mpm_ballistics.zip` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `notam_categories.py` | נקרא |  |
| `notam_drones.py` | נקרא |  |
| `ports.py` | נקרא |  |
| `qwebchannel.js` | נסרק |  |
| `radar_android.py` | נקרא |  |
| `radar_physics.py` | נקרא |  |
| `radar_placement.py` | נקרא |  |
| `radar_service.py` | נקרא |  |
| `radar_track.py` | נקרא |  |
| `rocket_model.py` | נקרא |  |
| `saved_stations.json` | נסרק | מבנה ומספר רשומות בלבד, לא ערכים |
| `security_checks.py` | נקרא |  |
| `security_types.py` | נקרא |  |
| `server_common.py` | נקרא |  |
| `srtm_dem.py` | נקרא |  |
| `test_requests.py` | נקרא |  |
| `uas_coordination_zones.py` | נקרא |  |
| `weather_server.py` | נקרא |  |
| `מדריך-הפעלה-Android.pdf` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |

## מנוע בליסטי MPM

| קובץ | סטטוס | הערה |
|---|---|---|
| `mpm/__init__.py` | נקרא |  |
| `mpm/atmosphere.py` | נקרא |  |
| `mpm/engine.py` | נקרא |  |
| `mpm/fire_control.py` | נקרא |  |
| `mpm/geodesy.py` | נקרא |  |
| `mpm/projectile.py` | נקרא |  |
| `mpm/units.py` | נקרא |  |

## פרופילי מכ"ם (נתונים)

| קובץ | סטטוס | הערה |
|---|---|---|
| `radar-profiles/ARTHUR_ModC_public_data.json` | נסרק |  |
| `radar-profiles/COBRA_public_data.json` | נסרק |  |
| `radar-profiles/ELM-2084_rotating_public_data.json` | נסרק |  |
| `radar-profiles/ELM-2084_sector_public_data.json` | נסרק |  |
| `radar-profiles/ELM-2311_rotating_public_data.json` | נסרק |  |
| `radar-profiles/ELM-2311_sector_public_data.json` | נסרק |  |
| `radar-profiles/RADA_ieMHR_4panel_public_data.json` | נסרק |  |
| `radar-profiles/RADA_ieMHR_single_public_data.json` | נסרק |  |
| `radar-profiles/TPQ-36_public_data.json` | נסרק |  |
| `radar-profiles/TPQ-37_public_data.json` | נסרק |  |
| `radar-profiles/TPQ-50_public_data.json` | נקרא |  |
| `radar-profiles/TPQ-53_360deg_public_data.json` | נסרק |  |
| `radar-profiles/TPQ-53_90deg_public_data.json` | נסרק |  |

## נתוני קליע

| קובץ | סטטוס | הערה |
|---|---|---|
| `data/projectiles/generic_155.json` | נקרא |  |
| `data/projectiles/generic_155_aero.csv` | נסרק |  |

## Android – קוד מקור (Flutter)

| קובץ | סטטוס | הערה |
|---|---|---|
| `maps-gui-android-src/android_MainActivity.kt` | נקרא |  |
| `maps-gui-android-src/android_app_build.gradle.kts` | נקרא |  |
| `maps-gui-android-src/android_build.gradle.kts` | נקרא |  |
| `maps-gui-android-src/android_gradle-wrapper.properties` | נקרא |  |
| `maps-gui-android-src/android_manifest.xml` | נקרא |  |
| `maps-gui-android-src/android_res/icon_master_1024.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `maps-gui-android-src/android_res/mipmap-hdpi/ic_launcher.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `maps-gui-android-src/android_res/mipmap-mdpi/ic_launcher.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `maps-gui-android-src/android_res/mipmap-xhdpi/ic_launcher.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `maps-gui-android-src/android_res/mipmap-xxhdpi/ic_launcher.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `maps-gui-android-src/android_res/mipmap-xxxhdpi/ic_launcher.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `maps-gui-android-src/android_settings.gradle.kts` | נקרא |  |
| `maps-gui-android-src/lib/data/airport_ctr_zones.dart` | נקרא |  |
| `maps-gui-android-src/lib/data/icao_glossary.dart` | נסרק |  |
| `maps-gui-android-src/lib/data/notam_categories.dart` | נקרא |  |
| `maps-gui-android-src/lib/data/uas_coordination_zones.dart` | נקרא |  |
| `maps-gui-android-src/lib/legal/about.dart` | נסרק |  |
| `maps-gui-android-src/lib/main.dart` | נקרא |  |
| `maps-gui-android-src/lib/models/airport_ctr_zone.dart` | נסרק |  |
| `maps-gui-android-src/lib/models/city_result.dart` | נסרק |  |
| `maps-gui-android-src/lib/models/flight_trail_point.dart` | נסרק |  |
| `maps-gui-android-src/lib/models/grid_point.dart` | נסרק |  |
| `maps-gui-android-src/lib/models/los_session.dart` | נסרק |  |
| `maps-gui-android-src/lib/models/radar_doppler_result.dart` | נסרק |  |
| `maps-gui-android-src/lib/models/radial_los_result.dart` | נסרק |  |
| `maps-gui-android-src/lib/models/route_evaluation_result.dart` | נסרק |  |
| `maps-gui-android-src/lib/models/route_point.dart` | נסרק |  |
| `maps-gui-android-src/lib/models/uas_coordination_zone.dart` | נסרק |  |
| `maps-gui-android-src/lib/models/uas_notam_zone.dart` | נסרק |  |
| `maps-gui-android-src/lib/screens/map_screen.dart` | נסרק |  |
| `maps-gui-android-src/lib/screens/user_guide_screen.dart` | נקרא |  |
| `maps-gui-android-src/lib/services/api_service.dart` | נקרא |  |
| `maps-gui-android-src/lib/services/file_bridge.dart` | נקרא |  |
| `maps-gui-android-src/lib/services/mpm_bridge.dart` | נקרא |  |
| `maps-gui-android-src/lib/state/area_fire_controller.dart` | נקרא |  |
| `maps-gui-android-src/lib/state/map_state.dart` | נקרא |  |
| `maps-gui-android-src/lib/state/radar_track_controller.dart` | נקרא |  |
| `maps-gui-android-src/lib/utils/heat_image.dart` | נקרא |  |
| `maps-gui-android-src/lib/version.dart` | נקרא |  |
| `maps-gui-android-src/lib/widgets/area_fire_panel.dart` | נסרק |  |
| `maps-gui-android-src/lib/widgets/ballistics_panel.dart` | נקרא |  |
| `maps-gui-android-src/lib/widgets/controls_panel.dart` | נקרא |  |
| `maps-gui-android-src/lib/widgets/radar_track_layers.dart` | נסרק |  |
| `maps-gui-android-src/lib/widgets/radar_track_panel.dart` | נסרק |  |
| `maps-gui-android-src/lib/widgets/scroll_pane.dart` | נקרא |  |
| `maps-gui-android-src/pubspec.lock` | נסרק |  |
| `maps-gui-android-src/pubspec.yaml` | נקרא |  |
| `maps-gui-android-src/test/logic_test.dart` | נקרא |  |

## Web (Vercel)

| קובץ | סטטוס | הערה |
|---|---|---|
| `web/api/ballistics.py` | נקרא |  |
| `web/api/flight.py` | נקרא |  |
| `web/api/geo.py` | נקרא |  |
| `web/api/weather.py` | נסרק |  |
| `web/app.py` | נקרא |  |
| `web/build_web.py` | נקרא |  |
| `web/lib/airport_ctr_zones.py` | נסרק |  |
| `web/lib/icao_glossary.py` | נסרק |  |
| `web/lib/job_store.py` | נקרא |  |
| `web/lib/notam_categories.py` | נסרק |  |
| `web/lib/notam_drones.py` | נסרק |  |
| `web/lib/ports.py` | נקרא |  |
| `web/lib/server_common.py` | נקרא |  |
| `web/lib/stations_store.py` | נקרא |  |
| `web/lib/uas_coordination_zones.py` | נסרק |  |
| `web/public/index.html` | נסרק |  |
| `web/requirements.txt` | נקרא |  |
| `web/vercel.json` | נקרא |  |

## בדיקות

| קובץ | סטטוס | הערה |
|---|---|---|
| `tests/README.md` | נקרא | תיעוד |
| `tests/e2e_all_tools.py` | נסרק |  |
| `tests/fuzz_r5_nan_params.py` | נקרא |  |
| `tests/golden/radar_scenario_golden.json` | נקרא |  |
| `tests/run_regression.py` | נקרא |  |
| `tests/self_test.py` | נקרא |  |
| `tests/test_area_fire.py` | נסרק |  |
| `tests/test_area_fire_android.py` | נסרק |  |
| `tests/test_area_fire_server.py` | נסרק |  |
| `tests/test_area_track.py` | נסרק |  |
| `tests/test_ballistics_api.py` | נקרא |  |
| `tests/test_doppler_heights.py` | נסרק |  |
| `tests/test_elev_cache.py` | נסרק |  |
| `tests/test_f011_radar_cancel_return.py` | נקרא |  |
| `tests/test_f012_no_stray_webmap.py` | נקרא |  |
| `tests/test_f013_osm_attribution.py` | נקרא |  |
| `tests/test_f014_secret_env_vars_coverage.py` | נקרא |  |
| `tests/test_los_target_ref.py` | נסרק |  |
| `tests/test_met_cache.py` | נסרק |  |
| `tests/test_r5_radar_algorithmic.py` | נסרק |  |
| `tests/test_r5_server_security.py` | נסרק |  |
| `tests/test_radar_android.py` | נסרק |  |
| `tests/test_radar_compare.py` | נסרק |  |
| `tests/test_radar_physics.py` | נקרא |  |
| `tests/test_radar_physics_oracle.py` | נסרק |  |
| `tests/test_radar_placement.py` | נסרק |  |
| `tests/test_radar_service.py` | נסרק |  |
| `tests/test_radar_track.py` | נסרק |  |
| `tests/test_requests_mocked.py` | נסרק |  |
| `tests/test_rocket_model.py` | נסרק |  |
| `tests/test_srtm_dem.py` | נסרק |  |
| `tests/ui_area_multi_runs.py` | נסרק |  |

## תצורה ומטא-נתונים

| קובץ | סטטוס | הערה |
|---|---|---|
| `.claude/settings.json` | נקרא |  |
| `.gitignore` | נקרא |  |
| `.vscode/extensions.json` | נקרא |  |
| `.vscode/settings.json` | נקרא |  |
| `CLAUDE.md` | נקרא | תיעוד |
| `LICENSE` | נקרא |  |
| `VERSION` | נקרא |  |
| `__init__.py.txt` | נסרק | קובץ ריק |
| `qodana.yaml` | נקרא |  |
| `requirements.txt` | נקרא |  |

## תיעוד קיים

| קובץ | סטטוס | הערה |
|---|---|---|
| `MAPS-GUI_README.md` | נסרק | כותרות ומבנה נסרקו בשלב 1; מקור עזר בלבד, ייאומת מול הקוד |
| `MAPS-GUI_SRS.md` | נסרק | שורות 1-140 ו-2087-2244 נקראו; השאר לפי כותרות |
| `docs/DEPENDENCIES.md` | נקרא | תיעוד |
| `docs/PLAN_BALLISTICS_AREA_FIRE.md` | נסרק | תיעוד |
| `מדריך-הפעלה-Android.md` | נקרא | כותרות ומבנה נסרקו בשלב 1; מקור עזר בלבד, ייאומת מול הקוד |
| `מדריך-הפעלה-Desktop.md` | נקרא | כותרות ומבנה נסרקו בשלב 1; מקור עזר בלבד, ייאומת מול הקוד |

## אייקונים

| קובץ | סטטוס | הערה |
|---|---|---|
| `icons/bell_icon.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `icons/bell_icon_green.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `icons/bell_icon_red.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `icons/save_log.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |

## תוצרי QA קודמים

| קובץ | סטטוס | הערה |
|---|---|---|
| `.qa/STAGE5_FINAL_REPORT.md` | נקרא | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/asvs_l1_desktop_compliance.md` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/bandit_report.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/bandit_report_round4.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/baseline_git_status.txt` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/build_executive_docx.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/build_executive_html.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/build_findings_form.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/build_findings_xlsx.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/executive-summary.docx` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/executive-summary.html` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/export_data_json.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/f028_fr24_licensing.md` | נקרא | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/findings.xlsx` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/findings_before_reanalysis.xlsx` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/findings_data.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/findings_form.html` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/findings_run4.xlsx` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/fix-plan.md` | נקרא | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/mypy_report.txt` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/mypy_report_round4.txt` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/pip_audit_req_round4_stderr.txt` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/pip_audit_requirements.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/pip_audit_requirements_round4.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/pip_audit_requirements_stderr.txt` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/pip_audit_web.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/pip_audit_web_round4.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/pip_audit_web_round4_stderr.txt` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/pip_audit_web_stderr.txt` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/progress.md` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/qa_data.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/ruff_report.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/ruff_report_round4.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/ruff_round4_stderr.txt` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/QA_REPORT_RUN5.md` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/_tables.md` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/apply_decisions_r5.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/bandit_delta.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/build_r5.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/coverage_radar.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/findings_r5.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/func_cov.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/fuzz_nan_results.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/licenses_env.csv` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/mut/.mutmut-cache` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/run5/mut/ast_mutate.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/mut/mutmut_results.txt` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/mut/radar_physics.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/mut/run_tests.bat` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/mut/setup.cfg` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/mut/tests/test_radar_physics.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/mutation_radar_physics.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/nan_rot.err` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/nan_rot.out` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/ok_rot.out` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/perf_baseline.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/pip_audit_env.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/pip_audit_req.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/ruff_delta.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/sbom-desktop-env.cdx.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/server_security_results.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/tests/README.md` | נקרא | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/tests/test_r5_wa_sanitize.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/tests/ui_r5_visual_and_controls.py` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/ui_report.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/run5/visual/baseline/ballistic_radar_tab.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/run5/visual/baseline/map_default.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/run5/visual/baseline/radar_panel.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/run5/visual/baseline/radar_panel_small.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/run5/visual/current/ballistic_radar_tab.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/run5/visual/current/map_default.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/run5/visual/current/radar_panel.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/run5/visual/current/radar_panel_small.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/sbom-desktop.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/sbom-web.json` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/secrets_scan.txt` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/severity_chart.png` | הוחרג | קובץ בינארי (תמונה/ארכיון/מסמך); נבדק קיומו בלבד |
| `.qa/stage0_android.md` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/stage0_desktop.md` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |
| `.qa/stage0_web.md` | נסרק | מקור עזר בלבד: דוחות QA ואבטחה קודמים; יאומתו מול הקוד |

## maps-gui-secure (עותק ישן)

| קובץ | סטטוס | הערה |
|---|---|---|
| `maps-gui-secure/.claude/settings.local.json` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/.env.example` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/MAP.py` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/apipyqt.py` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/flight_server.py` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/geo_server.py` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/heatmap_layer.py` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/main.py` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/map.html` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/requirements.txt` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/test_requests.py` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/weather_server.py` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |
| `maps-gui-secure/weather_tool.py` | נסרק | לפי README: עותק נפרד שלא מתוחזק; ייסרק לסודות ולסתירות, לא יתועד כתהליך |

## כלי עזר wa-status

| קובץ | סטטוס | הערה |
|---|---|---|
| `wa-status/.gitignore` | הוחרג | כלי עזר לעדכוני וואטסאפ; לפי ההוראות לא נכלל במדריך |
| `wa-status/CLAUDE_SNIPPET.md` | הוחרג | כלי עזר לעדכוני וואטסאפ; לפי ההוראות לא נכלל במדריך |
| `wa-status/README.md` | הוחרג | כלי עזר לעדכוני וואטסאפ; לפי ההוראות לא נכלל במדריך |
| `wa-status/config.example.json` | הוחרג | כלי עזר לעדכוני וואטסאפ; לפי ההוראות לא נכלל במדריך |
| `wa-status/wa_status.py` | הוחרג | כלי עזר לעדכוני וואטסאפ; לפי ההוראות לא נכלל במדריך |

## Android – תיקיית Build

| קובץ | סטטוס | הערה |
|---|---|---|
| `maps-gui-android/.gitignore` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/.metadata` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/README.md` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/analysis_options.yaml` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/.gitignore` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/build.gradle.kts` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/debug/AndroidManifest.xml` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/main/AndroidManifest.xml` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/main/kotlin/com/mapsapp/maps_gui_android/MainActivity.kt` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/main/res/drawable-v21/launch_background.xml` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/main/res/drawable/launch_background.xml` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/main/res/mipmap-hdpi/ic_launcher.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/main/res/mipmap-mdpi/ic_launcher.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/main/res/mipmap-xhdpi/ic_launcher.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/main/res/values-night/styles.xml` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/main/res/values/styles.xml` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/app/src/profile/AndroidManifest.xml` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/build.gradle.kts` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/build/reports/problems/problems-report.html` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/gradle.properties` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/gradle/wrapper/gradle-wrapper.properties` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/android/settings.gradle.kts` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/assets/user_guide.md` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/.gitignore` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Flutter/AppFrameworkInfo.plist` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Flutter/Debug.xcconfig` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Flutter/Release.xcconfig` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner.xcodeproj/project.pbxproj` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner.xcodeproj/project.xcworkspace/contents.xcworkspacedata` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner.xcworkspace/contents.xcworkspacedata` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/AppDelegate.swift` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@1x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@2x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@3x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@1x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@2x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@3x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@1x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@2x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@3x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@2x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@1x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@2x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-83.5x83.5@2x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/LaunchImage.imageset/Contents.json` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@2x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Base.lproj/LaunchScreen.storyboard` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Base.lproj/Main.storyboard` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Info.plist` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/Runner-Bridging-Header.h` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/Runner/SceneDelegate.swift` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/ios/RunnerTests/RunnerTests.swift` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/lib/data/airport_ctr_zones.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/data/icao_glossary.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/data/notam_categories.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/data/uas_coordination_zones.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/legal/about.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/main.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/models/airport_ctr_zone.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/models/city_result.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/models/flight_trail_point.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/models/grid_point.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/models/los_session.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/models/radar_doppler_result.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/models/radial_los_result.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/models/route_evaluation_result.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/models/route_point.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/models/uas_coordination_zone.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/models/uas_notam_zone.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/screens/map_screen.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/screens/user_guide_screen.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/services/api_service.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/services/file_bridge.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/services/mpm_bridge.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/state/area_fire_controller.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/state/map_state.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/state/radar_track_controller.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/utils/heat_image.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/version.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/widgets/area_fire_panel.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/widgets/ballistics_panel.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/widgets/controls_panel.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/widgets/radar_track_layers.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/widgets/radar_track_panel.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/lib/widgets/scroll_pane.dart` | הוחרג | עותק שנוצר ע"י build_apk.ps1 מתוך maps-gui-android-src; ייבדק בשלב 2 רק שהוא מסונכרן |
| `maps-gui-android/linux/.gitignore` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/linux/CMakeLists.txt` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/linux/flutter/CMakeLists.txt` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/linux/flutter/generated_plugin_registrant.cc` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/linux/flutter/generated_plugin_registrant.h` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/linux/flutter/generated_plugins.cmake` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/linux/runner/CMakeLists.txt` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/linux/runner/main.cc` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/linux/runner/my_application.cc` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/linux/runner/my_application.h` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/.gitignore` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Flutter/Flutter-Debug.xcconfig` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Flutter/Flutter-Release.xcconfig` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Flutter/GeneratedPluginRegistrant.swift` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner.xcodeproj/project.pbxproj` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner.xcworkspace/contents.xcworkspacedata` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/AppDelegate.swift` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_1024.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_128.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_16.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_256.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_32.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_512.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_64.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Base.lproj/MainMenu.xib` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Configs/AppInfo.xcconfig` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Configs/Debug.xcconfig` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Configs/Release.xcconfig` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Configs/Warnings.xcconfig` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/DebugProfile.entitlements` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Info.plist` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/MainFlutterWindow.swift` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/Runner/Release.entitlements` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/macos/RunnerTests/RunnerTests.swift` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/pubspec.lock` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/pubspec.yaml` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/test/widget_test.dart` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/web/favicon.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/web/icons/Icon-192.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/web/icons/Icon-512.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/web/icons/Icon-maskable-192.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/web/icons/Icon-maskable-512.png` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/web/index.html` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/web/manifest.json` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/.gitignore` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/CMakeLists.txt` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/flutter/CMakeLists.txt` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/flutter/generated_plugin_registrant.cc` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/flutter/generated_plugin_registrant.h` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/flutter/generated_plugins.cmake` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/CMakeLists.txt` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/Runner.rc` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/flutter_window.cpp` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/flutter_window.h` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/main.cpp` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/resource.h` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/resources/app_icon.ico` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/runner.exe.manifest` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/utils.cpp` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/utils.h` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/win32_window.cpp` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
| `maps-gui-android/windows/runner/win32_window.h` | הוחרג | שלד פלטפורמה של Flutter (ios/macos/linux/windows/web/android) שנוצר אוטומטית; לא קוד הפרויקט |
