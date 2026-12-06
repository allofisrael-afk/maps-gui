#!/bin/bash
# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# סיור צילומי מסך באמולטור (חלק 1): פאנלים תחתונים וכלים בעמודה. לא פותחים את פאנל הטיסות (FR24, החלטה D-M2).
E=/mnt/d/PY-IS/maps-gui/docs/manual/tests/E_android/emu.sh  # עזרי האמולטור
step() { bash $E tap "$2" "$3"; sleep "${4:-6}"; bash $E shot "$1"; bash $E dump "$1"; bash $E key 4; sleep 3; }  # הקשה, צילום, עץ רכיבים, חזור
step 03_layers_panel 897 2258  # פאנל שכבות
step 04_location_panel 536 2258  # פאנל מיקום
step 05_vlos_info 89 2001  # מידע על כלל VLOS
step 06_tool_radial 964 516 8  # כלי רדיוס ראייה
step 07_tool_doppler 964 652 8  # כלי דופלר (הסמל השני בעמודה)
step 08_tool_custom_route 964 789 8  # מסלול טיסה מותאם
step 09_tool_ballistic 964 926 8  # מסלול בליסטי
step 10_tool_radar_track 964 1062 8  # בדיקת מעקב מכ"ם (הסמל החמישי)
step 11_radar_selector 660 370 5  # בורר המכ"ם הפעיל
