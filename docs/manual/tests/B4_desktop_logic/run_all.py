# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# B4: מריץ את כל הבדיקות (חילול המפה, JS ב-Node, עזרי main.py) ומאחד לקובץ results/B4_desktop_logic.json.
# הרצה: source docs/manual/tests/iso_env.sh; cd "$ISO"; "$ISO_PY" <B4>/run_all.py
import json  # איחוד התוצאות
import os  # נתיבים
import subprocess  # הרצת שלבי הבדיקה כתהליכים נפרדים
import sys  # המפרש הנוכחי

HERE = os.path.dirname(os.path.abspath(__file__))  # תיקיית B4
ISO = os.environ["ISO"]  # העותק המבודד (חובה: source iso_env.sh)
RESULTS = os.path.join(os.path.dirname(HERE), "results", "B4_desktop_logic.json")  # קובץ התוצאות הסופי

steps = [  # שלבים לפי הסדר
    [sys.executable, os.path.join(HERE, "gen_map.py")],  # 1. חילול map.html לתיקייה זמנית בעותק המבודד
    ["node", os.path.join(HERE, "test_js.js")],  # 2. בדיקות ה-JS
    [sys.executable, os.path.join(HERE, "test_main.py")],  # 3. בדיקות main.py
]
for cmd in steps:  # כל שלב
    p = subprocess.run(cmd, cwd=ISO)  # הרצה מתוך $ISO
    if p.returncode != 0:  # כשל
        sys.exit(f"step failed: {cmd}")  # עצירה

merged = []  # כל התוצאות
for part in ("_js_results.json", "_py_results.json"):  # קבצי הביניים
    with open(os.path.join(HERE, part), encoding="utf-8") as f:  # קריאה
        merged.extend(json.load(f))  # צירוף
with open(RESULTS, "w", encoding="utf-8") as f:  # כתיבה
    json.dump(merged, f, ensure_ascii=False, indent=1)  # JSON
counts = {}  # ספירה לפי פסיקה
for r in merged:  # כל תוצאה
    counts[r["verdict"]] = counts.get(r["verdict"], 0) + 1  # צבירה
print("TOTAL", len(merged), counts, "->", RESULTS)  # סיכום
