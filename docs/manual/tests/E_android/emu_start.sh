#!/bin/bash
# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# שלב 3, הרצה E: מפעיל את האמולטור הקיים bonus34 ב-WSL (לא מתקין ולא יוצר אמולטור), ומחכה לסיום האתחול.
SDK="$HOME/.buildozer/android/platform/android-sdk"  # ה-SDK הקיים שבו האמולטור מותקן
ADB="$SDK/platform-tools/adb"  # כלי השליטה במכשיר
if ! "$ADB" devices | grep -q emulator; then  # האמולטור עוד לא רץ
  setsid -f nohup "$SDK/emulator/emulator" -avd bonus34 -no-snapshot-save -no-boot-anim > /tmp/emu_bonus34.log 2>&1 < /dev/null  # הפעלה מנותקת מהסשן (setsid), כדי שהאמולטור לא ייסגר כשהפקודה של WSL מסתיימת; לא שומר snapshot
fi
"$ADB" wait-for-device  # ממתין שהמכשיר יופיע
for i in $(seq 1 120); do  # עד 4 דקות לאתחול מלא
  [ "$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break  # האתחול הסתיים
  sleep 2  # המתנה קצרה בין בדיקות
done
echo "boot_completed=$("$ADB" shell getprop sys.boot_completed | tr -d '\r')"  # תוצאת האתחול
echo "installed:"; "$ADB" shell pm list packages | grep -i mapsapp || echo "(not installed)"  # האם האפליקציה כבר מותקנת
