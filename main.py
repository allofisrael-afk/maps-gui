# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
import json  # הזרקת טבעות גבול עיר (Nominatim) כליטרל JS
import logging  # רישום אירועים לקובץ לוג
import math  # חישוב זוויות למחוג שעוני הסקירה בדשבורד
import os  # גישה לנתיבי קבצים ומשתני סביבה
import subprocess  # הפעלת תהליכי שרת חיצוניים
import sys  # גישה לארגומנטים ויציאה מהאפליקציה
import time  # חישוב uptime בדשבורד התהליכים
import urllib.parse  # קידוד רתים בדשבורד
import requests  # שלישמות ערים לפורמט URL
import psutil  # מדידת CPU/זיכרון לתהליכי השחת בקשות HTTP לשרתים
from datetime import datetime  # חישוב פקיעת cache לפי זמן
from MAP import create_map  # ייבוא פונקציית יצירת המפה
from test_requests import run_health_checks, summarize  # בדיקת תקינות שרתים לדשבורד
from security_checks import run_security_checks, summarize_findings  # סריקת אבטחה/חשיפה לדשבורד
from notam_categories import NOTAM_CATEGORIES  # 7 קטגוריות סיווג NOTAM — מקור אמת יחיד, גם ל-MAP.py וגם לתפריט כאן
from ports import GEO_PORT, WEATHER_PORT, FLIGHT_PORT  # פורטים קבועים של שלושת שרתי ה-Flask המקומיים
import app_token  # T5 (F-031): טוקן לכל הפעלה — השרתים דוחים בקשות בלי הטוקן
APP_TOKEN = app_token.ensure_token()  # T5: נוצר לפני הפעלת השרתים, כך שתהליכי השרתים יורשים אותו ממשתנה הסביבה
app_token.install_requests_header()  # T5: קריאות requests של האפליקציה עצמה (דשבורד, מזג אוויר, בדיקות תקינות) נושאות את הטוקן
from PyQt5.QtCore import (  # רכיבי ליבה: טיימר, thread ברקע לדשבורד, אנימציה, כיוון, גיאומטריה לשעוני הסקירה
    Qt, QUrl, QDateTime, QSize, QTimer, QThread, pyqtSignal, QPropertyAnimation, QEasingCurve, QRectF, QPointF
)
from PyQt5.QtGui import QIcon, QColor, QPainter, QPen, QFont  # אייקונים/צבעים לממשק + ציור שעוני הסקירה בדשבורד
from PyQt5.QtWebEngineWidgets import QWebEngineView, QWebEnginePage, QWebEngineScript  # תצוגת דפדפן פנימי להצגת המפה; QWebEngineScript מזריק את טוקן ההפעלה (T5)
from PyQt5.QtWidgets import (  # רכיבי ממשק גרפי
    QApplication, QMainWindow, QVBoxLayout, QWidget, QPushButton, QHBoxLayout, QGridLayout,
    QTextEdit, QFileDialog, QSplitter, QSizePolicy, QDoubleSpinBox,
    QMessageBox, QLabel, QTabWidget, QSlider, QComboBox, QFrame,  # QLabel לכותרות, QTabWidget ללשוניות, QSlider לשקיפות, QComboBox להיסטוריה, QFrame להפרדה
    QDialog, QTableWidget, QTableWidgetItem, QHeaderView, QAbstractItemView,  # רכיבי דשבורד התהליכים
    QToolButton, QMenu, QCheckBox, QWidgetAction  # תפריט "toolbox" נגלל לבחירת קטגוריות NOTAM מרובות
)
from PyQt5.QtCore import QSettings  # שמירת הגדרות והיסטוריית ערים בין הפעלות

# הגדרת הלוגים בתחילת הקובץ
logging.basicConfig(filename='app_combined.log', level=logging.INFO, format='%(asctime)s - %(message)s')

MAX_LOG_LINES = 500  # מגבלת שורות לוג למניעת האטה לאחר שעות ריצה


def _load_app_version():
    """ קורא את קובץ VERSION בשורש הפרויקט — מקור אמת יחיד למספר גרסה, משותף גם לאנדרואיד
    (ר' lib/version.dart, מסונכרן ידנית לפי הוראה מפורשת "לסגור גרסה" — לא מתעדכן אוטומטית). """
    try:
        with open(os.path.join(os.path.dirname(__file__), 'VERSION'), 'r', encoding='utf-8') as f:
            return f.read().strip()
    except OSError:
        return '0.0.0'  # קובץ חסר — לא אמור לקרות, אך לא חוסם עלייה של האפליקציה


APP_VERSION = _load_app_version()  # למשל "1.0.0" — מוצג עם קידומת "V" ליד כותרת "שרתים"


class LoggingWebEnginePage(QWebEnginePage):
    """ עמוד WebEngine שמתעד שגיאות JS ללוג עם קובץ ומספר שורה מדויקים (לאבחון שגיאות כמו getSize). """
    def javaScriptConsoleMessage(self, level, message, lineNumber, sourceID):
        logging.warning(f"JS console [{level}] {sourceID}:{lineNumber} - {message}")
        super().javaScriptConsoleMessage(level, message, lineNumber, sourceID)


class MetricsWorker(QThread):
    """
    אוסף את נתוני הדשבורד ב-thread נפרד: קריאות HTTP חוסמות ל-GET /metrics (עד timeout=1
    שנייה, כפול 3 שרתים) ופעולות psutil היו רצות קודם בתוך QTimer על ה-thread הראשי —
    מה שהקפיא את כל ה-GUI (כולל תצוגת המפה) לזמן ניכר בכל טיק. כאן העבודה החוסמת
    מתבצעת ב-thread ברקע, ורק תוצאה מוכנה (רשימות טקסט) נשלחת ל-thread הראשי דרך signal.
    """
    resultReady = pyqtSignal(list, list)  # (proc_rows, api_rows)

    def __init__(self, app_ref, interval_sec, parent=None):
        super().__init__(parent)
        self.app_ref = app_ref
        self.interval_sec = interval_sec
        self._running = True
        self._psutil_procs = {}
        self._psutil_children = {}

    def stop(self):
        self._running = False
        self.wait(2000)

    def run(self):
        while self._running:
            try:
                proc_rows, api_rows = self._collect()
                self.resultReady.emit(proc_rows, api_rows)
            except Exception:
                pass  # לא מפילים את thread המדידה על שגיאה חד-פעמית — פשוט מדלגים לטיק הבא
            self.msleep(int(self.interval_sec * 1000))

    def _collect(self):
        proc_rows = []
        api_rows = []
        for attr, label, port in ProcessDashboard.SERVERS:
            proc = getattr(self.app_ref, attr, None)
            running = proc is not None and proc.poll() is None
            pid_str, uptime_str, res_str = "—", "—", "—"
            cpu_total, rss_mb = None, None  # None = אין נתונים (שרת כבוי/לא ניתן למדוד) — נצרך ע"י שעוני CPU/זיכרון

            if running:
                pid_str = str(proc.pid)
                try:
                    ps = self._get_root_process(attr, proc.pid)
                    # ה-PID שנשמר הוא ה"עוטף" החיצוני בלבד: virtualenv (python.exe ב-.venv) מריץ
                    # launcher stub שמבצע re-exec לתהליך האמיתי, ו-Flask עם debug=True מוסיף שכבת
                    # reloader משלו — כך שבפועל יש שרשרת תהליכי-בן. סיכום CPU/זיכרון על כל העץ
                    # (הורה + כל הצאצאים) הוא הדרך היחידה לקבל מספר משמעותי, במקום למדוד עוטף כמעט-ריק.
                    # cpu_percent(None) חייב להיקרא בדיוק פעם אחת לכל תהליך בכל טיק —
                    # קריאה שנייה מיד תמדוד דלתא של מיקרו-שניות ותחזיר כמעט תמיד 0.
                    children = self._get_cached_children(attr, ps)
                    tree = [ps] + children
                    uptime_str = ProcessDashboard._fmt_uptime(time.time() - ps.create_time())
                    cpu_total, rss_total = 0.0, 0
                    for p in tree:
                        try:
                            cpu_total += p.cpu_percent(None)
                            rss_total += p.memory_info().rss
                        except (psutil.NoSuchProcess, psutil.AccessDenied):
                            pass
                    rss_mb = rss_total / (1024 * 1024)
                    res_str = f"{cpu_total:.1f}%  /  {rss_mb:.0f} MB"
                except (psutil.NoSuchProcess, psutil.AccessDenied):
                    cpu_total, rss_mb = None, None

                try:
                    # "127.0.0.1" ולא "localhost" — במחשב הזה resolve ל-localhost מנסה IPv6 קודם
                    # ונופל ל-IPv4 רק אחרי ~2 שניות, כך שה-timeout=1 כאן היה נכשל כמעט תמיד.
                    resp = requests.get(f"http://127.0.0.1:{port}/metrics", timeout=1)
                    if resp.status_code == 200:
                        for endpoint, s in resp.json().get("endpoints", {}).items():
                            api_rows.append((label, endpoint, s["count"], s["errors"], s["avg_ms"], s["last_call"] or "—"))
                except requests.exceptions.RequestException:
                    pass  # שרת פעיל אך /metrics עדיין לא זמין (למשל ברגע ההפעלה) — פשוט מדלגים הפעם
            else:
                self._psutil_procs.pop(attr, None)
                self._psutil_children.pop(attr, None)

            proc_rows.append((label, port, running, pid_str, uptime_str, res_str, cpu_total, rss_mb))
        return proc_rows, api_rows

    def _get_root_process(self, attr, pid):
        """ מחזיר psutil.Process יציב עבור תהליך השורש, ממטמון בין טיקים — נדרש כדי
        ש-cpu_percent(None) ימדוד דלתא אמיתית מאז הטיק הקודם ולא מאז רגע ההפעלה. """
        ps = self._psutil_procs.get(attr)
        if ps is None or ps.pid != pid:
            ps = psutil.Process(pid)
            ps.cpu_percent(None)  # קריאת "חימום" — מדידה ראשונה תמיד מחזירה 0.0
            self._psutil_procs[attr] = ps
            self._psutil_children[attr] = {}
        return ps

    def _get_cached_children(self, attr, root_process):
        """ מחזיר את כל צאצאי התהליך (ה-launcher stub של virtualenv + reloader של Werkzeug
        יוצרים שרשרת תהליכי-בן), תוך שימוש במטמון קבוע per-PID כדי לשמר את מצב cpu_percent. """
        cached = self._psutil_children.setdefault(attr, {})
        current = {}
        try:
            for child in root_process.children(recursive=True):
                cached_child = cached.get(child.pid)
                if cached_child is None:
                    child.cpu_percent(None)  # קריאת "חימום" לתהליך-בן שהתגלה עכשיו לראשונה
                    current[child.pid] = child
                else:
                    current[child.pid] = cached_child
        except (psutil.NoSuchProcess, psutil.AccessDenied):
            pass
        self._psutil_children[attr] = current
        return list(current.values())


class HealthCheckWorker(QThread):
    """
    מריץ את בדיקות התקינות (test_requests.run_health_checks) על thread נפרד, כדי
    שהקריאות ל-HTTP (חלקן עד 20 שניות timeout — למשל /los, /flight_search) לא יקפיאו
    את ה-GUI. שולח תוצאה מלאה בסיום; progressReady משודר אחרי כל בדיקה בודדת כדי
    שהטבלה תתמלא בהדרגה במקום לקפוץ בבת אחת בסוף.
    """
    progressReady = pyqtSignal(object)  # TestResult בודד — נשלח מיד אחרי כל בדיקה
    finished_results = pyqtSignal(list)  # רשימת כל ה-TestResult בסיום

    def run(self):
        try:
            results = run_health_checks(on_progress=self.progressReady.emit)
        except Exception:
            results = []
        self.finished_results.emit(results)


class SecurityCheckWorker(QThread):
    """
    מריץ את בדיקות האבטחה (security_checks.run_security_checks) על thread נפרד — כולל
    סריקת pip-audit (עד 120 שניות) וסריקת קובץ APK שלם, כדי לא להקפיא את ה-GUI.
    """
    progressReady = pyqtSignal(object)  # SecurityFinding בודד — נשלח מיד אחרי כל בדיקה
    finished_findings = pyqtSignal(list)  # רשימת כל ה-SecurityFinding בסיום

    def run(self):
        try:
            findings = run_security_checks(on_progress=self.progressReady.emit)
        except Exception:
            findings = []
        self.finished_findings.emit(findings)


class WeatherFetchWorker(QThread):
    """
    מריץ קריאת GET אחת ל-WeatherServer (לפי lat/lon או לפי region) על thread נפרד — אותו
    דפוס בדיוק כמו HealthCheckWorker/SecurityCheckWorker למעלה. עד השלב הזה שלוש פונקציות
    נפרדות (submit_coordinates/save_and_send/save_and_send_city) ביצעו requests.get חוסם
    ישירות בתוך handler של כפתור, על ה-thread הראשי של Qt — מה שקיפיא את כל הממשק (כולל
    תצוגת המפה) לכל משך הקריאה. run() לא נוגע בשום widget — רק HTTP + פענוח JSON טהור;
    כל טיפול בתוצאה (כולל display_weather_on_map) קורה ב-slot שמחובר ל-finished, על ה-thread
    הראשי, בדיוק כמו ששאר ה-workers כבר עושים.
    """
    finished_weather = pyqtSignal(dict)  # {"ok": True, "data": weather_data} או {"ok": False, "error": str}

    def __init__(self, lat=None, lon=None, region=None, timeout=15, parent=None):
        super().__init__(parent)
        self.lat = lat
        self.lon = lon
        self.region = region
        self.timeout = timeout

    def run(self):
        try:
            if self.region is not None:
                url = f"http://127.0.0.1:{WEATHER_PORT}/weather?region={urllib.parse.quote(self.region)}"
            else:
                url = f"http://127.0.0.1:{WEATHER_PORT}/weather?lat={self.lat}&lon={self.lon}"
            response = requests.get(url, timeout=self.timeout)
            if response.status_code == 200:
                self.finished_weather.emit({"ok": True, "data": response.json()})
            else:
                self.finished_weather.emit({"ok": False, "error": f"שגיאת שרת: {response.status_code}"})
        except Exception as e:
            self.finished_weather.emit({"ok": False, "error": str(e)})


class FlightFetchWorker(QThread):
    """
    מריץ קריאת GET אחת ל-FlightServer על thread נפרד — אותו דפוס כמו WeatherFetchWorker
    למעלה. עד השלב הזה fetch_and_draw_flight ביצע את הקריאה (עד 35 שניות timeout, כי
    FR24 get_flights() יכול לקחת 20+ שניות) ישירות על ה-thread הראשי.
    """
    finished_flight = pyqtSignal(dict)  # {"ok": True, "data": route_data} או {"ok": False, "error": str}

    def __init__(self, flight_number, timeout=35, parent=None):
        super().__init__(parent)
        self.flight_number = flight_number
        self.timeout = timeout

    def run(self):
        try:
            url = f"http://127.0.0.1:{FLIGHT_PORT}/flight_route?flight={self.flight_number}"
            response = requests.get(url, timeout=self.timeout)
            if response.status_code == 200:
                self.finished_flight.emit({"ok": True, "data": response.json()})
            else:
                error = response.json().get("error", "שגיאה לא ידועה")
                self.finished_flight.emit({"ok": False, "error": error})
        except requests.exceptions.Timeout:
            self.finished_flight.emit({"ok": False, "error": "timeout"})
        except Exception as e:
            self.finished_flight.emit({"ok": False, "error": str(e)})


class GaugeWidget(QWidget):
    """
    שעון מד-מהירות (קשת 270°, אזורי צבע אדום/צהוב/ירוק, מחוג) שמציג אחוז תקינות בודד —
    נצרך ברשת 3×3 (שרת × סוג בדיקה) בלשונית "סקירה" של הדשבורד. value=None (לפני
    שהבדיקה הרלוונטית רצה בכלל) מצויר כקשת אפורה עם "—" במקום מספר.
    """
    _BANDS = ((0, 60, "#f38ba8"), (60, 90, "#f9e2af"), (90, 100, "#a6e3a1"))  # אדום / צהוב / ירוק
    _START_ANGLE = 225.0  # תחילת הקשת (למטה-שמאל, במעלות בקונבנציית Qt: 0°=3 שעונים, CCW חיובי)
    _SWEEP = 270.0        # טווח הקשת (מעלות) — נגמר ב-225-270=-45° (למטה-ימין)

    def __init__(self, parent=None):
        super().__init__(parent)
        self._value = None  # None = אין נתונים עדיין — קובע את מיקום המחוג/צבע (תמיד 0-100)
        self._display_text = None  # טקסט מותאם במרכז (למשל "142 MB") — None משתמש בברירת המחדל "{value:.0f}%"
        self.setFixedSize(120, 120)

    def setValue(self, value, display_text=None):
        """ value: מיקום המחוג בטווח 0–100 (100=ירוק/הכי טוב), או None להצגת "אין נתונים".
        display_text: טקסט חלופי במרכז השעון (למשל ערך גולמי ביחידות אמיתיות) — כשלא סופק
        מוצג "{value:.0f}%" הרגיל, שימושי לשעוני תקינות/עומס/אבטחה הקיימים. """
        self._value = value
        self._display_text = display_text
        self.update()

    def paintEvent(self, event):
        painter = QPainter(self)
        painter.setRenderHint(QPainter.Antialiasing)

        side = min(self.width(), self.height())
        margin = 16
        rect = QRectF((self.width() - side) / 2 + margin, (self.height() - side) / 2 + margin,
                       side - 2 * margin, side - 2 * margin)
        cx, cy = self.width() / 2.0, self.height() / 2.0
        radius = rect.width() / 2.0

        # קשת רקע אפורה על כל הטווח
        painter.setPen(QPen(QColor("#313244"), 10, Qt.SolidLine, Qt.RoundCap))
        painter.drawArc(rect, int(self._START_ANGLE * 16), int(-self._SWEEP * 16))

        # שלושת אזורי הצבע לפי סף (אדום/צהוב/ירוק)
        for lo, hi, color in self._BANDS:
            start_angle = self._START_ANGLE - (lo / 100.0) * self._SWEEP
            span_angle = -((hi - lo) / 100.0) * self._SWEEP
            painter.setPen(QPen(QColor(color), 10, Qt.SolidLine, Qt.FlatCap))
            painter.drawArc(rect, int(start_angle * 16), int(span_angle * 16))

        if self._value is None:
            painter.setPen(QColor("#585b70"))
            painter.setFont(QFont("Segoe UI", 15, QFont.Bold))
            painter.drawText(self.rect(), Qt.AlignCenter, "—")
            return

        value = max(0.0, min(100.0, self._value))
        angle_deg = self._START_ANGLE - (value / 100.0) * self._SWEEP
        angle_rad = math.radians(angle_deg)
        needle_len = radius - 8
        nx = cx + needle_len * math.cos(angle_rad)
        ny = cy - needle_len * math.sin(angle_rad)  # y הפוך — Qt מתחיל מלמעלה

        painter.setPen(QPen(QColor("#cdd6f4"), 3))
        painter.drawLine(QPointF(cx, cy), QPointF(nx, ny))
        painter.setPen(Qt.NoPen)
        painter.setBrush(QColor("#cdd6f4"))
        painter.drawEllipse(QPointF(cx, cy), 5, 5)

        painter.setPen(QColor("#cdd6f4"))
        painter.setFont(QFont("Segoe UI", 13, QFont.Bold))
        text_rect = QRectF(0, cy + radius * 0.32, self.width(), 24)
        painter.drawText(text_rect, Qt.AlignCenter, self._display_text if self._display_text is not None else f"{value:.0f}%")


class ProcessDashboard(QDialog):
    """
    חלון נפרד (לא-מודלי) למעקב חי אחר 3 שרתי ה-Flask: סטטוס תהליך (פעיל/כבוי, PID,
    זמן ריצה, CPU/זיכרון דרך psutil), מטריקות קריאות API לכל endpoint (נשלף מ-GET
    /metrics של כל שרת, ר' metrics.py), ותצוגת יומן חי המשקפת את self.logs.
    כל הפעולות החוסמות (HTTP, psutil) רצות ב-MetricsWorker על thread נפרד.
    """
    SERVERS = [
        ("geo_server_process", "GeoServer", GEO_PORT),
        ("weather_server_process", "WeatherServer", WEATHER_PORT),
        ("flight_server_process", "FlightServer", FLIGHT_PORT),
    ]
    REFRESH_SEC = 1.5  # תדירות רענון הדשבורד

    def __init__(self, app_ref, parent=None):
        super().__init__(parent)
        self.app_ref = app_ref  # הפניה ל-MapApp — גישה לתהליכים וליומן
        self.setWindowTitle("דשבורד מעקב תהליכים")
        # QDialog לא מציג כפתור מזעור כברירת מחדל ב-Windows — מוסיפים אותו במפורש
        # (כפתור מקסום לא מתבקש, אבל מזעור וסגירה כן) כדי שהחלון יתנהג כמו חלון רגיל.
        self.setWindowFlags(self.windowFlags() | Qt.WindowMinimizeButtonHint | Qt.WindowCloseButtonHint)
        self.resize(820, 980)
        if parent is not None:
            self.setStyleSheet(parent.styleSheet())  # ירושת ערכת הנושא הכהה מהחלון הראשי

        layout = QVBoxLayout(self)

        # ארבע לשוניות — סקירה (שעונים), סטטוס/מטריקות רגיל, בדיקת תקינות, ובדיקת אבטחה —
        # במקום ערימה אנכית אחת שהייתה נהיית עמוסה מדי עם כל הטבלאות יחד.
        self.tabs = QTabWidget()
        layout.addWidget(self.tabs)

        # --- לשונית 0: סקירה כללית — רשת שעונים 3×3 (שרת × תקינות/עומס/אבטחה) ---
        overview_tab = QWidget()
        overview_layout = QVBoxLayout(overview_tab)

        overview_header = QHBoxLayout()
        overview_label = QLabel("סקירה כללית")
        overview_label.setObjectName("sectionLabel")
        overview_header.addWidget(overview_label)
        overview_header.addStretch()
        self.overview_run_button = QPushButton("▶ הרץ הכל")
        self.overview_run_button.clicked.connect(self.run_all_checks)
        overview_header.addWidget(self.overview_run_button)
        overview_layout.addLayout(overview_header)

        gauge_grid = QGridLayout()
        gauge_grid.setHorizontalSpacing(24)
        gauge_grid.setVerticalSpacing(8)

        self._GAUGE_CATEGORIES = [("health", "תקינות"), ("load", "עומס"), ("security", "אבטחה")]
        self._GAUGE_SERVERS = ["GeoServer", "WeatherServer", "FlightServer"]

        for col, (_, cat_label) in enumerate(self._GAUGE_CATEGORIES, start=1):
            col_label = QLabel(cat_label)
            col_label.setAlignment(Qt.AlignCenter)
            col_label.setObjectName("sectionLabel")
            gauge_grid.addWidget(col_label, 0, col)

        self.gauges = {}  # {(server, category): GaugeWidget}
        for row, server in enumerate(self._GAUGE_SERVERS, start=1):
            row_label = QLabel(server)
            row_label.setAlignment(Qt.AlignCenter)
            gauge_grid.addWidget(row_label, row, 0)
            for col, (category, _) in enumerate(self._GAUGE_CATEGORIES, start=1):
                gauge = GaugeWidget()
                self.gauges[(server, category)] = gauge
                gauge_grid.addWidget(gauge, row, col, Qt.AlignCenter)

        overview_layout.addLayout(gauge_grid)

        # רשת שעונים שנייה — מדדים בזמן אמת (CPU/זיכרון/latency/שגיאות), נגזרים ישירות
        # מה-tick השוטף של MetricsWorker (כל REFRESH_SEC) ולכן מתעדכנים לבד ברקע, בלי
        # תלות בלחיצה על "הרץ הכל" — בשונה משלושת השעונים למעלה שדורשים בדיקה יזומה.
        live_label = QLabel(f"מדדים בזמן אמת (מתעדכן אוטומטית כל {self.REFRESH_SEC:g} שניות)")
        live_label.setObjectName("sectionLabel")
        overview_layout.addWidget(live_label)

        live_gauge_grid = QGridLayout()
        live_gauge_grid.setHorizontalSpacing(24)
        live_gauge_grid.setVerticalSpacing(8)

        self._LIVE_CATEGORIES = [
            ("cpu", "CPU"), ("ram", "זיכרון"), ("latency", "זמן תגובה"), ("errors", "שגיאות"),
        ]

        for col, (_, cat_label) in enumerate(self._LIVE_CATEGORIES, start=1):
            col_label = QLabel(cat_label)
            col_label.setAlignment(Qt.AlignCenter)
            col_label.setObjectName("sectionLabel")
            live_gauge_grid.addWidget(col_label, 0, col)

        for row, server in enumerate(self._GAUGE_SERVERS, start=1):
            row_label = QLabel(server)
            row_label.setAlignment(Qt.AlignCenter)
            live_gauge_grid.addWidget(row_label, row, 0)
            for col, (category, _) in enumerate(self._LIVE_CATEGORIES, start=1):
                gauge = GaugeWidget()
                self.gauges[(server, category)] = gauge  # אותו מילון כמו שעוני תקינות/עומס/אבטחה למעלה
                live_gauge_grid.addWidget(gauge, row, col, Qt.AlignCenter)

        overview_layout.addLayout(live_gauge_grid)
        overview_layout.addStretch()

        self.tabs.addTab(overview_tab, "סקירה")
        self._last_health_results = []    # תוצאות הריצה האחרונה — נצרך גם ע"י _update_gauges
        self._last_security_findings = []  # ממצאי הריצה האחרונה — נצרך גם ע"י _update_gauges

        # --- לשונית 1: סטטוס שרתים + מטריקות API + יומן ---
        status_tab = QWidget()
        status_layout = QVBoxLayout(status_tab)

        proc_label = QLabel("סטטוס שרתים")
        proc_label.setObjectName("sectionLabel")
        status_layout.addWidget(proc_label)

        self.proc_table = QTableWidget(len(self.SERVERS), 6)
        self.proc_table.setHorizontalHeaderLabels(["שרת", "פורט", "סטטוס", "PID", "זמן ריצה", "CPU / זיכרון"])
        self.proc_table.verticalHeader().setVisible(False)
        self.proc_table.setEditTriggers(QAbstractItemView.NoEditTriggers)
        self.proc_table.setSelectionMode(QAbstractItemView.NoSelection)
        self.proc_table.horizontalHeader().setSectionResizeMode(QHeaderView.Stretch)
        self.proc_table.setFixedHeight(150)
        status_layout.addWidget(self.proc_table)

        api_label = QLabel("מטריקות קריאות API")
        api_label.setObjectName("sectionLabel")
        status_layout.addWidget(api_label)

        self.api_table = QTableWidget(0, 6)
        self.api_table.setHorizontalHeaderLabels(["שרת", "נתיב", "קריאות", "שגיאות", "זמן ממוצע (ms)", "קריאה אחרונה"])
        self.api_table.verticalHeader().setVisible(False)
        self.api_table.setEditTriggers(QAbstractItemView.NoEditTriggers)
        self.api_table.setSelectionMode(QAbstractItemView.NoSelection)
        self.api_table.horizontalHeader().setSectionResizeMode(QHeaderView.Stretch)
        status_layout.addWidget(self.api_table)

        log_label = QLabel("יומן חי")
        log_label.setObjectName("sectionLabel")
        status_layout.addWidget(log_label)

        self.log_view = QTextEdit()
        self.log_view.setReadOnly(True)
        self.log_view.setMaximumHeight(160)
        for line in self.app_ref.logs[-200:]:  # מילוי ראשוני מהיומן הקיים
            self.log_view.append(f'<span style="color:#cdd6f4;">{line}</span>')
        status_layout.addWidget(self.log_view)

        self.tabs.addTab(status_tab, "שרתים ומטריקות")

        # --- לשונית 2: בדיקת תקינות (test_requests.py) ---
        health_tab = QWidget()
        health_layout = QVBoxLayout(health_tab)

        health_header = QHBoxLayout()
        health_label = QLabel("בדיקת תקינות (Health Check)")
        health_label.setObjectName("sectionLabel")
        health_header.addWidget(health_label)
        health_header.addStretch()
        self.health_run_button = QPushButton("▶ הרץ בדיקה")
        self.health_run_button.clicked.connect(self.run_health_check)
        health_header.addWidget(self.health_run_button)
        health_layout.addLayout(health_header)

        self.health_summary_label = QLabel("לא הורצה בדיקה עדיין")
        health_layout.addWidget(self.health_summary_label)

        self.health_table = QTableWidget(0, 5)
        self.health_table.setHorizontalHeaderLabels(["שרת", "בדיקה", "סטטוס", "זמן (ms)", "הודעה"])
        self.health_table.verticalHeader().setVisible(False)
        self.health_table.setEditTriggers(QAbstractItemView.NoEditTriggers)
        self.health_table.setSelectionMode(QAbstractItemView.NoSelection)
        self.health_table.horizontalHeader().setSectionResizeMode(QHeaderView.Stretch)
        health_layout.addWidget(self.health_table)

        self.tabs.addTab(health_tab, "בדיקת תקינות")
        self.health_worker = None  # מופע HealthCheckWorker פעיל — None כשאין בדיקה רצה

        # --- לשונית 3: בדיקת אבטחה (security_checks.py) ---
        security_tab = QWidget()
        security_layout = QVBoxLayout(security_tab)

        security_header = QHBoxLayout()
        security_label = QLabel("בדיקת אבטחה (Security Scan)")
        security_label.setObjectName("sectionLabel")
        security_header.addWidget(security_label)
        security_header.addStretch()
        self.security_run_button = QPushButton("🔒 הרץ סריקה")
        self.security_run_button.clicked.connect(self.run_security_check)
        security_header.addWidget(self.security_run_button)
        security_layout.addLayout(security_header)

        self.security_summary_label = QLabel("לא הורצה סריקה עדיין")
        security_layout.addWidget(self.security_summary_label)

        self.security_table = QTableWidget(0, 5)
        self.security_table.setHorizontalHeaderLabels(["בדיקה", "חומרה", "תוצאה", "הודעה", "המלצה לתיקון"])
        self.security_table.verticalHeader().setVisible(False)
        self.security_table.setEditTriggers(QAbstractItemView.NoEditTriggers)
        self.security_table.setSelectionMode(QAbstractItemView.NoSelection)
        self.security_table.horizontalHeader().setSectionResizeMode(QHeaderView.Stretch)
        security_layout.addWidget(self.security_table)

        self.tabs.addTab(security_tab, "אבטחה")
        self.security_worker = None  # מופע SecurityCheckWorker פעיל — None כשאין סריקה רצה

        # כל העבודה החוסמת (HTTP ל-/metrics, psutil) רצה ב-thread נפרד; כאן רק מציירים
        # את התוצאה המוכנה שהוא שולח — כך שה-GUI (כולל תצוגת המפה בחלון הראשי) לא נתקע.
        self.worker = MetricsWorker(self.app_ref, self.REFRESH_SEC, self)
        self.worker.resultReady.connect(self._apply_data)
        self.worker.start()

    def append_log_line(self, log_message, is_success=None):
        """ נקרא מ-MapApp.log_action בכל הודעת יומן חדשה, כדי לשקף אותה כאן חי. """
        color = "#a6e3a1" if is_success is True else "#f38ba8" if is_success is False else "#cdd6f4"
        self.log_view.append(f'<span style="color:{color};">{log_message}</span>')
        scrollbar = self.log_view.verticalScrollBar()
        scrollbar.setValue(scrollbar.maximum())

    _CPU_GAUGE_CEILING = 100.0   # % ניצול CPU (סכום על כל עץ התהליך) שממנו ואילך השעון אדום מלא
    _RAM_GAUGE_CEILING = 500.0   # MB RSS (סכום על כל עץ התהליך) שממנו ואילך השעון אדום מלא
    _LATENCY_GAUGE_CEILING = 500.0  # ms זמן תגובה ממוצע שממנו ואילך השעון אדום מלא

    def _apply_data(self, proc_rows, api_rows):
        """ Slot מהיר בלבד (ללא I/O) שמצייר את התוצאות שחושבו ב-MetricsWorker לתוך הטבלאות,
        וגם מעדכן את שעוני "מדדים בזמן אמת" (CPU/זיכרון/latency/שגיאות) — בשונה משעוני
        תקינות/עומס/אבטחה, אלה מתעדכנים כאן לבד בכל tick ולא רק בלחיצת "הרץ". """
        for row, (label, port, running, pid_str, uptime_str, res_str, cpu_total, rss_mb) in enumerate(proc_rows):
            self._set_cell(self.proc_table, row, 0, label)
            self._set_cell(self.proc_table, row, 1, str(port))
            status_item = QTableWidgetItem("● פעיל" if running else "○ כבוי")
            status_item.setForeground(QColor("#a6e3a1" if running else "#585b70"))
            self.proc_table.setItem(row, 2, status_item)
            self._set_cell(self.proc_table, row, 3, pid_str)
            self._set_cell(self.proc_table, row, 4, uptime_str)
            self._set_cell(self.proc_table, row, 5, res_str)

            self._set_cost_gauge(label, "cpu", cpu_total, self._CPU_GAUGE_CEILING, "%", decimals=1)
            self._set_cost_gauge(label, "ram", rss_mb, self._RAM_GAUGE_CEILING, " MB", decimals=0)

        self.api_table.setRowCount(len(api_rows))
        per_server = {}  # {server: [count_total, errors_total, weighted_ms_sum]} — לצבירת שעוני latency/שגיאות
        for r, (label, endpoint, count, errors, avg_ms, last_call) in enumerate(api_rows):
            self._set_cell(self.api_table, r, 0, label)
            self._set_cell(self.api_table, r, 1, endpoint)
            self._set_cell(self.api_table, r, 2, str(count))
            err_item = QTableWidgetItem(str(errors))
            if errors > 0:
                err_item.setForeground(QColor("#f38ba8"))
            self.api_table.setItem(r, 3, err_item)
            self._set_cell(self.api_table, r, 4, str(avg_ms))
            self._set_cell(self.api_table, r, 5, last_call)

            agg = per_server.setdefault(label, [0, 0, 0.0])
            agg[0] += count
            agg[1] += errors
            agg[2] += avg_ms * count  # משוקלל לפי מספר קריאות — endpoint שנקרא הרבה משפיע יותר על הממוצע

        for server in self._GAUGE_SERVERS:
            count_total, errors_total, weighted_ms_sum = per_server.get(server, (0, 0, 0.0))
            avg_latency = weighted_ms_sum / count_total if count_total else None
            self._set_cost_gauge(server, "latency", avg_latency, self._LATENCY_GAUGE_CEILING, " ms", decimals=0)

            if count_total:
                self._set_gauge(server, "errors", (count_total - errors_total, count_total),
                                 display_text=f"{errors_total}/{count_total}")
            else:
                self._set_gauge(server, "errors", None)

    def _set_cost_gauge(self, server, category, raw_value, ceiling, unit, decimals=0):
        """ שעון 'עלות' (CPU/זיכרון/latency) — ככל שהערך הגולמי נמוך יותר ביחס ל-ceiling, הציון
        גבוה יותר (ירוק) — בניגוד לשעוני תקינות/עומס/אבטחה שם ערך גבוה=טוב. raw_value=None
        (שרת כבוי/אין עדיין קריאות) מוצג כ"אין נתונים". """
        gauge = self.gauges.get((server, category))
        if gauge is None:
            return
        if raw_value is None:
            gauge.setValue(None)
            return
        score = max(0.0, 100.0 - min(100.0, (raw_value / ceiling) * 100.0))
        gauge.setValue(score, display_text=f"{raw_value:.{decimals}f}{unit}")

    def run_health_check(self):
        """ מריץ בדיקת תקינות מלאה (test_requests.run_health_checks) על thread נפרד — שומר את ה-GUI חי גם כשבדיקה בודדת (למשל /los, /flight_search) לוקחת עד 20 שניות. """
        if self.health_worker is not None and self.health_worker.isRunning():
            return  # בדיקה כבר רצה — מונע הרצות כפולות בלחיצה חוזרת
        self.health_run_button.setEnabled(False)
        self.health_summary_label.setText("מריץ בדיקה...")
        self.health_summary_label.setStyleSheet("")
        self.health_table.setRowCount(0)
        self.health_worker = HealthCheckWorker(self)
        self.health_worker.progressReady.connect(self._append_health_row)
        self.health_worker.finished_results.connect(self._finish_health_check)
        self.health_worker.start()

    def _append_health_row(self, result):
        """ מוסיף שורת תוצאה בודדת לטבלה מיד עם קבלתה — הטבלה מתמלאת בהדרגה במקום לקפוץ בסוף. """
        row = self.health_table.rowCount()
        self.health_table.insertRow(row)
        self._set_cell(self.health_table, row, 0, result.server)
        self._set_cell(self.health_table, row, 1, result.name)
        status_item = QTableWidgetItem("✓ תקין" if result.ok else "✗ שגיאה")
        status_item.setForeground(QColor("#a6e3a1" if result.ok else "#f38ba8"))
        self.health_table.setItem(row, 2, status_item)
        self._set_cell(self.health_table, row, 3, f"{result.elapsed_ms:.0f}")
        self._set_cell(self.health_table, row, 4, result.message)

    def _finish_health_check(self, results):
        """ מציג את אחוז התקינות הכולל ופירוט תקין/סה"כ לכל שרת — כך שרואים מיד גם ציון כללי וגם איזה שרת ספציפי לא תקין. """
        self.health_run_button.setEnabled(True)
        self._last_health_results = results
        self._update_gauges()
        health_percent, per_server = summarize(results)
        if health_percent >= 90:
            color = "#a6e3a1"  # ירוק — תקין
        elif health_percent >= 60:
            color = "#f9e2af"  # צהוב — תקין חלקית
        else:
            color = "#f38ba8"  # אדום — בעייתי
        per_server_text = "   |   ".join(f"{server}: {ok}/{total}" for server, (ok, total) in per_server.items())
        self.health_summary_label.setText(f"תקינות כוללת: {health_percent}%    ({per_server_text})")
        self.health_summary_label.setStyleSheet(f"color: {color}; font-weight: bold;")

    def run_security_check(self):
        """ מריץ סריקת אבטחה מלאה (security_checks.run_security_checks) על thread נפרד — כוללת pip-audit וסריקת APK שעלולות לקחת עד כ-2 דקות. """
        if self.security_worker is not None and self.security_worker.isRunning():
            return  # סריקה כבר רצה — מונע הרצות כפולות בלחיצה חוזרת
        self.security_run_button.setEnabled(False)
        self.security_summary_label.setText("מריץ סריקה...")
        self.security_summary_label.setStyleSheet("")
        self.security_table.setRowCount(0)
        self.security_worker = SecurityCheckWorker(self)
        self.security_worker.progressReady.connect(self._append_security_row)
        self.security_worker.finished_findings.connect(self._finish_security_check)
        self.security_worker.start()

    def _append_security_row(self, finding):
        """ מוסיף שורת ממצא בודד לטבלה מיד עם קבלתו. """
        row = self.security_table.rowCount()
        self.security_table.insertRow(row)
        self._set_cell(self.security_table, row, 0, finding.check)
        severity_colors = {"high": "#f38ba8", "medium": "#f9e2af", "low": "#89b4fa", "info": "#585b70"}
        severity_item = QTableWidgetItem(finding.severity)
        severity_item.setForeground(QColor(severity_colors.get(finding.severity, "#cdd6f4")))
        self.security_table.setItem(row, 1, severity_item)
        result_item = QTableWidgetItem("✓ תקין" if finding.ok else "⚠ ממצא")
        result_item.setForeground(QColor("#a6e3a1" if finding.ok else severity_colors.get(finding.severity, "#f38ba8")))
        self.security_table.setItem(row, 2, result_item)
        self._set_cell(self.security_table, row, 3, finding.message)
        self._set_cell(self.security_table, row, 4, finding.remediation if not finding.ok else "—")

    def _finish_security_check(self, findings):
        """ מציג כמה ממצאים נמצאו ובאיזו חומרה — כדי שרואים מיד אם יש משהו לטפל בו. """
        self.security_run_button.setEnabled(True)
        self._last_security_findings = findings
        self._update_gauges()
        issue_count, severity_counts = summarize_findings(findings)
        if issue_count == 0:
            color = "#a6e3a1"  # ירוק — לא נמצאו ממצאים
            self.security_summary_label.setText("לא נמצאו ממצאים")
        else:
            color = "#f38ba8" if severity_counts.get("high") else "#f9e2af"
            parts = "   |   ".join(f"{v} {k}" for k, v in severity_counts.items() if v)
            self.security_summary_label.setText(f"נמצאו {issue_count} ממצאים:    ({parts})")
        self.security_summary_label.setStyleSheet(f"color: {color}; font-weight: bold;")

    def run_all_checks(self):
        """ מריץ גם בדיקת תקינות וגם סריקת אבטחה במקביל (כל אחת ב-thread נפרד משלה) —
        כפתור "הרץ הכל" בלשונית הסקירה. השעונים מתעדכנים בהדרגה ככל שכל בדיקה מסיימת. """
        self.run_health_check()
        self.run_security_check()

    def _update_gauges(self):
        """ מחשב אחוז תקין/סה"כ לכל תא ברשת (שרת × תקינות/עומס/אבטחה) מתוך תוצאות הריצה
        האחרונות, ומעדכן את שעוני ה-GaugeWidget בהתאם. ממצאי אבטחה "Global" (pip-audit,
        APK) לא שייכים לשרת ספציפי — נספרים בציון האבטחה של כל שלושת השרתים כאחד. """
        health_by_server = {}
        load_by_server = {}
        for r in self._last_health_results:
            bucket = load_by_server if getattr(r, "category", "health") == "load" else health_by_server
            ok, total = bucket.get(r.server, (0, 0))
            bucket[r.server] = (ok + (1 if r.ok else 0), total + 1)

        security_by_server = {}
        global_ok, global_total = 0, 0
        for f in self._last_security_findings:
            if f.server == "Global":
                global_ok += 1 if f.ok else 0
                global_total += 1
            else:
                ok, total = security_by_server.get(f.server, (0, 0))
                security_by_server[f.server] = (ok + (1 if f.ok else 0), total + 1)

        for server in self._GAUGE_SERVERS:
            self._set_gauge(server, "health", health_by_server.get(server))
            self._set_gauge(server, "load", load_by_server.get(server))

            sec_ok, sec_total = security_by_server.get(server, (0, 0))
            combined_total = sec_total + global_total
            if combined_total == 0:
                self._set_gauge(server, "security", None)
            else:
                self._set_gauge(server, "security", (sec_ok + global_ok, combined_total))

    def _set_gauge(self, server, category, data, display_text=None):
        gauge = self.gauges.get((server, category))
        if gauge is None:
            return
        if not data or data[1] == 0:
            gauge.setValue(None)
        else:
            ok, total = data
            gauge.setValue(round(100.0 * ok / total, 1), display_text=display_text)

    @staticmethod
    def _set_cell(table, row, col, text):
        table.setItem(row, col, QTableWidgetItem(text))

    @staticmethod
    def _fmt_uptime(seconds):
        seconds = int(seconds)
        h, rem = divmod(seconds, 3600)
        m, s = divmod(rem, 60)
        return f"{h}:{m:02d}:{s:02d}" if h else f"{m}:{s:02d}"

    def closeEvent(self, event):
        self.worker.stop()  # עוצר את thread המדידה בצורה מסודרת לפני סגירה
        if self.health_worker is not None and self.health_worker.isRunning():
            # בדיקת תקינות עשויה עדיין לרוץ ברקע (עד 20 שניות לבדיקה) — מנתקים את ה-signals
            # כדי שהיא לא תנסה לעדכן widgets של דיאלוג שעומד להיהרס.
            try:
                self.health_worker.progressReady.disconnect(self._append_health_row)
                self.health_worker.finished_results.disconnect(self._finish_health_check)
            except TypeError:
                pass
        if self.security_worker is not None and self.security_worker.isRunning():
            # סריקת אבטחה עשויה לרוץ ברקע עד ~2 דקות (pip-audit) — אותו טיפול.
            try:
                self.security_worker.progressReady.disconnect(self._append_security_row)
                self.security_worker.finished_findings.disconnect(self._finish_security_check)
            except TypeError:
                pass
        self.app_ref._process_dashboard = None  # מאפשר פתיחה מחדש בלחיצה הבאה
        event.accept()


class MapApp(QMainWindow):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("ניהול מערכת מפה אינטראקטיבית")  # כותרת החלון
        self.setMinimumSize(900, 600)  # גודל מינימלי שמבטיח שהמפה תישאר שמישה
        self.resize(1280, 750)  # גודל פתיחה נוח — רחב מספיק למפה ולפאנל
        screen = QApplication.primaryScreen().geometry()  # קבלת גודל המסך הראשי לצורך מרכוז
        self.move((screen.width() - 1280) // 2, (screen.height() - 750) // 2)  # מרכוז החלון במסך
        self.map_view = QWebEngineView()  # תצוגת המפה המוטמעת
        self.map_view.setPage(LoggingWebEnginePage(self.map_view))  # עמוד מותאם שמתעד שגיאות JS עם קובץ ומספר שורה
        # הורדות מתוך הדף (ייצוא CSV של טבלת ירי / בדיקת מעקב מכ"ם): ב-QtWebEngine הורדה שאף אחד לא מאשר
        # (accept) מבוטלת בשקט — כך שעד עכשיו כפתורי הייצוא בדסקטופ לא שמרו כלום. המטפל שואל איפה לשמור.
        self.map_view.page().profile().downloadRequested.connect(self._on_download_requested)  # חיבור המטפל
        token_script = QWebEngineScript()  # T5 (F-031): הטוקן מוזרק בזמן ריצה, לא נכתב ל-map.html על הדיסק
        token_script.setName("maps_gui_app_token")  # T5: שם לזיהוי
        token_script.setSourceCode(app_token.fetch_wrapper_js(APP_TOKEN))  # T5: עוטף את fetch כך שכל בקשה לשרת מקומי נושאת X-App-Token
        token_script.setInjectionPoint(QWebEngineScript.DocumentCreation)  # T5: לפני כל סקריפט של הדף
        token_script.setWorldId(QWebEngineScript.MainWorld)  # T5: באותו עולם JS של המפה, כדי שה-fetch של הדף יעבור דרכו
        token_script.setRunsOnSubFrames(False)  # T5: רק המסמך הראשי
        self.map_view.page().scripts().insert(token_script)  # T5: חל גם על כל טעינה מחדש של המפה
        self.map_view.setUrl(QUrl.fromLocalFile(os.path.abspath("map.html")))  # טעינת המפה בנתיב מוחלט — נדרש ב-QWebEngineView
        self.map_file = os.path.abspath("map.html")  # נתיב מוחלט לקובץ המפה לשימוש בטעינה מחדש
        self.geo_server_process = None      # תהליך GeoServer — None כשהשרת כבוי
        self.weather_server_process = None  # תהליך WeatherServer — None כשהשרת כבוי
        self.flight_server_process = None   # תהליך FlightServer — None כשהשרת כבוי
        self.logs = []  # רשימת הודעות הלוג שנצברו מאז הפעלת האפליקציה
        self.unread_log_count = 0  # מונה לוגים שלא נצפו — מוצג כ-badge על כפתור הפעמון
        self.weather_cache = {}  # cache בזיכרון: {(lat, lon): (weather_data, timestamp)} — מונע בקשות כפולות
        self.debounce_timer = QTimer()  # טיימר debounce — שולח בקשה רק אחרי שהמשתמש הפסיק להקליד
        self.debounce_timer.setSingleShot(True)  # הטיימר יורה פעם אחת בלבד לכל הפעלה
        self.debounce_timer.timeout.connect(self.submit_coordinates)  # בסיום ה-debounce — שליחת הקואורדינטות
        self.settings = QSettings("MapApp", "MapGUI")  # אחסון הגדרות קבועות (היסטוריית ערים) בין הפעלות
        self._map_created = False  # האם המפה נוצרה לפחות פעם אחת — קובע אם לאפס JS או לייצר מחדש
        self._process_dashboard = None  # מופע יחיד של חלון דשבורד התהליכים — None כשסגור
        self._kill_zombie_servers()  # הרג שרתים שנשארו רצים מהפעלות קודמות
        self.init_ui()  # בניית ממשק המשתמש

    def _kill_zombie_servers(self):
        """ הורג תהליכים שנשארו רצים על פורטי השרתים מהפעלות קודמות. """
        for port in [WEATHER_PORT, GEO_PORT, FLIGHT_PORT]:
            try:
                result = subprocess.run(['netstat', '-ano'], capture_output=True, text=True)
                for line in result.stdout.splitlines():
                    if f':{port} ' in line and 'LISTENING' in line:
                        pid = line.strip().split()[-1]
                        subprocess.run(['taskkill', '/F', '/PID', pid], capture_output=True)
            except Exception:
                pass

    def log_action(self, message, is_success=None):
        """ פונקציה שמוסיפה את ההודעה לרשימת הלוגים עם תאריך ושעה. """
        timestamp = QDateTime.currentDateTime().toString("yyyy-MM-dd hh:mm:ss")  # חותמת זמן לכל הודעה
        log_message = f"{timestamp} - {message}"  # הרכבת הודעת הלוג המלאה

        self.logs.append(log_message)  # הוספה לרשימה הפנימית לצורך שמירה וייצוא

        if len(self.logs) > MAX_LOG_LINES:  # חיתוך רשימה ל-500 שורות — מונע האטה עם הזמן
            self.logs = self.logs[-MAX_LOG_LINES:]

        self.update_log_view(message, is_success)  # עדכון תצוגה עם צביעה לפי סוג ההודעה

        if self._process_dashboard is not None:  # שיקוף חי ליומן הדשבורד אם הוא פתוח
            self._process_dashboard.append_log_line(log_message, is_success)

        if not self.log_area.isVisible():  # רק כשהלוג סגור — עדכון badge
            self.unread_log_count += 1  # הגדלת מונה לוגים שלא נצפו
            self.badge_label.setText(str(self.unread_log_count))  # הצגת המספר על הbadge
            self.badge_label.setVisible(True)  # הצגת ה-badge

        self.statusBar().showMessage(message, 4000)  # הצגת ההודעה האחרונה ב-Status bar ל-4 שניות
        logging.info(log_message)  # כתיבה לקובץ הלוג

    def log_process_action(self, process_name, action, success=True):
        """
        פונקציה שמבצעת רישום של כל פעולה הקשורה בתהליך.
        :param process_name: שם התהליך (למשל, GeoServer או WeatherServer)
        :param action: פעולה שמתבצעת (הפעלה/עצירה)
        :param success: האם הפעולה הצליחה או לא
        """
        status = "הצליחה" if success else "נכשלה"
        self.log_action(f"פעולה '{action}' על {process_name} {status}.", is_success=success)

    def open_process_dashboard(self):
        """ פותח (או מעלה לחזית) את חלון דשבורד מעקב התהליכים. מופע יחיד — לא נפתח כפול. """
        if self._process_dashboard is None:
            self._process_dashboard = ProcessDashboard(self, self)
            self._process_dashboard.show()
        else:
            self._process_dashboard.raise_()
            self._process_dashboard.activateWindow()

    def update_log_view(self, message="", is_success=None):
        """ הוספת שורת לוג אחת עם צבע מתאים — מהיר יותר מ-setPlainText מחדש בכל פעם. """
        if is_success is True:
            color = "#a6e3a1"  # ירוק להצלחה
        elif is_success is False:
            color = "#f38ba8"  # אדום לשגיאה
        else:
            color = "#cdd6f4"  # אפור-לבן למידע רגיל

        timestamp = QDateTime.currentDateTime().toString("yyyy-MM-dd hh:mm:ss")  # חותמת זמן לתצוגה
        html_line = f'<span style="color:{color}">{timestamp} - {message}</span>'  # שורה מעוצבת ב-HTML
        self.log_area.append(html_line)  # append מוסיף שורה בודדת — יעיל מ-setPlainText כולו

        sb = self.log_area.verticalScrollBar()  # גלילה אוטומטית לתחתית בכל הוספה
        sb.setValue(sb.maximum())  # גלילה לשורה האחרונה

    def update_bell_icon(self, color):
        """ עדכון אייקון פעמון בצבע מתאים """
        if color == "green":
            bell_icon = QIcon(os.path.join("ICONS", "bell_icon_green.png"))  # אייקון ירוק — שרתים פעילים
        elif color == "red":
            bell_icon = QIcon(os.path.join("ICONS", "bell_icon_red.png"))  # אייקון אדום — שגיאה
        else:
            bell_icon = QIcon(os.path.join("ICONS", "bell_icon.png"))  # אייקון ברירת מחדל

        self.toggle_log_button.setIcon(bell_icon)  # עדכון האייקון על הכפתור

    # ── שיטות עזר חדשות ──

    def _restart_debounce(self):
        """ מאפס את טיימר ה-debounce — הבקשה תישלח רק 600ms אחרי שינוי אחרון. """
        self.debounce_timer.start(600)  # כל שינוי ב-Spinbox מאפס את הספירה לאחור

    def show_about_dialog(self):
        """דיאלוג אודות: הודעת זכויות היוצרים, גרסה, ורכיבי צד-שלישי עיקריים (רשימה מלאה ב-THIRD_PARTY_NOTICES.md)."""
        text = (  # תוכן הדיאלוג — HTML פשוט ש-QMessageBox מציג
            f"<b>מפה אינטראקטיבית</b> — גרסה {APP_VERSION}<br>"  # שם האפליקציה וגרסה ממקור-האמת (קובץ VERSION)
            "Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.<br>"  # הודעת זכויות היוצרים של הבעלים
            "<a href='https://israelalaluf.com'>israelalaluf.com</a><br><br>"  # כתובת ליצירת קשר
            "רכיבי צד-שלישי עיקריים: PyQt5 / Qt (GPL-3.0 / LGPL-3.0), Flask, requests, Leaflet, "  # רכיבים מרכזיים ורישיונם
            "FlightRadarAPI ועוד — הרשימה המלאה ורישיונותיהם בקובץ THIRD_PARTY_NOTICES.md בשורש הפרויקט.<br>"  # הפניה לקובץ ההודעות המלא
            "נתוני מפה: © OpenStreetMap contributors (ODbL), OpenTopoMap (CC-BY-SA), Esri, Open-Meteo.com (CC BY 4.0), OpenWeather (ODbL)."  # קרדיט מקורות נתונים
        )
        box = QMessageBox(self)  # דיאלוג מודאלי ביחס לחלון הראשי
        box.setWindowTitle("אודות")  # כותרת הדיאלוג
        box.setTextFormat(Qt.RichText)  # מאפשר HTML וקישור
        box.setText(text)  # הצבת התוכן
        box.setLayoutDirection(Qt.RightToLeft)  # כיוון עברית
        box.exec_()  # הצגה והמתנה לסגירה

    def _load_city_history(self):
        """ טוען רשימת ערים אחרונות מ-QSettings ומאכלס את ה-ComboBox. """
        history = self.settings.value("city_history", [])  # קריאה מ-QSettings — רשימה ריקה אם לא קיים
        if isinstance(history, str):  # QSettings מחזיר str אם רק פריט אחד נשמר
            history = [history]
        for city in history:
            self.city_name_input.addItem(city)  # הוספת כל עיר כאפשרות בתפריט

    def _save_city_to_history(self, city_name):
        """ שומר עיר בהיסטוריה ב-QSettings ומעדכן את ה-ComboBox. """
        history = self.settings.value("city_history", [])  # קריאת ההיסטוריה הקיימת
        if isinstance(history, str):
            history = [history]
        if city_name in history:  # הסרת הכניסה הישנה אם קיימת — נוסיף אותה בראש
            history.remove(city_name)
        history.insert(0, city_name)  # הוספה לראש הרשימה — האחרון ראשון
        history = history[:10]  # שמירת 10 ערים אחרונות בלבד
        self.settings.setValue("city_history", history)  # כתיבה בחזרה ל-QSettings
        self.city_name_input.clear()  # ניקוי ה-ComboBox לפני אכלוס מחדש
        for city in history:
            self.city_name_input.addItem(city)  # אכלוס ה-ComboBox מחדש עם הסדר המעודכן

    def center_map_israel(self):
        """ מחזיר את מרכז המפה מעל ישראל עם zoom מתאים. """
        self.map_view.page().runJavaScript(
            "map.setView([31.7683, 35.2137], 8);"  # Leaflet: setView([lat, lng], zoom)
        )
        self.log_action("המפה מורכזת מעל ישראל.")  # תיעוד הפעולה

    def clear_map_markers(self):
        """ מוחק את כל הסמנים וה-InfoWindows מהמפה דרך JavaScript. """
        self.map_view.page().runJavaScript("""
            if (typeof allMarkers !== 'undefined') {
                allMarkers.forEach(function(m) { m.remove(); });  /* Leaflet: remove() מסיר מהמפה */
                allMarkers = [];
            }
        """)
        self.log_action("כל הסמנים נמחקו מהמפה.")  # תיעוד

    def update_heatmap_opacity(self, value):
        """ שולח את ערך ה-Slider כ-opacity לשכבת מפת החום הטמפרטורה ב-JavaScript. """
        opacity = value / 100.0
        self.map_view.page().runJavaScript(f"setTempLayerOpacity({opacity});")

    def clear_logs(self):
        """ מנקה את תצוגת הלוגים ואת רשימת הלוגים הפנימית. """
        self.logs = []  # איפוס הרשימה הפנימית
        self.log_area.clear()  # ניקוי תצוגת ה-HTML
        self.unread_log_count = 0  # איפוס מונה הלוגים הלא-נקראים
        self.badge_label.setVisible(False)  # הסתרת ה-badge

    def _load_flight_history(self):
        """ טוען היסטוריית מספרי טיסות מ-QSettings לתוך ה-ComboBox. """
        history = self.settings.value("flight_history", [])  # קריאת היסטוריה — רשימה ריקה אם לא קיים
        if isinstance(history, str):  # QSettings מחזיר str אם רק פריט אחד נשמר
            history = [history]
        for flight in history:
            self.flight_input.addItem(flight)  # הוספת כל מספר טיסה לתפריט

    def _save_flight_to_history(self, flight_number):
        """ שומר מספר טיסה בהיסטוריה ב-QSettings ומעדכן את ה-ComboBox. """
        history = self.settings.value("flight_history", [])  # קריאת ההיסטוריה הקיימת
        if isinstance(history, str):
            history = [history]
        if flight_number in history:  # הסרת כניסה ישנה — נוסיף בראש
            history.remove(flight_number)
        history.insert(0, flight_number)  # הוספה לראש — האחרון ראשון
        history = history[:15]  # שמירת 15 טיסות אחרונות
        self.settings.setValue("flight_history", history)  # כתיבה ל-QSettings
        self.flight_input.clear()  # ניקוי לפני אכלוס מחדש
        for flight in history:
            self.flight_input.addItem(flight)  # אכלוס מחדש בסדר המעודכן

    def fetch_and_draw_flight(self):
        """ שולף מסלול טיסה מ-FlightServer (ב-thread נפרד — FlightFetchWorker) ומצייר אותו על המפה. """
        flight_number = self.flight_input.currentText().strip().upper()  # קריאת מספר הטיסה מה-ComboBox

        if not flight_number:
            self.log_action("לא הוזן מספר טיסה.", is_success=False)
            return

        self.log_action(f"מחפש טיסה: {flight_number}...")
        self.show_flight_button.setEnabled(False)  # נעילת הכפתור למניעת לחיצות כפולות בזמן הבקשה

        def _on_finished(result):
            self.show_flight_button.setEnabled(True)  # שחרור הכפתור בכל מקרה — הצלחה או כישלון, מקביל ל-finally הקודם
            if result["ok"]:
                route_data = result["data"]  # פירוק תשובת JSON עם נתוני המסלול
                trail_count = len(route_data.get("trail", []))  # מספר נקודות המסלול
                self.log_action(
                    f"נמצאה טיסה {route_data.get('callsign')} — {trail_count} נקודות מסלול",
                    is_success=True
                )
                self._draw_flight_on_map(route_data)  # ציור המסלול על המפה
                self._save_flight_to_history(flight_number)  # שמירה בהיסטוריה
                self.clear_flight_button.setEnabled(True)  # אפשור כפתור ניקוי לאחר הצגה
            elif result["error"] == "timeout":
                self.log_action("פסק זמן בחיפוש הטיסה — נסה שנית.", is_success=False)
            else:
                self.log_action(f"שגיאה בשליפת טיסה: {result['error']}", is_success=False)

        # שומר הפניה ב-self כדי ש-Python/Qt לא ינקו את ה-thread תוך כדי ריצה — אותו טעם כמו _weather_worker
        self._flight_worker = FlightFetchWorker(flight_number)
        self._flight_worker.finished_flight.connect(_on_finished)
        self._flight_worker.start()

    def _draw_flight_on_map(self, route_data):
        """ מעביר את נתוני המסלול ל-JavaScript ומצייר קו על המפה. """
        import json
        route_json = json.dumps(route_data, ensure_ascii=False)
        js = f"""
(function() {{
    try {{
        drawFlightRoute({route_json});
        'ok';
    }} catch(e) {{
        'ERROR: ' + e.message;
    }}
}})()
"""
        self.map_view.page().runJavaScript(js, self._on_flight_draw_result)

    def _on_flight_draw_result(self, result):
        """ callback מ-JavaScript לאחר ניסיון ציור המסלול. """
        if result and str(result).startswith("ERROR:"):
            self.log_action(f"שגיאת JavaScript בציור הטיסה: {result}", is_success=False)
        elif result == "ok":
            self.log_action("המסלול הוצג על המפה בהצלחה.", is_success=True)

    def clear_flight_route(self):
        """ מוחק את מסלול הטיסה מהמפה דרך JavaScript. """
        self.map_view.page().runJavaScript("clearFlightRoute();")  # קריאה לפונקציית JS לניקוי
        self.clear_flight_button.setEnabled(False)  # נעילת כפתור הניקוי לאחר הניקוי
        self.log_action("מסלול הטיסה הוסר מהמפה.")

    def init_ui(self):
        """ יצירת ממשק המשתמש, כולל כפתורים, תצוגת המפה, ולוגים. """
        self.servers_running = False  # השרתים כבויים בהפעלה ראשונה

        # ── פאנל עליון: כפתורים ושדות קלט ──
        top_layout = QVBoxLayout()  # Layout אנכי לכפתורים ולשדות הקלט
        top_layout.setSpacing(6)  # רווח אחיד של 6px בין כל רכיב
        top_layout.setContentsMargins(8, 10, 8, 6)  # שוליים פנימיים לפאנל הצד

        # ── סעיף: שרתים ──
        servers_header_row = QHBoxLayout()  # כותרת + תג גרסה קטן באותה שורה
        lbl_servers = QLabel("שרתים")  # כותרת קבוצת כפתורי השרתים
        lbl_servers.setObjectName("sectionLabel")  # שם לעיצוב QSS
        servers_header_row.addWidget(lbl_servers)
        lbl_version = QLabel(f"V{APP_VERSION}")  # תג גרסה — מקור: קובץ VERSION בשורש הפרויקט
        lbl_version.setObjectName("versionLabel")  # שם לעיצוב QSS — עמום יותר מ-sectionLabel
        lbl_version.setToolTip("גרסת האפליקציה (Desktop) — זהה לגרסה המוצגת באנדרואיד כשהבנייה מסונכרנת")
        lbl_version.setAccessibleName("גרסת האפליקציה")  # נגישות: accessibleName עבור קוראי-מסך (F-027, Q-1)
        servers_header_row.addWidget(lbl_version)
        about_button = QPushButton("אודות")  # כפתור "אודות": הודעת זכויות יוצרים + הפניה לרישיונות צד-שלישי (ביקורת רישוי)
        about_button.setToolTip("זכויות יוצרים ורישיונות צד-שלישי")  # tooltip מסביר תפקיד
        about_button.setAccessibleName("אודות וזכויות יוצרים")  # נגישות: שם לקוראי-מסך
        about_button.setFixedHeight(22)  # כפתור קטן שלא יבלוט ליד תג הגרסה
        about_button.clicked.connect(self.show_about_dialog)  # חיבור לפתיחת דיאלוג האודות
        servers_header_row.addWidget(about_button)  # מיקום ליד תג הגרסה
        servers_header_row.addStretch()  # דוחף את הכותרת+התג שמאלה, לא נמתחים לרוחב הפאנל
        top_layout.addLayout(servers_header_row)

        # שורת כפתור שרתים + נורות סטטוס
        servers_row = QHBoxLayout()  # Layout אופקי לכפתור ולנורות בשורה אחת
        self.manage_servers_button = QPushButton("הפעל שרתים")  # כפתור הפעלה/עצירת שרתים
        self.manage_servers_button.setFixedSize(140, 34)  # גודל עקבי עם שאר הכפתורים
        self.manage_servers_button.setToolTip("הפעל / עצור את GeoServer ו-WeatherServer")  # tooltip מסביר תפקיד
        self.manage_servers_button.setAccessibleName("הפעל / עצור את GeoServer ו-WeatherServer")  # נגישות (F-027, Q-1)
        self.manage_servers_button.clicked.connect(self.toggle_servers)  # חיבור לפונקציה המנהלת הפעלה/עצירה
        servers_row.addWidget(self.manage_servers_button)

        status_col = QVBoxLayout()  # עמודה אנכית לשתי נורות הסטטוס
        self.geo_status_dot = QLabel("⬤")  # נורת סטטוס GeoServer — ⬤ מעוצב ב-QSS
        self.geo_status_dot.setToolTip("GeoServer")  # tooltip מזהה את השרת
        self.geo_status_dot.setObjectName("dotOff")  # צבע ברירת מחדל: כבוי (QSS)
        self.geo_status_dot.setAccessibleName("מחוון סטטוס GeoServer: כבוי")  # נגישות — מתעדכן גם ב-toggle_servers (F-027, Q-1)
        self.weather_status_dot = QLabel("⬤")  # נורת סטטוס WeatherServer
        self.weather_status_dot.setToolTip("WeatherServer")  # tooltip מזהה את השרת
        self.weather_status_dot.setObjectName("dotOff")  # צבע ברירת מחדל: כבוי
        self.weather_status_dot.setAccessibleName("מחוון סטטוס WeatherServer: כבוי")  # נגישות — מתעדכן גם ב-toggle_servers (F-027, Q-1)
        status_col.addWidget(self.geo_status_dot)
        status_col.addWidget(self.weather_status_dot)
        servers_row.addLayout(status_col)
        top_layout.addLayout(servers_row)

        self.dashboard_button = QPushButton("📊 דשבורד תהליכים")  # פותח חלון מעקב חי אחר תהליכי השרתים
        self.dashboard_button.setFixedSize(140, 34)  # גודל עקבי עם שאר הכפתורים
        self.dashboard_button.setToolTip("מעקב חי: סטטוס תהליכים, CPU/זיכרון, מטריקות API ויומן")  # tooltip
        self.dashboard_button.setAccessibleName("מעקב חי: סטטוס תהליכים, CPU/זיכרון, מטריקות API ויומן")  # נגישות (F-027, Q-1)
        self.dashboard_button.clicked.connect(self.open_process_dashboard)  # חיבור לפתיחת הדשבורד
        top_layout.addWidget(self.dashboard_button)

        sep1 = QFrame()  # קו הפרדה חזותי בין הסעיפים
        sep1.setFrameShape(QFrame.HLine)  # קו אופקי
        sep1.setObjectName("separator")  # שם לעיצוב QSS
        top_layout.addWidget(sep1)

        # ── סעיף: מפה ──
        lbl_map = QLabel("מפה")  # כותרת קבוצת כפתורי המפה
        lbl_map.setObjectName("sectionLabel")  # שם לעיצוב QSS
        top_layout.addWidget(lbl_map)

        self.load_map_button = QPushButton("יצירת / איפוס מפה")  # יצירת מפה חדשה או טעינה מחדש
        self.load_map_button.setFixedSize(140, 34)  # גודל עקבי
        self.load_map_button.setEnabled(False)  # נעול עד להפעלת השרתים
        self.load_map_button.setToolTip("יצירת מפה חדשה או איפוס המפה הנוכחית")  # tooltip
        self.load_map_button.setAccessibleName("יצירת מפה חדשה או איפוס המפה הנוכחית")  # נגישות (F-027, Q-1)
        self.load_map_button.clicked.connect(self.create_map_from_file)  # חיבור לפונקציית יצירת המפה
        top_layout.addWidget(self.load_map_button)

        # כפתורי ניווט מהיר במפה
        self.home_button = QPushButton("ישראל")  # חזרה למרכז המפה מעל ישראל
        self.home_button.setFixedSize(140, 34)  # רוחב מלא לאחר הוצאת "נקה סמנים" לאזור המפה
        self.home_button.setToolTip("מרכז את המפה מעל ישראל")  # tooltip
        self.home_button.setAccessibleName("מרכז את המפה מעל ישראל")  # נגישות (F-027, Q-1)
        self.home_button.setEnabled(False)  # נעול עד ליצירת מפה
        self.home_button.clicked.connect(self.center_map_israel)  # חיבור לפונקציית מרכוז
        top_layout.addWidget(self.home_button)

        # clear_markers_button יוצב מתחת למפה — מוגדר כאן, מוסף לתצוגה בהמשך
        self.clear_markers_button = QPushButton("נקה סמנים")
        self.clear_markers_button.setFixedHeight(36)
        self.clear_markers_button.setToolTip("מחיקת כל הסמנים וה-InfoWindows מהמפה")
        self.clear_markers_button.setAccessibleName("מחיקת כל הסמנים וה-InfoWindows מהמפה")  # נגישות (F-027, Q-1)
        self.clear_markers_button.setEnabled(False)
        self.clear_markers_button.clicked.connect(self.clear_map_markers)

        sep2 = QFrame()  # קו הפרדה בין מפה למיקום
        sep2.setFrameShape(QFrame.HLine)  # קו אופקי
        sep2.setObjectName("separator")  # שם לעיצוב QSS
        top_layout.addWidget(sep2)

        # ── סעיף: מיקום ──
        lbl_location = QLabel("מיקום")  # כותרת קבוצת שדות הקלט
        lbl_location.setObjectName("sectionLabel")  # שם לעיצוב QSS
        top_layout.addWidget(lbl_location)

        self.Find_a_location = QPushButton("דקור נ.צ")  # כפתור להצגת/הסתרת שדות הקלט
        self.Find_a_location.setFixedSize(140, 34)  # גודל עקבי
        self.Find_a_location.setToolTip("הזן קואורדינטות או שם עיר כדי לדקור נקודה על המפה")  # tooltip
        self.Find_a_location.setAccessibleName("הזן קואורדינטות או שם עיר כדי לדקור נקודה על המפה")  # נגישות (F-027, Q-1)
        self.Find_a_location.setEnabled(False)  # נעול עד ליצירת מפה
        self.Find_a_location.clicked.connect(self.toggle_lat_lon_inputs)  # חיבור להצגת/הסתרת שדות
        top_layout.addWidget(self.Find_a_location)

        # QTabWidget — בוחר בין קואורדינטות לעיר (במקום שתי שיטות גלויות בו-זמנית)
        self.input_tabs = QTabWidget()  # לשוניות בין מצב קואורדינטות למצב עיר
        self.input_tabs.setVisible(False)  # מוסתר עד ללחיצה על "דקור נ.צ"
        self.input_tabs.setFixedHeight(130)  # גובה קבוע כדי שהפאנל לא יקפוץ

        # לשונית קואורדינטות
        coord_tab = QWidget()  # וידג'ט תכולת לשונית קואורדינטות
        coord_layout = QVBoxLayout(coord_tab)  # Layout אנכי בתוך הלשונית
        coord_layout.setContentsMargins(4, 4, 4, 4)  # שוליים צמודים בתוך הלשונית
        self.lat_input = QDoubleSpinBox()  # שדה הזנת קו רוחב
        self.lat_input.setRange(-90, 90)  # תחום תקין לקו רוחב
        self.lat_input.setPrefix("LAT: ")  # תווית מובנית בשדה
        self.lat_input.setDecimals(6)  # דיוק של 6 ספרות עשרוניות
        self.lat_input.setFixedHeight(30)  # גובה עקבי
        self.lat_input.valueChanged.connect(self._restart_debounce)  # הפעלת debounce בכל שינוי ערך
        self.lon_input = QDoubleSpinBox()  # שדה הזנת קו אורך
        self.lon_input.setRange(-180, 180)  # תחום תקין לקו אורך
        self.lon_input.setPrefix("LON: ")  # תווית מובנית בשדה
        self.lon_input.setDecimals(6)  # דיוק של 6 ספרות עשרוניות
        self.lon_input.setFixedHeight(30)  # גובה עקבי
        self.lon_input.valueChanged.connect(self._restart_debounce)  # הפעלת debounce בכל שינוי ערך
        self.save_send_button = QPushButton("שלח")  # כפתור שליחת קואורדינטות מיידית (עוקף debounce)
        self.save_send_button.setFixedHeight(28)  # גובה מותאם ללשונית
        self.save_send_button.clicked.connect(self.save_and_send)  # חיבור לשליחה מיידית
        coord_layout.addWidget(self.lat_input)
        coord_layout.addWidget(self.lon_input)
        coord_layout.addWidget(self.save_send_button)
        self.input_tabs.addTab(coord_tab, "קואורדינטות")  # הוספת לשונית ראשונה

        # לשונית שם עיר
        city_tab = QWidget()  # וידג'ט תכולת לשונית עיר
        city_layout = QVBoxLayout(city_tab)  # Layout אנכי בתוך הלשונית
        city_layout.setContentsMargins(4, 4, 4, 4)  # שוליים צמודים
        self.city_name_input = QComboBox()  # ComboBox עם היסטוריה במקום QLineEdit פשוט
        self.city_name_input.setEditable(True)  # מאפשר הקלדה חופשית
        self.city_name_input.setPlaceholderText("הכנס שם עיר")  # טקסט placeholder
        self.city_name_input.setFixedHeight(30)  # גובה עקבי
        self._load_city_history()  # טעינת ערים אחרונות מ-QSettings
        self.save_send_city_button = QPushButton("שלח")  # כפתור שליחת שם עיר
        self.save_send_city_button.setFixedHeight(28)  # גובה מותאם ללשונית
        self.save_send_city_button.clicked.connect(self.save_and_send_city)  # חיבור לשליחת עיר
        self.city_name_input.lineEdit().returnPressed.connect(self.save_and_send_city)  # Enter שולח ישירות
        city_layout.addWidget(self.city_name_input)
        city_layout.addWidget(self.save_send_city_button)
        self.input_tabs.addTab(city_tab, "עיר")  # הוספת לשונית שנייה
        top_layout.addWidget(self.input_tabs)

        sep3 = QFrame()  # קו הפרדה בין מיקום לכלים
        sep3.setFrameShape(QFrame.HLine)  # קו אופקי
        sep3.setObjectName("separator")  # שם לעיצוב QSS
        top_layout.addWidget(sep3)

        # ── סעיף: כלים ──
        lbl_tools = QLabel("כלים")  # כותרת קבוצת כלי המפה
        lbl_tools.setObjectName("sectionLabel")  # שם לעיצוב QSS
        top_layout.addWidget(lbl_tools)

        self.heatmap_button = QPushButton("שכבת חום")  # הפעלה/כיבוי שכבת HeatMap
        self.heatmap_button.setFixedSize(210, 34)  # גודל מותאם לטקסט הארוך ביותר
        self.heatmap_button.setEnabled(False)  # נעול עד ליצירת מפה
        self.heatmap_button.setCheckable(True)  # מצב דו-כיווני: לחיצה ראשונה מפעילה בחירה, שנייה מוחקת
        self.heatmap_button.setToolTip("לחץ ואז גרור על המפה לבחירת אזור — שכבת חום טמפרטורה ברזולוציה 5 ק\"מ")
        self.heatmap_button.setAccessibleName("שכבת חום טמפרטורה — לחץ ואז גרור על המפה לבחירת אזור")  # נגישות (F-027, Q-1)
        self.heatmap_button.clicked.connect(self.toggle_heatmap)  # חיבור לפונקציית toggle ב-JavaScript
        top_layout.addWidget(self.heatmap_button)

        # Slider לשקיפות מפת החום — שינוי opacity בלי לפגוע בשרתים
        opacity_row = QHBoxLayout()  # שורת Slider + תווית
        opacity_lbl = QLabel("שקיפות:")  # תווית מסבירה את הSlider
        opacity_lbl.setFixedWidth(50)  # רוחב קבוע לתווית
        self.opacity_slider = QSlider(Qt.Horizontal)  # Slider אופקי לשליטה ב-opacity
        self.opacity_slider.setRange(0, 100)  # טווח 0–100 אחוז
        self.opacity_slider.setValue(60)  # ערך ברירת מחדל: 60%
        self.opacity_slider.setEnabled(False)  # נעול עד להפעלת מפת החום
        self.opacity_slider.setToolTip("שליטה בשקיפות שכבת מפת החום")  # tooltip
        self.opacity_slider.setAccessibleName("שקיפות שכבת מפת החום")  # נגישות — אין תווית מחוברת, slider בלבד (F-027, Q-1)
        self.opacity_slider.valueChanged.connect(self.update_heatmap_opacity)  # שולח opacity ל-JS בכל שינוי
        opacity_row.addWidget(opacity_lbl)
        opacity_row.addWidget(self.opacity_slider)
        top_layout.addLayout(opacity_row)

        # שורת מצב תצוגת טמפרטורה — חום / גריד / נקודות
        temp_mode_row = QHBoxLayout()
        self.temp_mode_heat_btn = QPushButton("חום")
        self.temp_mode_heat_btn.setCheckable(True)
        self.temp_mode_heat_btn.setChecked(True)
        self.temp_mode_heat_btn.setFixedSize(44, 26)
        self.temp_mode_heat_btn.setEnabled(False)
        self.temp_mode_heat_btn.clicked.connect(lambda: self.set_temp_mode('heat'))
        self.temp_mode_grid_btn = QPushButton("גריד")
        self.temp_mode_grid_btn.setCheckable(True)
        self.temp_mode_grid_btn.setFixedSize(44, 26)
        self.temp_mode_grid_btn.setEnabled(False)
        self.temp_mode_grid_btn.clicked.connect(lambda: self.set_temp_mode('grid'))
        self.temp_mode_dots_btn = QPushButton("נקודות")
        self.temp_mode_dots_btn.setCheckable(True)
        self.temp_mode_dots_btn.setFixedSize(52, 26)
        self.temp_mode_dots_btn.setEnabled(False)
        self.temp_mode_dots_btn.clicked.connect(lambda: self.set_temp_mode('dots'))
        temp_mode_row.addWidget(self.temp_mode_heat_btn)
        temp_mode_row.addWidget(self.temp_mode_grid_btn)
        temp_mode_row.addWidget(self.temp_mode_dots_btn)
        top_layout.addLayout(temp_mode_row)

        # שורת כפתורי בחירת נקודות חום ידנית
        heat_pick_row = QHBoxLayout()
        self.heatmap_pick_button = QPushButton("בחר נקודות")
        self.heatmap_pick_button.setFixedSize(90, 30)
        self.heatmap_pick_button.setEnabled(False)
        self.heatmap_pick_button.setToolTip("לחץ על המפה כדי להוסיף נקודות חום ידנית")
        self.heatmap_pick_button.setAccessibleName("בחר נקודות חום — לחץ על המפה כדי להוסיף ידנית")  # נגישות (F-027, Q-1)
        self.heatmap_pick_button.setCheckable(True)
        self.heatmap_pick_button.clicked.connect(self.toggle_heatmap_picker)
        self.heatmap_clear_points_button = QPushButton("נקה")
        self.heatmap_clear_points_button.setFixedSize(44, 30)
        self.heatmap_clear_points_button.setEnabled(False)
        self.heatmap_clear_points_button.setToolTip("נקה את כל נקודות החום שנבחרו")
        self.heatmap_clear_points_button.setAccessibleName("נקה את כל נקודות החום שנבחרו")  # נגישות — מבדיל מכפתורי "נקה" אחרים (F-027, Q-1)
        self.heatmap_clear_points_button.clicked.connect(self.clear_heatmap_points)
        heat_pick_row.addWidget(self.heatmap_pick_button)
        heat_pick_row.addWidget(self.heatmap_clear_points_button)
        top_layout.addLayout(heat_pick_row)

        self.elevation_button = QPushButton("שכבת גבהים")  # כפתור toggle להפעלה/כיבוי שכבת גבהים
        self.elevation_button.setFixedSize(210, 34)  # גודל מותאם לטקסט הארוך ביותר
        self.elevation_button.setEnabled(False)  # נעול עד ליצירת מפה — אין טעם לטעון גבהים ללא מפה
        self.elevation_button.setCheckable(True)  # כפתור דו-מצבי: לחיצה ראשונה מפעילה, שנייה מכבה
        self.elevation_button.setToolTip("לחץ ואז גרור על המפה לבחירת אזור — כחול=נמוך, אדום=גבוה")  # הסבר ל-tooltip בריחוף
        self.elevation_button.setAccessibleName("שכבת גבהים — לחץ ואז גרור על המפה לבחירת אזור")  # נגישות (F-027, Q-1)
        self.elevation_button.clicked.connect(self.toggle_elevation_layer)  # חיבור לפונקציית הפעלה/כיבוי
        top_layout.addWidget(self.elevation_button)  # הוספת הכפתור לפאנל הכלים

        # שורת מצב תצוגת גבהים — חום / גריד / נקודות
        elev_mode_row = QHBoxLayout()
        self.elev_mode_heat_btn = QPushButton("חום")
        self.elev_mode_heat_btn.setCheckable(True)
        self.elev_mode_heat_btn.setChecked(True)
        self.elev_mode_heat_btn.setFixedSize(44, 26)
        self.elev_mode_heat_btn.setEnabled(False)
        self.elev_mode_heat_btn.clicked.connect(lambda: self.set_elev_mode('heat'))
        self.elev_mode_grid_btn = QPushButton("גריד")
        self.elev_mode_grid_btn.setCheckable(True)
        self.elev_mode_grid_btn.setFixedSize(44, 26)
        self.elev_mode_grid_btn.setEnabled(False)
        self.elev_mode_grid_btn.clicked.connect(lambda: self.set_elev_mode('grid'))
        self.elev_mode_dots_btn = QPushButton("נקודות")
        self.elev_mode_dots_btn.setCheckable(True)
        self.elev_mode_dots_btn.setFixedSize(52, 26)
        self.elev_mode_dots_btn.setEnabled(False)
        self.elev_mode_dots_btn.clicked.connect(lambda: self.set_elev_mode('dots'))
        elev_mode_row.addWidget(self.elev_mode_heat_btn)
        elev_mode_row.addWidget(self.elev_mode_grid_btn)
        elev_mode_row.addWidget(self.elev_mode_dots_btn)
        top_layout.addLayout(elev_mode_row)

        sep_measure = QFrame()
        sep_measure.setFrameShape(QFrame.HLine)
        sep_measure.setObjectName("separator")
        top_layout.addWidget(sep_measure)

        # תפריט "toolbox" נגלל לבחירת קטגוריות NOTAM מרובות — QToolButton+QMenu נפתח/נסגר בלחיצה
        # (לא פתוח כל הזמן, בניגוד לכפתורים הרגילים) כדי לא לצופף את המסך ב-7 כפתורים קבועים.
        # אפשר לסמן כמה קטגוריות בו-זמנית — QMenu לא נסגר אוטומטית בלחיצה על QCheckBox בתוכו.
        self.notam_menu_button = QToolButton()
        self.notam_menu_button.setText("✈️ NOTAM")
        self.notam_menu_button.setFixedSize(140, 34)
        self.notam_menu_button.setEnabled(False)  # נעול עד ליצירת מפה
        self.notam_menu_button.setToolTip(
            'אזורי פעילות/הגבלת טיסה מוכרזים (NOTAM) — להימנעות/מודעות, לא "מותר לך לטוס כאן". אפשר לסמן כמה קטגוריות')
        self.notam_menu_button.setAccessibleName(  # נגישות (F-027, Q-1)
            'תפריט קטגוריות NOTAM — אזורי פעילות/הגבלת טיסה מוכרזים, להימנעות/מודעות בלבד')
        self.notam_menu_button.setPopupMode(QToolButton.InstantPopup)  # לחיצה אחת פותחת את התפריט, לא לחיצה-והחזקה
        notam_menu = QMenu(self.notam_menu_button)  # ה"כותרת" של הכפתור עצמו משמשת ככותרת התפריט — אין צורך בכותרת נפרדת בתוך ה-QMenu
        self.notam_checkboxes = {}  # id קטגוריה -> QCheckBox, לשימוש בכל שאר הפונקציות (איפוס/נעילה/וכו')
        self._notam_loaded = False  # תואם ל-uasNotamLoaded ב-JS — האם הטעינה החד-פעמית מהשרת כבר הצליחה
        for cat in NOTAM_CATEGORIES:  # בונה תיבת סימון אחת לכל קטגוריה, מאותו מקור נתונים כמו MAP.py (notam_categories.py)
            checkbox = QCheckBox(cat["label"])
            checkbox.setStyleSheet(  # מרובע צבע בתוך תיבת הסימון עצמה — תואם ויזואלית לצבע הצורה על המפה
                f"QCheckBox {{ padding: 4px 10px; }} "
                f"QCheckBox::indicator:checked {{ background-color: {cat['color']}; border: 1px solid {cat['color']}; }}"
            )
            # cat_id=cat["id"] בברירת המחדל של הלמבדה — קושר את הערך הנוכחי, לא את המשתנה שממשיך להשתנות בלולאה
            checkbox.stateChanged.connect(lambda state, cat_id=cat["id"]: self.toggle_notam_category(cat_id, state))
            action = QWidgetAction(notam_menu)  # עטיפה הכרחית — QMenu.addWidget לא קיים, רק addAction עם QWidgetAction
            action.setDefaultWidget(checkbox)
            notam_menu.addAction(action)
            self.notam_checkboxes[cat["id"]] = checkbox
        self.notam_menu_button.setMenu(notam_menu)
        top_layout.addWidget(self.notam_menu_button)  # הוספת הכפתור לפאנל הכלים

        self.uas_coord_button = QPushButton('🛡️ אזורי תיאום כטב"ם')  # שכבת "אזורי תיאום" — נתונים סטטיים, ללא תלות בשרת
        self.uas_coord_button.setFixedSize(200, 34)
        self.uas_coord_button.setEnabled(False)  # נעול עד ליצירת מפה (לא תלוי בשרתים — ר' start/stop_servers)
        self.uas_coord_button.setCheckable(True)
        self.uas_coord_button.setToolTip(
            'אזורים שניתן לבקש לפעול בהם — כל אזור דורש אישור יחידת הנת"א מראש, לא אזור חופשי לטיסה')
        self.uas_coord_button.setAccessibleName(  # נגישות (F-027, Q-1)
            'שכבת אזורי תיאום כטב"ם — כל אזור דורש אישור יחידת הנת"א מראש')
        self.uas_coord_button.clicked.connect(self.toggle_uas_coord_layer)
        top_layout.addWidget(self.uas_coord_button)

        self.airport_ctr_button = QPushButton("✈️ גבולות CTR שדות תעופה")  # שכבת גבולות CTR קבועים — נתונים סטטיים, ר' airport_ctr_zones.py
        self.airport_ctr_button.setFixedSize(200, 34)
        self.airport_ctr_button.setEnabled(False)  # נעול עד ליצירת מפה (לא תלוי בשרתים — כמו uas_coord_button)
        self.airport_ctr_button.setCheckable(True)
        self.airport_ctr_button.setToolTip(
            'גבול המרחב המבוקר (CTR) הקבוע של השדה, ממקור AIP רשמי — לא נגזר מהודעות NOTAM ("אזורי פיקוח שדות תעופה" למעלה)')
        self.airport_ctr_button.setAccessibleName('שכבת גבולות CTR שדות תעופה')  # נגישות (F-027, Q-1)
        self.airport_ctr_button.clicked.connect(self.toggle_airport_ctr_layer)
        top_layout.addWidget(self.airport_ctr_button)

        lbl_measure = QLabel("מדידה")
        lbl_measure.setObjectName("sectionLabel")
        top_layout.addWidget(lbl_measure)

        self.ruler_button = QPushButton("📏 מדד מרחק")
        self.ruler_button.setFixedSize(140, 34)
        self.ruler_button.setEnabled(False)
        self.ruler_button.setCheckable(True)
        self.ruler_button.setToolTip('לחץ על המפה להוספת נקודות מדידה — מציג מרחק בק"מ ו-NM')
        self.ruler_button.setAccessibleName('מדידת מרחק — לחץ על המפה להוספת נקודות מדידה')  # נגישות (F-027, Q-1)
        self.ruler_button.clicked.connect(self.toggle_ruler)
        top_layout.addWidget(self.ruler_button)

        self.ruler_clear_button = QPushButton("נקה מדידה")
        self.ruler_clear_button.setFixedSize(140, 30)
        self.ruler_clear_button.setEnabled(False)
        self.ruler_clear_button.setToolTip("מחק את קו המדידה מהמפה")
        self.ruler_clear_button.setAccessibleName("מחק את קו המדידה מהמפה")  # נגישות — מבדיל מכפתורי "נקה" אחרים (F-027, Q-1)
        self.ruler_clear_button.clicked.connect(self.clear_ruler)
        top_layout.addWidget(self.ruler_clear_button)

        sep4 = QFrame()  # קו הפרדה בין כלים לטיסות
        sep4.setFrameShape(QFrame.HLine)  # קו אופקי
        sep4.setObjectName("separator")  # שם לעיצוב QSS
        top_layout.addWidget(sep4)

        # ── סעיף: טיסות ──
        lbl_flights = QLabel("טיסות")  # כותרת סעיף מעקב טיסות
        lbl_flights.setObjectName("sectionLabel")  # שם לעיצוב QSS
        top_layout.addWidget(lbl_flights)

        self.flight_input = QComboBox()  # שדה הזנת מספר טיסה עם היסטוריה
        self.flight_input.setEditable(True)  # מאפשר הקלדה חופשית
        self.flight_input.setPlaceholderText("מס' טיסה — LY001")  # רמז לפורמט
        self.flight_input.setFixedHeight(30)  # גובה עקבי
        self.flight_input.setEnabled(False)  # נעול עד להפעלת שרת הטיסות
        self.flight_input.setToolTip("הכנס מספר טיסה או callsign (לדוגמה: LY001, ELY001)")  # tooltip
        self.flight_input.setAccessibleName("מספר טיסה או callsign")  # נגישות — שדה עם placeholder בלבד, לא תווית קבועה (F-027, Q-1)
        self.flight_input.lineEdit().returnPressed.connect(self.fetch_and_draw_flight)  # Enter מפעיל חיפוש
        self._load_flight_history()  # טעינת מספרי טיסות אחרונים מ-QSettings
        top_layout.addWidget(self.flight_input)

        flight_btn_row = QHBoxLayout()  # שורת כפתורי טיסה
        self.show_flight_button = QPushButton("הצג מסלול")  # כפתור שליפה והצגת המסלול
        self.show_flight_button.setFixedSize(90, 30)  # גודל מותאם לשורה
        self.show_flight_button.setEnabled(False)  # נעול עד להפעלת שרת הטיסות
        self.show_flight_button.setToolTip("שלוף את מסלול הטיסה מ-FlightRadar24 והצג על המפה")  # tooltip
        self.show_flight_button.setAccessibleName("שלוף את מסלול הטיסה מ-FlightRadar24 והצג על המפה")  # נגישות (F-027, Q-1)
        self.show_flight_button.clicked.connect(self.fetch_and_draw_flight)  # חיבור לפונקציית שליפה
        self.clear_flight_button = QPushButton("נקה")  # כפתור ניקוי המסלול מהמפה
        self.clear_flight_button.setFixedSize(44, 30)  # גודל צר
        self.clear_flight_button.setEnabled(False)  # נעול עד שיש מסלול
        self.clear_flight_button.setToolTip("הסר את מסלול הטיסה מהמפה")  # tooltip
        self.clear_flight_button.setAccessibleName("הסר את מסלול הטיסה מהמפה")  # נגישות — מבדיל מכפתורי "נקה" אחרים (F-027, Q-1)
        self.clear_flight_button.clicked.connect(self.clear_flight_route)  # חיבור לניקוי
        flight_btn_row.addWidget(self.show_flight_button)
        flight_btn_row.addWidget(self.clear_flight_button)
        top_layout.addLayout(flight_btn_row)

        top_layout.addStretch()  # דוחף את כל הכפתורים לראש הפאנל — המרחב הפנוי נופל לתחתית

        # ── שורת אייקונים תחתונה ──
        icon_layout = QHBoxLayout()  # Layout אופקי לאייקוני פעמון ושמירה
        self.toggle_log_button = QPushButton()  # כפתור פעמון לפתיחת/סגירת אזור הלוג
        self.toggle_log_button.setFixedSize(28, 28)  # גודל ריבועי
        self.toggle_log_button.setIconSize(QSize(20, 20))  # אייקון קצת קטן מהכפתור
        self.toggle_log_button.setIcon(QIcon(os.path.join("ICONS", "bell_icon.png")))  # אייקון פעמון
        self.toggle_log_button.setToolTip("הצג / הסתר לוגים")  # tooltip
        self.toggle_log_button.setAccessibleName("הצג / הסתר לוגים")  # נגישות — כפתור-אייקון בלי טקסט גלוי (F-027, Q-1)
        self.toggle_log_button.clicked.connect(self.toggle_log_view)  # חיבור לפתיחת/סגירת הלוג

        self.badge_label = QLabel("", self.toggle_log_button)  # badge מספרי מעל כפתור הפעמון
        self.badge_label.setObjectName("badge")  # שם לעיצוב QSS (עיגול אדום)
        self.badge_label.setVisible(False)  # מוסתר כשאין לוגים חדשים
        self.badge_label.move(16, 0)  # מיקום badge בפינה הימנית-עליונה של הכפתור

        self.save_log_button = QPushButton()  # כפתור שמירת לוגים לקובץ
        self.save_log_button.setFixedSize(28, 28)  # גודל ריבועי
        self.save_log_button.setIconSize(QSize(20, 20))  # אייקון קצת קטן מהכפתור
        self.save_log_button.setIcon(QIcon(os.path.join("ICONS", "save_log.png")))  # אייקון שמירה
        self.save_log_button.setToolTip("שמור לוגים לקובץ טקסט")  # tooltip
        self.save_log_button.setAccessibleName("שמור לוגים לקובץ טקסט")  # נגישות — כפתור-אייקון בלי טקסט גלוי (F-027, Q-1)
        self.save_log_button.clicked.connect(self.save_logs_to_file)  # חיבור לשמירת הלוגים

        self.clear_log_button = QPushButton("נקה")  # כפתור ניקוי לוגים מהתצוגה
        self.clear_log_button.setFixedSize(40, 28)  # רוחב מצומצם
        self.clear_log_button.setToolTip("נקה את תצוגת הלוגים")  # tooltip
        self.clear_log_button.setAccessibleName("נקה את תצוגת הלוגים")  # נגישות — מבדיל מכפתורי "נקה" אחרים (F-027, Q-1)
        self.clear_log_button.clicked.connect(self.clear_logs)  # חיבור לניקוי

        icon_layout.addWidget(self.toggle_log_button)
        icon_layout.addWidget(self.save_log_button)
        icon_layout.addWidget(self.clear_log_button)
        icon_layout.addStretch()  # דוחף את האייקונים לצד שמאל
        top_layout.addLayout(icon_layout)

        # ── אזור לוגים ──
        self.log_area = QTextEdit()  # תיבת טקסט להצגת הלוגים הצבועים
        self.log_area.setReadOnly(True)  # מונע עריכה ידנית של הלוגים
        self.log_area.setVisible(False)  # מוסתר עד ללחיצה על הפעמון
        self.log_area.setMinimumHeight(80)  # גובה מינימלי כשמוצג
        self.log_area.setMaximumHeight(220)  # גובה מקסימלי — מונע כיסוי הכפתורים

        # ── פאנל צד: Splitter אנכי בין כפתורים ללוגים ──
        panel_splitter = QSplitter(Qt.Vertical)  # מאפשר למשתמש לגרור ולשנות גובה הלוג
        top_widget = QWidget()  # וידג'ט עוטף לחלק העליון של הפאנל
        top_widget.setLayout(top_layout)  # חיבור ה-Layout לוידג'ט
        panel_splitter.addWidget(top_widget)  # חלק עליון: כפתורים
        panel_splitter.addWidget(self.log_area)  # חלק תחתון: לוגים
        panel_splitter.setSizes([1, 0])  # לוג סגור בהתחלה — גובה 0
        panel_splitter.setCollapsible(1, True)  # ניתן לכווץ את אזור הלוג לאפס
        self.panel_splitter = panel_splitter  # שמירת הפניה לניהול פתיחה/סגירה

        button_widget = QWidget()  # וידג'ט חיצוני לפאנל הצד כולו
        button_widget.setLayout(QVBoxLayout())  # Layout עוטף
        button_widget.layout().setContentsMargins(0, 0, 0, 0)  # ביטול שוליים כפולים
        button_widget.layout().addWidget(panel_splitter)  # הכנסת ה-Splitter לפאנל
        button_widget.setMinimumWidth(165)  # רוחב מינימלי שמבטיח קריאות הכפתורים

        # ── Layout ראשי: מפה + פאנל צד ──
        main_layout = QHBoxLayout()  # Layout ראשי אופקי

        # ── עטיפת המפה + כפתור "נקה סמנים" מורחב מתחתיה ──
        map_container = QWidget()
        map_vbox = QVBoxLayout(map_container)
        map_vbox.setContentsMargins(0, 0, 0, 0)
        map_vbox.setSpacing(0)
        map_vbox.addWidget(self.map_view)
        map_vbox.addWidget(self.clear_markers_button)

        self.splitter = QSplitter(Qt.Horizontal)  # Splitter בין המפה לפאנל הצד
        self.splitter.addWidget(map_container)  # המפה + כפתור ניקוי בצד שמאל
        self.splitter.addWidget(button_widget)  # הפאנל בצד ימין
        self.splitter.setSizes([1110, 170])  # חלוקה ראשונית: מפה רחבה, פאנל קבוע
        self.splitter.setCollapsible(1, False)  # מונע כיסוי מוחלט של הפאנל

        self.map_view.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Expanding)  # המפה מתרחבת לכל השטח הפנוי

        main_layout.addWidget(self.splitter)  # הוספת ה-Splitter ל-Layout הראשי
        main_layout.setContentsMargins(0, 0, 0, 0)  # ביטול שוליים חיצוניים

        container = QWidget()  # וידג'ט מרכזי שעוטף את כל הממשק
        container.setLayout(main_layout)  # חיבור ה-Layout המרכזי
        self.setCentralWidget(container)  # קביעת הוידג'ט המרכזי לחלון

        # ── Status bar ──
        self.statusBar().showMessage("מוכן")  # הודעת סטטוס ראשונית בתחתית החלון

        # ── QSS Stylesheet ──
        self.setStyleSheet("""
            QMainWindow, QWidget {
                background-color: #1e1e2e;
                color: #cdd6f4;
                font-family: 'Segoe UI', Arial;
                font-size: 13px;
            }
            QPushButton {
                background-color: #313244;
                color: #cdd6f4;
                border: 1px solid #45475a;
                border-radius: 6px;
                padding: 3px 8px;
            }
            QPushButton:hover { background-color: #45475a; }
            QPushButton:disabled { background-color: #1e1e2e; color: #585b70; border-color: #313244; }
            QPushButton:pressed { background-color: #585b70; }
            QPushButton:checked { background-color: #89b4fa; color: #1e1e2e; border-color: #89b4fa; font-weight: bold; }
            QLabel#sectionLabel {
                color: #89b4fa;
                font-weight: bold;
                font-size: 11px;
                padding: 2px 0px;
            }
            QLabel#versionLabel {
                color: #585b70;
                font-size: 9px;
                padding: 2px 0px 2px 6px;
            }
            QFrame#separator { color: #313244; }
            QTextEdit {
                background-color: #181825;
                color: #a6e3a1;
                border: 1px solid #313244;
                border-radius: 4px;
                font-family: Consolas, monospace;
                font-size: 11px;
            }
            QDoubleSpinBox, QLineEdit, QComboBox {
                background-color: #313244;
                color: #cdd6f4;
                border: 1px solid #45475a;
                border-radius: 4px;
                padding: 2px 4px;
            }
            QTabWidget::pane { border: 1px solid #313244; background-color: #1e1e2e; }
            QTabBar::tab {
                background-color: #313244;
                color: #cdd6f4;
                padding: 4px 10px;
                border-radius: 4px 4px 0 0;
            }
            QTabBar::tab:selected { background-color: #45475a; color: #89b4fa; }
            QSlider::groove:horizontal {
                height: 4px;
                background: #313244;
                border-radius: 2px;
            }
            QSlider::handle:horizontal {
                background: #89b4fa;
                width: 12px;
                height: 12px;
                margin: -4px 0;
                border-radius: 6px;
            }
            QSplitter::handle { background-color: #313244; }
            QStatusBar { background-color: #181825; color: #6c7086; font-size: 11px; }
            QLabel#dotOff  { color: #585b70; font-size: 10px; }
            QLabel#dotOn   { color: #a6e3a1; font-size: 10px; }
            QLabel#badge {
                background-color: #f38ba8;
                color: white;
                border-radius: 7px;
                font-size: 9px;
                min-width: 14px;
                min-height: 14px;
                padding: 0px 2px;
            }
        """)


    def create_map_from_file(self):
        """ יצירת המפה בפעם הראשונה, או איפוס מצב המפה בלחיצות הבאות ללא טעינה מחדש. """
        if not self._map_created:
            self.log_action("יצירת המפה התחילה.")
            create_map()
            self.load_map()
            self._map_created = True
            self.log_action("המפה נוצרה בהצלחה.", is_success=True)
            self.Find_a_location.setEnabled(True)
            self.home_button.setEnabled(True)
            self.clear_markers_button.setEnabled(True)
            self.heatmap_button.setEnabled(True)
            self.heatmap_pick_button.setEnabled(True)
            self.elevation_button.setEnabled(True)
            self.notam_menu_button.setEnabled(True)
            self.uas_coord_button.setEnabled(True)  # שכבה סטטית — מופעלת יחד עם שאר שכבות המפה, לא תלויה בשרתים
            self.airport_ctr_button.setEnabled(True)  # שכבה סטטית נוספת — אותו עיקרון, ר' airport_ctr_zones.py
            self.ruler_button.setEnabled(True)
            self.opacity_slider.setEnabled(True)
            if not getattr(self, '_title_connected', False):
                self.map_view.titleChanged.connect(self._on_title_changed)
                self._title_connected = True
        else:
            self.log_action("איפוס המפה...")
            self.map_view.page().runJavaScript("resetMapState();")
            self._reset_layer_buttons()
            self.log_action("המפה אופסה — כל השכבות נוקו.", is_success=True)

    def _reset_layer_buttons(self):
        """ מאפס את מצב כל כפתורי השכבות לברירת המחדל שלהם. """
        self.heatmap_button.setChecked(False)
        self.heatmap_button.setText("שכבת חום")
        self.elevation_button.setChecked(False)
        self.elevation_button.setText("שכבת גבהים")
        # חוסם סיגנלים בזמן האיפוס — resetMapState() ב-JS כבר מנקה את activeNotamCategories דרך
        # clearAllNotamCategories(), כך שאין צורך (ולא רצוי) שכל תיבת סימון תפעיל שוב toggleNotamCategory
        for checkbox in self.notam_checkboxes.values():
            checkbox.blockSignals(True)
            checkbox.setChecked(False)
            checkbox.blockSignals(False)
        self.uas_coord_button.setChecked(False)
        self.uas_coord_button.setText('🛡️ אזורי תיאום כטב"ם')
        self.airport_ctr_button.setChecked(False)  # איפוס מצב כפתור גבולות CTR יחד עם שאר השכבות
        self.airport_ctr_button.setText("✈️ גבולות CTR שדות תעופה")
        self.heatmap_pick_button.setChecked(False)
        self.heatmap_pick_button.setText("בחר נקודות")
        self.heatmap_clear_points_button.setEnabled(False)
        for btn in (self.temp_mode_heat_btn, self.temp_mode_grid_btn, self.temp_mode_dots_btn):
            btn.setEnabled(False)
        self.temp_mode_heat_btn.setChecked(True)
        self.temp_mode_grid_btn.setChecked(False)
        self.temp_mode_dots_btn.setChecked(False)
        for btn in (self.elev_mode_heat_btn, self.elev_mode_grid_btn, self.elev_mode_dots_btn):
            btn.setEnabled(False)
        self.elev_mode_heat_btn.setChecked(True)
        self.elev_mode_grid_btn.setChecked(False)
        self.elev_mode_dots_btn.setChecked(False)
        # היה חסר — הסרגל לא התאפס יחד עם שאר השכבות (הכפתור נשאר "תקוע" גם אחרי שה-JS כבר ניקה את הקווים)
        self.ruler_button.setChecked(False)
        self.ruler_button.setText("📏 מדד מרחק")
        self.ruler_clear_button.setEnabled(False)

    def load_map(self):
        """ טעינת המפה לתוך תצוגת QWebEngineView. """
        if os.path.exists(self.map_file):  # בדיקה שהקובץ אכן נוצר
            self.map_view.setUrl(QUrl.fromLocalFile(self.map_file))  # טעינת הקובץ בנתיב מוחלט
            self.log_action("המפה נטענה בהצלחה.", is_success=True)

            def _sync_servers(ok):
                self.map_view.loadFinished.disconnect(_sync_servers)
                if self.servers_running:
                    # קורא ל-_setServersRunning (לא לקביעה ישירה של המשתנה) — היא גם מעדכנת
                    # וגם משחררת בפועל את כפתורי הכלים (👁/📡/🎯), ר' _setServersRunning ב-MAP.py.
                    # בלעדיה: אחרי טעינת/איפוס מפה כשהשרתים כבר רצים, serversRunning חוזר ל-true
                    # אבל הכפתורים נשארים תקועים במצב מנוטרל (עמומים) שנקבע ב-map.whenReady עוד
                    # לפני שהאיתות הזה הגיע — נמצא בבדיקה חיה של המשתמש.
                    self.map_view.page().runJavaScript(
                        "if (typeof _setServersRunning === 'function') { _setServersRunning(true); } "
                        "else { window.serversRunning = true; }"
                    )
            self.map_view.loadFinished.connect(_sync_servers)
        else:
            self.log_action("שגיאה: קובץ המפה לא נמצא.", is_success=False)

    def toggle_servers(self):
        """ ניהול הפעלת וכיבוי השרתים בכפתור אחד """
        if self.servers_running:
            self.stop_servers()  # עצירת שני השרתים
            self.servers_running = False  # עדכון מצב פנימי
            self.manage_servers_button.setText("הפעל שרתים")  # עדכון טקסט הכפתור
            self.manage_servers_button.setStyleSheet("background-color: #e64553; color: white; font-weight: bold;")  # אדום — שרתים כבויים
        else:
            self.start_servers()  # הפעלת שני השרתים
            self.servers_running = True  # עדכון מצב פנימי
            self.manage_servers_button.setText("עצור שרתים")  # עדכון טקסט הכפתור
            self.manage_servers_button.setStyleSheet("background-color: #40a02b; color: white; font-weight: bold;")  # ירוק — שרתים פעילים

    def start_servers(self):
        """ הפעלת שרתי GeoServer ו-WeatherServer. """
        try:
            self.log_action("הפעלת GeoServer התחילה.")
            self.geo_server_process = subprocess.Popen([sys.executable, "geo_server.py"])  # הפעלת GeoServer בתהליך נפרד
            self.log_process_action("GeoServer", "הפעלת", success=True)
            self.geo_status_dot.setObjectName("dotOn")  # נורת סטטוס ירוקה — GeoServer פעיל
            self.geo_status_dot.setStyle(self.geo_status_dot.style())  # רענון QSS לאחר שינוי objectName
            self.geo_status_dot.setAccessibleName("מחוון סטטוס GeoServer: פעיל")  # נגישות — עדכון-מצב לקורא-מסך (F-027)
        except Exception as e:
            self.log_process_action("GeoServer", "הפעלת", success=False)
            self.log_action(f"שגיאה בהפעלת GeoServer: {e}", is_success=False)

        try:
            self.log_action("הפעלת WeatherServer התחילה.")
            self.weather_server_process = subprocess.Popen([sys.executable, "weather_server.py"])  # הפעלת WeatherServer בתהליך נפרד
            self.log_action("WeatherServer הופעל בהצלחה.", is_success=True)
            self.weather_status_dot.setObjectName("dotOn")  # נורת סטטוס ירוקה — WeatherServer פעיל
            self.weather_status_dot.setStyle(self.weather_status_dot.style())  # רענון QSS
            self.weather_status_dot.setAccessibleName("מחוון סטטוס WeatherServer: פעיל")  # נגישות — עדכון-מצב לקורא-מסך (F-027)
        except Exception as e:
            self.log_action(f"שגיאה בהפעלת WeatherServer: {e}", is_success=False)

        try:
            self.log_action("הפעלת FlightServer התחילה.")
            self.flight_server_process = subprocess.Popen([sys.executable, "flight_server.py"])  # הפעלת שרת הטיסות על פורט 5004
            self.log_action("FlightServer הופעל בהצלחה.", is_success=True)
            self.flight_input.setEnabled(True)  # אפשור שדה מספר הטיסה לאחר הפעלת השרת
            self.show_flight_button.setEnabled(True)  # אפשור כפתור הצגת מסלול
        except Exception as e:
            self.log_action(f"שגיאה בהפעלת FlightServer: {e}", is_success=False)

        # קורא לפונקציית JS ייעודית (לא קביעה ישירה של המשתנה) — היא גם מעדכנת את מצב serversRunning
        # וגם מנטרלת/משחררת בפועל את כפתורי הכלים (👁/📡/🎯) שתלויים בשרתים, ר' _setServersRunning ב-MAP.py
        self.map_view.page().runJavaScript(
            "if (typeof _setServersRunning === 'function') { _setServersRunning(true); } "
            "else { window.serversRunning = true; }"  # רשת ביטחון אם המפה עוד לא נטענה/נוצרה בפועל
        )
        self.load_map_button.setEnabled(True)  # אפשור יצירת מפה לאחר הפעלת השרתים
        if self._map_created:  # אם המפה כבר נוצרה בעבר, יש לשחזר כפתורים שנעלו ע"י stop_servers
            self.Find_a_location.setEnabled(True)  # שחזור נעילת דקירת נ.צ
            self.heatmap_button.setEnabled(True)  # שחזור נעילת שכבת חום
            self.notam_menu_button.setEnabled(True)  # שחזור נעילת תפריט קטגוריות NOTAM
            # uas_coord_button/airport_ctr_button לא נכללים כאן בכוונה — שכבות סטטיות ללא תלות בשרתים, לא נעלות ע"י stop_servers
            self.opacity_slider.setEnabled(True)  # שחזור נעילת ה-slider

    @staticmethod
    def _terminate_process_tree(proc):
        """ עוצר תהליך + כל צאצאיו. השרת נפתח דרך python.exe של virtualenv (launcher stub
        שמבצע re-exec) ודרך reloader של Flask debug=True — שתי שכבות שכל אחת מוסיפה תהליך-בן.
        terminate() על ה-PID הנשמר בלבד משאיר את הצאצאים חיים ותופסים את הפורט, כך שהשרת
        בפועל ממשיך לרוץ גם אחרי "עצירה" והפעלה חוזרת עלולה להיכשל על פורט תפוס. """
        try:
            parent = psutil.Process(proc.pid)
            children = parent.children(recursive=True)
        except psutil.NoSuchProcess:
            children = []
        for child in children:
            try:
                child.terminate()
            except psutil.NoSuchProcess:
                pass
        if children:
            _, alive = psutil.wait_procs(children, timeout=3)
            for child in alive:
                try:
                    child.kill()
                except psutil.NoSuchProcess:
                    pass
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()

    def stop_servers(self):
        """ עצירת שרתי GeoServer ו-WeatherServer. """
        try:
            if self.geo_server_process:  # עצירה רק אם התהליך קיים
                self._terminate_process_tree(self.geo_server_process)  # עצירת התהליך וכל צאצאיו
                self.geo_server_process = None  # ניקוי הפניה
                self.log_action("GeoServer נעצר בהצלחה.", is_success=True)
                self.geo_status_dot.setObjectName("dotOff")  # נורה אפורה — כבוי
                self.geo_status_dot.setStyle(self.geo_status_dot.style())  # רענון QSS
                self.geo_status_dot.setAccessibleName("מחוון סטטוס GeoServer: כבוי")  # נגישות — עדכון-מצב לקורא-מסך (F-027)
            if self.weather_server_process:  # עצירה רק אם התהליך קיים
                self._terminate_process_tree(self.weather_server_process)  # עצירת התהליך וכל צאצאיו
                self.weather_server_process = None  # ניקוי הפניה
                self.log_action("WeatherServer נעצר בהצלחה.", is_success=True)
                self.weather_status_dot.setObjectName("dotOff")  # נורה אפורה — כבוי
                self.weather_status_dot.setStyle(self.weather_status_dot.style())  # רענון QSS
                self.weather_status_dot.setAccessibleName("מחוון סטטוס WeatherServer: כבוי")  # נגישות — עדכון-מצב לקורא-מסך (F-027)
            if self.flight_server_process:  # עצירה רק אם התהליך קיים
                self._terminate_process_tree(self.flight_server_process)  # עצירת התהליך וכל צאצאיו
                self.flight_server_process = None  # ניקוי הפניה
                self.log_action("FlightServer נעצר בהצלחה.", is_success=True)
        except Exception as e:
            self.log_action(f"שגיאה בעצירת השרתים: {e}", is_success=False)
        # אותו דפוס כמו ב-start_servers — קורא לפונקציית JS שגם מעדכנת וגם מנטרלת בחזרה את כפתורי הכלים
        self.map_view.page().runJavaScript(
            "if (typeof _setServersRunning === 'function') { _setServersRunning(false); } "
            "else { window.serversRunning = false; }"
        )
        self.load_map_button.setEnabled(False)  # נעילת יצירת מפה
        self.Find_a_location.setEnabled(False)  # נעילת דקירת נ.צ
        self.heatmap_button.setEnabled(False)  # נעילת שכבת חום
        self.notam_menu_button.setEnabled(False)  # נעילת תפריט קטגוריות NOTAM
        # uas_coord_button/airport_ctr_button לא נכללים כאן בכוונה — שכבות סטטיות ללא תלות בשרתים, נשארות פעילות גם כששרתי GeoServer/... כבויים
        self.opacity_slider.setEnabled(False)  # נעילת Slider
        self.show_flight_button.setEnabled(False)  # נעילת כפתור הצגת מסלול
        self.flight_input.setEnabled(False)  # נעילת שדה מספר הטיסה

    def save_and_send(self):
        """ שמור ושלח את נתוני ה-LAT ו-LON """
        lat = self.lat_input.value()  # קריאת קו רוחב מה-SpinBox
        lon = self.lon_input.value()  # קריאת קו אורך מה-SpinBox
        self.log_action("הנתונים נשמרו ונשלחו")

        if lat == 0 or lon == 0:  # ולידציה בסיסית — 0,0 לא מיקום תקין
            self.log_action("נתוני קואורדינטות אינם תקינים.", is_success=False)
            return

        message = {"lat": lat, "lon": lon}  # מבנה ההודעה לשמירה ולשליחה

        try:
            with open("coordinates_log.txt", "a") as log_file:  # שמירה לקובץ לוג קואורדינטות
                log_file.write(f"{message}\n")
            self.log_action(f"מבנה ההודעה נשמר: {message}", is_success=True)
        except Exception as e:
            self.log_action(f"שגיאה בשמירת מבנה ההודעה: {e}", is_success=False)
            return

        # שליחה ל-thread נפרד (WeatherFetchWorker) — לא חוסמת יותר את ה-thread הראשי, ר' _fetch_weather_async
        def _on_success(weather_data):
            self.log_action(f"נתוני מזג האוויר התקבלו: {weather_data}", is_success=True)
            self.display_weather_on_map(lat, lon, weather_data)  # הצגה על המפה

        def _on_error(msg):
            self.log_action(f"שגיאה בשליחת ההודעה לשרת: {msg}", is_success=False)

        self._fetch_weather_async(_on_success, _on_error, lat=lat, lon=lon)

    def toggle_lat_lon_inputs(self):
        """ הצגת או הסתרת לשוניות הקלט (קואורדינטות / עיר) """
        is_visible = not self.input_tabs.isVisible()  # toggle מצב הlשוניות
        self.input_tabs.setVisible(is_visible)  # הצגה/הסתרה של ה-QTabWidget

        # חיבור/ניתוק submit_coordinates לפי מצב התצוגה
        if is_visible:
            self.Find_a_location.clicked.connect(self.submit_coordinates)  # חיבור בפתיחת הלשוניות
            self.log_action("בוצע חיבור לפונקציה לדקירת נ.צ.")
        else:
            try:
                self.Find_a_location.clicked.disconnect(self.submit_coordinates)  # ניתוק submit_coordinates בלבד — לא ניתוק toggle_lat_lon_inputs
            except TypeError:
                pass  # disconnect זורק TypeError אם הסיגנל לא היה מחובר — בטוח להתעלם
            self.log_action("בוצע ניתוק מפונקציה לדקירת נ.צ.")

    def save_and_send_city(self):
        """ שמור ושלח את שם העיר """
        city_name = self.city_name_input.currentText().strip()  # קריאת הטקסט הנוכחי מה-ComboBox
        self.log_action("הוקלד ונשלח שם של עיר")

        if not city_name:
            self.log_action("שם העיר אינו תקין.", is_success=False)
            return

        self._save_city_to_history(city_name)  # שמירת העיר בהיסטוריה ל-QSettings ולComboBox

        try:
            with open("city_log.txt", "a", encoding="utf-8") as log_file:  # שמירת לוג ערים עם תמיכה בעברית
                log_file.write(f"City: {city_name}\n")
            self.log_action(f"שם העיר נשמר: {city_name}", is_success=True)
        except Exception as e:
            self.log_action(f"שגיאה בשמירת שם העיר: {e}", is_success=False)
            return

        # שליחה ל-thread נפרד (WeatherFetchWorker) — הקידוד ל-URL נעשה בתוך ה-worker עצמו,
        # לכן מעבירים את שם העיר הגולמי (לא מקודד) ב-region. לא חוסמת יותר את ה-thread הראשי.
        def _on_success(weather_data):
            self.log_action(f"נתוני מזג האוויר התקבלו: {weather_data}")
            lat = weather_data.get("latitude")
            lon = weather_data.get("longitude")
            if lat and lon:
                self.display_weather_on_map(lat, lon, weather_data)
            else:
                self.log_action(f"לא התקבלו קואורדינטות עבור העיר {city_name}")

        def _on_error(msg):
            self.log_action(f"שגיאה בשליחת הבקשה לשרת: {msg}")

        self._fetch_weather_async(_on_success, _on_error, region=city_name)

    def enable_heatmap_layer(self):
        """
        מפעיל שכבת חום על המפה
        """
        QMessageBox.information(self, "שכבת חום", "שכבת חום נוספה למפה.")

    def toggle_log_view(self):
        """ פתיחה / סגירה של אזור הלוגים דרך ניהול ה-Splitter. """
        if self.log_area.isVisible():
            self.log_area.setVisible(False)
            self.panel_splitter.setSizes([1, 0])
        else:
            self.log_area.setVisible(True)
            self.panel_splitter.setSizes([1, 160])  # פתיחה בגובה 160px
            self.unread_log_count = 0
            self.badge_label.setVisible(False)
            sb = self.log_area.verticalScrollBar()
            sb.setValue(sb.maximum())

    def _register_heatmap_bridge(self):
        """ רושם callback מ-JS שיעדכן את טקסט הכפתור כשמפת החום נטענה. """
        self.map_view.page().runJavaScript("""
            window.pyBridge = window.pyBridge || {};
            window.pyBridge.onHeatmapLoaded = function() {
                document.title = '__heatmap_loaded__';
            };
        """)

    # טבלת dispatch לאיתותי JS->Python (document.title) — במקום שרשרת if/elif ארוכה עם 13
    # ענפים שכל אחד חוזר על אותה שורת איפוס כותרת. (handler, reset_title): reset_title=False
    # רק לאיתותי "התחלה" (heatmap/elev_computing) שמוחלפים מהר ע"י האיתות הבא ולא היו
    # מאפסים כותרת קודם — שאר הענפים כן מאפסים, כמו בגרסה הקודמת.
    def _title_exact_handlers(self):
        return {
            '__heatmap_computing__':  (self._on_heatmap_computing,  False),
            '__heatmap_loaded__':     (self._on_heatmap_loaded,     True),
            '__heatmap_error__':      (self._on_heatmap_error,      True),
            '__heatmap_edit_error__': (self._on_heatmap_edit_error, True),
            '__elev_computing__':     (self._on_elev_computing,     False),
            '__elev_loaded__':        (self._on_elev_loaded,        True),
            '__elev_error__':         (self._on_elev_error,         True),
            '__los_loading__':        (self._on_los_loading,        True),
            '__los_loaded__':         (self._on_los_loaded,         True),
            '__los_error__':          (self._on_los_error,          True),
            '__radial_los_loading__': (self._on_radial_los_loading, True),
            '__radial_los_loaded__':  (self._on_radial_los_loaded,  True),
            '__radial_los_error__':   (self._on_radial_los_error,   True),
            '__radial_los_cancelled__': (self._on_radial_los_cancelled, True),
            '__radar_doppler_loading__':   (self._on_radar_doppler_loading,   True),
            '__radar_doppler_loaded__':    (self._on_radar_doppler_loaded,    True),
            '__radar_doppler_error__':     (self._on_radar_doppler_error,     True),
            '__radar_doppler_cancelled__': (self._on_radar_doppler_cancelled, True),
            '__uas_notam_loading__':  (self._on_uas_notam_loading,  True),
            '__sync_layer_checkboxes__': (self._sync_layer_checkboxes, True),  # Ctrl+Z/Y ב-JS שינה שכבת NOTAM/תיאום/CTR — מיישר את תיבות/כפתורי הפאנל
        }

    def _on_title_changed(self, title):
        if title.startswith('__jserror__:'):
            logging.error(f"JS error: {title[len('__jserror__:'):]}")
            self.map_view.page().runJavaScript("document.title = 'מפת Leaflet משולבת';")
            return

        exact = self._title_exact_handlers()
        if title in exact:
            handler, reset_title = exact[title]
            handler()
            if reset_title:
                self.map_view.page().runJavaScript("document.title = 'מפת Leaflet משולבת';")
            return

        # איתותים עם payload מוטמע בכותרת עצמה (מספר/מזהה קטגוריה) — נבדקים לפי קידומת
        prefix_handlers = {
            '__uas_notam_loaded__:': self._on_uas_notam_loaded,
            '__uas_notam_error__:':  self._on_uas_notam_error,
        }
        for prefix, handler in prefix_handlers.items():
            if title.startswith(prefix):
                handler(title[len(prefix):])
                self.map_view.page().runJavaScript("document.title = 'מפת Leaflet משולבת';")
                return

    def _on_heatmap_computing(self):
        self.heatmap_button.setText("מחשב מפה")

    def _on_heatmap_loaded(self):
        self.heatmap_button.setText("נקה שכבה")
        for btn in (self.temp_mode_heat_btn, self.temp_mode_grid_btn, self.temp_mode_dots_btn):
            btn.setEnabled(True)

    def _on_heatmap_error(self):
        self.heatmap_button.setChecked(False)
        self.heatmap_button.setText("שכבת חום")
        self.log_action("שגיאה בטעינת נתוני טמפרטורה — בדוק חיבור רשת", is_success=False)

    def _on_heatmap_edit_error(self):
        self.log_action("שגיאה בעדכון נתוני טמפרטורה — הנתונים הקודמים נשמרו", is_success=False)

    def _on_elev_computing(self):
        self.elevation_button.setText("מחשב מפה")

    def _on_elev_loaded(self):
        self.elevation_button.setText("נקה שכבה")
        for btn in (self.elev_mode_heat_btn, self.elev_mode_grid_btn, self.elev_mode_dots_btn):
            btn.setEnabled(True)

    def _on_elev_error(self):
        self.elevation_button.setChecked(False)
        self.elevation_button.setText("שכבת גבהים")
        self.log_action("שגיאה בטעינת נתוני גבהים — בדוק חיבור רשת", is_success=False)

    def _on_los_loading(self):
        # JS שלח איתות — החישוב החל, השרת שולף נתוני גובה מ-open-meteo
        self.log_action("מחשב קו ראייה — שולף נתוני גובה...")

    def _on_los_loaded(self):
        # JS שלח איתות — החישוב הסתיים בהצלחה, הגרף והקווים מוצגים
        self.log_action("קו ראייה חושב בהצלחה", is_success=True)

    def _on_los_error(self):
        # JS שלח איתות — החישוב נכשל (בעיית רשת או שגיאת שרת)
        self.log_action("שגיאה בחישוב קו ראייה — בדוק חיבור רשת", is_success=False)

    def _on_radial_los_loading(self):
        # JS שלח איתות — חישוב רדיוס-ראייה החל, השרת שולף גבהים ב-batches מ-Open-Meteo ברקע
        self.log_action("מחשב רדיוס ראייה — שולף נתוני גובה (עשוי לקחת עד כמה דקות בטווח ארוך)...")

    def _on_radial_los_loaded(self):
        # JS שלח איתות — החישוב הסתיים בהצלחה, הפוליגון מוצג על המפה
        self.log_action("רדיוס ראייה חושב בהצלחה", is_success=True)

    def _on_radial_los_error(self):
        # JS שלח איתות — החישוב נכשל (בעיית רשת, שגיאת שרת, או job לא נמצא)
        self.log_action("שגיאה בחישוב רדיוס ראייה — בדוק חיבור רשת", is_success=False)

    def _on_radial_los_cancelled(self):
        # JS שלח איתות — המשתמש ביטל את החישוב באמצע ריצה
        self.log_action("חישוב רדיוס ראייה בוטל")

    def _on_radar_doppler_loading(self):
        # JS שלח איתות — חישוב תצפית מכ"ם דופלר החל, השרת שולף גבהים ב-batches ברקע
        self.log_action("מחשב תצפית מכ\"ם דופלר — שולף נתוני גובה (עשוי לקחת עד כמה דקות בטווח ארוך)...")

    def _on_radar_doppler_loaded(self):
        # JS שלח איתות — החישוב הסתיים בהצלחה, הפוליגון מוצג על המפה
        self.log_action("תצפית מכ\"ם דופלר חושבה בהצלחה", is_success=True)

    def _on_radar_doppler_error(self):
        # JS שלח איתות — החישוב נכשל (בעיית רשת, שגיאת שרת, או job לא נמצא)
        self.log_action("שגיאה בחישוב תצפית מכ\"ם דופלר — בדוק חיבור רשת", is_success=False)

    def _on_radar_doppler_cancelled(self):
        # JS שלח איתות — המשתמש ביטל את החישוב באמצע ריצה
        self.log_action("חישוב תצפית מכ\"ם דופלר בוטל")

    def _on_uas_notam_loading(self):
        self.log_action("טוען נתוני NOTAM...")

    def _on_uas_notam_loaded(self, count):
        self._notam_loaded = True  # תואם ל-uasNotamLoaded ב-JS — הטעינה החד-פעמית הצליחה, אין fetch נוסף מעכשיו
        for checkbox in self.notam_checkboxes.values():
            checkbox.setEnabled(True)  # שחרור הנעילה שהוטלה בתחילת הטעינה ב-toggle_notam_category
        count, _, unclassified = count.partition("|")  # FR-D-322: "<אזורים>|<לא סווגו>"; בלי "|" (גרסה ישנה) המונה ריק
        msg = f"נתוני NOTAM נטענו — {count} אזורים (להימנעות, לא לטיסה חופשית)"  # ההודעה הבסיסית, כמו קודם
        if unclassified and unclassified != "0":  # FR-D-322 (D-M8): יש פריטים שלא סווגו לאף קטגוריה
            msg += f". {unclassified} פריטי NOTAM לא סווגו לאף קטגוריה ולכן לא מוצגים"  # דיווח במקום היעלמות שקטה
        self.log_action(msg, is_success=True)  # רישום ביומן

    def _on_uas_notam_error(self, failed_cat_id):
        # failed_cat_id — מזהה הקטגוריה שהטעינה שלה נכשלה, ר' toggleNotamCategory ב-JS
        checkbox = self.notam_checkboxes.get(failed_cat_id)
        if checkbox:
            checkbox.blockSignals(True)  # מונע הפעלה חוזרת של toggle_notam_category בעת ביטול הסימון התכנותי
            checkbox.setChecked(False)
            checkbox.blockSignals(False)
        for cb in self.notam_checkboxes.values():
            cb.setEnabled(True)  # שחרור הנעילה גם על שאר התיבות, לא רק זו שנכשלה
        self.log_action("שגיאה בטעינת נתוני NOTAM — בדוק חיבור רשת", is_success=False)

    def toggle_heatmap(self):
        if self.heatmap_button.isChecked():
            self.heatmap_button.setText("בחר איזור ליצירת השכבה")
            self.log_action("גרור מלבן על המפה לבחירת אזור טמפרטורה")
            self._register_heatmap_bridge()
            self.map_view.page().runJavaScript("clearTempHeatmap(); startTempHeatmap();")
        else:
            self.heatmap_button.setText("שכבת חום")
            self.map_view.page().runJavaScript("clearTempHeatmap();")
            for btn in (self.temp_mode_heat_btn, self.temp_mode_grid_btn, self.temp_mode_dots_btn):
                btn.setEnabled(False)

    def toggle_heatmap_picker(self, checked):
        self.map_view.page().runJavaScript("startHeatmapPicker();")
        if checked:
            self.heatmap_pick_button.setText("סיים בחירה")
            self.heatmap_clear_points_button.setEnabled(True)
            self.log_action("מצב בחירת נקודות חום פעיל — לחץ על המפה להוספת נקודות")
        else:
            self.heatmap_pick_button.setText("בחר נקודות")
            self.log_action("מצב בחירת נקודות חום כובה")

    def clear_heatmap_points(self):
        self.map_view.page().runJavaScript("clearHeatmapPoints();")
        self.log_action("נקודות מפת החום נמחקו")

    def _toggle_layer(self, checked, *, js_call, button, on_text, off_text, on_extra=None, off_extra=None):
        """ תבנית משותפת ל-toggle_X_layer שחזרה כמעט-זהה בכמה שכבות (ר' toggle_ruler/
        toggle_elevation_layer/toggle_uas_coord_layer למטה): קריאת JS קבועה, ואז החלפת
        טקסט הכפתור לפי מצב הסימון. on_extra/off_extra — callback אופציונלי לפעולות
        הנוספות הייחודיות לכל שכבה (לוג, הפעלת/נעילת כפתורים נלווים) שממשיכות להשתנות
        מהותית בין השכבות ולכן לא אוחדו לתוך התבנית עצמה. toggle_heatmap לא הועבר לכאן
        בכוונה — JS שונה בין on/off ותלוי בסדר קריאה מול _register_heatmap_bridge. """
        self.map_view.page().runJavaScript(js_call)
        if checked:
            button.setText(on_text)
            if on_extra:
                on_extra()
        else:
            button.setText(off_text)
            if off_extra:
                off_extra()

    def toggle_ruler(self, checked):
        def _on():
            self.ruler_clear_button.setEnabled(True)
            self.log_action("מצב מדידת מרחק הופעל — לחץ על המפה להוספת נקודות")
        self._toggle_layer(
            checked, js_call="toggleRuler();", button=self.ruler_button,
            on_text="לחץ על המפה לנקודה...", off_text="📏 מדד מרחק", on_extra=_on,
        )

    def clear_ruler(self):
        self.map_view.page().runJavaScript("clearRuler();")
        self.ruler_button.setChecked(False)
        self.ruler_button.setText("📏 מדד מרחק")
        self.ruler_clear_button.setEnabled(False)
        self.log_action("קו המדידה נמחק")

    def set_elev_mode(self, mode):
        self.elev_mode_heat_btn.setChecked(mode == 'heat')
        self.elev_mode_grid_btn.setChecked(mode == 'grid')
        self.elev_mode_dots_btn.setChecked(mode == 'dots')
        self.map_view.page().runJavaScript(f"setElevMode('{mode}');")

    def set_temp_mode(self, mode):
        self.temp_mode_heat_btn.setChecked(mode == 'heat')
        self.temp_mode_grid_btn.setChecked(mode == 'grid')
        self.temp_mode_dots_btn.setChecked(mode == 'dots')
        self.map_view.page().runJavaScript(f"setTempMode('{mode}');")

    def toggle_elevation_layer(self, checked):
        """ הפעלה/כיבוי שכבת גבהים — לחיצה ראשונה פותחת מצב בחירת אזור. """
        def _off():
            self.log_action("שכבת גבהים כובתה")
            for btn in (self.elev_mode_heat_btn, self.elev_mode_grid_btn, self.elev_mode_dots_btn):
                btn.setEnabled(False)
        self._toggle_layer(
            checked, js_call="toggleElevationLayer();", button=self.elevation_button,
            on_text="בחר איזור ליצירת השכבה", off_text="שכבת גבהים",
            on_extra=lambda: self.log_action("גרור מלבן על המפה לבחירת אזור גבהים"), off_extra=_off,
        )

    def toggle_notam_category(self, cat_id, state):
        """ הפעלה/כיבוי קטגוריית NOTAM בודדת (מתוך 7 — ר' notam_categories.py) בתפריט ה-toolbox.
        אזורי פעילות/הגבלת טיסה מוכרזים — שכבת הימנעות/מודעות, לא "מותר לך לטוס כאן".
        הטעינה מהשרת חד-פעמית ומשותפת לכל הקטגוריות (ר' toggleNotamCategory ב-MAP.py). """
        self.map_view.page().runJavaScript(f"toggleNotamCategory('{cat_id}');")
        checked = state == Qt.Checked
        if checked and not self._notam_loaded:
            # סימון ראשון אי-פעם — מפעיל טעינה מהשרת; נועלים את שאר התיבות עד שהיא מסתיימת
            # (הצלחה/כישלון) כדי למנוע race condition של כמה סימונים בו-זמנית לפני שהנתונים נטענו
            for checkbox in self.notam_checkboxes.values():
                checkbox.setEnabled(False)
            self.log_action("טוען נתוני NOTAM...")
        else:
            label = self.notam_checkboxes[cat_id].text()  # תווית עברית לתצוגה בלוג, במקום ה-id הטכני
            self.log_action(f"קטגוריית NOTAM \"{label}\" {'הופעלה' if checked else 'כובתה'}")

    def toggle_uas_coord_layer(self, checked):
        """ הפעלה/כיבוי שכבת "אזורי תיאום כטב"ם" — נתונים סטטיים (לא נשלפים בזמן ריצה),
        כל אזור דורש אישור יחידת הנת"א מראש. שכבה סינכרונית לגמרי — אין מצב טעינה/שגיאה
        כי הנתונים כבר מוטמעים בדף. ר' uas_coordination_zones.py. """
        self._toggle_layer(
            checked, js_call="toggleUasCoordZonesLayer();", button=self.uas_coord_button,
            on_text="🛡️ הסתר אזורי תיאום", off_text='🛡️ אזורי תיאום כטב"ם',
            on_extra=lambda: self.log_action(
                'שכבת "אזורי תיאום כטב"ם" הופעלה — כל אזור דורש אישור נת"א מראש', is_success=True),
            off_extra=lambda: self.log_action('שכבת "אזורי תיאום כטב"ם" כובתה'),
        )

    def toggle_airport_ctr_layer(self, checked):
        """ הפעלה/כיבוי שכבת גבולות CTR קבועים של שדות תעופה — נתונים סטטיים ממקור AIP רשמי
        (לא נגזרים מהודעות NOTAM). שכבה סינכרונית לגמרי, כמו toggle_uas_coord_layer. ר' airport_ctr_zones.py. """
        self._toggle_layer(
            checked, js_call="toggleAirportCtrLayer();", button=self.airport_ctr_button,
            on_text="✈️ הסתר גבולות CTR", off_text="✈️ גבולות CTR שדות תעופה",
            on_extra=lambda: self.log_action(
                'שכבת גבולות CTR שדות תעופה הופעלה — מקור: AIP רשמי', is_success=True),
            off_extra=lambda: self.log_action('שכבת גבולות CTR שדות תעופה כובתה'),
        )

    def _sync_layer_checkboxes(self):
        """ קורא מה-JS את המצב האמיתי של שכבות NOTAM/אזורי-תיאום/CTR ומיישר את תיבות/כפתורי
        הפאנל בהתאם. נדרש כי Ctrl+Z/Ctrl+Y (ר' MAP.py, _performUndo/_performRedo) יכולים לשנות
        את המצב ישירות ב-JS בלי לעבור דרך לחיצה על הכפתור/תיבת הסימון עצמה בצד Qt. """
        self.map_view.page().runJavaScript(
            "JSON.stringify({notam: Array.from(activeNotamCategories), coord: uasCoordActive, ctr: airportCtrActive});",
            self._apply_layer_checkbox_sync,
        )

    def _apply_layer_checkbox_sync(self, result):
        try:
            state = json.loads(result) if result else {}
        except (TypeError, ValueError):
            return  # תשובת JS לא תקינה — לא מעדכן כלום, עדיף מצב ישן על קריסה
        notam_active = set(state.get('notam', []))
        for cat_id, checkbox in self.notam_checkboxes.items():
            should_check = cat_id in notam_active
            if checkbox.isChecked() != should_check:
                checkbox.blockSignals(True)  # מונע הפעלה חוזרת של toggle_notam_category (היה גורם ל-loop/כפילות)
                checkbox.setChecked(should_check)
                checkbox.blockSignals(False)
        coord_active = bool(state.get('coord', False))
        if self.uas_coord_button.isChecked() != coord_active:
            self.uas_coord_button.blockSignals(True)
            self.uas_coord_button.setChecked(coord_active)
            self.uas_coord_button.setText('🛡️ הסתר אזורי תיאום' if coord_active else '🛡️ אזורי תיאום כטב"ם')
            self.uas_coord_button.blockSignals(False)
        ctr_active = bool(state.get('ctr', False))
        if self.airport_ctr_button.isChecked() != ctr_active:
            self.airport_ctr_button.blockSignals(True)
            self.airport_ctr_button.setChecked(ctr_active)
            self.airport_ctr_button.setText("✈️ הסתר גבולות CTR" if ctr_active else "✈️ גבולות CTR שדות תעופה")
            self.airport_ctr_button.blockSignals(False)

    def _on_download_requested(self, item):
        """מטפל בהורדה מתוך דף המפה (ייצוא CSV): שואל היכן לשמור ומאשר; ביטול בחלון = ביטול ההורדה.
        בלי המטפל הזה QtWebEngine מבטל כל הורדה בשקט (ר' MAPS-GUI_SRS.md FR-D-270)."""
        suggested = item.downloadFileName() if hasattr(item, "downloadFileName") else os.path.basename(item.path())  # השם שהדף הציע
        start_path = os.path.join(os.path.expanduser("~"), "Downloads", suggested or "export.csv")  # ברירת-מחדל: תיקיית ההורדות
        file_path, _ = QFileDialog.getSaveFileName(self, "שמירת קובץ", start_path, "CSV (*.csv);;All Files (*)")  # חלון שמירה בשם
        if not file_path:  # המשתמש ביטל
            item.cancel()  # מבטלים את ההורדה
            return  # סיום
        if hasattr(item, "setDownloadDirectory"):  # Qt 5.14+ — ה-API המומלץ
            item.setDownloadDirectory(os.path.dirname(file_path))  # התיקייה שנבחרה
            item.setDownloadFileName(os.path.basename(file_path))  # שם הקובץ שנבחר
        else:  # גרסאות ישנות יותר
            item.setPath(file_path)  # הנתיב המלא
        item.accept()  # מאשרים — ההורדה מתבצעת
        self.log_action(f"קובץ נשמר: {os.path.basename(file_path)}")  # שורה בלוג (שם בלבד)

    def save_logs_to_file(self):
        """ שמירה של הלוגים לקובץ טקסט במערכת הקבצים. """
        options = QFileDialog.Options()  # יצירת חלון שמירה
        file_path, _ = QFileDialog.getSaveFileName(self, "שמור לוגים לקובץ", "", "Text Files (*.txt);;All Files (*)", options=options)
        if file_path:  # אם נבחר קובץ לשמירה
            try:
                with open(file_path, "w", encoding="utf-8") as f:
                    for log in self.logs:  # כתיבת הלוגים לקובץ
                        f.write(log + "\n")
                self.log_action(f"לוגים נשמרו בהצלחה ב-{file_path}")
            except Exception as e:
                self.log_action(f"שגיאה בשמירת הלוגים: {e}")

    def submit_coordinates(self):
        """שליחת הקואורדינטות כדי לקבל נתוני מזג אוויר ולתעד את הפעולה"""
        # קבלת קואורדינטות מהשדות
        lat = self.lat_input.value()
        lon = self.lon_input.value()

        # תיעוד שליחת הקואורדינטות
        self.log_action(f"שליחה של קואורדינטות: LAT={lat}, LON={lon}")

        def _handle_weather_data(weather_data):
            self.log_action(f"נתוני מזג האוויר התקבלו: {weather_data}")
            # קבלת הקואורדינטות מהתשובה — WeatherServer מחזיר latitude/longitude (לא coord)
            res_lat = weather_data.get("latitude")
            res_lon = weather_data.get("longitude")
            if res_lat is not None and res_lon is not None:
                self.display_weather_on_map(res_lat, res_lon, weather_data)
            else:
                self.log_action("לא התקבלו קואורדינטות בתשובת השרת", is_success=False)

        # בדיקת cache — אם כבר שלפנו נתונים לקואורדינטות אלו לאחרונה, לא נשלח בקשה חוזרת
        cache_key = (round(lat, 3), round(lon, 3))  # דיוק 3 ספרות — הבדל של פחות מ-100 מ' נחשב זהה
        cached = self.weather_cache.get(cache_key)
        if cached:
            weather_data, _ = cached
            self.log_action(f"נתוני מזג האוויר נטענו מה-cache עבור {cache_key}")
            _handle_weather_data(weather_data)
            return

        # שליחת בקשה ל-thread נפרד (WeatherFetchWorker) עם lat/lon כפרמטרים נפרדים — לא כשם עיר.
        # לא חוסם את ה-thread הראשי יותר — ר' _fetch_weather_async
        def _on_success(weather_data):
            self.weather_cache[cache_key] = (weather_data, datetime.now())  # שמירה ב-cache
            _handle_weather_data(weather_data)

        def _on_error(msg):
            self.log_action(f"לא הצלחנו לקבל נתוני מזג אוויר עבור LAT={lat}, LON={lon}: {msg}", is_success=False)

        self._fetch_weather_async(_on_success, _on_error, lat=lat, lon=lon)

    @staticmethod
    def _js_str_escape(s):
        """ בטיחות להטמעת טקסט חיצוני (למשל תיאור מזג אוויר מ-API) בתוך JS string literal
        מצוטט בגרשיים כפולים שמוזרק גם כתוכן HTML (Leaflet popup) — הגנה כפולה, מקביל ל-
        _escHtml ב-MAP.py. סדר הפעולות חשוב: קודם \\ (לפני שמוסיפים \\ נוספים לגרשיים). """
        s = str(s)
        s = s.replace("\\", "\\\\")
        s = s.replace('"', '\\"')
        s = s.replace("<", "&lt;").replace(">", "&gt;")
        return s

    def _fetch_weather_async(self, on_success, on_error=None, *, lat=None, lon=None, region=None):
        """ שולף מזג אוויר ב-thread נפרד (WeatherFetchWorker) במקום requests.get חוסם על
        ה-thread הראשי — מאחד את שלוש נקודות הקריאה הכמעט-זהות (submit_coordinates/
        save_and_send/save_and_send_city). on_success(weather_data) נקרא על ה-thread הראשי
        (בטוח לגעת ב-widgets/JS) אם הבקשה הצליחה; on_error(msg) נקרא אם נכשלה — ברירת
        המחדל רק רושמת ללוג. שומר את ה-worker ב-self כדי ש-Python/Qt לא ינקו אותו תוך כדי
        ריצה (worker בלי הפניה חיה עלול להירצח לפני שה-signal מגיע). """
        def _on_finished(result):
            if result["ok"]:
                on_success(result["data"])
            elif on_error:
                on_error(result["error"])
            else:
                self.log_action(f"שגיאה בשליפת מזג אוויר: {result['error']}", is_success=False)

        self._weather_worker = WeatherFetchWorker(lat=lat, lon=lon, region=region)
        self._weather_worker.finished_weather.connect(_on_finished)
        self._weather_worker.start()

    def display_weather_on_map(self, lat, lon, weather_data):
        """
         פונקציה להצגת נתוני מזג האוויר והוספת גבולות העיר על המפה.
         :param lat: קו רוחב של המיקום המרכזי
         :param lon: קו אורך של המיקום המרכזי
         :param weather_data: נתוני מזג האוויר שהתקבלו מהשרת
         """
        try:
            # שליפת גובה פני השטח — נדרש לפני בניית ה-JS כי ה-popup נבנה ב-Python
            elevation_text = "לא זמין"
            try:
                elev_response = requests.post(
                    f"http://127.0.0.1:{WEATHER_PORT}/elevation",
                    json={"locations": [{"latitude": lat, "longitude": lon}]},
                    timeout=5
                )
                if elev_response.status_code == 200:
                    elev_results = elev_response.json().get("results", [])
                    if elev_results:
                        elevation_text = f"{elev_results[0]['elevation']} מ'"
            except Exception:
                pass  # כשל בגובה לא מונע הצגת מזג אוויר

            # הכנת טקסט להצגה על גבי הסמן
            weather_info = f"Temperature: {weather_data['temperature']}°C, Weather: {weather_data['weather']}"

            # רישום בלוג של נתוני מזג האוויר שמוצגים
            self.log_action(f"מציג מזג אוויר: {weather_info}")

            # קוד JavaScript להצגת סמן Leaflet במיקום המרכזי
            # weather/elevation_text מגיעים מ-API חיצוני/מחושבים משם עיר שהמשתמש הקליד — escaping
            # לפני הזרקה ל-JS string literal, כדי שתו כמו " לא ישבור את המחרוזת או יזריק HTML/JS
            weather_esc = self._js_str_escape(weather_data['weather'])
            temp_esc = self._js_str_escape(weather_data['temperature'])
            elevation_esc = self._js_str_escape(elevation_text)
            js_code_marker = f"""
             var marker = L.marker([{lat}, {lon}]).addTo(map);  /* Leaflet: [lat, lng] */
             allMarkers.push(marker);  /* רישום לניקוי עתידי */
             marker.bindPopup(
                 "קו רוחב: {lat}, קו אורך: {lon}<br>מזג אוויר: {weather_esc}<br>טמפרטורה: {temp_esc}°C<br>גובה: {elevation_esc}"
             ).openPopup();  /* קישור ופתיחת Popup מיידית */
             """
            #הרצת קוד ה-JavaScript להצגת הסמן על המפה
            # הרצת קוד ה-JavaScript להצגת הסמן על המפה
            self.map_view.page().runJavaScript(js_code_marker)

            # בדיקה אם נתוני גבולות העיר קיימים בתגובה
            boundary = weather_data.get("boundary")
            if boundary:
                rings = boundary.get("rings")  # טבעות גבול אמיתיות מ-Nominatim (עשוי לכלול כמה עשרות/מאות — אזורי A/B/C מפוצלים לאנקלבים רבים)
                if rings:
                    # ציור הצורה האמיתית — כל טבעת כפוליגון נפרד, מקובצים יחד לניקוי אחיד
                    rings_json = json.dumps(rings)  # [[[lat,lon],...], ...] — כבר בסדר lat/lon התואם ל-Leaflet
                    js_code_polygon = f"""
                            var cityRings = {rings_json};
                            var cityShapes = cityRings.map(function(ring) {{
                                return L.polygon(ring, {{
                                    color:       '#e64553',  /* צבע קו המסגרת — מודגש */
                                    weight:      3.5,
                                    opacity:     0.85,
                                    fillColor:   '#e64553',
                                    fillOpacity: 0.18
                                }});
                            }});
                            var cityBoundaryLayer = L.layerGroup(cityShapes).addTo(map);
                            allMarkers.push(cityBoundaryLayer);  /* רישום לניקוי עתידי */
                            """
                    self.map_view.page().runJavaScript(js_code_polygon)
                    self.log_action(f"גבולות העיר סומנו בהצלחה ({len(rings)} חלקים).", is_success=True)
                else:
                    # נפילה חזרה למלבן — לא כל תוצאה כוללת geojson עם צורה אמיתית
                    ne = boundary["northeast"]
                    sw = boundary["southwest"]
                    js_code_polygon = f"""
                            var cityRect = L.rectangle(
                                [[{sw['lat']}, {sw['lng']}], [{ne['lat']}, {ne['lng']}]],
                                {{
                                    color:       '#e64553',
                                    weight:      3.5,
                                    opacity:     0.85,
                                    fillColor:   '#e64553',
                                    fillOpacity: 0.18
                                }}
                            ).addTo(map);
                            allMarkers.push(cityRect);  /* רישום לניקוי עתידי */
                            """
                    self.map_view.page().runJavaScript(js_code_polygon)
                    self.log_action("גבולות העיר סומנו (מלבן בלבד — אין צורה מדויקת זמינה).", is_success=True)
            else:
                # תיעוד בלוג במקרה שנתוני הגבולות לא נמצאו
                self.log_action("גבולות העיר לא נמצאו.")
        except Exception as e:
            # טיפול בשגיאה ותיעוד בלוג
            self.log_action(f"שגיאה בהצגת המידע על המפה: {e}")

    def fetch_weather_data(self, location):
        """ שולחת בקשה לשרת ה-API לקבלת נתוני מזג אוויר עבור מיקום נתון """
        try:
            # בדוק שהפרמטרים נכונים
            print(f"שליחת בקשה לשרת עבור המיקום: {location}")

            url = f"http://127.0.0.1:{WEATHER_PORT}/weather?region={location}"
            response = requests.get(url, timeout=15)  # timeout היה חסר, כמו בשתי הפונקציות הדומות למעלה

            # מדפיס את התשובה שהתקבלה לצורך ניתוח שגיאות
            print(f"סטטוס הבקשה: {response.status_code}")

            if response.status_code == 200:
                return response.json()  # החזרת הנתונים אם הם תקינים
            else:
                print(f"שגיאה בקבלת מזג האוויר עבור {location}, סטטוס: {response.status_code}")
                return None  # במקרה של שגיאה
        except Exception as e:
            # טיפול בשגיאות
            print(f"שגיאה בתקשורת עם שרת ה-API: {e}")
            return None  # במקרה של שגיאה

    def closeEvent(self, event):
        """ טיפול בסגירת היישום. """
        self.stop_servers()  # עצירת השרתים לפני סגירת היישום
        self.log_action("היישום נסגר.")  # רישום סגירת היישום בלוגים
        event.accept()  # קבלת האירוע וסגירת היישום



if __name__ == "__main__":
    app = QApplication(sys.argv)  # יצירת אובייקט אפליקציה
    gui = MapApp()  # יצירת אובייקט של הממשק הגרפי
    gui.show()  # הצגת הממשק
    sys.exit(app.exec_())  # הרצת לולאת האירועים של PyQt
