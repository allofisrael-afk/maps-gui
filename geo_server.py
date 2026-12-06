# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
import logging  # רישום אירועים לקובץ לוג משותף (ה-basicConfig עצמו הוגדר ב-server_common.create_app)
import os  # ייבוא מודול os לגישה למשתני סביבה
from flask import jsonify, request  # פענוח פרמטרים — Flask() עצמו נוצר ב-server_common.create_app
import requests  # קריאה ל-Google Geocoding API

from server_common import create_app  # תשתית משותפת לשלושת השרתים — .env/logging/Flask/CORS/metrics
from notam_drones import get_uas_notams, last_unclassified_count  # שליפה/פרסור/cache של שכבת ה-NOTAM לרחפנים; FR-D-322: מונה "לא סווגו"
from ports import GEO_PORT

# יצירת מופע Flask (טעינת .env, logging, CORS, ו-/metrics כבר מוכנים בתוך create_app)
app = create_app(__name__)

# מפתח ה-API נטען ממשתה סביבה ולא מוטמע בקוד מטעמי אבטחה
GOOGLE_API_KEY = os.getenv("GOOGLE_API_KEY")  # קריאת מפתח Google API מקובץ .env

@app.route("/geo_data", methods=["GET"])
def get_geo_data():
    """
    שליחת בקשה ל-API של Google Geocoding לקבלת נתונים גיאוגרפיים של מקום מסוים.
    :return: נתוני גיאוגרפיה עבור מקום אם נמצא, או הודעת שגיאה אם לא.
    """
    location = request.args.get("location")  # קבלת פרמטר 'location' מהבקשה

    if not location:
        logging.error("חסר פרמטר 'location'")  # רישום שגיאה אם אין מיקום
        return jsonify({"error": "יש לספק פרמטר 'location'"}), 400  # החזרת שגיאה אם הפרמטר חסר

    # URL של ה-API
    url = f"https://maps.googleapis.com/maps/api/geocode/json"
    params = {"address": location, "key": GOOGLE_API_KEY}  # הכנת פרמטרים עם המפתח

    try:
        # שליחת בקשה ל-API
        response = requests.get(url, params=params, timeout=5)  # הגבלת זמן לתגובה של 5 שניות
        response.raise_for_status()  # העלאת שגיאה אם יש בעיית HTTP

        # המרת התשובה לפורמט JSON
        data = response.json()

        if data["status"] == "OK":
            # אם התקבל מענה תקין, מחזירים את המיקום ואת הקואורדינטות
            result = data["results"][0]  # בוחרים את התוצאה הראשונה מתוך הרשימה
            return jsonify({
                "address": result["formatted_address"],
                "latitude": result["geometry"]["location"]["lat"],
                "longitude": result["geometry"]["location"]["lng"]
            })
        else:
            logging.error(f"שגיאה במענה מ-Google API עבור מיקום: {location}")  # רישום שגיאה אם לא נמצא המיקום
            return jsonify({"error": "מיקום לא נמצא"}), 404

    except requests.exceptions.Timeout:
        logging.error("שגיאה: הזמן שהוקצב לחיבור פג")  # רישום שגיאה אם פג הזמן
        return jsonify({"error": "שגיאה: הזמן שהוקצב לחיבור פג"}), 408  # החזרת קוד שגיאה 408

    except requests.exceptions.RequestException as e:
        status = getattr(getattr(e, "response", None), "status_code", None)  # FR-D-317: קוד הסטטוס של Google, אם התקבלה תשובה בכלל
        logging.error(f"שגיאה בחיבור ל-Google API: {type(e).__name__}, סטטוס {status}")  # FR-D-317: רק סוג החריגה וקוד הסטטוס; str(e) כולל את ה-URL עם המפתח
        return jsonify({"error": "שגיאה בחיבור ל-Google API"}), 500  # FR-D-317: הודעה קבועה למשתמש, בלי פרטי החריגה (שכללו את המפתח)

@app.route("/uas_notams", methods=["GET"])
def get_uas_notams_route():
    """
    שכבת "אזורי פעילות רחפנים (NOTAM)" — מסונן ל-UAS/UAV בלבד מתוך NOTAM של רשות שדות
    התעופה, עם גיאומטריה (מעגל/פוליגון) שחולצה מהטקסט. חשוב: אלה אזורים של פעילות
    רחפנים *מאושרת של אחרים* — אזור להימנעות/מודעות, לא "מותר לך לטוס כאן".
    force=1 מדלג על ה-cache (20 דק') ומושך מחדש — לשימוש זהיר, לא לרענון אוטומטי תכוף.
    """
    force = request.args.get("force") == "1"  # "?force=1" בלבד מחשיב כ-True — כל ערך אחר מתעלם
    zones, text_only_count, fetched_at, error = get_uas_notams(force_refresh=force)  # לוגיקת ה-cache כולה נמצאת ב-notam_drones
    return jsonify({
        "zones": zones,
        "text_only_count": text_only_count,  # רשומות UAS/UAV שנמצאו אך בלי גיאומטריה ניתנת לזיהוי בטקסט
        "unclassified_count": last_unclassified_count(),  # FR-D-322 (D-M8): פריטים שלא סווגו לאף קטגוריה ולכן לא מוצגים
        "fetched_at": fetched_at,
        "error": error,  # None אם הצליח; אחרת הודעת השגיאה מהניסיון האחרון (וייתכן שהוחזר cache ישן)
    })


if __name__ == "__main__":
    # הפעלת השרת
    # threaded=True — בלעדיו שרת הפיתוח של Flask מטפל בבקשה אחת בכל רגע נתון; שליפת NOTAM
    # (עד 27 בקשות POST רצופות, כ-20 שניות) הייתה חוסמת גם בקשות /metrics/geo_data אחרות
    # שמגיעות באותו החלון, ונראית כאילו כל האפליקציה "נתקעה" ולא רק שכבת ה-NOTAM
    app.run(port=GEO_PORT, debug=True, threaded=True)
