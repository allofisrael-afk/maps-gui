# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
B1: מאחד את out/*.json לקובץ התוצאות docs/manual/tests/results/B1_algorithms.json ומדפיס ספירות לפי קטגוריה ותוצאה.
"""

import collections  # ספירות
import glob  # רשימת הקבצים
import json  # קריאה וכתיבה
import os  # נתיבים

HERE = os.path.dirname(os.path.abspath(__file__))  # תיקיית B1
OUT = os.path.join(HERE, "out")  # תוצאות הביניים
DEST = os.path.join(HERE, "..", "results", "B1_algorithms.json")  # קובץ היעד
KEYS = ["id", "process", "category", "kind", "input", "expected", "actual", "verdict", "source", "note"]  # המפתחות לפי ה-brief

items = []  # כל התוצאות
for f in sorted(glob.glob(os.path.join(OUT, "t*.json"))):  # כל קבוצה לפי הסדר
    with open(f, encoding="utf-8") as fh:  # פתיחה
        items.extend(json.load(fh))  # הוספה
items = [{k: it.get(k) for k in KEYS} for it in items]  # רק המפתחות המוגדרים, בסדר קבוע
ids = collections.Counter(it["id"] for it in items)  # בדיקת כפילויות
dups = [i for i, n in ids.items() if n > 1]  # מזהים כפולים
os.makedirs(os.path.dirname(DEST), exist_ok=True)  # תיקיית התוצאות
with open(DEST, "w", encoding="utf-8") as fh:  # כתיבה
    json.dump(items, fh, ensure_ascii=False, indent=1)  # JSON קריא
print("written:", os.path.normpath(DEST), "items:", len(items), "dups:", dups)  # סיכום
print("verdicts:", dict(collections.Counter(it["verdict"] for it in items)))  # לפי תוצאה
print("kinds:", dict(collections.Counter(it["kind"] for it in items)))  # לפי סוג
by_cat = collections.defaultdict(collections.Counter)  # לפי קטגוריה
for it in items:  # כל תוצאה
    by_cat[it["category"]][it["verdict"]] += 1  # ספירה
for cat in sorted(by_cat):  # הדפסה
    print(f"{cat} | " + ", ".join(f"{k}={v}" for k, v in sorted(by_cat[cat].items())))  # שורה לקטגוריה
print("--- fail/unclear/not_run ---")  # רשימת החריגים
for it in items:  # כל תוצאה
    if it["verdict"] != "pass":  # רק החריגים
        print(it["id"], it["verdict"], it["source"], "|", str(it["note"])[:90])  # שורה
