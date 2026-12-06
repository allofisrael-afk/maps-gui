# כלי פיתוח להפקת המדריך

הכלים האלה משמשים רק להפקת `manual-he.docx` ולתרשימים. הם **לא** חלק מהאפליקציה, לא נכללים בה ולא מופצים איתה. הם הותקנו במחשב הפיתוח לפי החלטה D-M4 ב-`../decisions.md`.

רישיונות אומתו ב-04/12/2026 ממקור ראשי: נתוני החבילה ב-PyPI וב-npm, וקובץ הרישיון של הדפדפן.

| כלי | גרסה | רישיון | מקור האימות | שימוש | חובות |
|---|---|---|---|---|---|
| python-docx | 1.2.0 | MIT | PyPI JSON (`license_expression`, classifier) | בניית קובץ ה-DOCX | אין, כל עוד לא מופץ |
| lxml (תלות של python-docx) | 6.2.1 | BSD-3-Clause | PyPI JSON | כנ"ל | אין, כל עוד לא מופץ |
| typing-extensions (תלות) | 4.16.0 | PSF-2.0 | PyPI JSON | כנ"ל | אין, כל עוד לא מופץ |
| @mermaid-js/mermaid-cli | 12.2.0 | MIT | npm registry / `package.json` | המרת תרשימי Mermaid לתמונות PNG | אין, כל עוד לא מופץ |
| mermaid (תלות) | 12.4.1 | MIT | `package.json` המותקן | כנ"ל | אין, כל עוד לא מופץ |
| puppeteer | 26.0.0 (גלובלי) | Apache-2.0 | npm registry / `package.json` | מפעיל דפדפן ללא מסך עבור mermaid-cli | אין, כל עוד לא מופץ |
| chrome-headless-shell | 158.0.8127.88 | רישיון Chromium (BSD) ורכיבי צד שלישי | `LICENSE.headless_shell` בתיקיית ההתקנה | הדפדפן שמצייר את התרשימים | אין, כל עוד לא מופץ |
| Microsoft Word (מותקן מראש) | Office 16 | רישיון מסחרי של המשתמש | — | המרת ה-DOCX ל-PDF לבדיקה ויזואלית | — |
| pypdfium2 | 5.15.2 | BSD-3-Clause או Apache-2.0, ורישיונות תלויות מתירניים (PDFium BSD-3, ‏FreeType ברישיון FTL, ‏zlib, ‏libpng ועוד) | המטא-דאטה בקובץ ה-wheel (`License:` ותיקיית `licenses/`), נבדק ב-05/12/2026 | המרת ה-PDF של המדריך לתמונות לבדיקה ויזואלית | אין, כל עוד לא מופץ |
| PyMuPDF (מותקן מראש) | — | AGPL-3.0 או מסחרי | — | **לא ישמש.** לפי `CLAUDE.md` לא מוסיפים רכיב AGPL בלי לשאול. להמרת ה-PDF לתמונות ישמש כלי ברישיון מתירני (למשל pypdfium2), והרישיון שלו ייבדק לפני ההתקנה | — |

## התקנה מחדש במחשב אחר

```powershell
python -m pip install python-docx==1.2.0
python -m pip install pypdfium2==5.15.2
npm install -g @mermaid-js/mermaid-cli@12.2.0 puppeteer
npx puppeteer browsers install chrome-headless-shell
```

הסבר: הפקודה הראשונה מתקינה את ספריית ה-Python לבניית Word. השנייה מתקינה את ממיר התרשימים. השלישית מורידה את הדפדפן שהממיר צריך, כי npm חוסם כברירת מחדל את סקריפט ההורדה האוטומטי שלו.

> הערה: אם יוחלט בעתיד לשמור את הכלים האלה כחלק קבוע מהפרויקט, צריך לרשום אותם גם ב-`docs/DEPENDENCIES.md`. במשימה הנוכחית נאסר לשנות קבצים מחוץ ל-`docs/manual/`.
