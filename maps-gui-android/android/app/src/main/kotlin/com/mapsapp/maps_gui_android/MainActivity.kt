// Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
// See LICENSE in the project root.
package com.mapsapp.maps_gui_android

import android.app.Activity
import android.content.Intent
import com.chaquo.python.PyObject
import com.chaquo.python.Python
import com.chaquo.python.android.AndroidPlatform
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// כלי מסלול בליסטי (MPM) — Stage 3 (FR-D-237). MethodChannel יחיד בין Dart (lib/services/
// mpm_bridge.dart) ל-mpm_api.py (שורש-הפרויקט, דרך android_python/, ר' build_apk.ps1).
// שם-הערוץ ושם-הפעולה חייבים להיות זהים למה ש-mpm_bridge.dart קורא להם.
class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.mapsapp.maps_gui_android/mpm"

    // ── ערוץ קבצים (כלי בדיקת מעקב המכ"ם, שלב ג', FR-D-283): שמירה/פתיחה של קובץ טקסט דרך חלון הקבצים
    // המובנה של אנדרואיד (Storage Access Framework) — בלי ספריית צד-שלישי ובלי הרשאות אחסון. ייצוא CSV,
    // פרופילי מכ"ם (JSON) וטעינת מסלול מ-CSV. בקשה אחת בכל פעם; התוצאה חוזרת ב-onActivityResult. ──
    private val FILES_CHANNEL = "com.mapsapp.maps_gui_android/files"  // חייב להיות זהה ל-file_bridge.dart
    private val REQ_SAVE = 7101  // קוד בקשה לשמירה
    private val REQ_OPEN = 7102  // קוד בקשה לפתיחה
    private val MAX_OPEN_BYTES = 20L * 1024 * 1024  // T17 (F-049): תקרת קובץ לפתיחה — 20MB (מסלול CSV/ייבוא JSON גדולים הרבה פחות)
    private var pendingResult: MethodChannel.Result? = null  // התשובה שממתינה לחלון הקבצים
    private var pendingText: String? = null  // הטקסט שממתין לשמירה
    private val REQ_SAVE_ASSET = 7103  // FR-D-325: קוד בקשה לשמירת נכס מתוך ה-APK (המדריך המלא, Word)
    private var pendingAsset: String? = null  // FR-D-325: נתיב הנכס (כמו ב-pubspec.yaml) שממתין לשמירה
    private var pendingAssetMime: String? = null  // FR-D-325: סוג ה-MIME של הנכס, לפתיחה אחרי השמירה

    @Suppress("DEPRECATION")  // onActivityResult — ה-API שזמין ל-FlutterActivity בלי תלות ב-AndroidX Activity Result
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val res = pendingResult ?: return  // לא שלנו
        pendingResult = null  // הבקשה הסתיימה
        val uri = data?.data  // הקובץ שנבחר
        if (resultCode != Activity.RESULT_OK || uri == null) {  // המשתמש ביטל
            pendingText = null
            pendingAsset = null  // FR-D-325: גם נכס שממתין — בוטל
            res.success(null)  // null = בוטל
            return
        }
        if (requestCode == REQ_SAVE_ASSET) {  // FR-D-325: שמירת נכס גדול (כ-27MB) — העתקה ברקע, כדי לא לתקוע את המסך
            val asset = pendingAsset ?: ""  // FR-D-325: הנכס המבוקש
            val mime = pendingAssetMime ?: "application/octet-stream"  // FR-D-325: הסוג, לפתיחה
            pendingAsset = null  // FR-D-325: הבקשה נלקחה
            Thread {  // FR-D-325: תהליכון רקע להעתקה
                try {
                    val key = io.flutter.FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(asset)  // FR-D-325: הנתיב הפנימי של נכס Flutter בתוך ה-APK
                    assets.open(key).use { input ->  // FR-D-325: קריאה מתוך ה-APK, בזרם (לא כולו לזיכרון)
                        contentResolver.openOutputStream(uri)?.use { output -> input.copyTo(output, 64 * 1024) }  // FR-D-325: העתקה בחלקים של 64KB לקובץ שהמשתמש בחר
                            ?: throw java.io.IOException("לא ניתן לכתוב לקובץ שנבחר")  // FR-D-325: ספק הקבצים לא החזיר זרם כתיבה
                    }
                    var opened = false  // FR-D-325: האם נפתח באפליקציה חיצונית
                    runOnUiThread {  // FR-D-325: פתיחה ותשובה — רק מהתהליכון הראשי
                        try {
                            val view = Intent(Intent.ACTION_VIEW).apply {  // FR-D-325: בקשה לפתוח את הקובץ שנשמר
                                setDataAndType(uri, mime)  // FR-D-325: הקובץ וסוגו (Word)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)  // FR-D-325: הרשאת קריאה זמנית לאפליקציה שתפתח אותו
                            }
                            startActivity(view)  // FR-D-325: פותח ב-Word / Google Docs / כל מציג אחר שמותקן
                            opened = true  // FR-D-325: נפתח
                        } catch (e: android.content.ActivityNotFoundException) {  // FR-D-325: אין במכשיר אפליקציה שפותחת Word
                            opened = false  // FR-D-325: נשמר בלבד
                        }
                        res.success(if (opened) "opened" else "saved")  // FR-D-325: "opened" = נשמר ונפתח, "saved" = נשמר בלבד
                    }
                } catch (e: Exception) {  // FR-D-325: נכס חסר או כשל כתיבה — הודעה ברורה ל-Dart
                    runOnUiThread { res.error("FILE_IO", e.message ?: "asset copy error", null) }  // FR-D-325: התשובה מהתהליכון הראשי
                }
            }.start()  // FR-D-325: הפעלת ההעתקה
            return  // FR-D-325: התשובה תישלח מהתהליכון
        }
        try {
            if (requestCode == REQ_SAVE) {  // שמירה
                contentResolver.openOutputStream(uri)?.use { it.write((pendingText ?: "").toByteArray(Charsets.UTF_8)) }  // כתיבה
                pendingText = null
                res.success(true)  // נשמר
            } else if (requestCode == REQ_OPEN) {  // פתיחה
                val bytes = contentResolver.openInputStream(uri)?.use { input ->  // T17 (F-049): קריאה בחלקים עם תקרה — קובץ ענק לא ימלא את הזיכרון
                    val out = java.io.ByteArrayOutputStream()  // באפר
                    val chunk = ByteArray(64 * 1024)  // 64KB בכל פעם
                    var total = 0L  // כמה נקראו
                    while (true) {  // עד הסוף
                        val n = input.read(chunk)  // חלק
                        if (n < 0) break  // סוף הקובץ
                        total += n  // צבירה
                        if (total > MAX_OPEN_BYTES) throw java.io.IOException("הקובץ גדול מדי (עד ${MAX_OPEN_BYTES / (1024 * 1024)}MB)")  // T17: תקרה
                        out.write(chunk, 0, n)  // הוספה
                    }
                    out.toByteArray()  // התוכן
                }
                res.success(bytes?.toString(Charsets.UTF_8))  // התוכן
            } else {
                res.success(null)
            }
        } catch (e: Exception) {  // כשל קריאה/כתיבה — חוזר כשגיאה ברורה ל-Dart
            res.error("FILE_IO", e.message ?: "file error", null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILES_CHANNEL).setMethodCallHandler { call, result ->
            if (pendingResult != null) {  // כבר פתוח חלון קבצים
                result.error("BUSY", "file dialog already open", null)
                return@setMethodCallHandler
            }
            when (call.method) {
                "saveText" -> {  // שמירה: שם מוצע, סוג MIME, והטקסט
                    pendingText = call.argument<String>("text") ?: ""
                    pendingResult = result
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = call.argument<String>("mime") ?: "text/plain"
                        putExtra(Intent.EXTRA_TITLE, call.argument<String>("fileName") ?: "export.txt")
                    }
                    @Suppress("DEPRECATION") startActivityForResult(intent, REQ_SAVE)
                }
                "openText" -> {  // פתיחה: כל קובץ טקסט (CSV/JSON)
                    pendingResult = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"  // ספקי קבצים מסמנים CSV/JSON בסוגים שונים — מסננים לפי התוכן ב-Dart
                    }
                    @Suppress("DEPRECATION") startActivityForResult(intent, REQ_OPEN)
                }
                "saveAsset" -> {  // FR-D-325: שמירת נכס מתוך ה-APK (המדריך המלא) לקובץ שהמשתמש בוחר, ואז פתיחה
                    pendingAsset = call.argument<String>("asset")  // FR-D-325: נתיב הנכס, כמו ב-pubspec.yaml
                    pendingAssetMime = call.argument<String>("mime") ?: "application/octet-stream"  // FR-D-325: סוג הקובץ
                    pendingResult = result  // FR-D-325: התשובה ממתינה לחלון הקבצים
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {  // FR-D-325: חלון "שמירה בשם" המובנה — בלי הרשאות אחסון
                        addCategory(Intent.CATEGORY_OPENABLE)  // FR-D-325: רק מיקומים שאפשר לכתוב אליהם
                        type = pendingAssetMime  // FR-D-325: סוג הקובץ
                        putExtra(Intent.EXTRA_TITLE, call.argument<String>("fileName") ?: "manual.docx")  // FR-D-325: שם מוצע
                    }
                    @Suppress("DEPRECATION") startActivityForResult(intent, REQ_SAVE_ASSET)  // FR-D-325: התוצאה חוזרת ב-onActivityResult
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "dispatch") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val action = call.argument<String>("action")
            val paramsJson = call.argument<String>("paramsJson")
            if (action == null || paramsJson == null) {
                result.error("BAD_ARGS", "action/paramsJson חסרים", null)
                return@setMethodCallHandler
            }
            try {
                // Python.start נדרש פעם אחת בחיי-התהליך — isStarted בודק כדי לא להפעיל פעמיים
                if (!Python.isStarted()) {
                    Python.start(AndroidPlatform(applicationContext))
                }
                val py = Python.getInstance()
                val mpmApi: PyObject = py.getModule("mpm_api")
                // dispatch_json(action, params_json) -> JSON string — ר' mpm_api.py, אותה חתימה
                // בדיוק כמו ה-routes ב-weather_server.py/web/api/ballistics.py, בלי Flask
                val resultJson: String = mpmApi.callAttr("dispatch_json", action, paramsJson).toString()
                result.success(resultJson)
            } catch (e: Exception) {
                // חריגת-Python (PyException) או כל שגיאה אחרת — חוזרת כ-JSON-שגיאה כדי ש-Dart
                // יוכל להציג הודעה ברורה, לא לקרוס. לא "תופס-כלום" (bare catch) — Exception
                // מכוון בכוונה, כי Chaquopy עטף את כל שגיאות-Python כ-RuntimeException/תת-מחלקותיו.
                result.success("{\"ok\": false, \"error\": \"Chaquopy bridge error: " +
                    (e.message ?: "unknown").replace("\"", "'") + "\"}")
            }
        }
    }
}
