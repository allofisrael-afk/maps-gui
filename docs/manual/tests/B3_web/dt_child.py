# -*- coding: utf-8 -*-
# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
"""
dt_child.py - תהליך-בן לבדיקה B3-30 (dt abuse). מקבל JSON של גוף בקשה ל-/ballistics/trajectory,
מייבא את האפליקציה מהעותק המבודד (רשת חסומה, Redis מזויף, דרך b3_harness), מדפיס READY,
מריץ בקשה אחת ומדפיס שורת JSON עם התוצאה. ההורה הורג אותו אם עבר ה-timeout החיצוני.
"""
import json  # קלט/פלט
import os  # נתיב התיקייה
import sys  # argv ו-sys.path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # כדי לייבא את b3_harness
import b3_harness as H  # noqa: E402 - חוסם רשת ומכניס את $ISO ראשון

H.RESULTS_PATH = os.devnull  # תהליך-הבן לא כותב לקובץ התוצאות
app, _ = H.load_app()  # web/app.py מהעותק
client = app.test_client()  # Flask test client
body = json.loads(sys.argv[1])  # גוף הבקשה מההורה
print("READY", flush=True)  # מכאן ההורה מודד את ה-timeout
r = client.post("/ballistics/trajectory", json=body)  # הבקשה הנבדקת
b = r.get_json(silent=True) or {}  # תשובת JSON
print(json.dumps({"status": r.status_code, "ok": b.get("ok"), "error": b.get("error"), "message": b.get("message"),
                  "dt_effective_note": None}, ensure_ascii=False), flush=True)  # שורת התוצאה להורה
