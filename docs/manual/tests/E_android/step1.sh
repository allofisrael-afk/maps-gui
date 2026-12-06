#!/bin/bash
# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# צעד בודד באמולטור: מנקה הודעות "לא מגיב" (Wait), מקיש בנקודה, ממתין, ומדפיס את הטקסטים שעל המסך. שימוש: step1.sh <name> [x y] [sleep]
E=/mnt/d/PY-IS/maps-gui/docs/manual/tests/E_android/emu.sh  # עזרי האמולטור
S=/mnt/d/PY-IS/maps-gui/docs/manual/tests/E_android/screens  # תיקיית הצילומים
clear_anr() { for _ in 1 2 3 4; do bash $E dump _anr_check >/dev/null; b=$(grep -o 'text="Wait"[^>]*bounds="[^"]*"' $S/_anr_check.xml | grep -o '[0-9]\+' | tr '\n' ' '); [ -z "$b" ] && return; set -- $b; bash $E tap $(( ($1+$3)/2 )) $(( ($2+$4)/2 )); sleep 4; done; }  # עד 4 הודעות ברצף
clear_anr  # ניקוי לפני ההקשה
[ -n "$2" ] && { bash $E tap "$2" "$3"; sleep "${4:-6}"; clear_anr; }  # הקשה וניקוי אחריה
bash $E shot "$1" >/dev/null; bash $E dump "$1" >/dev/null  # צילום ועץ רכיבים
grep -o '\(text\|content-desc\)="[^"]\+"' "$S/$1.xml" | head -40  # מה מוצג על המסך
