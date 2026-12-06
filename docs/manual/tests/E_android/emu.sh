#!/bin/bash
# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# שלב 3, הרצה E: פעולות על האמולטור הקיים bonus34 (WSL). שימוש: emu.sh <פקודה> [ארגומנטים]
#   install            — התקנת app-release.apk הקיים (2.1.0), בלי בנייה
#   launch             — הפעלת האפליקציה
#   shot <name>        — צילום מסך ל-screens/<name>.png
#   tap <x> <y>        — הקשה במסך
#   swipe x1 y1 x2 y2  — גרירה
#   text <txt>         — הקלדת טקסט בשדה הממוקד
#   key <code>         — מקש (למשל 4 = חזור)
#   dump <name>        — שמירת עץ הרכיבים של המסך (uiautomator) ל-screens/<name>.xml
#   uninstall          — הסרת האפליקציה מהאמולטור בסיום
SDK="$HOME/.buildozer/android/platform/android-sdk"  # ה-SDK הקיים
ADB="$SDK/platform-tools/adb"  # כלי השליטה
OUT="/mnt/d/PY-IS/maps-gui/docs/manual/tests/E_android/screens"  # תיקיית התוצרים
APK="/mnt/d/PY-IS/maps-gui/maps-gui-android/build/app/outputs/flutter-apk/app-release.apk"  # ה-APK הקיים (קריאה בלבד)
PKG="com.mapsapp.maps_gui_android"  # מזהה האפליקציה
mkdir -p "$OUT"  # יצירת תיקיית הצילומים
case "$1" in
  install) "$ADB" install "$APK" ;;  # התקנה (האפליקציה לא הייתה מותקנת — נבדק לפני כן)
  launch) "$ADB" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null ;;  # פתיחת מסך הפתיחה
  shot) "$ADB" exec-out screencap -p > "$OUT/$2.png" && echo "saved $2.png" ;;  # צילום מסך
  tap) "$ADB" shell input tap "$2" "$3" ;;  # הקשה
  swipe) "$ADB" shell input swipe "$2" "$3" "$4" "$5" 400 ;;  # גרירה
  text) "$ADB" shell input text "$2" ;;  # הקלדה
  key) "$ADB" shell input keyevent "$2" ;;  # מקש
  dump) "$ADB" shell uiautomator dump /sdcard/ui.xml >/dev/null && "$ADB" exec-out cat /sdcard/ui.xml > "$OUT/$2.xml" && echo "dumped $2.xml" ;;  # עץ רכיבים
  uninstall) "$ADB" uninstall "$PKG" ;;  # הסרה בסיום
  *) echo "unknown command" ;;
esac
