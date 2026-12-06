# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
"""הפקת manual-he.docx מקובצי ה-Markdown של המדריך (docs/manual/00_index.md עד 15_open_questions.md).

מה הסקריפט עושה:
- עמוד שער, תוכן עניינים (שדה TOC שמתעדכן ב-Word), מספרי עמודים בתחתית.
- כל פסקה, רשימה וטבלה מימין לשמאל (bidi). קוד ופקודות בבלוקים משמאל לימין בגופן Consolas.
- תרשימי Mermaid מומרים לתמונות PNG עם mermaid-cli (mmdc) ומוטמעים. התמונות נשמרות ב-docs/manual/_build/mermaid/ לפי hash, כך שהרצה חוזרת מהירה.
- צילומי מסך (![..](images/..)) מוטמעים בגודל שמתאים לרוחב העמוד.
שימוש (מתיקיית הריפו):  python docs/manual/tools/build_docx.py
אחר כך: update_and_pdf.ps1 מעדכן את תוכן העניינים ב-Word ומפיק PDF לבדיקה ויזואלית."""
import hashlib  # שם קובץ יציב לכל תרשים
import os  # נתיבים
import re  # פענוח Markdown
import subprocess  # הפעלת mmdc
import sys  # פלט וקוד יציאה

from docx import Document  # python-docx (MIT)
from docx.enum.section import WD_ORIENT  # noqa: F401  # כיוון עמוד (לא בשימוש כרגע, נשמר לשינוי עתידי)
from docx.enum.table import WD_TABLE_ALIGNMENT  # יישור טבלה
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_BREAK  # יישור ושבירת עמוד
from docx.oxml import OxmlElement  # יצירת רכיבי XML שאין להם API
from docx.oxml.ns import qn  # שמות XML מלאים
from docx.shared import Cm, Pt, RGBColor  # יחידות וצבעים

sys.stdout.reconfigure(encoding="utf-8")  # פלט עברי
MAN = os.environ.get("MANUAL_DIR") or os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))  # docs/manual (או תיקיית ניסיון דרך משתנה הסביבה MANUAL_DIR)
BUILD = os.path.join(MAN, "_build", "mermaid")  # מטמון תמונות התרשימים
OUT = os.path.join(MAN, "manual-he.docx")  # קובץ הפלט
CHAPTERS = ["01_intro.md", "02_quick_start.md", "03_install_config.md", "04_architecture.md", "05_users_permissions.md",
            "06_processes.md", "07_gui_guide.md", "08_algorithms.md", "09_categories_results.md", "10_security.md",
            "11_troubleshooting.md", "12_improvements.md", "13_bugs_debt.md", "14_glossary.md", "15_open_questions.md"]  # סדר הפרקים
FONT, CODE_FONT = "Arial", "Consolas"  # גופן הטקסט וגופן הקוד
HEB = re.compile(r"[֐-׿]")  # זיהוי אותיות עבריות
PAGE_W_CM = 16.0  # רוחב שטח הכתיבה (A4 פחות שוליים של 2.5 ס"מ)
warnings = []  # בעיות שנמצאו בזמן ההמרה (מודפסות בסוף)


# ---------- עזרי XML ל-RTL ----------
def set_bidi(par, rtl=True):  # כיוון פסקה: ימין לשמאל או שמאל לימין
    ppr = par._p.get_or_add_pPr()  # מאפייני הפסקה
    for old in ppr.findall(qn("w:bidi")):  # הסרת הגדרה קודמת
        ppr.remove(old)  # הסרה
    if rtl:  # רק בפסקה עברית
        b = OxmlElement("w:bidi")  # הרכיב
        ppr.insert(0, b)  # הוספה בתחילת המאפיינים
    par.alignment = None if rtl else WD_ALIGN_PARAGRAPH.LEFT  # בפסקת bidi בלי יישור מפורש: Word מיישר לימין. נבדק: RIGHT בפסקת bidi מוצג דווקא בשמאל


def style_run(run, code=False, bold=False, italic=False, size=None, color=None):  # עיצוב קטע טקסט
    rpr = run._r.get_or_add_rPr()  # מאפייני הקטע
    fonts = rpr.find(qn("w:rFonts"))  # רכיב הגופנים
    if fonts is None:  # אם חסר
        fonts = OxmlElement("w:rFonts")  # יצירה
        rpr.insert(0, fonts)  # הוספה
    f = CODE_FONT if code else FONT  # הגופן
    for a in ("w:ascii", "w:hAnsi", "w:cs", "w:eastAsia"):  # כל סוגי התווים, כולל עברית (cs)
        fonts.set(qn(a), f)  # הגדרה
    if (HEB.search(run.text or "") or "‏" in (run.text or "")) and not code:  # קטע עם עברית, או סימן רשימה עם RLM (אחרת Word מציב את המספר בסוף השורה)
        rpr.append(OxmlElement("w:rtl"))  # סימון כיוון הקטע
    run.bold, run.italic = bold or None, italic or None  # מודגש ונטוי
    if bold:  # הדגשה גם לתווי complex script
        rpr.append(OxmlElement("w:bCs"))  # עברית מודגשת
    if size:  # גודל
        run.font.size = Pt(size)  # לטיני
        szcs = OxmlElement("w:szCs")  # גודל לעברית
        szcs.set(qn("w:val"), str(int(size * 2)))  # בחצאי נקודה
        rpr.append(szcs)  # הוספה
    if color:  # צבע
        run.font.color.rgb = RGBColor.from_string(color)  # הגדרה
    if code:  # רקע אפור לקוד בתוך שורה
        shd = OxmlElement("w:shd")  # הצללה
        shd.set(qn("w:val"), "clear"); shd.set(qn("w:fill"), "EFEFEF")  # אפור בהיר
        rpr.append(shd)  # הוספה


INLINE = re.compile(r"(\*\*[^*]+\*\*|`[^`]+`|\[[^\]]+\]\([^)]+\)|(?<![\w*])\*[^*\s][^*]*\*(?!\w))")  # מודגש, קוד, קישור, נטוי


def add_inline(par, text, base_bold=False, size=None):  # הוספת טקסט עם עיצוב שורה
    text = text.replace("<br>", "\n").replace("<br/>", "\n")  # ירידות שורה בטבלאות
    for part in INLINE.split(text):  # חלוקה לקטעים
        if not part:  # ריק
            continue  # דילוג
        if part.startswith("**") and part.endswith("**"):  # מודגש
            add_inline(par, part[2:-2], base_bold=True, size=size)  # רקורסיה (יכול להכיל קוד)
        elif part.startswith("`") and part.endswith("`"):  # קוד בתוך שורה
            r = par.add_run(part[1:-1]); style_run(r, code=True, size=(size or 10) - 1)  # גופן קוד, קצת קטן
        elif part.startswith("[") and "](" in part:  # קישור: מציגים רק את הטקסט
            add_inline(par, part[1:part.index("](")], base_bold=base_bold, size=size)  # טקסט הקישור
        elif part.startswith("*") and part.endswith("*") and len(part) > 2:  # נטוי
            r = par.add_run(part[1:-1]); style_run(r, italic=True, bold=base_bold, size=size)  # נטוי
        else:  # טקסט רגיל
            r = par.add_run(part); style_run(r, bold=base_bold, size=size)  # רגיל


# ---------- רכיבי מסמך ----------
def heading(doc, text, level):  # כותרת בסגנון Heading של Word (נכנס לתוכן העניינים)
    p = doc.add_heading(level=min(level, 4))  # סגנון הכותרת
    add_inline(p, text.strip(), base_bold=True, size={1: 18, 2: 15, 3: 13, 4: 12}[min(level, 4)])  # הטקסט
    set_bidi(p)  # ימין לשמאל
    return p  # הפסקה


def code_block(doc, lines, lang=""):  # בלוק קוד משמאל לימין, רקע אפור
    for ln in lines or [""]:  # שורה-שורה, כדי לשמור רווחים
        p = doc.add_paragraph()  # פסקה
        set_bidi(p, rtl=False)  # שמאל לימין
        pf = p.paragraph_format; pf.space_after = Pt(0); pf.space_before = Pt(0)  # בלי רווחים בין שורות הקוד
        r = p.add_run(ln.replace("\t", "    ") or " ")  # הטקסט
        style_run(r, code=True, size=9)  # גופן קוד
        ppr = p._p.get_or_add_pPr(); shd = OxmlElement("w:shd")  # הצללת כל הפסקה
        shd.set(qn("w:val"), "clear"); shd.set(qn("w:fill"), "F3F3F3"); ppr.append(shd)  # אפור
    doc.add_paragraph().paragraph_format.space_after = Pt(2)  # רווח קטן אחרי הבלוק


def render_mermaid(src):  # Mermaid → PNG (מטמון לפי hash); מחזיר נתיב או None
    os.makedirs(BUILD, exist_ok=True)  # תיקיית המטמון
    h = hashlib.sha1(src.encode("utf-8")).hexdigest()[:12]  # שם יציב
    mmd, png = os.path.join(BUILD, h + ".mmd"), os.path.join(BUILD, h + ".png")  # קבצים
    if os.path.exists(png):  # כבר צויר
        return png  # מהמטמון
    with open(mmd, "w", encoding="utf-8") as f:  # קובץ המקור
        f.write(src)  # התוכן
    css = os.path.join(BUILD, "rtl.css")  # CSS שמכוון את תוויות התרשים מימין לשמאל (אחרת סימני פיסוק קופצים לצד הלא נכון)
    with open(css, "w", encoding="utf-8") as f:  # כתיבה (קטן, בכל הרצה)
        f.write(".nodeLabel, .edgeLabel, .label, foreignObject div, span { direction: rtl; unicode-bidi: plaintext; }\n")  # הכלל
    cmd = ["mmdc", "-i", mmd, "-o", png, "-b", "white", "-s", "2", "-C", css, "-q"]  # רקע לבן, רזולוציה כפולה, RTL
    res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", shell=(os.name == "nt"))  # הפעלה (ב-Windows דרך cmd כי mmdc הוא קובץ .cmd)
    if res.returncode != 0 or not os.path.exists(png):  # כשל
        warnings.append(f"Mermaid {h}: {(res.stderr or res.stdout).strip().splitlines()[-1:] }")  # רישום
        return None  # אין תמונה
    return png  # הצלחה


def picture(doc, path, caption=None, max_w=PAGE_W_CM, max_h=21.0):  # הטמעת תמונה בגודל שמתאים לעמוד
    try:  # גודל התמונה
        from PIL import Image  # Pillow (מותקן בסביבה; לקריאת מידות בלבד)
        with Image.open(path) as im:  # פתיחה
            w, h = im.size  # מידות בפיקסלים
    except Exception:  # בלי Pillow: רוחב מלא
        w, h = 1, 1  # יחס ברירת מחדל
    width = min(max_w, max_h * w / h)  # רוחב שמכבד גם את הגובה המרבי
    p = doc.add_paragraph(); p.alignment = WD_ALIGN_PARAGRAPH.CENTER  # פסקה ממורכזת
    p.add_run().add_picture(path, width=Cm(width))  # התמונה
    if caption:  # כיתוב
        c = doc.add_paragraph(); add_inline(c, caption, size=9); set_bidi(c); c.alignment = WD_ALIGN_PARAGRAPH.CENTER  # מתחת לתמונה


def table(doc, rows):  # טבלת Markdown → טבלת Word מימין לשמאל
    cells = [[c.strip() for c in r.strip().strip("|").split("|")] for r in rows]  # תאים (ללא תמיכה ב-| מוברח בתוך קוד)
    cells = [r for r in cells if not all(re.fullmatch(r":?-{2,}:?", c or "--") for c in r)]  # הסרת שורת המפריד
    ncol = max(len(r) for r in cells)  # מספר עמודות
    t = doc.add_table(rows=len(cells), cols=ncol)  # הטבלה
    t.style = "Table Grid"  # קווי רשת
    t.alignment = WD_TABLE_ALIGNMENT.RIGHT  # צמודה לימין
    tblpr = t._tbl.tblPr; bv = OxmlElement("w:bidiVisual"); tblpr.append(bv)  # סדר עמודות מימין לשמאל
    for i, r in enumerate(cells):  # שורות
        for j in range(ncol):  # עמודות
            cell = t.cell(i, j); par = cell.paragraphs[0]  # התא
            add_inline(par, (r[j] if j < len(r) else "").replace("\\|", "|"), base_bold=(i == 0), size=9)  # הטקסט, כותרת מודגשת
            set_bidi(par)  # ימין לשמאל
            if i == 0:  # רקע לשורת הכותרת
                tcpr = cell._tc.get_or_add_tcPr(); shd = OxmlElement("w:shd")  # הצללה
                shd.set(qn("w:val"), "clear"); shd.set(qn("w:fill"), "DCE6F1"); tcpr.append(shd)  # תכלת
    trpr = t.rows[0]._tr.get_or_add_trPr(); th = OxmlElement("w:tblHeader"); trpr.append(th)  # כותרת חוזרת בכל עמוד
    doc.add_paragraph().paragraph_format.space_after = Pt(2)  # רווח אחרי הטבלה


def field(par, instr):  # שדה Word (PAGE, TOC)
    r = par.add_run()  # קטע
    b = OxmlElement("w:fldChar"); b.set(qn("w:fldCharType"), "begin"); r._r.append(b)  # התחלה
    r2 = par.add_run(); it = OxmlElement("w:instrText"); it.set(qn("xml:space"), "preserve"); it.text = instr; r2._r.append(it)  # ההוראה
    r3 = par.add_run(); s = OxmlElement("w:fldChar"); s.set(qn("w:fldCharType"), "separate"); r3._r.append(s)  # מפריד
    r4 = par.add_run("עדכן את השדה (F9)" if "TOC" in instr else "1"); style_run(r4)  # טקסט זמני עד העדכון
    r5 = par.add_run(); e = OxmlElement("w:fldChar"); e.set(qn("w:fldCharType"), "end"); r5._r.append(e)  # סוף


# ---------- המרת קובץ Markdown ----------
def convert(doc, path):  # קובץ פרק אחד
    base = os.path.dirname(path)  # לנתיבי תמונות יחסיים
    lines = open(path, encoding="utf-8").read().splitlines()  # השורות
    i = 0  # מיקום
    para = []  # פסקה מצטברת
    def flush():  # כתיבת פסקה מצטברת
        if para:  # יש טקסט
            p = doc.add_paragraph(); add_inline(p, " ".join(s.strip() for s in para)); set_bidi(p)  # פסקה ימין לשמאל
            para.clear()  # איפוס
    while i < len(lines):  # לולאת שורות
        ln = lines[i]  # השורה
        s = ln.strip()  # בלי רווחים
        m_fence = re.match(r"^\s*(```+|~~~+)\s*([\w-]*)", ln)  # תחילת בלוק קוד
        if m_fence:  # בלוק קוד או תרשים
            flush(); fence, lang = m_fence.group(1), m_fence.group(2).lower()  # סוג
            body = []; i += 1  # תוכן
            while i < len(lines) and not lines[i].strip().startswith(fence[:3]):  # עד סוף הבלוק
                body.append(lines[i]); i += 1  # שורה
            i += 1  # דילוג על הסוגר
            if lang == "mermaid":  # תרשים
                png = render_mermaid("\n".join(body))  # ציור
                if png:  # הצליח
                    picture(doc, png, max_h=10.0)  # הטמעה; גובה מרבי 10 ס"מ כדי שתרשים צר וגבוה לא יתפוס עמוד שלם
                else:  # נכשל: מציגים את הקוד ומסמנים
                    code_block(doc, body, lang)  # הקוד עצמו
                    warnings.append(f"תרשים לא צויר ב-{os.path.basename(path)}")  # רישום
            else:  # קוד רגיל
                code_block(doc, body, lang)  # משמאל לימין
            continue  # הבא
        if not s:  # שורה ריקה
            flush(); i += 1; continue  # סוף פסקה
        m_h = re.match(r"^(#{1,6})\s+(.*)$", s)  # כותרת
        if m_h:  # כותרת
            flush(); heading(doc, m_h.group(2), len(m_h.group(1))); i += 1; continue  # הוספה
        m_img = re.match(r"^!\[([^\]]*)\]\(([^)]+)\)\s*$", s)  # תמונה בשורה משלה
        if m_img:  # תמונה
            flush(); ip = os.path.normpath(os.path.join(base, m_img.group(2)))  # הנתיב
            cap = None  # כיתוב
            if i + 1 < len(lines) and lines[i + 1].strip() and not lines[i + 1].strip().startswith(("#", "|", "!", "-", "```")):  # שורת כיתוב מתחת
                cap = lines[i + 1].strip(); i += 1  # נלקחת ככיתוב
            if os.path.exists(ip):  # קיימת
                picture(doc, ip, cap or m_img.group(1), max_h=(17.0 if "android" in ip else 12.0))  # מסכי אנדרואיד גבוהים
            else:  # חסרה
                warnings.append(f"תמונה חסרה: {m_img.group(2)} ({os.path.basename(path)})")  # רישום
            i += 1; continue  # הבא
        if s.startswith("|"):  # טבלה
            flush(); rows = []  # שורות הטבלה
            while i < len(lines) and lines[i].strip().startswith("|"):  # כל השורות
                rows.append(lines[i]); i += 1  # הוספה
            table(doc, rows); continue  # הטבלה
        if re.match(r"^(-{3,}|\*{3,}|_{3,})$", s):  # קו מפריד
            flush(); i += 1; continue  # מדלגים (לא נדרש ב-Word)
        m_li = re.match(r"^(\s*)([-*+]|\d+[.)])\s+(.*)$", ln)  # פריט רשימה
        if m_li:  # רשימה
            flush(); depth = len(m_li.group(1).replace("\t", "    ")) // 2  # עומק לפי הזחה
            numbered = m_li.group(2)[0].isdigit()  # ממוספרת?
            p = doc.add_paragraph()  # פסקה
            mark = (m_li.group(2).rstrip(".)") + ".‏ ") if numbered else "• "  # סימן הפריט; תו RLM אחרי הנקודה מצמיד אותה למספר בכיוון ימין-לשמאל
            add_inline(p, mark + m_li.group(3))  # הטקסט
            set_bidi(p); p.paragraph_format.right_indent = Cm(0.6 + 0.6 * min(depth, 4))  # הזחה מימין
            p.paragraph_format.space_after = Pt(1)  # צפוף
            i += 1; continue  # הבא
        if s.startswith(">"):  # ציטוט/הערה
            flush(); p = doc.add_paragraph(); add_inline(p, s.lstrip("> ").strip(), size=10); set_bidi(p)  # פסקה
            p.paragraph_format.right_indent = Cm(0.8)  # הזחה
            ppr = p._p.get_or_add_pPr(); shd = OxmlElement("w:shd"); shd.set(qn("w:val"), "clear"); shd.set(qn("w:fill"), "FFF8E1"); ppr.append(shd)  # רקע צהבהב
            i += 1; continue  # הבא
        para.append(ln); i += 1  # המשך פסקה
    flush()  # שארית


def main():  # בניית המסמך
    doc = Document()  # מסמך חדש
    st = doc.styles["Normal"]; st.font.name = FONT; st.font.size = Pt(10.5)  # סגנון בסיס
    rpr = st.element.get_or_add_rPr(); rf = rpr.find(qn("w:rFonts"))  # גופני הסגנון
    if rf is None:  # חסר
        rf = OxmlElement("w:rFonts"); rpr.insert(0, rf)  # יצירה
    for a in ("w:ascii", "w:hAnsi", "w:cs"):  # כולל עברית
        rf.set(qn(a), FONT)  # הגדרה
    sec = doc.sections[0]  # הגדרות עמוד
    sec.page_width, sec.page_height = Cm(21.0), Cm(29.7)  # A4
    for side in ("left_margin", "right_margin"):  # שוליים
        setattr(sec, side, Cm(2.5))  # 2.5 ס"מ
    sec.top_margin = sec.bottom_margin = Cm(2.2)  # עליון ותחתון
    sp = sec._sectPr; bidi = OxmlElement("w:bidi"); sp.append(bidi)  # מקטע מימין לשמאל (מספור, טורים)
    fp = sec.footer.paragraphs[0]; fp.alignment = WD_ALIGN_PARAGRAPH.CENTER; field(fp, "PAGE")  # מספר עמוד בתחתית
    sec.different_first_page_header_footer = True  # בלי מספר בעמוד השער

    # עמוד שער
    for _ in range(6):  # ריווח עליון
        doc.add_paragraph()  # שורה ריקה
    for txt, size, bold in (("מדריך הפעלה", 30, True), ("maps-gui: מפה אינטראקטיבית, מכ\"ם ובליסטיקה", 18, True),
                            ("Desktop · Android · Web", 14, False), ("גרסה 2.1.0", 13, False),
                            ("דצמבר 2026", 12, False)):  # שורות השער
        p = doc.add_paragraph(); add_inline(p, txt, base_bold=bold, size=size); set_bidi(p); p.alignment = WD_ALIGN_PARAGRAPH.CENTER  # ממורכז
    for _ in range(10):  # ריווח
        doc.add_paragraph()  # שורה ריקה
    p = doc.add_paragraph(); add_inline(p, "Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.", size=9); set_bidi(p, rtl=False); p.alignment = WD_ALIGN_PARAGRAPH.CENTER  # זכויות יוצרים
    doc.add_paragraph().add_run().add_break(WD_BREAK.PAGE)  # מעבר עמוד

    # תוכן עניינים
    heading(doc, "תוכן עניינים", 1)  # כותרת
    p = doc.add_paragraph(); set_bidi(p); field(p, 'TOC \\o "1-2" \\h \\z \\u')  # שדה TOC (רמות 1–2), מתעדכן ב-Word
    doc.add_paragraph().add_run().add_break(WD_BREAK.PAGE)  # מעבר עמוד

    for k, ch in enumerate(CHAPTERS):  # הפרקים לפי הסדר
        path = os.path.join(MAN, ch)  # הנתיב
        if not os.path.exists(path):  # פרק חסר
            warnings.append(f"פרק חסר: {ch}"); continue  # רישום
        convert(doc, path)  # המרה
        if k < len(CHAPTERS) - 1:  # מעבר עמוד בין פרקים
            doc.add_paragraph().add_run().add_break(WD_BREAK.PAGE)  # עמוד חדש

    # בכוונה בלי w:updateFields: ההגדרה פותחת ב-Word שאלה ("לעדכן שדות?") שתוקעת את Word כשהוא רץ מוסתר.
    # תוכן העניינים ומספרי העמודים מתעדכנים ב-update_and_pdf.ps1.
    doc.save(OUT)  # שמירה
    print("saved", OUT)  # סיום
    for w in warnings:  # בעיות
        print("WARN", w)  # הדפסה
    return 0 if not warnings else 1  # קוד יציאה


if __name__ == "__main__":  # הפעלה ישירה
    sys.exit(main())  # הרצה
