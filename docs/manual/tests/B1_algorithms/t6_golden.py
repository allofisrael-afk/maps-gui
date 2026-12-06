# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
B1 / קבוצה 6 (בדיקה 36 בניתוח): הרצת בדיקת הייחוס הקיימת tests/test_r5_radar_algorithmic.py בתוך תהליך
שבו הרשת חסומה. בלי דגלים — הקובץ golden קיים, ולכן הבדיקה רק קוראת אותו ולא כותבת דבר.
"""

import contextlib  # לכידת הפלט
import io  # מאגר טקסט
import os  # נתיבים
import runpy  # הרצת קובץ כסקריפט
import sys  # argv
import b1_common as C  # התשתית המשותפת (חוסמת רשת)

R = C.Recorder("t6_golden")  # קובץ התוצאות
path = os.path.join(C.ISO, "tests", "test_r5_radar_algorithmic.py")  # הבדיקה הקיימת
gold = os.path.join(C.ISO, "tests", "golden", "radar_scenario_golden.json")  # קובץ הייחוס
mtime = os.path.getmtime(gold)  # זמן השינוי לפני ההרצה (לוודא שלא נכתב)
sys.argv = [path]  # בלי --update-golden / --update-perf
class _Buf(io.StringIO):  # מאגר שמקבל גם reconfigure (הבדיקה קוראת לו)
    def reconfigure(self, *a, **k):  # בלי פעולה
        return None  # כלום


buf = _Buf()  # הפלט
code = 0  # קוד היציאה
with contextlib.redirect_stdout(buf):  # לוכדים את ההדפסות
    try:
        runpy.run_path(path, run_name="__main__")  # הרצה
    except SystemExit as e:  # הסקריפט מסיים ב-sys.exit
        code = e.code if isinstance(e.code, int) else (0 if e.code is None else 1)  # הקוד
out = buf.getvalue()  # הטקסט
fails = [ln for ln in out.splitlines() if "FAIL" in ln or "נכשל" in ln]  # שורות כישלון
tail = out.strip().splitlines()[-3:]  # שורות הסיכום
R.add("B1-41", "tests/test_r5_radar_algorithmic.py (golden)", "רגרסיה: תרחיש ייחוס של בדיקת המכ\"ם", "valid",
      {"args": "ללא דגלים", "golden": "tests/golden/radar_scenario_golden.json"}, {"exit_code": 0, "fail_lines": 0, "golden_unchanged": True},
      {"exit_code": code, "fail_lines": len(fails), "golden_unchanged": os.path.getmtime(gold) == mtime, "tail": tail},
      ok=(code == 0 and not fails and os.path.getmtime(gold) == mtime), source="tests/test_r5_radar_algorithmic.py:225-240",
      note="; ".join(fails[:3]))  # רישום
print("t6 done")  # סיום
