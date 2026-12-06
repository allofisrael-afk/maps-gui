# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
"""מדפיס את רכיבי המסך מתוך קובץ uiautomator (XML): טקסט/תיאור ומיקום — כדי לדעת היכן להקיש באמולטור."""
import re  # חילוץ מאפיינים מה-XML
import sys  # שם הקובץ מהשורה
sys.stdout.reconfigure(encoding="utf-8")  # פלט עברית תקין
xml = open(sys.argv[1], encoding="utf-8").read()  # קובץ ה-dump
for node in re.findall(r"<node [^>]*>", xml):  # כל רכיב במסך
    desc = re.search(r'content-desc="([^"]*)"', node)  # התיאור (אם קיים)
    text = re.search(r'text="([^"]*)"', node)  # הטקסט (אם קיים)
    label = (desc.group(1) if desc else "") or (text.group(1) if text else "")  # התיאור או הטקסט
    if not label:  # רכיב בלי טקסט — לא מעניין
        continue  # מדלגים
    bounds = re.search(r'bounds="([^"]*)"', node).group(1)  # [x1,y1][x2,y2]
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", bounds))  # הפינות
    print(f"({(x1 + x2) // 2},{(y1 + y2) // 2}) | {label[:70]!r}")  # מרכז הרכיב ותוויתו
