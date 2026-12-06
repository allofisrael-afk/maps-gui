# נספח לדוח הבדיקות: כל הבדיקות (שלב 3, 04-05/12/2026)

נוצר אוטומטית על ידי `docs/manual/tests/build_report.py` מתוך `docs/manual/tests/results/*.json`. הפרטים המלאים של כל בדיקה (קלט, צפוי, בפועל, מקור והערה) נמצאים בקובצי ה-JSON.

מקרא: ✅ עבר · ❌ נכשל · ❔ לא ברור · ⏸ לא הורץ · ℹ מידע

## אבטחת שרתים: טוקן, CORS, מגבלות, דליפות (75)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B2-BODY-01 | תקרת גוף בקשה (T8) | בדיוק 8MB | ✅ | server_common.py:37 |
| B2-BODY-02 | תקרת גוף בקשה (T8) | 8MB + בית | ✅ | server_common.py:37 |
| B2-CORS-01 | CORS (T4) | מקור הממשק | ✅ | server_common.py:44 |
| B2-CORS-02 | CORS (T4) | מקור null | ❌ | server_common.py:46 |
| B2-CORS-03 | CORS (T4) | אתר זר | ✅ | server_common.py:44 |
| B2-CORS-04 | CORS (T4) | התאמה לא מדויקת | ✅ | server_common.py:44 |
| B2-CORS-05 | CORS (T4) | רישיות שונה | ❌ | server_common.py:14 (flask-cors, caseSensitive=False) |
| B2-CORS-06 | CORS (T4) | localhost לא מורשה כברירת מחדל | ✅ | server_common.py:44 |
| B2-CORS-07 | CORS (T4) | הרחבה ממשתנה סביבה | ✅ | server_common.py:44 |
| B2-CORS-08 | CORS (T4) | אתר זר, שרת בלי טוקן | ✅ | server_common.py:44 |
| B2-CORS-09 | CORS (T4) | CSRF בבקשה פשוטה | ✅ | app_token.py:67 |
| B2-CSV-01 | ייצוא CSV (_csv_safe) | הזרקת נוסחה | ✅ | weather_server.py:2586 |
| B2-CSV-02 | ייצוא CSV (_csv_safe) | הזרקת נוסחה | ✅ | weather_server.py:2586 |
| B2-CSV-03 | ייצוא CSV (_csv_safe) | הזרקת נוסחה | ✅ | weather_server.py:2586 |
| B2-CSV-04 | ייצוא CSV (_csv_safe) | הזרקת נוסחה | ✅ | weather_server.py:2586 |
| B2-CSV-05 | ייצוא CSV (_csv_safe) | הזרקת נוסחה | ✅ | weather_server.py:2586 |
| B2-CSV-06 | ייצוא CSV (_csv_safe) | הזרקת נוסחה | ✅ | weather_server.py:2586 |
| B2-CSV-07 | ייצוא CSV (_csv_safe) | הזרקת נוסחה | ✅ | weather_server.py:2586 |
| B2-CSV-08 | ייצוא CSV (_csv_safe) | הזרקת נוסחה | ✅ | weather_server.py:2586 |
| B2-CSV-09 | ייצוא CSV (_csv_safe) | הזרקת נוסחה | ✅ | weather_server.py:2586 |
| B2-CSV-10 | ייצוא CSV (_csv_safe) | הזרקת נוסחה | ✅ | weather_server.py:2586 |
| B2-DASH-09.1 | דשבורד אבטחה: security_checks | מדיניות CORS | ✅ | security_checks.py:108 |
| B2-DASH-09.2 | דשבורד אבטחה: security_checks | מדיניות CORS | ✅ | security_checks.py:108 |
| B2-DASH-09.3 | דשבורד אבטחה: security_checks | מדיניות CORS | ✅ | security_checks.py:108 |
| B2-DASH-09.4 | דשבורד אבטחה: security_checks | מדיניות CORS | ✅ | security_checks.py:108 |
| B2-DASH-10 | דשבורד אבטחה: security_checks | מדיניות CORS מול שרת אמיתי | ❌ | security_checks.py:113-115 |
| B2-JOB-01 | תור ה-jobs (T9) | 16 פעילים, 4 במקביל | ✅ | weather_server.py:959 |
| B2-JOB-02 | תור ה-jobs (T9) | חריגה מהתקרה | ✅ | weather_server.py:959 |
| B2-JOB-03 | תור ה-jobs (T9) | חריגה מהתקרה בכלי אחר | ✅ | weather_server.py:959 |
| B2-JOB-04 | תור ה-jobs (T9) | job בתור | ✅ | weather_server.py:912 |
| B2-JOB-05 | תור ה-jobs (T9) | ביטול בתור | ✅ | weather_server.py:965 |
| B2-JOB-06 | תור ה-jobs (T9) | job לא קיים | ✅ | weather_server.py:912 |
| B2-JOB-07 | תור ה-jobs (T9) | job לא קיים | ✅ | weather_server.py:1286 |
| B2-JOB-08 | תור ה-jobs (T9) | ניקוי jobs (TTL) | ❌ | weather_server.py:684 |
| B2-JOB-09 | תור ה-jobs (T9) | ניקוי jobs (TTL) | ✅ | weather_server.py:1017 |
| B2-LEAK-01 | דליפת מפתח בשגיאות (S-4) | HTTPError מ-Google | ❌ | geo_server.py:59-60 |
| B2-LEAK-02 | דליפת מפתח בשגיאות (S-4) | ConnectionError מ-Google | ❌ | geo_server.py:59-60 |
| B2-LEAK-03 | דליפת מפתח בשגיאות (S-4) | Timeout מ-Google | ✅ | geo_server.py:54 |
| B2-LEAK-04 | דליפת מפתח בשגיאות (S-4) | ConnectionError מ-OpenWeather | ❌ | weather_server.py:160-162 |
| B2-LEAK-05 | דליפת מפתח בשגיאות (S-4) | 401 מ-OpenWeather | ✅ | weather_server.py:157 |
| B2-TOK-01 | טוקן הפעלה (T5) | טוקן נכון | ✅ | app_token.py:67 |
| B2-TOK-02 | טוקן הפעלה (T5) | טוקן חסר | ✅ | app_token.py:67 |
| B2-TOK-03 | טוקן הפעלה (T5) | טוקן ריק | ✅ | app_token.py:67 |
| B2-TOK-04 | טוקן הפעלה (T5) | טוקן שגוי באותו אורך | ✅ | app_token.py:67 |
| B2-TOK-05 | טוקן הפעלה (T5) | טוקן ארוך בתו אחד | ✅ | app_token.py:67 |
| B2-TOK-06 | טוקן הפעלה (T5) | טוקן עם רווח בסוף | ✅ | app_token.py:67 |
| B2-TOK-07 | טוקן הפעלה (T5) | שם כותרת באותיות קטנות | ✅ | app_token.py:67 |
| B2-TOK-08 | טוקן הפעלה (T5) | preflight בלי טוקן | ✅ | app_token.py:67 |
| B2-TOK-09 | טוקן הפעלה (T5) | OPTIONS לא עוקף טוקן בבקשה אמיתית | ✅ | app_token.py:67 |
| B2-TOK-10 | טוקן הפעלה (T5) | שרת בלי טוקן (מצב ללא אכיפה) | ✅ | app_token.py:67 |
| B2-TOK-11 | טוקן הפעלה (T5) | טוקן מוגדר ריק | ✅ | app_token.py:67 |
| B2-TOK-12 | טוקן הפעלה (T5) | יצירת טוקן | ✅ | app_token.py:22 |
| B2-TOK-13.01 | טוקן הפעלה (T5) | is_local_server_url | ✅ | app_token.py:30 |
| B2-TOK-13.02 | טוקן הפעלה (T5) | is_local_server_url | ✅ | app_token.py:30 |
| B2-TOK-13.03 | טוקן הפעלה (T5) | is_local_server_url | ✅ | app_token.py:30 |
| B2-TOK-13.04 | טוקן הפעלה (T5) | is_local_server_url | ✅ | app_token.py:30 |
| B2-TOK-13.05 | טוקן הפעלה (T5) | is_local_server_url | ✅ | app_token.py:30 |
| B2-TOK-13.06 | טוקן הפעלה (T5) | is_local_server_url | ✅ | app_token.py:30 |
| B2-TOK-13.07 | טוקן הפעלה (T5) | is_local_server_url | ✅ | app_token.py:30 |
| B2-TOK-13.08 | טוקן הפעלה (T5) | is_local_server_url | ✅ | app_token.py:30 |
| B2-TOK-13.09 | טוקן הפעלה (T5) | is_local_server_url | ✅ | app_token.py:30 |
| B2-TOK-13.10 | טוקן הפעלה (T5) | is_local_server_url | ✅ | app_token.py:30 |
| B2-TOK-14 | טוקן הפעלה (T5) | install_requests_header | ✅ | app_token.py:38 |
| B3-01a | web.structure | route list vs §2.2 | ✅ | web/app.py:39-42 |
| B3-01b | web.structure | UI fetch paths vs backend (drift) | ❌ | MAP.py (lines in actual) vs web/app.py:39-42 |
| B3-03a | web.build | web build output | ✅ | MAP.py:176 |
| B3-03b | web.build | build must not touch desktop map.html (FR-D-240) | ✅ | web/build_web.py:37 |
| B3-03c | web.build | build_web writes only inside web/ | ✅ | web/build_web.py:37 |
| B3-03d | web.build | committed index.html attribution (CLAUDE.md) | ❌ | web/public/index.html (stale, built 10/11) vs MAP.py:964 |
| B3-04 | web.structure | GET / | ✅ | web/app.py:45 |
| B3-20-name100 | web.stations | name length (Desktop T8 limit 100) | ✅ | web/api/weather.py:1682 |
| B3-20-name101 | web.stations | name length (Desktop T8 limit 100) | ❌ | web/api/weather.py:1682 |
| B3-20-name10000 | web.stations | name length (Desktop T8 limit 100) | ❌ | web/api/weather.py:1682 |
| B3-20-maxlen | web.structure | MAX_CONTENT_LENGTH | ❌ | web/lib/server_common.py:37 |
| B4-PY-SAFE-01 | בטיחות ההרצה | _kill_zombie_servers לא הורץ | ✅ | main.py:822 |

## דשבורד אבטחה ותקינות (94)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B2-CIS-01 | דשבורד אבטחה: CIS | password_policy | ✅ | cis_checks.py:173 |
| B2-CIS-02 | דשבורד אבטחה: CIS | password_policy | ✅ | cis_checks.py:173 |
| B2-CIS-03 | דשבורד אבטחה: CIS | password_policy | ❌ | cis_checks.py:181 |
| B2-CIS-04 | דשבורד אבטחה: CIS | password_policy | ✅ | cis_checks.py:173 |
| B2-CIS-05 | דשבורד אבטחה: CIS | password_policy | ❌ | cis_checks.py:177 |
| B2-CIS-06.1 | דשבורד אבטחה: CIS | account_lockout_policy | ✅ | cis_checks.py:193 |
| B2-CIS-06.2 | דשבורד אבטחה: CIS | account_lockout_policy | ✅ | cis_checks.py:193 |
| B2-CIS-06.3 | דשבורד אבטחה: CIS | account_lockout_policy | ✅ | cis_checks.py:193 |
| B2-CIS-06.4 | דשבורד אבטחה: CIS | account_lockout_policy | ✅ | cis_checks.py:193 |
| B2-CIS-06.5 | דשבורד אבטחה: CIS | account_lockout_policy | ✅ | cis_checks.py:193 |
| B2-CIS-06.6 | דשבורד אבטחה: CIS | account_lockout_policy | ❌ | cis_checks.py:199 |
| B2-CIS-07.1 | דשבורד אבטחה: CIS | inactivity_lock | ✅ | cis_checks.py:288 |
| B2-CIS-07.2 | דשבורד אבטחה: CIS | inactivity_lock | ✅ | cis_checks.py:288 |
| B2-CIS-07.3 | דשבורד אבטחה: CIS | inactivity_lock | ✅ | cis_checks.py:288 |
| B2-CIS-07.4 | דשבורד אבטחה: CIS | inactivity_lock | ✅ | cis_checks.py:288 |
| B2-CIS-07.5 | דשבורד אבטחה: CIS | inactivity_lock | ✅ | cis_checks.py:288 |
| B2-CIS-08.1 | דשבורד אבטחה: CIS | autorun_disabled | ✅ | cis_checks.py:237 |
| B2-CIS-08.2 | דשבורד אבטחה: CIS | autorun_disabled | ✅ | cis_checks.py:237 |
| B2-CIS-08.3 | דשבורד אבטחה: CIS | autorun_disabled | ✅ | cis_checks.py:237 |
| B2-CIS-09.1 | דשבורד אבטחה: CIS | always_install_elevated_disabled | ✅ | cis_checks.py:344 |
| B2-CIS-09.2 | דשבורד אבטחה: CIS | always_install_elevated_disabled | ✅ | cis_checks.py:344 |
| B2-CIS-09.3 | דשבורד אבטחה: CIS | always_install_elevated_disabled | ✅ | cis_checks.py:344 |
| B2-CIS-10 | דשבורד אבטחה: CIS | חפיפת RDP (L1 #13 מול L2 #9) | ✅ | cis_checks.py:418 |
| B2-CIS-11.1 | דשבורד אבטחה: CIS | restrict_remote_sam | ✅ | cis_checks.py:373 |
| B2-CIS-11.2 | דשבורד אבטחה: CIS | restrict_remote_sam | ✅ | cis_checks.py:373 |
| B2-CIS-11.3 | דשבורד אבטחה: CIS | restrict_remote_sam | ✅ | cis_checks.py:373 |
| B2-CIS-12 | דשבורד אבטחה: CIS | firewall_enabled | ✅ | cis_checks.py:78 |
| B2-CIS-13 | דשבורד אבטחה: CIS | firewall_enabled | ✅ | cis_checks.py:78 |
| B2-CIS-14 | דשבורד אבטחה: CIS | firewall_enabled | ❌ | cis_checks.py:82 |
| B2-CIS-15 | דשבורד אבטחה: CIS | firewall_enabled | ❌ | cis_checks.py:87-88 |
| B2-CIS-16.1 | דשבורד אבטחה: CIS | netbios_disabled | ✅ | cis_checks.py:127 |
| B2-CIS-16.2 | דשבורד אבטחה: CIS | netbios_disabled | ✅ | cis_checks.py:127 |
| B2-CIS-16.3 | דשבורד אבטחה: CIS | netbios_disabled | ❌ | cis_checks.py:133-134 |
| B2-CIS-17.1 | דשבורד אבטחה: CIS | smartscreen_enabled | ✅ | cis_checks.py:446 |
| B2-CIS-17.2 | דשבורד אבטחה: CIS | smartscreen_enabled | ✅ | cis_checks.py:446 |
| B2-CIS-17.3 | דשבורד אבטחה: CIS | smartscreen_enabled | ✅ | cis_checks.py:446 |
| B2-CIS-17.4 | דשבורד אבטחה: CIS | smartscreen_enabled | ✅ | cis_checks.py:446 |
| B2-CIS-18 | דשבורד אבטחה: CIS | lsa_protection | ❌ | cis_checks.py:322 |
| B2-CIS-19 | דשבורד אבטחה: CIS | smb1_disabled | ❌ | cis_checks.py:103 |
| B2-CIS-20 | דשבורד אבטחה: CIS | bitlocker_enabled | ❌ | cis_checks.py:434-436 |
| B2-CIS-21 | דשבורד אבטחה: CIS | סריקה מלאה, מחשב מוקשח | ✅ | cis_checks.py:477 |
| B2-DASH-01 | דשבורד אבטחה: security_checks | חשיפת debug console | ✅ | security_checks.py:46 |
| B2-DASH-02 | דשבורד אבטחה: security_checks | חומרה של ממצא תקין | ❌ | security_checks.py:66 |
| B2-DASH-03 | דשבורד אבטחה: security_checks | חשיפת debug console | ✅ | security_checks.py:46 |
| B2-DASH-04 | דשבורד אבטחה: security_checks | חשיפת debug console | ✅ | security_checks.py:46 |
| B2-DASH-05 | דשבורד אבטחה: security_checks | לא ניתן לבדוק (אין הרשאה) | ✅ | security_checks.py:46 |
| B2-DASH-06 | דשבורד אבטחה: security_checks | חשיפת debug console | ✅ | security_checks.py:46 |
| B2-DASH-07 | דשבורד אבטחה: security_checks | סודות בתגובות: אורך מינימלי | ✅ | security_checks.py:75 |
| B2-DASH-08 | דשבורד אבטחה: security_checks | סודות בתגובות: אורך מינימלי | ✅ | security_checks.py:75 |
| B2-DASH-11 | דשבורד אבטחה: security_checks | סריקת CVE: כלי חסר | ❌ | security_checks.py:141-144 |
| B2-DASH-12 | דשבורד אבטחה: security_checks | סריקת CVE: פגיעויות | ✅ | security_checks.py:136 |
| B2-DASH-13 | דשבורד אבטחה: security_checks | סריקת CVE: אין פגיעויות | ✅ | security_checks.py:136 |
| B2-DASH-14 | דשבורד אבטחה: security_checks | סריקת CVE: פלט פגום | ❌ | security_checks.py:160-162 |
| B2-DASH-15 | דשבורד אבטחה: security_checks | סריקת CVE: פלט ריק | ❌ | security_checks.py:152-157 |
| B2-DASH-16.1 | דשבורד אבטחה: security_checks | סודות ב-APK | ✅ | security_checks.py:179 |
| B2-DASH-16.2 | דשבורד אבטחה: security_checks | סודות ב-APK | ✅ | security_checks.py:179 |
| B2-DASH-16.3 | דשבורד אבטחה: security_checks | סודות ב-APK | ❌ | security_checks.py:198 |
| B2-DASH-16.4 | דשבורד אבטחה: security_checks | סודות ב-APK | ❌ | security_checks.py:198 |
| B2-DASH-16.5 | דשבורד אבטחה: security_checks | סודות ב-APK | ❌ | security_checks.py:198 |
| B2-DASH-17 | דשבורד אבטחה: security_checks | סודות ב-APK | ✅ | security_checks.py:179 |
| B2-DASH-18 | דשבורד אבטחה: security_checks | סיכום ממצאים | ✅ | security_checks.py:239 |
| B2-DASH-19 | דשבורד אבטחה: security_checks | עמידות הסריקה המלאה | ❌ | cis_checks.py:181 → security_checks.py:220-236 |
| B2-DASH-20 | דשבורד אבטחה: כללי | עקביות 'לא ניתן לבדוק' | ❌ | security_checks.py:56-58 מול cis_checks.py:82 ו-security_checks.py:141-144 |
| B2-DASH-21 | דשבורד אבטחה: כללי | שומר מוקים | ✅ |  |
| B4-PY-GG-01 | דשבורד — שעוני עלות (_set_cost_gauge) | ערך גולמי → ציון 0–100 | ✅ | main.py:608 |
| B4-PY-GG-02 | דשבורד — שעוני עלות (_set_cost_gauge) | ערך גולמי → ציון 0–100 | ✅ | main.py:608 |
| B4-PY-GG-03 | דשבורד — שעוני עלות (_set_cost_gauge) | ערך גולמי → ציון 0–100 | ✅ | main.py:608 |
| B4-PY-GG-04 | דשבורד — שעוני עלות (_set_cost_gauge) | ערך גולמי → ציון 0–100 | ✅ | main.py:608 |
| B4-PY-GG-05 | דשבורד — שעוני עלות (_set_cost_gauge) | ערך גולמי → ציון 0–100 | ✅ | main.py:608 |
| B4-PY-GG-06 | דשבורד — שעוני עלות (_set_cost_gauge) | ערך גולמי → ציון 0–100 | ❌ | main.py:608 |
| B4-PY-SG-01 | דשבורד — שעוני תקינות (_set_gauge) | ok/total → אחוז | ✅ | main.py:743 |
| B4-PY-SG-02 | דשבורד — שעוני תקינות (_set_gauge) | ok/total → אחוז | ✅ | main.py:743 |
| B4-PY-SG-03 | דשבורד — שעוני תקינות (_set_gauge) | ok/total → אחוז | ✅ | main.py:743 |
| B4-PY-SG-04 | דשבורד — שעוני תקינות (_set_gauge) | ok/total → אחוז | ✅ | main.py:743 |
| B4-PY-UG-01 | דשבורד — צבירת שעונים (_update_gauges) | ממצאי Global נספרים בכל שרת | ✅ | main.py:711 |
| B4-PY-HC-01 | דשבורד — סיכום תקינות (_finish_health_check) | אחוז → צבע (≥90 ירוק, ≥60 צהוב) | ✅ | main.py:646 |
| B4-PY-HC-02 | דשבורד — סיכום תקינות (_finish_health_check) | אחוז → צבע (≥90 ירוק, ≥60 צהוב) | ✅ | main.py:646 |
| B4-PY-HC-03 | דשבורד — סיכום תקינות (_finish_health_check) | אחוז → צבע (≥90 ירוק, ≥60 צהוב) | ✅ | main.py:646 |
| B4-PY-HC-04 | דשבורד — סיכום תקינות (_finish_health_check) | אחוז → צבע (≥90 ירוק, ≥60 צהוב) | ✅ | main.py:646 |
| B4-PY-HC-05 | דשבורד — סיכום תקינות (_finish_health_check) | אחוז → צבע (≥90 ירוק, ≥60 צהוב) | ✅ | main.py:646 |
| B4-PY-HC-06 | דשבורד — סיכום תקינות (_finish_health_check) | אחוז → צבע | ❔ | main.py:646 |
| B4-PY-SC-01 | דשבורד — סיכום אבטחה (_finish_security_check) | חומרה → צבע (high אדום) | ✅ | main.py:690 |
| B4-PY-SC-02 | דשבורד — סיכום אבטחה (_finish_security_check) | חומרה → צבע (high אדום) | ✅ | main.py:690 |
| B4-PY-SC-03 | דשבורד — סיכום אבטחה (_finish_security_check) | חומרה → צבע (high אדום) | ✅ | main.py:690 |
| B4-PY-SC-04 | דשבורד — סיכום אבטחה (_finish_security_check) | חומרה → צבע (high אדום) | ✅ | main.py:690 |
| B4-PY-UP-01 | דשבורד — זמן פעילות (_fmt_uptime) | שניות → H:MM:SS | ✅ | main.py:758 |
| B4-PY-UP-02 | דשבורד — זמן פעילות (_fmt_uptime) | שניות → H:MM:SS | ✅ | main.py:758 |
| B4-PY-UP-03 | דשבורד — זמן פעילות (_fmt_uptime) | שניות → H:MM:SS | ✅ | main.py:758 |
| B4-PY-UP-04 | דשבורד — זמן פעילות (_fmt_uptime) | שניות → H:MM:SS | ✅ | main.py:758 |
| B4-PY-UP-05 | דשבורד — זמן פעילות (_fmt_uptime) | שניות → H:MM:SS | ✅ | main.py:758 |
| B4-PY-UP-06 | דשבורד — זמן פעילות (_fmt_uptime) | שניות → H:MM:SS | ✅ | main.py:758 |
| B4-PY-UP-07 | דשבורד — זמן פעילות (_fmt_uptime) | שניות → H:MM:SS | ✅ | main.py:758 |
| B4-PY-GB-01 | דשבורד — אזורי צבע בשעון (GaugeWidget._BANDS) | ספי צבע | ✅ | main.py:274 |
| D-SCR-01 | צילומי מסך של ה-Desktop (MapApp מהעותק) | הפעלה, שרתים, מפה, 8 כלים, דשבורד | ✅ | docs/manual/tests/D_desktop/d_screens.py |

## NOTAM ומילון ICAO (101)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B2-FLT-ICAO-01 | נרמול מספר טיסה | IATA ל-ICAO | ✅ | flight_server.py:32 |
| B2-FLT-ICAO-02 | נרמול מספר טיסה | IATA ל-ICAO | ✅ | flight_server.py:32 |
| B2-FLT-ICAO-03 | נרמול מספר טיסה | IATA ל-ICAO | ✅ | flight_server.py:32 |
| B2-FLT-ICAO-04 | נרמול מספר טיסה | IATA ל-ICAO | ✅ | flight_server.py:32 |
| B2-GLOSS-01 | מילון ICAO (render_hebrew_gloss) | תרגום מקוצרים | ✅ | icao_glossary.py:97 |
| B2-GLOSS-02 | מילון ICAO (render_hebrew_gloss) | תרגום מקוצרים | ❌ | icao_glossary.py:91-94 |
| B2-GLOSS-03 | מילון ICAO (render_hebrew_gloss) | תרגום מקוצרים | ✅ | icao_glossary.py:97 |
| B2-GLOSS-04 | מילון ICAO (render_hebrew_gloss) | תרגום מקוצרים | ✅ | icao_glossary.py:97 |
| B2-GLOSS-05 | מילון ICAO (render_hebrew_gloss) | תרגום מקוצרים | ✅ | icao_glossary.py:97 |
| B2-GLOSS-06 | מילון ICAO (render_hebrew_gloss) | תרגום מקוצרים | ✅ | icao_glossary.py:97 |
| B2-GLOSS-07 | מילון ICAO (render_hebrew_gloss) | תרגום מקוצרים | ❌ | icao_glossary.py:91-94 |
| B2-GLOSS-08 | מילון ICAO (render_hebrew_gloss) | תרגום מקוצרים | ❌ | icao_glossary.py:62 |
| B2-GLOSS-09 | מילון ICAO (render_hebrew_gloss) | תרגום מקוצרים | ✅ | icao_glossary.py:97 |
| B2-GLOSS-10 | מילון ICAO (render_hebrew_gloss) | תרגום מקוצרים | ✅ | icao_glossary.py:97 |
| B2-NOTAM-ALT-01 | פרסור NOTAM (notam_drones) | משפט גובה | ✅ | notam_drones.py:157 |
| B2-NOTAM-ALT-02 | פרסור NOTAM (notam_drones) | משפט גובה | ✅ | notam_drones.py:157 |
| B2-NOTAM-ALT-03 | פרסור NOTAM (notam_drones) | משפט גובה | ❌ | notam_drones.py:66 |
| B2-NOTAM-ALT-04 | פרסור NOTAM (notam_drones) | משפט גובה | ❌ | notam_drones.py:66 |
| B2-NOTAM-ALT-05 | פרסור NOTAM (notam_drones) | משפט גובה | ✅ | notam_drones.py:157 |
| B2-NOTAM-BLK-01 | פרסור NOTAM (notam_drones) | פירוק בלוקים | ✅ | notam_drones.py:163 |
| B2-NOTAM-CACHE-01 | פרסור NOTAM (notam_drones) | מטמון 20 דקות | ✅ | notam_drones.py:276 |
| B2-NOTAM-CACHE-02 | פרסור NOTAM (notam_drones) | מטמון 20 דקות | ✅ | notam_drones.py:276 |
| B2-NOTAM-CACHE-03 | פרסור NOTAM (notam_drones) | מטמון 20 דקות | ✅ | notam_drones.py:276 |
| B2-NOTAM-CACHE-04 | פרסור NOTAM (notam_drones) | כשל רשת | ✅ | notam_drones.py:276 |
| B2-NOTAM-CACHE-05 | פרסור NOTAM (notam_drones) | כשל פרסור | ❌ | notam_drones.py:288 |
| B2-NOTAM-CAT-01 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ✅ | notam_categories.py:53 |
| B2-NOTAM-CAT-02 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ✅ | notam_categories.py:53 |
| B2-NOTAM-CAT-03 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ✅ | notam_categories.py:53 |
| B2-NOTAM-CAT-04 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ✅ | notam_categories.py:53 |
| B2-NOTAM-CAT-05 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ❔ | notam_categories.py:53 |
| B2-NOTAM-CAT-06 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ✅ | notam_categories.py:53 |
| B2-NOTAM-CAT-07 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ❌ | notam_categories.py:37-40 |
| B2-NOTAM-CAT-08 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ❌ | notam_categories.py:37-40 |
| B2-NOTAM-CAT-09 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ❌ | notam_categories.py:37-40 |
| B2-NOTAM-CAT-10 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ❌ | notam_categories.py:37-40 |
| B2-NOTAM-CAT-11 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ❌ | notam_categories.py:25-26 (מילות המפתח) |
| B2-NOTAM-CAT-12 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ✅ | notam_categories.py:53 |
| B2-NOTAM-CAT-13 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ✅ | notam_categories.py:53 |
| B2-NOTAM-CAT-14 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ✅ | notam_categories.py:53 |
| B2-NOTAM-CAT-15 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ❌ | notam_categories.py:31 (מילות המפתח) |
| B2-NOTAM-CAT-16 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ❌ | notam_categories.py:26 (מילות המפתח) |
| B2-NOTAM-CAT-17 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ❌ | notam_categories.py:28 (מילות המפתח) |
| B2-NOTAM-CAT-18 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ✅ | notam_categories.py:53 |
| B2-NOTAM-CAT-19 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ✅ | notam_categories.py:53 |
| B2-NOTAM-CAT-20 | סיווג NOTAM (classify_notam) | קטגוריית NOTAM | ✅ | notam_categories.py:53 |
| B2-NOTAM-COORD-01 | פרסור NOTAM (notam_drones) | קואורדינטה | ✅ | notam_drones.py:91 |
| B2-NOTAM-COORD-02 | פרסור NOTAM (notam_drones) | קואורדינטה | ✅ | notam_drones.py:91 |
| B2-NOTAM-COORD-03 | פרסור NOTAM (notam_drones) | קואורדינטה | ✅ | notam_drones.py:91 |
| B2-NOTAM-COORD-04 | פרסור NOTAM (notam_drones) | קואורדינטה | ✅ | notam_drones.py:91 |
| B2-NOTAM-COORD-05 | פרסור NOTAM (notam_drones) | קואורדינטה | ✅ | notam_drones.py:91 |
| B2-NOTAM-COORD-06 | פרסור NOTAM (notam_drones) | קואורדינטה | ✅ | notam_drones.py:91 |
| B2-NOTAM-GEOM-01 | פרסור NOTAM (notam_drones) | מעגל | ✅ | notam_drones.py:112 |
| B2-NOTAM-GEOM-02 | פרסור NOTAM (notam_drones) | מעגל | ✅ | notam_drones.py:112 |
| B2-NOTAM-GEOM-03 | פרסור NOTAM (notam_drones) | מעגל | ✅ | notam_drones.py:112 |
| B2-NOTAM-GEOM-04 | פרסור NOTAM (notam_drones) | מעגל ברדיוס 0 | ❔ | notam_drones.py:112 |
| B2-NOTAM-GEOM-05 | פרסור NOTAM (notam_drones) | חצי מעגל | ✅ | notam_drones.py:112 |
| B2-NOTAM-GEOM-06 | פרסור NOTAM (notam_drones) | חצי מעגל | ❔ | notam_drones.py:112 |
| B2-NOTAM-GEOM-07 | פרסור NOTAM (notam_drones) | פוליגון | ✅ | notam_drones.py:112 |
| B2-NOTAM-GEOM-08 | פרסור NOTAM (notam_drones) | פוליגון | ✅ | notam_drones.py:112 |
| B2-NOTAM-PG-01 | פרסור NOTAM (notam_drones) | NOTAM רגיל | ✅ | notam_drones.py:219 |
| B2-NOTAM-PG-02 | פרסור NOTAM (notam_drones) | צורת רבים (D-M8) | ❌ | notam_drones.py:242-244 + notam_categories.py:37-40 |
| B2-NOTAM-PG-03 | פרסור NOTAM (notam_drones) | צורת רבים (D-M8) | ❌ | notam_drones.py:242-244 + notam_categories.py:37-40 |
| B2-NOTAM-PG-04 | פרסור NOTAM (notam_drones) | פריט שלא סווג (D-M8) | ❌ | notam_drones.py:243-244 |
| B2-NOTAM-PG-05 | פרסור NOTAM (notam_drones) | מילת מפתח רק בטקסט המלא | ❌ | notam_drones.py:242 |
| B2-NOTAM-PG-06 | פרסור NOTAM (notam_drones) | תואם בלי גיאומטריה | ✅ | notam_drones.py:260 |
| B2-NOTAM-PG-07 | פרסור NOTAM (notam_drones) | בקשות הרחבה | ✅ | notam_drones.py:219 |
| B2-NOTAM-Q-01 | פרסור NOTAM (notam_drones) | שורת Q | ✅ | notam_drones.py:133 |
| B2-NOTAM-Q-02 | פרסור NOTAM (notam_drones) | שורת Q | ✅ | notam_drones.py:133 |
| B2-NOTAM-Q-03 | פרסור NOTAM (notam_drones) | שורת Q | ✅ | notam_drones.py:133 |
| B3-25-cache-memory | web.notam | 20-min cache | ✅ | web/lib/notam_drones.py:316 |
| B3-25-force1-memory | web.notam | force=1 bypass | ✅ | web/api/geo.py:77 |
| B3-25-forcetrue-memory | web.notam | force=true | ❔ | web/api/geo.py:77 |
| B3-25-cache-redis | web.notam | 20-min cache | ✅ | web/lib/notam_drones.py:316 |
| B3-25-force1-redis | web.notam | force=1 bypass | ✅ | web/api/geo.py:77 |
| B3-25-forcetrue-redis | web.notam | force=true | ❔ | web/api/geo.py:77 |
| B3-25-fail | web.notam | fetch failure keeps old cache | ✅ | web/lib/notam_drones.py:325 |
| B4-NT-01 | שכבת NOTAM (_redrawNotamLayer) | NOTAM — צבע לאזור רב-קטגורי | ✅ | MAP.py:1511 |
| B4-NT-02 | שכבת NOTAM (_redrawNotamLayer) | NOTAM — צבע לאזור רב-קטגורי | ✅ | MAP.py:1511 |
| B4-NT-03 | שכבת NOTAM (_redrawNotamLayer) | NOTAM — צבע לאזור רב-קטגורי | ✅ | MAP.py:1511 |
| B4-NT-04 | שכבת NOTAM (_redrawNotamLayer) | NOTAM — צבע לאזור רב-קטגורי | ✅ | MAP.py:1511 |
| B4-NT-05 | שכבת NOTAM (_redrawNotamLayer) | NOTAM — צבע לאזור רב-קטגורי | ✅ | MAP.py:1511 |
| B4-NT-06 | שכבת NOTAM (_redrawNotamLayer) | NOTAM — צבע לאזור רב-קטגורי | ✅ | MAP.py:1518 |
| B4-NT-07 | שכבת NOTAM (_redrawNotamLayer) | NOTAM — צבע לאזור רב-קטגורי | ✅ | MAP.py:1511 |
| B4-NT-08 | שכבת NOTAM (_redrawNotamLayer) | NOTAM — צבע לאזור רב-קטגורי | ✅ | notam_categories.py |
| B4-RCS-01 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ✅ | MAP.py:3501 |
| B4-RCS-02 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ✅ | MAP.py:3501 |
| B4-RCS-03 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ✅ | MAP.py:3501 |
| B4-RCS-04 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ✅ | MAP.py:3501 |
| B4-RCS-05 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ✅ | MAP.py:3501 |
| B4-RCS-06 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ✅ | MAP.py:3501 |
| B4-RCS-07 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ✅ | MAP.py:3501 |
| B4-RCS-08 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ✅ | MAP.py:3501 |
| B4-RCS-09 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ✅ | MAP.py:3501 |
| B4-RCS-10 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ❌ | MAP.py:3501 |
| B4-RCS-11 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ❌ | MAP.py:3501 |
| B4-RCS-12 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ❌ | MAP.py:3501 |
| B4-RCS-13 | RCS לפי סוג מטוס (_rcsForAircraftType, מקבילה ל-ApiService.rcsForAircraftType ב-Android) | קידומת ICAO → RCS | ❔ | MAP.py:3501 |
| B4-AND-02 | Android classifyNotam | NOTAM — Android | ⏸ | maps-gui-android-src/lib (Dart) |
| C-NOTAM-01 | שליפת NOTAM מהאתר הציבורי | הצלחה / כשל רשת | ❔ | notam_drones.py:219-300 |
| C-NOTAM-02 | סיווג NOTAM בנתונים אמיתיים | נזרק בלי סיווג (D-M8: לספור) | ❔ | notam_categories.py:23-40, notam_drones.py:243-244 |
| C-NOTAM-03 | סיווג NOTAM בנתונים אמיתיים | התפלגות קטגוריות | ℹ | notam_categories.py |

## טיסות ו-RCS (36)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B1-17a | radar_track.aspect_rcs | RCS לפי זווית | ✅ | radar_track.py:687-697 |
| B1-17b | radar_track.aspect_rcs | RCS לפי זווית | ✅ | radar_track.py:687-697 |
| B1-17c | radar_track.aspect_rcs | RCS לפי זווית | ✅ | radar_track.py:687-697 |
| B1-17d | radar_track.aspect_rcs | RCS לפי זווית | ✅ | radar_track.py:687-697 |
| B1-17e | radar_track.aspect_rcs | RCS לפי זווית | ✅ | radar_track.py:687-697 |
| B2-FLT-EP-01 | נקודות קצה של flight_server | פרמטר חסר | ✅ | flight_server.py:122 |
| B2-FLT-EP-02 | נקודות קצה של flight_server | קלט עוין | ✅ | flight_server.py:122 |
| B2-FLT-EP-03 | נקודות קצה של flight_server | חיפוש קצר | ✅ | flight_server.py:295 |
| B2-FLT-EP-04 | נקודות קצה של flight_server | חיפוש | ✅ | flight_server.py:326 |
| B2-FLT-EP-05 | נקודות קצה של flight_server | חיפוש | ❔ | flight_server.py:325 |
| B2-FLT-M-01 | התאמת טיסה (_find_in_list) | התאמת מספר טיסה | ❌ | flight_server.py:158, 224 |
| B2-FLT-M-02 | התאמת טיסה (_find_in_list) | התאמת מספר טיסה | ❌ | flight_server.py:158, 224 |
| B2-FLT-M-03 | התאמת טיסה (_find_in_list) | התאמת מספר טיסה | ✅ | flight_server.py:154 |
| B2-FLT-M-04 | התאמת טיסה (_find_in_list) | התאמת מספר טיסה | ✅ | flight_server.py:154 |
| B2-FLT-M-05 | התאמת טיסה (_find_in_list) | התאמת מספר טיסה | ✅ | flight_server.py:154 |
| B2-FLT-M-06 | התאמת טיסה (_find_in_list) | התאמת מספר טיסה | ✅ | flight_server.py:154 |
| B2-FLT-M-07 | התאמת טיסה (_find_in_list) | התאמת מספר טיסה | ✅ | flight_server.py:154 |
| B2-FLT-M-08 | התאמת טיסה (_find_in_list) | התאמת מספר טיסה | ❌ | flight_server.py:158, 224 |
| B2-FLT-M-09 | התאמת טיסה (_find_in_list) | קוד IATA עם ספרה | ❌ | flight_server.py:126-128 + 41 |
| B2-FLT-M-10 | התאמת טיסה (_find_in_list) | fallback של search | ✅ | flight_server.py:189 |
| B2-FLT-NORM-01 | נרמול מספר טיסה | הסרת אפסים מובילים | ✅ | flight_server.py:39 |
| B2-FLT-NORM-02 | נרמול מספר טיסה | הסרת אפסים מובילים | ✅ | flight_server.py:39 |
| B2-FLT-NORM-03 | נרמול מספר טיסה | הסרת אפסים מובילים | ✅ | flight_server.py:39 |
| B2-FLT-NORM-04 | נרמול מספר טיסה | הסרת אפסים מובילים | ❌ | flight_server.py:41 |
| B2-FLT-NORM-05 | נרמול מספר טיסה | הסרת אפסים מובילים | ❌ | flight_server.py:41 |
| B2-FLT-TRAIL-01 | נרמול מספר טיסה | נקודת מסלול | ✅ | flight_server.py:45 |
| B2-FLT-TRAIL-02 | נרמול מספר טיסה | נקודת מסלול | ✅ | flight_server.py:45 |
| B2-FLT-TRAIL-03 | נרמול מספר טיסה | נקודת מסלול | ✅ | flight_server.py:56 |
| B3-26a | web.flight | missing flight | ✅ | web/api/flight.py:136 |
| B3-26b | web.flight | flight_search below 2 chars | ✅ | web/api/flight.py:307 |
| B3-26c | web.flight | flight_search exactly 2 chars | ✅ | web/api/flight.py:307 |
| B3-26d | web.flight | flight not found | ✅ | web/api/flight.py:226 |
| B3-27 | web.flight | trail point ts (Desktop parity) | ❌ | web/api/flight.py:53 |
| B4-RCS-14 | RCS לפי סוג מטוס — Desktop מול Android | זהות טבלאות | ✅ | MAP.py:3501 ; maps-gui-android-src/lib/services/api_service.dart:1320 |
| B4-AND-03 | Android rcsForAircraftType | RCS — Android | ⏸ | maps-gui-android-src/lib (Dart) |
| E-08 | Android באמולטור | מסלול טיסה מותאם | ✅ | screens/08 |

## בליסטיקה (MPM, רקטה) (80)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B1-19a | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19b | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19c | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19d | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19e | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19f | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19g | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19h | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19i | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19j | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19k | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19l | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-19m | mpm.engine.stability_warnings | אזהרות יציבות | ✅ | mpm/engine.py:243-257 |
| B1-20a | mpm.fire_control.solve | מחוץ לטווח (target > r_max) | ❌ | mpm/fire_control.py:100-103, 122-131 |
| B1-20b | mpm.fire_control.solve | מחוץ לטווח (target > r_max) | ❌ | mpm/fire_control.py:100-103, 122-131 |
| B1-20c | mpm.fire_control.solve | מחוץ לטווח (target > r_max) | ✅ | mpm/fire_control.py:100-103, 122-131 |
| B1-20f | mpm.fire_control.solve | פס הכשל מתחת ל-r_max | ❌ | mpm/fire_control.py:100, 120-131 |
| B1-20d | mpm.fire_control.solve | פתרון ירי (דוגמה מספרית) | ✅ | mpm/fire_control.py:81-159 |
| B1-20e | mpm.fire_control.solve | פתרון ירי ענף גבוה (דוגמה) | ✅ | mpm/fire_control.py:107-108 |
| B1-21a | mpm.fire_control.solve_mv | מונוטוניות (יורד) | ❌ | mpm/fire_control.py:185-189 |
| B1-21b | mpm.fire_control.solve_mv | מונוטוניות (לא מונוטוני) | ❌ | mpm/fire_control.py:185-189 |
| B1-21c | mpm.fire_control.solve_mv | מהירות לוע נדרשת (דוגמה מספרית) | ✅ | mpm/fire_control.py:168-233 |
| B1-22a | mpm.projectile.Projectile | אימות נתוני פגז | ✅ | mpm/projectile.py:52-63 |
| B1-22b | mpm.projectile.Projectile | אימות נתוני פגז | ✅ | mpm/projectile.py:52-63 |
| B1-22c | mpm.projectile.Projectile | אימות נתוני פגז | ✅ | mpm/projectile.py:52-63 |
| B1-22d | mpm.projectile.Projectile | אימות נתוני פגז | ✅ | mpm/projectile.py:52-63 |
| B1-22e | mpm.projectile.Projectile | אימות נתוני פגז | ✅ | mpm/projectile.py:52-63 |
| B1-22f | mpm.projectile.Projectile | אימות נתוני פגז | ✅ | mpm/projectile.py:52-63 |
| B1-22g | mpm.projectile.Projectile | אימות נתוני פגז | ✅ | mpm/projectile.py:52-63 |
| B1-22h | mpm.projectile.Projectile | אימות נתוני פגז | ✅ | mpm/projectile.py:52-63 |
| B1-22i | mpm.projectile.Projectile | אימות נתוני פגז | ✅ | mpm/projectile.py:52-63 |
| B1-22j | mpm.projectile.Projectile | אימות נתוני פגז | ❌ | mpm/projectile.py:52-63 |
| B1-22k | mpm.projectile.Projectile | אימות נתוני פגז | ❌ | mpm/projectile.py:52-63 |
| B1-22l | mpm.engine.simulate | cm_a=0 בסימולציה | ❌ | mpm/engine.py (sg_of, alpha) |
| B1-22m | mpm.projectile.Projectile.coeffs | צמידה לקצוות הטבלה | ✅ | mpm/projectile.py:65-77 |
| B1-22n | mpm.projectile.Projectile.coeffs | mach NaN | ✅ | mpm/projectile.py:68-69 |
| B1-22o | mpm.projectile.Projectile.muzzle_spin | ספין בלוע (דוגמה מספרית) | ✅ | mpm/projectile.py:78-81 |
| B1-23a | mpm.geodesy.inverse | נקודה עם עצמה | ✅ | mpm/geodesy.py:13-14 |
| B1-23b | mpm.geodesy.inverse | הפרש 1e-13° | ✅ | mpm/geodesy.py:13 |
| B1-23c | mpm.geodesy.inverse | כמעט אנטיפודיות | ✅ | mpm/geodesy.py:38-39, 47-55 |
| B1-23d | mpm.geodesy.inverse/direct | Vincenty (דוגמה מספרית) | ✅ | mpm/geodesy.py:11-89 |
| B1-23e | mpm.units.angle_to_rad | 1600 מיל | ✅ | mpm/units.py:26-33 |
| B1-23f | mpm.units.angle_to_rad | יחידה לא מוכרת | ✅ | mpm/units.py:33 |
| B1-31a | rocket_model.simulate | התרוממות (T·sin el מול m0·g0) | ✅ | rocket_model.py:71 |
| B1-31b | rocket_model.simulate | התרוממות (T·sin el מול m0·g0) | ✅ | rocket_model.py:71 |
| B1-31c | rocket_model.simulate | התרוממות (T·sin el מול m0·g0) | ✅ | rocket_model.py:71 |
| B1-31d | rocket_model.simulate | התרוממות (דוגמת 45°) | ✅ | rocket_model.py:71 |
| B1-31e | rocket_model.simulate | אימות פרמטרי רקטה | ❌ | rocket_model.py:45-46, 57; mpm/atmosphere.py:89 |
| B1-31f | rocket_model.simulate | אימות פרמטרי רקטה | ✅ | rocket_model.py:45-46 |
| B1-31g | rocket_model.simulate | אימות פרמטרי רקטה | ✅ | rocket_model.py:45-46 |
| B1-31h | rocket_model.simulate | אימות פרמטרי רקטה | ✅ | rocket_model.py:45-46 |
| B1-31i | rocket_model.simulate | אימות פרמטרי רקטה | ✅ | rocket_model.py:45-46 |
| B1-31j | rocket_model.simulate | אימות פרמטרי רקטה | ✅ | rocket_model.py:45-46 |
| B1-31k | rocket_model.simulate | אימות פרמטרי רקטה | ✅ | rocket_model.py:45-46 |
| B1-31l | rocket_model.simulate | אימות פרמטרי רקטה | ✅ | rocket_model.py:45-46, 57; mpm/atmosphere.py:89 |
| B1-31m | rocket_model.simulate | מסלול רקטה (דוגמה מספרית) | ✅ | rocket_model.py:30-112 |
| B3-28a | web.ballistics | trajectory valid | ✅ | web/api/ballistics.py:110 |
| B3-28b | web.ballistics | trajectory without gun | ✅ | web/api/ballistics.py:124 |
| B3-29-step0 | web.ballistics | table qe_step=0 | ✅ | mpm_api.py:211 |
| B3-29-reversed | web.ballistics | table qe_end<qe_start | ✅ | mpm_api.py:211 |
| B3-29-rows399 | web.ballistics | table row limit (max 400 rows) | ✅ | mpm_api.py:212 |
| B3-29-rows400 | web.ballistics | table row limit (max 400 rows) | ✅ | mpm_api.py:212 |
| B3-29-rows401 | web.ballistics | table row limit (max 400 rows) | ❌ | mpm_api.py:212 |
| B3-29-rows402 | web.ballistics | table row limit (max 400 rows) | ✅ | mpm_api.py:212 |
| B3-30-dt0.02 | web.ballistics | dt abuse (DoS) | ✅ | mpm/engine.py:174 |
| B3-30-dt0.0001 | web.ballistics | dt abuse (DoS) | ❌ | mpm/engine.py:174 |
| B3-30-dt-0.02 | web.ballistics | dt abuse (DoS) | ✅ | mpm/engine.py:174 |
| B3-30-dt0 | web.ballistics | dt abuse (DoS) | ❔ | mpm/engine.py:174 |
| B3-30-dtabc | web.ballistics | dt abuse (DoS) | ✅ | mpm/engine.py:174 |
| B3-30-dt0.0001-duration | web.ballistics | dt abuse (DoS) | ❌ | mpm/engine.py:174 |
| B3-31-res0.01 | web.ballistics | terrain_check resolution_m bound | ❌ | mpm_api.py:259 |
| B3-31-res0 | web.ballistics | terrain_check resolution_m bound | ❌ | mpm_api.py:259 |
| B3-31-res-5 | web.ballistics | terrain_check resolution_m bound | ❌ | mpm_api.py:259 |
| B3-31-res75 | web.ballistics | terrain_check resolution_m bound | ✅ | mpm_api.py:259 |
| B3-32 | web.ballistics | live met hour selection | ❌ | web/api/ballistics.py:64 |
| B4-BU-01 | כלי בליסטי — החלפת "יחידות קלט" | המרת יחידות זווית (מיל NATO 6400 ↔ מעלות) | ✅ | MAP.py:7495 |
| B4-BU-02 | כלי בליסטי — החלפת "יחידות קלט" | המרת יחידות זווית (מיל NATO 6400 ↔ מעלות) | ❌ | MAP.py:7495 |
| B4-BU-03 | כלי בליסטי — החלפת "יחידות קלט" | המרת יחידות זווית (מיל NATO 6400 ↔ מעלות) | ❌ | MAP.py:7495 |
| C-MET-01 | פרופיל מטאו לבליסטיקה | פרופיל מלא / חסר | ✅ | weather_server.py:2122-2170 |
| E-09 | Android באמולטור | מסלול בליסטי | ✅ | screens/09 |

## ירי מאזור לאזור (93)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B1-24a | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24b | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24c | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24d | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24e | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24f | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24g | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24h | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24i | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24j | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24k | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24l | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24m | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24n | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24o | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24p | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24q | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24r | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24s | area_fire.parse_request | אימות בקשה | ✅ | area_fire.py:65-76, 118-166 |
| B1-24t | area_fire.parse_request | seed לא מספרי | ❌ | area_fire.py:154 |
| B1-24u | area_fire.parse_request | צמידת dt | ✅ | area_fire.py:150 |
| B1-24v | area_fire.parse_request | groups ריק | ❔ | area_fire.py:128 |
| B1-24w | area_fire.parse_request | min_range_m שלילי | ✅ | area_fire.py:137-141 |
| B1-25a | area_fire.grid_points | רשת נקודות באזור | ✅ | area_fire.py:97-115 |
| B1-25b | area_fire.grid_points | רשת נקודות באזור | ✅ | area_fire.py:97-115 |
| B1-25c | area_fire.grid_points | רשת נקודות באזור | ✅ | area_fire.py:97-115 |
| B1-25d | area_fire.grid_points | רשת נקודות באזור | ✅ | area_fire.py:97-115 |
| B1-25e | area_fire.grid_points | רשת נקודות באזור | ✅ | area_fire.py:97-115 |
| B1-26a | area_fire._invert | out_of_range (טווח מחוץ לענף) | ✅ | area_fire.py:209-215 |
| B1-26b | area_fire._invert | out_of_range (טווח מחוץ לענף) | ✅ | area_fire.py:209-215 |
| B1-26c | area_fire._invert | out_of_range (טווח מחוץ לענף) | ✅ | area_fire.py:209-215 |
| B1-26d | area_fire._invert | out_of_range (טווח מחוץ לענף) | ✅ | area_fire.py:209-215 |
| B1-26e | area_fire._invert | out_of_range (טווח מחוץ לענף) | ✅ | area_fire.py:209-215 |
| B1-26f | area_fire._invert | out_of_range (טווח מחוץ לענף) | ✅ | area_fire.py:209-215 |
| B1-26g | area_fire._invert | out_of_range (טווח מחוץ לענף) | ✅ | area_fire.py:209-215 |
| B1-26h | area_fire._invert | out_of_range (טווח מחוץ לענף) | ✅ | area_fire.py:209-215 |
| B1-27a | area_fire._in_sector | גזרה (כולל קצוות) | ✅ | area_fire.py:625-631 |
| B1-27b | area_fire._in_sector | גזרה (כולל קצוות) | ✅ | area_fire.py:625-631 |
| B1-27c | area_fire._in_sector | גזרה (כולל קצוות) | ✅ | area_fire.py:625-631 |
| B1-27d | area_fire._in_sector | גזרה (כולל קצוות) | ✅ | area_fire.py:625-631 |
| B1-27e | area_fire._in_sector | גזרה (כולל קצוות) | ✅ | area_fire.py:625-631 |
| B1-27f | area_fire._in_sector | גזרה (כולל קצוות) | ✅ | area_fire.py:625-631 |
| B1-27g | area_fire._in_sector | גזרה (כולל קצוות) | ✅ | area_fire.py:625-631 |
| B1-27h | area_fire._in_sector | גזרה (כולל קצוות) | ✅ | area_fire.py:625-631 |
| B1-27i | area_fire._in_sector | גזרה (כולל קצוות) | ✅ | area_fire.py:625-631 |
| B1-28a | area_fire.run | מסלול אפשרי (דוגמה מספרית) | ✅ | area_fire.py:327-564 |
| B1-28am | area_fire.run | פסילה min_range | ✅ | area_fire.py:472-473 |
| B1-28bm | area_fire.run | פסילה min_range | ✅ | area_fire.py:472-473 |
| B1-28cm | area_fire.run | פסילה min_range | ✅ | area_fire.py:472-473 |
| B1-28at | area_fire.run | פסילה max_tof | ✅ | area_fire.py:474-475 |
| B1-28bt | area_fire.run | פסילה max_tof | ✅ | area_fire.py:474-475 |
| B1-28ct | area_fire.run | פסילה max_tof | ✅ | area_fire.py:474-475 |
| B1-28aq | area_fire.run | פסילה qe_limits (qe_max) | ✅ | area_fire.py:470-471 |
| B1-28bq | area_fire.run | פסילה qe_limits (qe_max) | ✅ | area_fire.py:470-471 |
| B1-28cq | area_fire.run | פסילה qe_limits (qe_max) | ✅ | area_fire.py:470-471 |
| B1-28an | area_fire.run | פסילה qe_limits (qe_min) | ✅ | area_fire.py:470-471 |
| B1-28bn | area_fire.run | פסילה qe_limits (qe_min) | ✅ | area_fire.py:470-471 |
| B1-28cn | area_fire.run | פסילה qe_limits (qe_min) | ✅ | area_fire.py:470-471 |
| B1-28d | area_fire.run | qe_max במעלות | ✅ | area_fire.py:131-136 |
| B1-28as | area_fire.run | פסילה terrain (מרווח רכס) | ✅ | area_fire.py:510-520 |
| B1-28bs | area_fire.run | פסילה terrain (מרווח רכס) | ✅ | area_fire.py:510-520 |
| B1-28cs | area_fire.run | פסילה terrain (מרווח רכס) | ✅ | area_fire.py:510-520 |
| B1-28e | area_fire.run | פסילה out_of_range | ✅ | area_fire.py:465-467 |
| B1-28f | area_fire.run | סדר פסילות | ✅ | area_fire.py:470-476 |
| B1-28g | area_fire.run | שטח חסר בבדיקת רכס (D-M7) | ❌ | area_fire.py:506-508 |
| B1-29a | area_fire.visibility | ירוק/אדום (שוויון לאופק) | ✅ | area_fire.py:715 |
| B1-29b | area_fire.visibility | ירוק/אדום (שוויון לאופק) | ✅ | area_fire.py:715 |
| B1-29c | area_fire.visibility | ירוק/אדום (שוויון לאופק) | ✅ | area_fire.py:715 |
| B1-29d | area_fire.visibility | טווח המכ"ם (d ≤ r_max) | ✅ | area_fire.py:679 |
| B1-29e | area_fire.visibility | טווח המכ"ם (d ≤ r_max) | ✅ | area_fire.py:679 |
| B1-29f | area_fire.visibility | טווח המכ"ם (d ≤ r_max) | ✅ | area_fire.py:679 |
| B1-29g | area_fire.visibility | נקודה פחות מ-1 מ' מהמכ"ם | ❔ | area_fire.py:679 |
| B1-29h | area_fire.visibility | גזרת המכ"ם | ✅ | area_fire.py:625-631, 679 |
| B1-29i | area_fire.visibility | גזרת המכ"ם | ✅ | area_fire.py:625-631, 679 |
| B1-29j | area_fire.visibility | גזרת המכ"ם | ✅ | area_fire.py:625-631, 679 |
| B1-29k | area_fire.visibility | גזרת המכ"ם | ✅ | area_fire.py:625-631, 679 |
| B1-29l | area_fire.visibility | בלי מכ"מים | ✅ | area_fire.py:659-660 |
| B1-29m | area_fire.visibility | יותר מ-30 מכ"מים | ❌ | area_fire.py:665-666 |
| B1-29n | area_fire.visibility | בדיוק 30 מכ"מים | ✅ | area_fire.py:665 |
| B1-29o | area_fire.visibility | רכס חוסם (ידוע) | ✅ | area_fire.py:700-716 |
| B1-29p | area_fire.visibility | שטח חסר (D-M7) | ❌ | area_fire.py:703-706 |
| B1-30a | area_track.point_code | קוד מצב | ✅ | area_track.py:27-34 |
| B1-30b | area_track.point_code | קוד מצב | ✅ | area_track.py:27-34 |
| B1-30c | area_track.point_code | קוד מצב | ✅ | area_track.py:27-34 |
| B1-30d | area_track.point_code | קוד מצב | ✅ | area_track.py:27-34 |
| B1-30e | area_track.point_code | קוד מצב | ✅ | area_track.py:27-34 |
| B1-30f | area_track.point_code | קוד מצב | ✅ | area_track.py:27-34 |
| B1-30g | area_track.point_code | סטטוס לא מוכר | ❔ | area_track.py:34 |
| B1-30h | area_track (נצפה ≥3) | סף 'נצפה' | ✅ | radar_android.py:442 |
| B1-30i | area_track.track_check | בדיקה מלאה (דוגמה מספרית) | ✅ | area_track.py:51-136 |
| B4-CL-11 | מאזור לאזור — בדיקה מלאה (_afCodeKey) | קוד מצב → מפתח צבע | ✅ | MAP.py:6578 |
| B4-CL-12 | מאזור לאזור — בדיקה מלאה (_afCodeKey) | קוד מצב → מפתח צבע | ✅ | MAP.py:6578 |
| B4-CL-13 | מאזור לאזור — בדיקה מלאה (_afCodeKey) | קוד מצב → מפתח צבע | ❌ | MAP.py:6578 |

## מעקב מכ"ם והערכת מסלול (88)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B1-07a | radar_track.evaluate_points | out_of_range | ✅ | radar_track.py:320 |
| B1-07b | radar_track.evaluate_points | out_of_range | ✅ | radar_track.py:320 |
| B1-07c | radar_track.evaluate_points | out_of_range | ✅ | radar_track.py:320 |
| B1-08a | radar_track.evaluate_points | blocked/min_range | ✅ | radar_track.py:322 |
| B1-08b | radar_track.evaluate_points | blocked/min_range | ✅ | radar_track.py:322 |
| B1-08c | radar_track.evaluate_points | blocked/min_range | ✅ | radar_track.py:322 |
| B1-08d | radar_track.evaluate_points | min_range מול range (חפיפה) | ✅ | radar_track.py:320-322 |
| B1-09a | radar_track.evaluate_points | blocked/elevation (גבול עליון) | ✅ | radar_track.py:330 |
| B1-09b | radar_track.evaluate_points | blocked/elevation (גבול עליון) | ✅ | radar_track.py:330 |
| B1-09c | radar_track.evaluate_points | blocked/elevation (גבול עליון) | ✅ | radar_track.py:330 |
| B1-09d | radar_track.evaluate_points | blocked/elevation (גבול תחתון) | ✅ | radar_track.py:330 |
| B1-09e | radar_track.evaluate_points | blocked/elevation (גבול תחתון) | ✅ | radar_track.py:330 |
| B1-09f | radar_track.evaluate_points | blocked/elevation (גבול תחתון) | ✅ | radar_track.py:330 |
| B1-10a | radar_track.evaluate_points | blocked/radar_range | ✅ | radar_track.py:351 |
| B1-10b | radar_track.evaluate_points | blocked/radar_range | ✅ | radar_track.py:351 |
| B1-10c | radar_track.evaluate_points | blocked/radar_range | ✅ | radar_track.py:351 |
| B1-10d | radar_track.evaluate_points | blocked/rain | ✅ | radar_track.py:347, 353 |
| B1-10e | radar_track.evaluate_points | blocked/rain | ✅ | radar_track.py:347, 353 |
| B1-10f | radar_track.evaluate_points | blocked/rain | ✅ | radar_track.py:347, 353 |
| B1-10g | radar_track.evaluate_points | blocked/sector | ✅ | radar_track.py:349; radar_physics.py:109 |
| B1-10h | radar_track.evaluate_points | blocked/sector | ✅ | radar_track.py:349; radar_physics.py:109 |
| B1-10i | radar_track.evaluate_points | blocked/sector | ✅ | radar_track.py:349; radar_physics.py:109 |
| B1-10j | radar_track.evaluate_points | blocked/terrain | ✅ | radar_track.py:328 |
| B1-10k | radar_track.evaluate_points | blocked/terrain | ✅ | radar_track.py:328 |
| B1-10l | radar_track.evaluate_points | blocked/terrain | ✅ | radar_track.py:328 |
| B1-10m | radar_track.evaluate_points | blocked/terrain (מרווח רכס) | ✅ | radar_track.py:305, 328 |
| B1-10n | radar_track.evaluate_points | doppler_blind | ✅ | radar_track.py:355 |
| B1-10o | radar_track.evaluate_points | detected | ✅ | radar_track.py:319 |
| B1-11a | radar_track.evaluate_points | blocked/terrain (רכס ידוע) | ✅ | radar_track.py:328 |
| B1-11b | radar_track.evaluate_points | שטח חסר (D-M7) | ❌ | radar_track.py:278-279, 328 |
| B1-11c | radar_track.evaluate_points | שטח חסר חלקית (D-M7) | ❌ | radar_track.py:250-252 |
| B1-12a | radar_track.run_track_logic | שבירת מעקב (coast) | ✅ | radar_track.py:527, 538 |
| B1-12b | radar_track.run_track_logic | שבירת מעקב (coast) | ✅ | radar_track.py:527, 538 |
| B1-12c | radar_track.run_track_logic | שבירת מעקב (coast) | ✅ | radar_track.py:527, 538 |
| B1-12d | radar_track.track_states | tracked/coasting/detected_untracked | ✅ | radar_track.py:573-588 |
| B1-12e | radar_track.track_states | coasting בסוף מסלול | ❔ | radar_track.py:582 |
| B1-12f | radar_track.run_track_logic | פתיחת מעקב M מתוך N | ✅ | radar_track.py:525-527 |
| B1-12g | radar_track.run_track_logic | פתיחת מעקב M מתוך N | ✅ | radar_track.py:525-527 |
| B1-13a | radar_track.run_track_logic (tracker) | angular_rate | ✅ | radar_track.py:508 |
| B1-13b | radar_track.run_track_logic (tracker) | angular_rate | ✅ | radar_track.py:508 |
| B1-13c | radar_track.run_track_logic (tracker) | angular_rate | ✅ | radar_track.py:508 |
| B1-14 | radar_track.summarize | coverage_pct (דוגמה מספרית) | ✅ | radar_track.py:374-390 |
| B1-15 | radar_track.rain_specific_attenuation | גשם (דוגמה מספרית) | ✅ | radar_track.py:642-662 |
| B1-16a | radar_track.rain_path_km | אורך מסלול בגשם | ✅ | radar_track.py:665-673 |
| B1-16b | radar_track.rain_path_km | אורך מסלול בגשם | ✅ | radar_track.py:665-673 |
| B1-16c | radar_track.rain_path_km | אורך מסלול בגשם | ✅ | radar_track.py:665-673 |
| B1-16d | radar_track.rain_path_km | אורך מסלול בגשם | ✅ | radar_track.py:665-673 |
| B1-16e | radar_track.rain_path_km | אורך מסלול בגשם | ✅ | radar_track.py:665-673 |
| B1-16f | radar_track.rain_path_km | אורך מסלול בגשם | ✅ | radar_track.py:665-673 |
| B1-16g | radar_track.rain_specific_attenuation | בלי גשם | ✅ | radar_track.py:656 |
| B1-17f | radar_track.aspect_angle_deg | מטרה נייחת | ✅ | radar_track.py:679-680 |
| B1-18 | radar_service.run_check | צינור מלא (דוגמה מספרית) | ✅ | radar_service.py:175-218 |
| B1-40a | /radar_doppler/evaluate_route | out_of_range (D-M6: הסף = range) | ✅ | weather_server.py:1006, 1442-1446 |
| B1-40b | /radar_doppler/evaluate_route | out_of_range (D-M6: הסף = range) | ✅ | weather_server.py:1006, 1442-1446 |
| B1-40c | /radar_doppler/evaluate_route | out_of_range (D-M6: הסף = range) | ❌ | weather_server.py:1006, 1442-1446 |
| B1-40d | /radar_doppler/evaluate_route | out_of_range (D-M6: הסף = range) | ❌ | weather_server.py:1006, 1442-1446 |
| B1-40e | /radar_doppler/evaluate_route | out_of_range (D-M6: הסף = range) | ❌ | weather_server.py:1006, 1442-1446 |
| B1-40f | /radar_doppler/evaluate_route | out_of_range (D-M6: הסף = range) | ✅ | weather_server.py:1006, 1442-1446 |
| B1-40g | /radar_doppler/evaluate_route | out_of_range (D-M6: הסף = range) | ✅ | weather_server.py:1006, 1442-1446 |
| B1-40k | /radar_doppler/evaluate_route | out_of_range (D-M6: הסף = range) | ✅ | weather_server.py:1442-1446 |
| B1-40l | /radar_doppler/evaluate_route | out_of_range (D-M6: הסף = range) | ❌ | weather_server.py:1006, 1442-1446 |
| B1-40m | /radar_doppler/evaluate_route | out_of_range (D-M6: הסף = range) | ✅ | weather_server.py:1006, 1442-1446 |
| B1-40h | /radar_doppler/evaluate_route | סיווג נקודות (דוגמה מספרית) | ✅ | weather_server.py:1572-1582 |
| B1-40i | /radar_doppler/evaluate_route | אין גובה בנקודת המטוס (D-M7) | ❌ | weather_server.py:1528-1534 |
| B1-40j | /radar_doppler/evaluate_route | בלי כיוון ובלי נקודה קודמת | ❔ | weather_server.py:1549-1554 |
| B2-RT-01 | בדיקת מעקב מכ"ם (/radar_track/start) | אורך מסלול | ✅ | weather_server.py:1905 |
| B2-RT-02 | בדיקת מעקב מכ"ם (/radar_track/start) | אורך מסלול | ✅ | weather_server.py:1905 |
| B2-RT-03 | בדיקת מעקב מכ"ם (/radar_track/start) | אורך מסלול | ✅ | weather_server.py:1905 |
| B2-RT-04 | בדיקת מעקב מכ"ם (/radar_track/start) | אורך מסלול | ✅ | weather_server.py:1905 |
| B2-RT-05 | בדיקת מעקב מכ"ם (/radar_track/start) | גובה מעל הקרקע | ✅ | weather_server.py:1905 |
| B2-RT-06 | בדיקת מעקב מכ"ם (/radar_track/start) | גובה מעל הקרקע | ✅ | weather_server.py:1905 |
| B2-RT-07 | בדיקת מעקב מכ"ם (/radar_track/start) | מיקום המכ"ם | ✅ | weather_server.py:1905 |
| B2-RT-08 | בדיקת מעקב מכ"ם (/radar_track/start) | מיקום המכ"ם | ✅ | weather_server.py:1905 |
| B2-RT-09 | בדיקת מעקב מכ"ם (/radar_track/start) | מיקום המכ"ם | ✅ | weather_server.py:1905 |
| B2-RT-10 | בדיקת מעקב מכ"ם (/radar_track/start) | מסלול | ✅ | weather_server.py:1905 |
| B2-RT-11 | השוואת מכ"מים (/radar_track/compare) | אין מכ"מים | ✅ | weather_server.py:1964 |
| B3-14 | web.radar_route_eval | evaluate_route start -> status polling | ❌ | web/api/weather.py:1638 vs web/api/weather.py:1288 |
| B3-15-no_trail | web.radar_route_eval | trail validation | ✅ | web/api/weather.py:1631 |
| B3-15-trail | web.radar_route_eval | trail validation | ✅ | web/api/weather.py:1631 |
| B3-15-trail | web.radar_route_eval | trail validation | ✅ | web/api/weather.py:1631 |
| B4-CL-04 | הערכת מסלול מול מכ"ם (_drawRouteEvalRun) | סטטוס נקודה → צבע | ✅ | MAP.py:3594 |
| B4-CL-05 | הערכת מסלול מול מכ"ם (_drawRouteEvalRun) | שטח בלי נתוני גובה (D-M7) | ❌ | MAP.py:3594 |
| B4-CL-06 | הערכת מסלול מול מכ"ם (_drawRouteEvalRun) | שטח בלי נתוני גובה (D-M7) | ❌ | MAP.py:3594 |
| B4-CL-07 | בדיקת מעקב מכ"ם — צבע נקודה | במעקב מול מזוהה בלבד | ❌ | MAP.py:3783 |
| B4-CL-08 | בדיקת מעקב מכ"ם — צבע נקודה | מצב מעקב → צבע | ✅ | MAP.py:3783 |
| B4-CL-09 | בדיקת מעקב מול הערכת מסלול — טקסט סיבה | עקביות תוויות סיבה | ❌ | MAP.py:3783 מול MAP.py:3606 |
| D-E2E-06 | Desktop מקצה לקצה (map.html מול weather_server) | בדיקת מעקב מכ"ם | ✅ | tests/e2e_all_tools.py |
| E-10 | Android באמולטור | בדיקת מעקב מכ"ם | ✅ | screens/10 |

## הצבת מכ"ם (12)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B1-34a | radar_placement.candidate_grid | מועמדים בתוך המעגל | ✅ | radar_placement.py:27-39 |
| B1-34b | radar_placement.candidate_grid | מועמדים בתוך המעגל | ✅ | radar_placement.py:27-39 |
| B1-34c | radar_placement.candidate_grid | מועמדים בתוך המעגל | ✅ | radar_placement.py:27-39 |
| B1-34d | radar_placement.candidate_grid | מועמדים בתוך המעגל | ✅ | radar_placement.py:27-39 |
| B1-34e | radar_placement.candidate_grid | מועמדים בתוך המעגל | ✅ | radar_placement.py:27-39 |
| B1-34f | radar_placement.candidate_grid | מועמדים בתוך המעגל | ✅ | radar_placement.py:27-39 |
| B1-35a | radar_placement.best_candidates | מיון ושבירת שוויון | ✅ | radar_placement.py:141-144 |
| B1-35b | radar_placement.DemGrid.at | פינה חסרה | ✅ | radar_placement.py:81-88 |
| B1-35c | radar_placement.DemGrid.at | בלי נתונים | ✅ | radar_placement.py:84-85 |
| B1-35d | radar_placement.evaluate_candidate | מועמד בלי גובה | ✅ | radar_placement.py:104-106 |
| B1-35e | radar_placement.score_of | ציון התרעה במצב גילוי | ✅ | radar_placement.py:91-99 |
| D-E2E-07 | Desktop מקצה לקצה (map.html מול weather_server) | מפת חום להצבה | ✅ | tests/e2e_all_tools.py |

## פיזיקת מכ"ם ודופלר (63)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B1-01a | radar_physics._doppler_detectable | doppler_blind (v<MDV) | ✅ | radar_physics.py:80 |
| B1-01b | radar_physics._doppler_detectable | doppler_blind (v<MDV) | ✅ | radar_physics.py:80 |
| B1-01c | radar_physics._doppler_detectable | doppler_blind (v<MDV) | ✅ | radar_physics.py:80 |
| B1-02a | radar_physics._doppler_detectable | doppler_blind (חור סביב v_b) | ✅ | radar_physics.py:85-87 |
| B1-02b | radar_physics._doppler_detectable | doppler_blind (חור סביב v_b) | ✅ | radar_physics.py:85-87 |
| B1-02c | radar_physics._doppler_detectable | doppler_blind (חור סביב v_b) | ✅ | radar_physics.py:85-87 |
| B1-02d | radar_physics._doppler_detectable | doppler_blind (חור סביב v_b, צד תחתון) | ✅ | radar_physics.py:85-87 |
| B1-02e | radar_physics._doppler_detectable | doppler_blind (חור סביב v_b, צד תחתון) | ✅ | radar_physics.py:85-87 |
| B1-02f | radar_physics._doppler_detectable | doppler_blind (חור סביב v_b, צד תחתון) | ✅ | radar_physics.py:85-87 |
| B1-02g | radar_physics._doppler_detectable | doppler (דוגמה מספרית) | ✅ | radar_physics.py:75-88 |
| B1-02h | radar_physics._doppler_detectable | doppler (MDV=0) | ✅ | radar_physics.py:86 |
| B1-03a | radar_physics._scan_loss_factor | blocked/sector | ✅ | radar_physics.py:109-111 |
| B1-03b | radar_physics._scan_loss_factor | blocked/sector | ✅ | radar_physics.py:109-111 |
| B1-03c | radar_physics._scan_loss_factor | blocked/sector | ✅ | radar_physics.py:109-111 |
| B1-03d | radar_physics._scan_loss_factor | scan loss (דוגמה מספרית) | ✅ | radar_physics.py:111 |
| B1-04a | radar_physics._scan_loss_factor | blocked/sector (max_scan>90) | ✅ | radar_physics.py:43, 109-111 |
| B1-04b | radar_physics._scan_loss_factor | blocked/sector (max_scan>90) | ✅ | radar_physics.py:43, 109-111 |
| B1-04c | radar_physics._scan_loss_factor | blocked/sector (max_scan>90) | ❌ | radar_physics.py:43, 109-111 |
| B1-04d | radar_physics._scan_loss_factor | blocked/sector (max_scan>90) | ❌ | radar_physics.py:43, 109-111 |
| B1-05a | radar_physics._radar_max_range_m | תקרת מכ"ם (דוגמה מספרית) | ✅ | radar_physics.py:46-60 |
| B1-05b | radar_physics._radar_max_range_m | תקרת מכ"ם (TPQ-50) | ✅ | radar_physics.py:46-60 |
| B1-05c | radar_physics._max_unambiguous_range_m | טווח חד-משמעי | ✅ | radar_physics.py:91-94 |
| B1-05d | radar_physics._lobing_factor | ריבוד θ=0 | ✅ | radar_physics.py:63-72 |
| B1-06a | radar_physics._parse_radar_common_params | צמידת range_km | ✅ | radar_physics.py:114-166 |
| B1-06b | radar_physics._parse_radar_common_params | צמידת range_km | ✅ | radar_physics.py:114-166 |
| B1-06c | radar_physics._parse_radar_common_params | צמידת range_km | ✅ | radar_physics.py:114-166 |
| B1-06d | radar_physics._parse_radar_common_params | צמידת range_km | ✅ | radar_physics.py:114-166 |
| B1-06e | radar_physics._parse_radar_common_params | צמידת range_km | ✅ | radar_physics.py:114-166 |
| B1-06f | radar_physics._parse_radar_common_params | צמידת range_km | ✅ | radar_physics.py:114-166 |
| B1-06g | radar_physics._parse_radar_common_params | צמידת range_km | ✅ | radar_physics.py:114-166 |
| B1-06h | radar_physics._parse_radar_common_params | צמידת min_range_km | ✅ | radar_physics.py:114-166 |
| B1-06i | radar_physics._parse_radar_common_params | צמידת max_scan_deg | ✅ | radar_physics.py:114-166 |
| B1-06j | radar_physics._parse_radar_common_params | צמידת max_scan_deg | ✅ | radar_physics.py:114-166 |
| B1-06k | radar_physics._parse_radar_common_params | צמידת mdv_kt | ✅ | radar_physics.py:114-166 |
| B1-06l | radar_physics._parse_radar_common_params | צמידת target_heading_deg | ✅ | radar_physics.py:114-166 |
| B1-06m | radar_physics._parse_radar_common_params | צמידת h_antenna | ❌ | radar_physics.py:129 |
| B1-06n | radar_physics._parse_radar_common_params | reflectivity לא מוכר | ❔ | radar_physics.py:147-149 |
| B1-06o | radar_physics._parse_radar_common_params | antenna_type לא מוכר | ❔ | radar_physics.py:151-153 |
| B1-39a | /radar_doppler | רכס בתוך האזור המת | ❌ | weather_server.py:1083, 1175 |
| B1-39b | /radar_doppler | רכס בתוך האזור המת | ✅ | weather_server.py:1083, 1175 |
| B1-39c | /radar_doppler | תקרת מכ"ם (rng ≤ ceiling) | ✅ | weather_server.py:1171-1175 |
| B1-39d | /radar_doppler | תקרת מכ"ם (rng ≤ ceiling) | ✅ | weather_server.py:1171-1175 |
| B1-39e | /radar_doppler | תקרת מכ"ם (rng ≤ ceiling) | ✅ | weather_server.py:1171-1175 |
| B1-39f | /radar_doppler | doppler_ok לפי כיוון (דוגמה מספרית) | ✅ | weather_server.py:1104-1108 |
| B3-05r | web.radar_doppler_job | valid doppler chunked job | ✅ | web/api/weather.py:1225 |
| B3-05r-enum | web.radar_doppler_job | unknown reflectivity / antenna_type | ❔ | web/api/weather.py:1205 |
| B4-CL-10 | סריקת מכ"ם דופלר (_drawRadarScanRun) | קרן → צבע | ✅ | MAP.py:5103 |
| B4-TH-01 | גבהי בחינה בכלי הדופלר (_radarTargetHeights) | רשימת גבהים — פורמט/כמות | ✅ | MAP.py:3401 |
| B4-TH-02 | גבהי בחינה בכלי הדופלר (_radarTargetHeights) | רשימת גבהים — פורמט/כמות | ✅ | MAP.py:3401 |
| B4-TH-03 | גבהי בחינה בכלי הדופלר (_radarTargetHeights) | רשימת גבהים — פורמט/כמות | ✅ | MAP.py:3401 |
| B4-TH-04 | גבהי בחינה בכלי הדופלר (_radarTargetHeights) | רשימת גבהים — פורמט/כמות | ✅ | MAP.py:3401 |
| B4-TH-05 | גבהי בחינה בכלי הדופלר (_radarTargetHeights) | רשימת גבהים — פורמט/כמות | ✅ | MAP.py:3401 |
| B4-TH-06 | גבהי בחינה בכלי הדופלר (_radarTargetHeights) | רשימת גבהים — פורמט/כמות | ✅ | MAP.py:3401 |
| B4-TH-07 | גבהי בחינה בכלי הדופלר (_radarTargetHeights) | רשימת גבהים — פורמט/כמות | ❌ | MAP.py:3401 |
| B4-TH-08 | גבהי בחינה בכלי הדופלר (_radarTargetHeights) | רשימת גבהים — פורמט/כמות | ❔ | MAP.py:3401 |
| B4-TH-09 | גבהי בחינה בכלי הדופלר (_radarTargetHeights) | רשימת גבהים — פורמט/כמות | ❔ | MAP.py:3401 |
| B4-HM-01 | המרת גובה בחינה (_rsHeightM) | יחידות גובה | ✅ | MAP.py:593 |
| B4-HM-02 | המרת גובה בחינה (_rsHeightM) | יחידות גובה | ✅ | MAP.py:593 |
| B4-HM-03 | המרת גובה בחינה (_rsHeightM) | יחידות גובה | ✅ | MAP.py:593 |
| B4-HM-04 | המרת גובה בחינה (_rsHeightM) | יחידות גובה | ✅ | MAP.py:593 |
| B4-HM-05 | המרת גובה בחינה (_rsHeightM) | יחידות גובה | ❔ | MAP.py:593 |
| D-E2E-05 | Desktop מקצה לקצה (map.html מול weather_server) | תצפית דופלר | ✅ | tests/e2e_all_tools.py |
| E-07 | Android באמולטור | כלי דופלר | ✅ | screens/07 |

## קו ראייה ורדיוס ראייה (75)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B1-36a | weather_server._horizon_ratchet | קו ראייה: גלוי/חסום (שוויון לאופק) | ✅ | weather_server.py:459 |
| B1-36b | weather_server._horizon_ratchet | קו ראייה: גלוי/חסום (שוויון לאופק) | ✅ | weather_server.py:459 |
| B1-36c | weather_server._horizon_ratchet | קו ראייה: גלוי/חסום (שוויון לאופק) | ✅ | weather_server.py:459 |
| B1-36d | weather_server._horizon_ratchet | מרווח רכס | ✅ | weather_server.py:459 |
| B1-36e | weather_server._horizon_ratchet | שדה ראייה אנכי (קצוות) | ✅ | weather_server.py:460-463 |
| B1-36f | weather_server._horizon_ratchet | שדה ראייה אנכי (קצוות) | ✅ | weather_server.py:460-463 |
| B1-36g | weather_server._horizon_ratchet | שדה ראייה אנכי (קצוות) | ✅ | weather_server.py:460-463 |
| B1-36h | weather_server._horizon_ratchet | שדה ראייה אנכי (קצוות) | ✅ | weather_server.py:460-463 |
| B1-36i | weather_server._horizon_ratchet | קו ראייה (דוגמה מספרית) | ✅ | weather_server.py:431-468 |
| B1-37a | /los | קו ראייה (דוגמה מספרית) | ✅ | weather_server.py:533-646 |
| B1-37b | /los | חסום ע"י רכס | ✅ | weather_server.py:610-612 |
| B1-37h | /los | חסום ע"י רכס (רכס בין דגימות) | ❌ | weather_server.py:568-572 |
| B1-37c | /los | יעד MSL מתחת לקרקע | ✅ | weather_server.py:609-610 |
| B1-37d | /los מול Dart | מספר דגימות לאורך קו הראייה | ❌ | weather_server.py:572-573; maps-gui-android-src/lib/services/api_service.dart:455 |
| B1-37j | /los מול Dart | מספר דגימות לאורך קו הראייה | ✅ | weather_server.py:572-573; maps-gui-android-src/lib/services/api_service.dart:455 |
| B1-37k | /los מול Dart | מספר דגימות לאורך קו הראייה | ✅ | weather_server.py:572-573; maps-gui-android-src/lib/services/api_service.dart:455 |
| B1-37i | /los | מספר דגימות בפועל (10.0005 ק"מ) | ✅ | weather_server.py:572-573 |
| B1-37e | /los | מרחק מעל 500 ק"מ | ❌ | weather_server.py:571-579 |
| B1-37f | /los | פרמטרים חסרים | ✅ | weather_server.py:539-545 |
| B1-37g | /los | גובה חסר בדגימת ביניים (D-M7) | ❌ | weather_server.py:599-618 |
| B1-38a | /los_radial | ברירות מחדל (range=min_range=5) | ❔ | weather_server.py:673, 731, 837 |
| B1-38b | /los_radial | קרן חסומה מול פנויה | ✅ | weather_server.py:798 |
| B1-38c | /los_radial | קרן בלי גבהים (D-M7) | ❌ | weather_server.py:757-762 |
| B2-LOS-01 | קו ראייה (/los) | פרמטר חסר | ✅ | weather_server.py:534 |
| B2-LOS-02 | קו ראייה (/los) | פורמט שגוי | ✅ | weather_server.py:534 |
| B2-LOS-03 | קו ראייה (/los) | NaN | ❌ | weather_server.py:572 |
| B2-LOS-04 | קו ראייה (/los) | אינסוף | ❌ | weather_server.py:572 |
| B2-LOS-05 | קו ראייה (/los) | מחוץ לטווח | ❌ | weather_server.py:540-543 |
| B2-LOS-06 | קו ראייה (/los) | גובה לא סופי | ✅ | weather_server.py:534 |
| B2-LOS-07 | קו ראייה (/los) | מרווח רכס | ✅ | weather_server.py:534 |
| B2-LOS-08 | קו ראייה (/los) | מרווח רכס | ✅ | weather_server.py:534 |
| B2-LOS-09 | קו ראייה (/los) | יעד מתחת לקרקע (MSL) | ✅ | weather_server.py:534 |
| B2-LOS-10 | קו ראייה (/los) | מכסה | ✅ | weather_server.py:534 |
| B3-05 | web.radial_job | valid chunked job | ✅ | web/api/weather.py:730 |
| B3-06-0.5 | web.radial_job | range_km clamp [0.5,300] | ✅ | web/api/weather.py:745 |
| B3-06-0.49 | web.radial_job | range_km clamp [0.5,300] | ✅ | web/api/weather.py:745 |
| B3-06-0.51 | web.radial_job | range_km clamp [0.5,300] | ✅ | web/api/weather.py:745 |
| B3-06-300 | web.radial_job | range_km clamp [0.5,300] | ✅ | web/api/weather.py:745 |
| B3-06-300.1 | web.radial_job | range_km clamp [0.5,300] | ✅ | web/api/weather.py:745 |
| B3-07-step-2.9 | web.radial_job | angle_step_deg clamp [3,45] | ✅ | web/api/weather.py:757 |
| B3-07-step-3 | web.radial_job | angle_step_deg clamp [3,45] | ✅ | web/api/weather.py:757 |
| B3-07-step-45 | web.radial_job | angle_step_deg clamp [3,45] | ✅ | web/api/weather.py:757 |
| B3-07-step-45.1 | web.radial_job | angle_step_deg clamp [3,45] | ✅ | web/api/weather.py:757 |
| B3-07-ridge--1 | web.radial_job | ridge_margin_deg clamp [0,10] | ✅ | web/api/weather.py:763 |
| B3-07-ridge-0 | web.radial_job | ridge_margin_deg clamp [0,10] | ✅ | web/api/weather.py:763 |
| B3-07-ridge-10 | web.radial_job | ridge_margin_deg clamp [0,10] | ✅ | web/api/weather.py:763 |
| B3-07-ridge-10.1 | web.radial_job | ridge_margin_deg clamp [0,10] | ✅ | web/api/weather.py:763 |
| B3-08-missing | web.radial_job | lat/lon validation | ✅ | web/api/weather.py:736 |
| B3-08-lat=abc | web.radial_job | lat/lon validation | ✅ | web/api/weather.py:736 |
| B3-08-lat=999 | web.radial_job | lat/lon validation | ❌ | web/api/weather.py:736 |
| B3-08-lat=nan | web.radial_job | lat/lon validation | ❌ | web/api/weather.py:736 |
| B3-09-range_km | web.radial_job | NaN numeric param | ❌ | web/api/weather.py:626 |
| B3-09-angle_step_deg | web.radial_job | NaN numeric param | ❌ | web/api/weather.py:621 |
| B3-10 | web.radial_job | defaults only (no range/min_range) | ❌ | web/api/weather.py:751 |
| B3-11a | web.radial_job | no Redis configured: start | ✅ | web/lib/job_store.py:34 |
| B3-11b | web.radial_job | no Redis: external calls before 503 | ❌ | web/api/weather.py:818 |
| B3-11c | web.radial_job | no Redis: cancel | ✅ | web/api/weather.py:852 |
| B3-11d | web.radial_job | no Redis: status | ✅ | web/api/weather.py:829 |
| B3-12a | web.radial_job | status unknown job_id | ✅ | web/api/weather.py:838 |
| B3-12b | web.radial_job | status without job_id | ✅ | web/api/weather.py:829 |
| B3-13 | web.radial_job | Open-Meteo 429 in 2nd batch | ✅ | web/api/weather.py:652 |
| B4-CL-01 | קו ראייה — צביעה על המפה (_drawLosOnMap) | LOS גלוי/חסום | ✅ | MAP.py:2468 |
| B4-CL-02 | קו ראייה — צביעה על המפה (_drawLosOnMap) | LOS גלוי/חסום | ❌ | MAP.py:2468 |
| B4-CL-03 | קו ראייה — צביעה על המפה (_drawLosOnMap) | LOS גלוי/חסום | ✅ | MAP.py:2468 |
| B4-LL-01 | מגבלות מכ"ם לצמד קו ראייה (_rsLosLimitsText) | טווח / טווח מינימלי / שדה אנכי | ✅ | MAP.py:4834 |
| B4-LL-02 | מגבלות מכ"ם לצמד קו ראייה (_rsLosLimitsText) | טווח / טווח מינימלי / שדה אנכי | ✅ | MAP.py:4834 |
| B4-LL-03 | מגבלות מכ"ם לצמד קו ראייה (_rsLosLimitsText) | טווח / טווח מינימלי / שדה אנכי | ✅ | MAP.py:4834 |
| B4-LL-04 | מגבלות מכ"ם לצמד קו ראייה (_rsLosLimitsText) | טווח / טווח מינימלי / שדה אנכי | ✅ | MAP.py:4834 |
| B4-LL-05 | מגבלות מכ"ם לצמד קו ראייה (_rsLosLimitsText) | טווח / טווח מינימלי / שדה אנכי | ✅ | MAP.py:4834 |
| B4-LL-06 | מגבלות מכ"ם לצמד קו ראייה (_rsLosLimitsText) | טווח / טווח מינימלי / שדה אנכי | ✅ | MAP.py:4834 |
| D-E2E-02 | Desktop מקצה לקצה (map.html מול weather_server) | קו ראייה: גלוי | ✅ | tests/e2e_all_tools.py |
| D-E2E-03 | Desktop מקצה לקצה (map.html מול weather_server) | קו ראייה: חסום | ✅ | tests/e2e_all_tools.py |
| D-E2E-04 | Desktop מקצה לקצה (map.html מול weather_server) | רדיוס ראייה | ✅ | tests/e2e_all_tools.py |
| E-06 | Android באמולטור | כלי רדיוס ראייה | ✅ | screens/06 |
| E-14 | Android באמולטור | רדיוס ראייה: ברירות מחדל | ❌ | maps-gui-android-src/lib/state/map_state.dart:574-575 |

## גבהים ונתוני שטח (35)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B1-32a | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32b | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32c | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32d | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32e | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32f | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32g | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32h | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32i | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32j | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32k | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32l | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32m | srtm_dem.elevation | גובה SRTM | ✅ | srtm_dem.py:173-193 |
| B1-32n | srtm_dem.elevation | קובץ פגום נמחק | ✅ | srtm_dem.py:121-124 |
| B1-32o | srtm_dem.tile_status | שם משבצת | ✅ | srtm_dem.py:138-149 |
| B1-32p | srtm_dem.lookup | SRTM כבוי | ✅ | srtm_dem.py:40-41, 196-198 |
| B1-33a | elev_cache.ElevCache | None לא נשמר | ✅ | elev_cache.py:100-101 |
| B1-33b | elev_cache.ElevCache | ערך חוזר | ✅ | elev_cache.py:76-98 |
| B1-33c | elev_cache.ElevCache | count | ✅ | elev_cache.py:115-124 |
| B1-33d | elev_cache._key | עיגול מפתח ל-6 ספרות | ✅ | elev_cache.py:36-37 |
| B1-33e | elev_cache.ElevCache | תקרת זיכרון | ✅ | elev_cache.py:105-106 |
| B2-EL-01 | גבהים (/elevation) | גוף ריק | ✅ | weather_server.py:204 |
| B2-EL-02 | גבהים (/elevation) | רשימה ריקה | ✅ | weather_server.py:204 |
| B2-EL-03 | גבהים (/elevation) | כמות נקודות | ✅ | weather_server.py:204 |
| B2-EL-04 | גבהים (/elevation) | כמות נקודות | ✅ | weather_server.py:204 |
| B2-EL-05 | גבהים (/elevation) | נקודה חסרה שדה | ❌ | weather_server.py:226 |
| B2-EL-06 | גבהים (/elevation) | ערך לא מספרי | ❌ | weather_server.py:244-246 |
| B2-EL-07 | גבהים (/elevation) | locations לא רשימה | ❌ | weather_server.py:216,226 |
| B2-EL-08 | גבהים (/elevation) | מכסה | ✅ | weather_server.py:204 |
| C-EL-01 | גובה קרקע מ-Open-Meteo | ערך גובה (כולל שלילי) | ✅ | weather_server.py:494-520 |
| C-EL-02 | גובה קרקע מ-Open-Meteo | ערך גובה (כולל שלילי) | ✅ | weather_server.py:494-520 |
| C-EL-03 | גובה קרקע מ-Open-Meteo | ערך גובה (כולל שלילי) | ❔ | weather_server.py:494-520 |
| C-EL-04 | גובה קרקע מ-Open-Meteo | ערך גובה (כולל שלילי) | ✅ | weather_server.py:494-520 |
| C-EL-05 | גובה קרקע מ-Open-Meteo | ערך גובה (כולל שלילי) | ✅ | weather_server.py:494-520 |
| C-EL-06 | גובה קרקע מ-Open-Meteo | ערך גובה (כולל שלילי) | ✅ | weather_server.py:494-520 |

## מכ"מים מוצבים ועמדות שמורות (63)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B2-ST-01 | עמדות שמורות (/stations/*) | אורך שם | ✅ | weather_server.py:2066 |
| B2-ST-02 | עמדות שמורות (/stations/*) | אורך שם | ✅ | weather_server.py:2066 |
| B2-ST-03 | עמדות שמורות (/stations/*) | אורך שם | ✅ | weather_server.py:2066 |
| B2-ST-04 | עמדות שמורות (/stations/*) | אורך שם | ✅ | weather_server.py:2066 |
| B2-ST-05 | עמדות שמורות (/stations/*) | גודל params | ✅ | weather_server.py:2066 |
| B2-ST-06 | עמדות שמורות (/stations/*) | גודל params | ✅ | weather_server.py:2066 |
| B2-ST-07 | עמדות שמורות (/stations/*) | גודל params | ❌ | weather_server.py:2080 |
| B2-ST-08 | עמדות שמורות (/stations/*) | כלי | ✅ | weather_server.py:2066 |
| B2-ST-09 | עמדות שמורות (/stations/*) | כלי | ✅ | weather_server.py:2066 |
| B2-ST-10 | עמדות שמורות (/stations/*) | כלי | ✅ | weather_server.py:2066 |
| B2-ST-11 | עמדות שמורות (/stations/*) | שם | ✅ | weather_server.py:2066 |
| B2-ST-12 | עמדות שמורות (/stations/*) | שם | ✅ | weather_server.py:2066 |
| B2-ST-13 | עמדות שמורות (/stations/*) | שם | ❌ | weather_server.py:2070 |
| B2-ST-14 | עמדות שמורות (/stations/*) | params | ✅ | weather_server.py:2066 |
| B2-ST-15 | עמדות שמורות (/stations/*) | params | ✅ | weather_server.py:2066 |
| B2-ST-16 | עמדות שמורות (/stations/*) | גוף | ✅ | weather_server.py:2066 |
| B2-ST-17 | עמדות שמורות (/stations/*) | גוף | ❌ | weather_server.py:2068-2069 |
| B2-ST-18 | עמדות שמורות (/stations/*) | גוף | ✅ | weather_server.py:2066 |
| B2-ST-19 | עמדות שמורות (/stations/*) | גוף | ✅ | weather_server.py:2066 |
| B2-ST-20 | עמדות שמורות (/stations/*) | כפילות | ✅ | weather_server.py:2066 |
| B2-ST-21 | עמדות שמורות (/stations/*) | כפילות | ✅ | weather_server.py:2066 |
| B2-ST-22 | עמדות שמורות (/stations/*) | כפילות | ✅ | weather_server.py:2066 |
| B2-ST-23 | עמדות שמורות (/stations/*) | מחיקה | ❌ | weather_server.py:2098-2105 |
| B2-ST-24 | עמדות שמורות (/stations/*) | מחיקה | ✅ | weather_server.py:2095 |
| B2-ST-25 | עמדות שמורות (/stations/*) | מחיקה | ✅ | weather_server.py:2095 |
| B2-ST-26 | עמדות שמורות (/stations/*) | מחיקה | ❌ | weather_server.py:2097-2098 |
| B2-ST-27 | עמדות שמורות (/stations/*) | תקרת עמדות לכלי | ✅ | weather_server.py:2066 |
| B2-ST-28 | עמדות שמורות (/stations/*) | תקרת עמדות לכלי | ✅ | weather_server.py:2066 |
| B2-ST-29 | עמדות שמורות (/stations/*) | תקרת עמדות לכלי | ✅ | weather_server.py:2066 |
| B2-ST-30 | עמדות שמורות (/stations/*) | רשימה | ✅ | weather_server.py:2055 |
| B2-ST-31 | עמדות שמורות (/stations/*) | התאוששות מקובץ פגום | ✅ | weather_server.py:2015 |
| B2-ST-32 | עמדות שמורות (/stations/*) | התאוששות מקובץ פגום | ✅ | weather_server.py:2031 |
| B3-02a | web.stations | valid tool list web ⊇ desktop | ❌ | web/api/weather.py:1658 |
| B3-02-radar_sites | web.stations | tool sent by UI | ❌ | web/api/weather.py:1658 |
| B3-02-radar_profile | web.stations | tool sent by UI | ❌ | web/api/weather.py:1658 |
| B3-02-ballistics_areas | web.stations | tool sent by UI | ❌ | web/api/weather.py:1658 |
| B3-16 | web.stations | save/list/delete | ✅ | web/lib/stations_store.py:41 |
| B3-17 | web.stations | duplicate name | ✅ | web/lib/stations_store.py:44 |
| B3-18a | web.stations | cap 20 per tool | ✅ | web/lib/stations_store.py:14 |
| B3-18b | web.stations | cap 20 per tool | ✅ | web/lib/stations_store.py:14 |
| B3-19-tool | web.stations | input validation | ✅ | web/api/weather.py:1682 |
| B3-19-name | web.stations | input validation | ✅ | web/api/weather.py:1682 |
| B3-19-params | web.stations | input validation | ✅ | web/api/weather.py:1682 |
| B3-19-delete | web.stations | input validation | ❌ | web/api/weather.py:1702 |
| B3-19-list-xyz | web.stations | input validation | ✅ | web/api/weather.py:1670 |
| B3-20-params1MB | web.stations | params size (Desktop limit 256KB) | ❌ | web/api/weather.py:1682 |
| B4-RS-01 | מכ"מים מוצבים — שורת מצב (_rsStatusText) | מצב סוג מכ"ם | ✅ | MAP.py:4538 |
| B4-RS-02 | מכ"מים מוצבים — שורת מצב (_rsStatusText) | מצב סוג מכ"ם | ✅ | MAP.py:4538 |
| B4-RS-03 | מכ"מים מוצבים — שורת מצב (_rsStatusText) | מצב סוג מכ"ם | ✅ | MAP.py:4538 |
| B4-RS-04 | מכ"מים מוצבים — שורת מצב (_rsStatusText) | מצב סוג מכ"ם | ❌ | MAP.py:4538 |
| B4-RS-05 | מכ"מים מוצבים — שורת מצב (_rsStatusText) | מצב סוג מכ"ם | ✅ | MAP.py:4538 |
| B4-RS-06 | מכ"מים מוצבים — שורת מצב (_rsStatusText) | מצב סוג מכ"ם | ✅ | MAP.py:4538 |
| B4-RS-07 | מכ"מים מוצבים — שורת מצב (_rsStatusText) | מצב סוג מכ"ם | ✅ | MAP.py:4538 |
| B4-SEC-01 | בדיקת גזרה (_rsInSector/_rsSectorSpan) | אזימוט בגזרה | ✅ | MAP.py:641 |
| B4-SEC-02 | בדיקת גזרה (_rsInSector/_rsSectorSpan) | אזימוט בגזרה | ✅ | MAP.py:641 |
| B4-SEC-03 | בדיקת גזרה (_rsInSector/_rsSectorSpan) | אזימוט בגזרה | ✅ | MAP.py:641 |
| B4-SEC-04 | בדיקת גזרה (_rsInSector/_rsSectorSpan) | אזימוט בגזרה | ✅ | MAP.py:641 |
| B4-SEC-05 | בדיקת גזרה (_rsInSector/_rsSectorSpan) | אזימוט בגזרה | ✅ | MAP.py:641 |
| B4-SEC-06 | בדיקת גזרה (_rsInSector/_rsSectorSpan) | אזימוט בגזרה | ✅ | MAP.py:641 |
| B4-SEC-07 | בדיקת גזרה (_rsInSector/_rsSectorSpan) | אזימוט בגזרה | ✅ | MAP.py:641 |
| B4-SEC-08 | בדיקת גזרה (_rsInSector/_rsSectorSpan) | אזימוט בגזרה | ✅ | MAP.py:641 |
| E-11 | Android באמולטור | בורר המכ"ם | ✅ | screens/11 |
| E-12 | Android באמולטור | מנהל מכ"מים מוצבים | ✅ | screens/12 |

## מזג אוויר וגיאוקוד (46)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B2-GEO-01 | גיאוקוד (/geo_data) | פרמטר חסר | ✅ | geo_server.py:19 |
| B2-TG-01 | רשת טמפרטורות (/temp_grid) | גוף ריק | ✅ | weather_server.py:266 |
| B2-TG-02 | רשת טמפרטורות (/temp_grid) | שדה חסר | ✅ | weather_server.py:266 |
| B2-TG-03 | רשת טמפרטורות (/temp_grid) | אזור הפוך | ✅ | weather_server.py:266 |
| B2-TG-04 | רשת טמפרטורות (/temp_grid) | ערך לא מספרי | ❌ | weather_server.py:280 |
| B2-TG-05 | רשת טמפרטורות (/temp_grid) | שדה פנימי חסר | ❌ | weather_server.py:280 |
| B2-TG-06 | רשת טמפרטורות (/temp_grid) | נקודה אחת | ✅ | weather_server.py:266 |
| B2-TG-07 | רשת טמפרטורות (/temp_grid) | תקרת נקודות | ❌ | weather_server.py:285-306 |
| B2-TG-08 | רשת טמפרטורות (/temp_grid) | תקרת נקודות | ❌ | weather_server.py:285-306 |
| B2-WX-01 | מזג אוויר (/weather) | פרמטר חסר | ✅ | weather_server.py:93 |
| B2-WX-02 | מזג אוויר (/weather) | פרמטר חסר | ✅ | weather_server.py:93 |
| B3-21 | web.geo | missing location | ✅ | web/api/geo.py:35 |
| B3-22-ok | web.geo | Google OK | ✅ | web/api/geo.py:49 |
| B3-22-zero | web.geo | Google ZERO_RESULTS | ✅ | web/api/geo.py:59 |
| B3-22-denied | web.geo | Google REQUEST_DENIED (bad/missing key) | ❌ | web/api/geo.py:59 |
| B3-22-timeout | web.geo | Google timeout | ✅ | web/api/geo.py:61 |
| B3-23-403 | web.geo | API key leak in error response | ❌ | web/api/geo.py:67 |
| B3-23-net | web.geo | API key leak in error response | ❌ | web/api/geo.py:67 |
| B3-24a | web.weather | no params | ✅ | web/api/weather.py:104 |
| B3-24b | web.weather | lat without lon | ✅ | web/api/weather.py:103 |
| B3-24c | web.weather | lat/lon valid (mock OpenWeather) | ✅ | web/api/weather.py:93 |
| B3-23-weather | web.weather | API key leak in error response | ❌ | web/api/weather.py:161 |
| B4-WX-01 | שליפת מזג אוויר בלחיצה על המפה (fetchWeather → displayWeatherOnMap) | טמפרטורה/תצוגת מזג אוויר | ✅ | MAP.py:2327 |
| B4-WX-02 | שליפת מזג אוויר בלחיצה על המפה (fetchWeather → displayWeatherOnMap) | טמפרטורה/תצוגת מזג אוויר | ❌ | MAP.py:2327 |
| B4-WX-03 | שליפת מזג אוויר בלחיצה על המפה (fetchWeather → displayWeatherOnMap) | טמפרטורה/תצוגת מזג אוויר | ✅ | MAP.py:2327 |
| B4-WX-04 | שליפת מזג אוויר בלחיצה על המפה (fetchWeather → displayWeatherOnMap) | טמפרטורה/תצוגת מזג אוויר | ✅ | MAP.py:2327 |
| B4-WX-05 | שליפת מזג אוויר בלחיצה על המפה (fetchWeather → displayWeatherOnMap) | טמפרטורה/תצוגת מזג אוויר | ✅ | MAP.py:2327 |
| B4-WX-06 | שליפת מזג אוויר בלחיצה על המפה (fetchWeather → displayWeatherOnMap) | טמפרטורה/תצוגת מזג אוויר | ❌ | MAP.py:2327 |
| B4-WX-07 | שליפת מזג אוויר בלחיצה על המפה (fetchWeather → displayWeatherOnMap) | טמפרטורה/תצוגת מזג אוויר | ❌ | MAP.py:2327 |
| B4-WX-08 | שליפת מזג אוויר בלחיצה על המפה (fetchWeather → displayWeatherOnMap) | טמפרטורה/תצוגת מזג אוויר | ✅ | MAP.py:2327 |
| B4-PY-DW-01 | הצגת מזג אוויר מ-Python (display_weather_on_map) | תצוגת מזג אוויר — טמפרטורה/תיאור | ✅ | main.py:2333 |
| B4-PY-DW-02 | הצגת מזג אוויר מ-Python (display_weather_on_map) | תצוגת מזג אוויר — טמפרטורה/תיאור | ✅ | main.py:2333 |
| B4-PY-DW-03 | הצגת מזג אוויר מ-Python (display_weather_on_map) | תצוגת מזג אוויר — טמפרטורה/תיאור | ❌ | main.py:2333 |
| B4-PY-DW-04 | הצגת מזג אוויר מ-Python (display_weather_on_map) | תצוגת מזג אוויר — טמפרטורה/תיאור | ❌ | main.py:2333 |
| B4-PY-DW-05 | הצגת מזג אוויר מ-Python (display_weather_on_map) | תצוגת מזג אוויר — טמפרטורה/תיאור | ✅ | main.py:2333 |
| B4-PY-CT-01 | חיפוש מזג אוויר לפי עיר (save_and_send_city) | שם עיר | ✅ | main.py:1868 |
| B4-PY-CT-02 | חיפוש מזג אוויר לפי עיר (save_and_send_city) | שם עיר | ✅ | main.py:1868 |
| B4-PY-CT-03 | חיפוש מזג אוויר לפי עיר — תשובת השרת | קואורדינטות בתשובה | ✅ | main.py:1868 |
| B4-PY-CT-04 | חיפוש מזג אוויר לפי עיר — תשובת השרת | קואורדינטות בתשובה | ❌ | main.py:1868 |
| B4-PY-CT-05 | חיפוש מזג אוויר לפי עיר — תשובת השרת | קואורדינטות בתשובה | ✅ | main.py:1868 |
| B4-PY-CT-06 | חיפוש מזג אוויר לפי עיר — שגיאת שרת | צבע הודעה ביומן | ❌ | main.py:1868 |
| C-GEO-01 | חיפוש אזור (Nominatim) | נמצא עם גבול / נמצא בלי גבול / לא נמצא | ✅ | weather_server.py:26-70 |
| C-GEO-02 | חיפוש אזור (Nominatim) | נמצא עם גבול / נמצא בלי גבול / לא נמצא | ❌ | weather_server.py:26-70 |
| C-GEO-03 | חיפוש אזור (Nominatim) | נמצא עם גבול / נמצא בלי גבול / לא נמצא | ✅ | weather_server.py:26-70 |
| D-E2E-01 | Desktop מקצה לקצה (map.html מול weather_server) | מצב התחלתי ומכ"ם ידני | ✅ | tests/e2e_all_tools.py |
| D-E2E-08 | Desktop מקצה לקצה (map.html מול weather_server) | בידוד ונתוני המשתמש | ✅ | tests/e2e_all_tools.py |

## קלט, תצוגה וניווט ב-Desktop/Android (80)

| מזהה | תהליך | קטגוריה | תוצאה | מקור |
|---|---|---|---|---|
| B1-41 | tests/test_r5_radar_algorithmic.py (golden) | רגרסיה: תרחיש ייחוס של בדיקת המכ"ם | ✅ | tests/test_r5_radar_algorithmic.py:225-240 |
| B4-CR-01 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5503 |
| B4-CR-02 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5503 |
| B4-CR-03 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5503 |
| B4-CR-04 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5503 |
| B4-CR-05 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5603 |
| B4-CR-06 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5549 |
| B4-CR-07 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5549 |
| B4-CR-08 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5576 |
| B4-CR-09 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5576 |
| B4-CR-10 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5576 |
| B4-CR-11 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ❔ | MAP.py:5576 |
| B4-CR-12 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ❔ | MAP.py:5576 |
| B4-CR-13 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ❔ | MAP.py:5576 |
| B4-CR-14 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5576 |
| B4-CR-15 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5576 |
| B4-CR-16 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ❌ | MAP.py:5576 |
| B4-CR-17 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5576 |
| B4-CR-18 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5503 |
| B4-CR-19 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5503 |
| B4-CR-20 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ❌ | MAP.py:5503 |
| B4-CR-21 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5503 |
| B4-CR-22 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ❌ | MAP.py:5549 |
| B4-CR-23 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5603 |
| B4-CR-24 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5603 |
| B4-CR-25 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5603 |
| B4-CR-26 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5603 |
| B4-CR-27 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ❌ | MAP.py:5576 |
| B4-CR-28 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5503 |
| B4-CR-29 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5503 |
| B4-CR-30 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ❌ | MAP.py:5603 |
| B4-CR-31 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5503 |
| B4-CR-32 | פענוח שורת קואורדינטות במסלול מותאם (_parseCustomRouteLine) | קואורדינטות — פורמט/טווח | ✅ | MAP.py:5503 |
| B4-JS-01 | רשימת חישובים ברקע (_jrRow) | סטטוס חישוב → תווית | ✅ | MAP.py:365 |
| B4-JS-02 | רשימת חישובים ברקע (_jrRow) | סטטוס חישוב → תווית | ✅ | MAP.py:365 |
| B4-JS-03 | רשימת חישובים ברקע (_jrRow) | סטטוס חישוב → תווית | ✅ | MAP.py:365 |
| B4-JS-04 | רשימת חישובים ברקע (_jrRow) | סטטוס חישוב → תווית | ✅ | MAP.py:365 |
| B4-JS-05 | רשימת חישובים ברקע (_jrRow) | סטטוס חישוב → תווית | ✅ | MAP.py:365 |
| B4-JS-06 | רשימת חישובים ברקע (_jrRow) | סטטוס חישוב → תווית | ❌ | MAP.py:365 |
| B4-JS-07 | רשימת חישובים ברקע (_jrRow) | סטטוס חישוב → תווית | ❌ | MAP.py:365 |
| B4-JS-08 | רשימת חישובים ברקע (_jrRow) | סטטוס חישוב → תווית | ❔ | MAP.py:365 |
| B4-RST-01 | איפוס מפה (resetMapState ← כפתור "איפוס" ב-main.py) | מה האיפוס מנקה | ✅ | MAP.py:1756 |
| B4-RST-02 | איפוס מפה (resetMapState ← כפתור "איפוס" ב-main.py) | מה האיפוס מנקה | ❌ | MAP.py:1756 |
| B4-RST-03 | איפוס מפה (resetMapState ← כפתור "איפוס" ב-main.py) | מה האיפוס מנקה | ❔ | MAP.py:1756 |
| B4-RST-04 | איפוס מפה (resetMapState ← כפתור "איפוס" ב-main.py) | מה האיפוס מנקה | ❔ | MAP.py:1756 |
| B4-DST-01 | סרגל מדידה (_haversineM) | מרחק | ✅ | MAP.py:1111 |
| B4-DST-02 | סרגל מדידה (_haversineM) | מרחק | ✅ | MAP.py:1111 |
| B4-DST-03 | סרגל מדידה (_fmtDist) | תצוגת מרחק | ✅ | MAP.py:1143 |
| B4-DST-04 | סרגל מדידה (_fmtDist) | תצוגת מרחק | ✅ | MAP.py:1143 |
| B4-DST-05 | סרגל מדידה (_fmtDist) | תצוגת מרחק | ✅ | MAP.py:1143 |
| B4-DST-06 | סרגל מדידה (_fmtDist) | תצוגת מרחק | ✅ | MAP.py:1143 |
| B4-UN-01 | Undo/Redo (_pushUndo) | תקרת מחסנית | ✅ | MAP.py:352 |
| B4-UN-02 | Undo/Redo (_pushUndo/_performUndo) | פעולה חדשה מוחקת Redo | ✅ | MAP.py:352 |
| B4-UN-03 | קיצור Ctrl+Z גלובלי | Undo בזמן הקלדה | ❌ | MAP.py:572 |
| B4-AND-01 | Android parseCoordLine | קואורדינטות — Android | ⏸ | maps-gui-android-src/lib (Dart) |
| B4-PY-ESC-01 | הטמעת טקסט חיצוני ב-JS (_js_str_escape) | מחרוזת בטוחה ל-JS | ✅ | main.py:2304 |
| B4-PY-ESC-02 | הטמעת טקסט חיצוני ב-JS (_js_str_escape) | מחרוזת בטוחה ל-JS | ✅ | main.py:2304 |
| B4-PY-ESC-03 | הטמעת טקסט חיצוני ב-JS (_js_str_escape) | מחרוזת בטוחה ל-JS | ✅ | main.py:2304 |
| B4-PY-ESC-04 | הטמעת טקסט חיצוני ב-JS (_js_str_escape) | מחרוזת בטוחה ל-JS | ✅ | main.py:2304 |
| B4-PY-ESC-05 | הטמעת טקסט חיצוני ב-JS (_js_str_escape) | מחרוזת בטוחה ל-JS | ✅ | main.py:2304 |
| B4-PY-ESC-06 | הטמעת טקסט חיצוני ב-JS (_js_str_escape) | מחרוזת בטוחה ל-JS | ❌ | main.py:2304 |
| B4-PY-ESC-07 | הטמעת טקסט חיצוני ב-JS (_js_str_escape) | מחרוזת בטוחה ל-JS | ❌ | main.py:2304 |
| B4-PY-ESC-08 | הטמעת טקסט חיצוני ב-JS (_js_str_escape) | מחרוזת בטוחה ל-JS | ✅ | main.py:2304 |
| B4-PY-ESC-09 | הטמעת טקסט חיצוני ב-JS (_js_str_escape) | מחרוזת בטוחה ל-JS | ✅ | main.py:2304 |
| B4-PY-SS-01 | שליחת קואורדינטות בכפתור 'שלח' (save_and_send) | ולידציית קואורדינטות | ✅ | main.py:1822 |
| B4-PY-SS-02 | שליחת קואורדינטות בכפתור 'שלח' (save_and_send) | ולידציית קואורדינטות | ✅ | main.py:1822 |
| B4-PY-SS-03 | שליחת קואורדינטות בכפתור 'שלח' (save_and_send) | ולידציית קואורדינטות | ❌ | main.py:1822 |
| B4-PY-SS-04 | שליחת קואורדינטות בכפתור 'שלח' (save_and_send) | ולידציית קואורדינטות | ❌ | main.py:1822 |
| B4-PY-SS-05 | שליחת קואורדינטות בכפתור 'שלח' (save_and_send) | ולידציית קואורדינטות | ✅ | main.py:1822 |
| B4-PY-SS-06 | שליחת קואורדינטות אוטומטית אחרי הקלדה (submit_coordinates) | ולידציית קואורדינטות | ❌ | main.py:2264 |
| B4-PY-VER-01 | גרסת האפליקציה (_load_app_version) | קריאת VERSION | ✅ | main.py:42 |
| D-SCR-02 | ייחוס מפות (CLAUDE.md) | ייחוס גלוי | ✅ | MAP.py |
| E-01 | Android באמולטור | הפעלה ראשונה | ✅ | screens/01 |
| E-02 | Android באמולטור | ייחוס מפות (CLAUDE.md) | ✅ | screens/02 |
| E-03 | Android באמולטור | פאנל שכבות | ✅ | screens/03 |
| E-04 | Android באמולטור | פאנל מיקום | ✅ | screens/04 |
| E-05 | Android באמולטור | מידע VLOS | ✅ | screens/05 |
| E-13 | Android באמולטור | דיאלוג איפוס | ✅ | screens/13 |
| E-15 | Android באמולטור | טיסות | ⏸ |  |
| E-16 | Android באמולטור | Dart unit tests | ⏸ | maps-gui-android-src/test |

