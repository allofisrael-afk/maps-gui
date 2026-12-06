# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
"""הרצה D (שלב 3): צילומי מסך של אפליקציית ה-Desktop מתוך העותק המבודד (ISO), לשימוש במדריך.
מפעיל את MapApp האמיתי, לוחץ על הכפתורים כמו משתמש ומצלם את החלון עם QWidget.grab() (בלי צילום של כל המסך).
לא לוחץ על: טיסות (FR24), סריקת אבטחה ובדיקת CIS (קוראות את הגדרות המחשב האמיתי). בסוף סוגר את החלון, ולכן גם את השרתים.
שימוש: cd "$ISO"; "$ISO_PY" d_screens.py <out_dir> [explore]
במצב explore רק שומר רשימה של כפתורי המפה (כותרת ומזהה) ל-map_buttons.json, כדי לבחור מה לצלם."""
import json  # כתיבת רשימת הכפתורים
import os  # נתיבים
import sys  # ארגומנטים ונתיב ייבוא

OUT = os.path.abspath(sys.argv[1])  # תיקיית הצילומים
EXPLORE = len(sys.argv) > 2 and sys.argv[2] == "explore"  # מצב סיור בלבד
os.makedirs(OUT, exist_ok=True)  # יצירת התיקייה
sys.path.insert(0, os.getcwd())  # ייבוא main מהעותק המבודד (cwd = ISO)
sys.stdout.reconfigure(encoding="utf-8", errors="replace")  # פלט עברי

from PyQt5.QtCore import QTimer  # noqa: E402  # תזמון הצעדים
from PyQt5.QtWidgets import QApplication  # noqa: E402  # אובייקט האפליקציה
from PyQt5 import QtWebEngineWidgets  # noqa: E402,F401  # חייב להיטען לפני יצירת QApplication (דרישת Qt)

app = QApplication(sys.argv)  # האפליקציה
import main  # noqa: E402  # המודול מהעותק (לא מהריפו האמיתי)

gui = main.MapApp()  # החלון הראשי האמיתי
gui.show()  # הצגה

# כפתורי כלים במפה לצילום: (שם הקובץ, טקסט שמופיע בכותרת/בתיאור הכפתור). מתמלא אחרי מצב explore
TOOLS = json.load(open(os.path.join(OUT, "tools_to_shoot.json"), encoding="utf-8")) if os.path.exists(os.path.join(OUT, "tools_to_shoot.json")) else []

steps = []  # רשימת (השהיה במ"ש, פעולה)


def shot(name):  # צילום החלון הראשי לקובץ
    gui.grab().save(os.path.join(OUT, name + ".png"))  # צילום הווידג'ט בלבד
    print("shot", name, flush=True)  # מעקב


def js(code, cb=None):  # הרצת JS בדף המפה
    if cb:  # עם קבלת תוצאה
        gui.map_view.page().runJavaScript(code, cb)  # קריאה אסינכרונית
    else:  # בלי תוצאה
        gui.map_view.page().runJavaScript(code)  # קריאה


COLLECT_JS = r"""(function(){var out=[];document.querySelectorAll('button,a,[role=button],.leaflet-control *[title]').forEach(function(e,i){
var t=(e.getAttribute('title')||e.getAttribute('aria-label')||e.textContent||'').trim().replace(/\s+/g,' ').slice(0,80);
var r=e.getBoundingClientRect(); if(t&&r.width>0&&r.height>0){out.push({i:i,id:e.id||'',t:t,x:Math.round(r.x),y:Math.round(r.y)});}});return JSON.stringify(out);})()"""  # כל הכפתורים הגלויים


def save_buttons(res):  # שמירת רשימת הכפתורים
    with open(os.path.join(OUT, "map_buttons.json"), "w", encoding="utf-8") as f:  # קובץ
        f.write(res or "[]")  # התוכן
    print("buttons saved", flush=True)  # מעקב


def click_js(text):  # לחיצה על הכפתור הגלוי הראשון שכותרתו או תיאורו מכילים את הטקסט
    t = json.dumps(text)  # הבחת הטקסט ל-JS
    return ("(function(){var q=%s;var els=document.querySelectorAll('button,a,[role=button],.leaflet-control *[title]');"
            "for(var k=0;k<els.length;k++){var e=els[k];var t=(e.getAttribute('title')||e.getAttribute('aria-label')||e.textContent||'');"
            "var r=e.getBoundingClientRect();if(t.indexOf(q)>=0&&r.width>0){e.click();return 'clicked';}}return 'not found';})()") % t  # הקוד


steps.append((4000, lambda: shot("D01_start")))  # מסך הפתיחה, לפני הפעלת השרתים
steps.append((500, lambda: gui.manage_servers_button.click()))  # הפעלת שרתים
steps.append((9000, lambda: shot("D02_servers_on")))  # אחרי הפעלת השרתים
steps.append((500, lambda: gui.load_map_button.click()))  # יצירת המפה
steps.append((20000, lambda: shot("D03_map_created")))  # המפה עם האריחים
if EXPLORE:  # מצב סיור
    steps.append((500, lambda: js(COLLECT_JS, save_buttons)))  # איסוף הכפתורים
else:  # מצב צילום
    for name, text in TOOLS:  # כל כלי
        steps.append((500, lambda text=text: js(click_js(text), lambda r, text=text: print("click", text, r, flush=True))))  # פתיחה
        steps.append((4000, lambda name=name: shot(name)))  # צילום
        steps.append((300, lambda text=text: js(click_js(text))))  # סגירה (לחיצה חוזרת על אותו כפתור)
    steps.append((1500, lambda: gui.dashboard_button.click()))  # דשבורד התהליכים (בלי להריץ סריקות)
    steps.append((5000, lambda: gui._process_dashboard.grab().save(os.path.join(OUT, "D90_dashboard_overview.png")) if gui._process_dashboard else None))  # צילום הלשונית הראשונה
    steps.append((300, lambda: gui._process_dashboard.tabs.setCurrentIndex(1) if gui._process_dashboard else None))  # לשונית שרתים ומטריקות
    steps.append((4000, lambda: gui._process_dashboard.grab().save(os.path.join(OUT, "D91_dashboard_servers.png")) if gui._process_dashboard else None))  # צילום
    steps.append((300, lambda: gui._process_dashboard.tabs.setCurrentIndex(3) if gui._process_dashboard else None))  # לשונית אבטחה, בלי להריץ סריקה
    steps.append((1500, lambda: gui._process_dashboard.grab().save(os.path.join(OUT, "D92_dashboard_security_idle.png")) if gui._process_dashboard else None))  # צילום
    steps.append((300, lambda: gui._process_dashboard.close() if gui._process_dashboard else None))  # סגירת הדשבורד
    steps.append((500, lambda: gui.toggle_log_button.click()))  # פתיחת אזור הלוג
    steps.append((1500, lambda: shot("D95_log_open")))  # צילום הלוג
steps.append((1000, lambda: gui.close()))  # סגירה מסודרת: closeEvent עוצר את השרתים
steps.append((4000, lambda: app.quit()))  # יציאה


def run_step(k=0):  # הרצת הצעדים בזה אחר זה
    if k >= len(steps):  # סוף
        return  # אין עוד
    delay, fn = steps[k]  # הצעד
    def go():  # ביצוע ומעבר לצעד הבא
        try:  # שגיאה בצעד לא עוצרת את השאר
            fn()  # הפעולה
        except Exception as e:  # רישום בלבד
            print("step error", k, type(e).__name__, e, flush=True)  # מעקב
        run_step(k + 1)  # הבא
    QTimer.singleShot(delay, go)  # תזמון


run_step()  # התחלה
QTimer.singleShot(600000, app.quit)  # רשת ביטחון: 10 דקות לכל היותר
app.exec_()  # לולאת האירועים
print("done", flush=True)  # סיום
