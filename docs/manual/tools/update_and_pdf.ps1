# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# עדכון תוכן העניינים ומספרי העמודים ב-manual-he.docx דרך Word, ושמירת עותק PDF לבדיקה ויזואלית.
# שימוש (מתיקיית הריפו):  powershell -ExecutionPolicy Bypass -File docs\manual\tools\update_and_pdf.ps1
param([string]$Manual = '')                                        # תיקיית מדריך חלופית (לבניית ניסיון); ריק = docs\manual
$ErrorActionPreference = 'Stop'                                    # כל שגיאה עוצרת את הסקריפט
$man  = if ($Manual) { (Resolve-Path $Manual).Path } else { (Resolve-Path (Join-Path $PSScriptRoot '..')).Path }  # docs\manual או תיקיית הניסיון
$docx = Join-Path $man 'manual-he.docx'                            # קובץ ה-Word
$pdf  = Join-Path $man '_build\manual-he.pdf'                      # ה-PDF לבדיקה (לא חלק מהמדריך)
New-Item -ItemType Directory -Force (Split-Path $pdf) | Out-Null   # תיקיית הבנייה
$word = New-Object -ComObject Word.Application                     # Word ברקע
$word.Visible = $false                                             # בלי חלון
$word.DisplayAlerts = 0                                            # בלי דיאלוגים
try {
    $doc = $word.Documents.Open($docx, $false, $false, $false)     # פתיחה: בלי אישור המרה, לא לקריאה בלבד, בלי רשימת אחרונים
    foreach ($toc in $doc.TablesOfContents) { $toc.Update() }      # עדכון תוכן העניינים
    $doc.Fields.Update() | Out-Null                                # עדכון שאר השדות (מספרי עמודים)
    foreach ($toc in $doc.TablesOfContents) { $toc.Update() }      # עדכון שני, אחרי שמספרי העמודים התייצבו
    $doc.Save()                                                    # שמירת ה-DOCX המעודכן
    [object]$pdfPath = [string]$pdf                                # נתיב כמחרוזת רגילה (Join-Path מחזיר אובייקט עטוף ש-COM לא מקבל)
    [object]$fmt = 17                                              # 17 = PDF
    $doc.SaveAs2([ref]$pdfPath, [ref]$fmt)                         # SaveAs2 ולא ExportAsFixedFormat, שנתקע ב-Word מוסתר במסמך הזה
    $doc.Close([ref]0)                                             # סגירה בלי שמירה נוספת (ה-DOCX כבר נשמר)
    Write-Output "updated: $docx"                                  # דיווח
    Write-Output "pdf: $pdf"                                       # דיווח
} finally {
    $word.Quit()                                                   # יציאה מ-Word תמיד
}
