# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
"""בדיקה ויזואלית של המדריך: ממיר את _build/manual-he.pdf לתמונות עמודים (pypdfium2, BSD-3/Apache-2.0)
ובונה דפי סקירה (contact sheets) של 12 עמודים כל אחד, כדי לעבור על כיווניות, טבלאות, תרשימים וחיתוכים.
שימוש:  python docs/manual/tools/render_pages.py [scale]   (ברירת מחדל scale=1.0)"""
import os  # נתיבים
import sys  # ארגומנטים

import pypdfium2 as pdfium  # המרת PDF לתמונה
from PIL import Image  # בניית דפי הסקירה

MAN = os.environ.get("MANUAL_DIR") or os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))  # docs/manual (או תיקיית ניסיון דרך MANUAL_DIR)
PDF = os.path.join(MAN, "_build", "manual-he.pdf")  # הקלט
OUT = os.path.join(MAN, "_build", "pages")  # תמונות העמודים
scale = float(sys.argv[1]) if len(sys.argv) > 1 else 1.0  # רזולוציה (1.0 = 72dpi)
os.makedirs(OUT, exist_ok=True)  # תיקייה
pdf = pdfium.PdfDocument(PDF)  # פתיחה
files = []  # עמודים
for i in range(len(pdf)):  # כל עמוד
    img = pdf[i].render(scale=scale).to_pil()  # ציור
    path = os.path.join(OUT, f"p{i+1:03d}.png")  # שם
    img.save(path)  # שמירה
    files.append(path)  # רישום
print("pages", len(files))  # מספר העמודים
tw, th, cols, per = 300, 424, 4, 12  # גודל ממוזער, עמודות, עמודים לדף סקירה
for s in range(0, len(files), per):  # דף סקירה לכל 12 עמודים
    chunk = files[s:s + per]  # העמודים
    sheet = Image.new("RGB", (cols * tw, ((len(chunk) + cols - 1) // cols) * th), "white")  # הדף
    for k, f in enumerate(chunk):  # כל עמוד
        im = Image.open(f).convert("RGB"); im.thumbnail((tw - 8, th - 8))  # הקטנה
        sheet.paste(im, ((k % cols) * tw + 4, (k // cols) * th + 4))  # מיקום
    sheet.save(os.path.join(OUT, f"sheet_{s // per + 1:02d}.png"))  # שמירה
print("sheets", (len(files) + per - 1) // per)  # מספר דפי הסקירה
