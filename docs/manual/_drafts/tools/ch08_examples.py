# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
ch08_examples — דוגמאות מספריות לפרק 8 במדריך, לאלגוריתמים שאף הרצה בשלב 3 לא כיסתה.
רץ רק בעותק המבודד, בלי רשת:
  source /d/PY-IS/maps-gui/docs/manual/tests/iso_env.sh; cd "$ISO"; "$ISO_PY" <path>/ch08_examples.py
"""

import os  # משתני סביבה ונתיבים
import socket  # חסימת רשת
import sys  # sys.path

ISO = os.environ.get("ISO")  # העותק המבודד (מוגדר ב-iso_env.sh)
if not ISO or not os.path.isdir(ISO):  # בלי סביבה מבודדת לא מריצים
    raise SystemExit("ISO לא מוגדר — יש להריץ קודם: source docs/manual/tests/iso_env.sh")  # עצירה ברורה
sys.path.insert(0, ISO)  # הייבוא מהעותק המבודד בלבד
os.chdir(ISO)  # תיקיית העבודה = העותק המבודד
os.environ["MAPS_GUI_DEM"] = "off"  # בלי משבצות SRTM


def _blocked(*_a, **_k):  # כל ניסיון התחברות נכשל
    raise OSError("network blocked in ch08_examples")  # כמו ניתוק רשת


socket.socket.connect = _blocked  # חסימת connect
socket.socket.connect_ex = _blocked  # חסימת connect_ex
socket.create_connection = _blocked  # חסימת create_connection

import datetime  # בניית זמן קבוע לדוגמת pick_index
import math  # עיגול והמרות

import met_cache  # מטמון התחזית (מפתח אזור ובחירת שעה)
import radar_track  # גיאומטריה כדורית ועקמומיות
from mpm import atmosphere, units  # אטמוספרה ויחידות זווית

print("met_cache._key(31.76, 35.21) =", met_cache._key(31.76, 35.21))  # מפתח אזור מעוגל ל-0.1°
times = ["2026-12-05T10:00", "2026-12-05T11:00"]  # סדרת שעות מדומה
for hh, mm in ((10, 29), (10, 30), (10, 40)):  # שלוש שעות בדיקה
    now = datetime.datetime(2026, 12, 5, hh, mm, tzinfo=datetime.timezone.utc).timestamp()  # זמן UTC קבוע
    print(f"met_cache.pick_index at {hh:02d}:{mm:02d} UTC ->", met_cache.pick_index(times, None, now))  # אינדקס השעה שנבחרה

atm = atmosphere.AtmosphereProfile.standard(0.0)  # אטמוספרה תקנית מפני הים
rho, a, T, P, _we, _wn = atm.at(0.0)  # ערכים בגובה 0
print(f"ISA h=0: T={T:.2f} K, P={P:.1f} Pa, rho={rho:.4f} kg/m3, a={a:.2f} m/s")  # פלט
rho, a, T, P, _we, _wn = atm.at(5000.0)  # ערכים בגובה 5 ק"מ
print(f"ISA h=5000: T={T:.2f} K, P={P:.1f} Pa, rho={rho:.4f} kg/m3, a={a:.2f} m/s")  # פלט

print("units.both(pi/2) =", units.both(math.pi / 2))  # 1600 מיל = 90°
print("curvature_drop_m(10000) =", round(radar_track.curvature_drop_m(10000.0), 2))  # ירידת קו ראייה ב-10 ק"מ
print("bearing_deg(31,35 -> 31.1,35.1) =", round(radar_track.bearing_deg(31.0, 35.0, 31.1, 35.1), 3))  # אזימוט התחלתי
print("haversine_m(31,35 -> 31.1,35) =", round(radar_track.haversine_m(31.0, 35.0, 31.1, 35.0), 1))  # מרחק
