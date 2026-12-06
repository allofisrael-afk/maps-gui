# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""מריץ את כל בדיקות B2 ברצף, כל קובץ בתהליך נפרד, ומדפיס ספירה לפי תהליך וקטגוריה.
הרצה: source docs/manual/tests/iso_env.sh && cd "$ISO" && "$ISO_PY" <repo>/docs/manual/tests/B2_servers_security/run_all.py"""
import collections  # ספירה
import json  # קריאת התוצאות
import os  # נתיבים
import subprocess  # תהליך לכל קובץ
import sys  # המפרש

HERE = os.path.dirname(os.path.abspath(__file__))  # תיקיית B2
RESULTS = os.path.normpath(os.path.join(HERE, "..", "results", "B2_servers_security.json"))  # קובץ התוצאות
FILES = ["t1_token_cors.py", "t2_weather_validation.py", "t3_key_leak.py", "t4_dashboard.py", "t5_notam.py", "t6_flight.py"]  # הסדר

if "--keep" not in sys.argv and os.path.exists(RESULTS):  # הרצה נקייה כברירת מחדל
    os.remove(RESULTS)  # מתחילים מאפס
for f in FILES:  # כל קובץ
    print(f"\n##### {f}")  # כותרת
    rc = subprocess.run([sys.executable, os.path.join(HERE, f)], timeout=900).returncode  # הרצה
    if rc != 0:  # קובץ שקרס
        print(f"!!! {f} exited with {rc}")  # התראה
with open(RESULTS, encoding="utf-8") as fh:  # התוצאות
    data = json.load(fh)  # הרשימה
by = collections.defaultdict(collections.Counter)  # ספירה לפי תהליך
for e in data:  # כל רשומה
    by[e["process"]][e["verdict"]] += 1  # ספירה
print("\n===== סיכום לפי תהליך")  # כותרת
for p, c in by.items():  # כל תהליך
    print(f"{p}: {dict(c)}")  # שורה
print("TOTAL:", dict(collections.Counter(e["verdict"] for e in data)))  # סה"כ
