#!/bin/bash
# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# סיור צילומי מסך באמולטור (חלק 2): כלים בעמודה ובורר המכ"ם. סוגרים כל פאנל בכפתור "סגור" שלו (לא בכפתור חזור, שסוגר את האפליקציה).
E=/mnt/d/PY-IS/maps-gui/docs/manual/tests/E_android/emu.sh  # עזרי האמולטור
S=/mnt/d/PY-IS/maps-gui/docs/manual/tests/E_android/screens  # תיקיית הצילומים
close_panel() {  # מוצא בעץ הרכיבים כפתור שתיאורו מתחיל ב"סגור" ומקיש עליו
  local b; b=$(grep -o 'content-desc="סגור[^"]*"[^>]*bounds="[^"]*"' "$S/$1.xml" | head -1 | grep -o 'bounds="[^"]*"' | grep -o '[0-9]\+' | tr '\n' ' ')  # [x1,y1][x2,y2]
  if [ -n "$b" ]; then set -- $b; bash $E tap $(( ($1+$3)/2 )) $(( ($2+$4)/2 )); else echo "no close button in $1"; fi  # הקשה במרכז הכפתור
  sleep 3  # המתנה לסגירה
}
no_anr() {  # אם מוצגת הודעת "isn't responding" של המערכת (עומס על האמולטור) — מקישים "Wait" כדי שלא תסתיר את המסך
  for _ in 1 2 3; do  # עד שלוש הודעות ברצף
    bash $E dump _anr_check >/dev/null  # עץ הרכיבים הנוכחי
    local b; b=$(grep -o 'text="Wait"[^>]*bounds="[^"]*"' "$S/_anr_check.xml" | grep -o 'bounds="[^"]*"' | grep -o '[0-9]\+' | tr '\n' ' ')  # מיקום כפתור Wait
    [ -z "$b" ] && return  # אין הודעה — ממשיכים
    set -- $b; bash $E tap $(( ($1+$3)/2 )) $(( ($2+$4)/2 )); sleep 3  # הקשה על Wait
  done
}
step() { no_anr; bash $E tap "$2" "$3"; sleep "${4:-8}"; no_anr; bash $E shot "$1"; bash $E dump "$1"; close_panel "$1"; }  # הקשה, צילום, עץ רכיבים, סגירה (עם ניקוי הודעות מערכת)
bash $E launch >/dev/null; sleep 15  # פתיחה מחדש של האפליקציה
step 07_tool_doppler 964 652  # כלי דופלר
step 08_tool_custom_route 964 789  # מסלול טיסה מותאם
step 09_tool_ballistic 964 926  # מסלול בליסטי
step 10_tool_radar_track 964 1062  # בדיקת מעקב מכ"ם
no_anr; bash $E tap 660 370; sleep 5; no_anr; bash $E shot 11_radar_selector; bash $E dump 11_radar_selector; bash $E key 4; sleep 3  # בורר המכ"ם (תפריט נפתח — חזור סוגר אותו)
no_anr; bash $E tap 225 367; sleep 6; no_anr; bash $E shot 12_radar_sites_manager; bash $E dump 12_radar_sites_manager; close_panel 12_radar_sites_manager  # כפתור ההגדרות ליד הבורר
no_anr; bash $E tap 979 212; sleep 4; no_anr; bash $E shot 13_reset_dialog; bash $E dump 13_reset_dialog; bash $E key 4; sleep 3  # דיאלוג איפוס המפה (מבטלים)
