# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
"""יוצר דף תמונות ממוזערות (contact sheet) מצילומי המסך, לבדיקה מהירה בבת אחת. שימוש: contact_sheet.py <פלט> <תמונה>..."""
import sys  # ארגומנטים
from PIL import Image, ImageDraw  # Pillow — עיבוד תמונה
out, files = sys.argv[1], sys.argv[2:]  # קובץ הפלט ורשימת התמונות
tw, th, cols = 270, 600, 5  # גודל תמונה ממוזערת ומספר עמודות
rows = (len(files) + cols - 1) // cols  # מספר השורות
sheet = Image.new("RGB", (cols * tw, rows * (th + 20)), "white")  # הדף
draw = ImageDraw.Draw(sheet)  # לכתיבת שמות הקבצים
for i, f in enumerate(files):  # כל תמונה
    im = Image.open(f).convert("RGB").resize((tw, th))  # הקטנה
    x, y = (i % cols) * tw, (i // cols) * (th + 20)  # המיקום בדף
    sheet.paste(im, (x, y + 20))  # הדבקה
    draw.text((x + 4, y + 4), f.replace("\\", "/").split("/")[-1][:40], fill="black")  # שם הקובץ מעל
sheet.save(out)  # שמירה
