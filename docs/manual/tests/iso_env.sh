#!/bin/bash
# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# סביבת ההרצה המבודדת של שלב 3 (מדריך ההפעלה). שימוש: source iso_env.sh, ואז מריצים פקודות מתוך "$ISO".
# כל המטמונים ונתוני המשתמש מופנים לתיקייה בתוך העותק המבודד, כדי שהנתונים האמיתיים לא ייפתחו ולא ישתנו.
export ISO="${ISO:-C:/Users/allof/AppData/Local/Temp/claude/s/489794632556/scratchpad/iso/maps-gui}"  # העותק המבודד (git archive HEAD, בלי .env); אפשר לקבוע נתיב אחר: ISO=<נתיב> לפני ה-source
export ISO_PY="$ISO/.venv/Scripts/python.exe"  # מפרש ה-Python של הפרויקט (junction ל-.venv הקיים, שימוש בקריאה בלבד)
export LOCALAPPDATA="$ISO/_isolated/localappdata"  # ברירת המחדל של כל המטמונים עוברת לתיקייה מבודדת
export MAPS_GUI_ELEV_CACHE="$ISO/_isolated/localappdata/maps-gui/elev_cache.sqlite"  # מטמון הגבהים
export MAPS_GUI_MET_CACHE="$ISO/_isolated/localappdata/maps-gui/met_cache.sqlite"  # מטמון התחזית
export MAPS_GUI_DEM_DIR="$ISO/_isolated/localappdata/maps-gui/srtm"  # משבצות SRTM
export MAPS_GUI_STATIONS_FILE="$ISO/_isolated/data/saved_stations.json"  # עותק של קובץ העמדות
export PYTHONIOENCODING=utf-8  # פלט עברית תקין בקונסולה
export PYTHONDONTWRITEBYTECODE=1  # לא ליצור __pycache__ בתוך .venv המשותף
mkdir -p "$ISO/_isolated/localappdata/maps-gui/srtm"  # יצירת התיקיות אם חסרות
