# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# B4: מחולל map.html מתוך העותק המבודד ($ISO) לתיקייה זמנית, בלי רשת ובלי .env.
# שימוש: "$ISO_PY" gen_map.py   (מתוך cwd=$ISO, אחרי source iso_env.sh)
import os  # קריאת משתני סביבה ונתיבים
import sys  # שליטה ב-sys.path כדי לייבא רק מהעותק המבודד
import socket  # חסימת רשת

ISO = os.environ["ISO"]  # שורש העותק המבודד, מוגדר ב-iso_env.sh
sys.path.insert(0, ISO)  # העותק המבודד ראשון בנתיב הייבוא, אף פעם לא הריפו האמיתי


def _no_net(*a, **k):  # כל ניסיון חיבור רשת נכשל מיד
    raise OSError("network blocked by B4 test")  # הודעה ברורה במקרה שקוד ינסה לצאת לרשת


socket.socket.connect = _no_net  # חסימת connect ברמת ה-socket
socket.create_connection = _no_net  # חסימת create_connection (requests/urllib)

import dotenv  # noqa: E402  ייבוא מוקדם כדי לנטרל את load_dotenv לפני ש-MAP.py ירוץ
dotenv.load_dotenv = lambda *a, **k: False  # לא לקרוא שום .env (סודות של בעל הפרויקט)

import MAP  # noqa: E402  ייבוא מתוך $ISO (sys.path[0])

assert os.path.abspath(MAP.__file__).replace("\\", "/").lower().startswith(os.path.abspath(ISO).replace("\\", "/").lower()), MAP.__file__  # וידוא שהמודול נטען מהעותק המבודד

OUT_DIR = os.path.join(ISO, "_isolated", "b4_tmp")  # תיקייה זמנית בתוך אזור הבידוד
os.makedirs(OUT_DIR, exist_ok=True)  # יצירה אם חסרה
OUT = os.path.join(OUT_DIR, "map_desktop.html")  # קובץ הפלט
MAP.create_map(target="desktop", output_path=OUT)  # יצירת גרסת הדסקטופ בלבד
print("GENERATED", OUT, os.path.getsize(OUT))  # דיווח נתיב וגודל
