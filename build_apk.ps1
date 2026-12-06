# Copyright (c) 2024-2026 Israel Alalouf. All rights reserved.
# See LICENSE in the project root.
# build_apk.ps1 - Install Flutter + Android SDK and build APK
# Run from: d:\PY-IS\maps-gui\
# Output:   d:\PY-IS\maps-gui\maps-gui-android\build\app\outputs\flutter-apk\app-release.apk
$ErrorActionPreference = 'Stop'

$DEV          = "C:\dev"
$FLUTTER_DIR  = "$DEV\flutter"
$ANDROID_DIR  = "$DEV\android-sdk"
$CMDTOOLS_DIR = "$ANDROID_DIR\cmdline-tools\latest"
$PROJECT_SRC  = "$PSScriptRoot\maps-gui-android-src"
$PROJECT_DIR  = "$PSScriptRoot\maps-gui-android"

# הפרויקט יושב על כונן D:, ואילו pub cache / gradle home ברירת המחדל יושבים על C:.
# מקמפל ה-Kotlin המשולב יש באג ידוע ב-Windows: הוא מנסה לחשב נתיב יחסי בין קבצים
# שנמצאים על כוננים שונים (relativeTo), וזה נכשל עם "different roots". פותרים
# בכך שממקמים את שני המטמונים על אותו כונן כמו הפרויקט (D:).
$DEV_CACHE = (Split-Path -Qualifier $PSScriptRoot) + "\dev-cache"
$env:PUB_CACHE         = "$DEV_CACHE\pub_cache"
$env:GRADLE_USER_HOME  = "$DEV_CACHE\gradle_home"
New-Item -ItemType Directory -Force $env:PUB_CACHE, $env:GRADLE_USER_HOME | Out-Null

$FLUTTER_URL  = "https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.41.9-stable.zip"
$CMDTOOLS_URL = "https://dl.google.com/android/repository/commandlinetools-win-14742923_latest.zip"

function Log($msg) { Write-Host "[BUILD] $msg" -ForegroundColor Cyan }
function Ok($msg)  { Write-Host "[  OK ] $msg" -ForegroundColor Green }
function Err($msg) { Write-Host "[FAIL] $msg" -ForegroundColor Red; exit 1 }

# הורדה עמידה לחיבור איטי/לא יציב: curl.exe עם --continue-at - (חידוש הורדה חלקית)
# ו---retry לניסיונות חוזרים אוטומטיים על ניתוקים, במקום Invoke-WebRequest שמתחיל מאפס בכל כשל
function Download-Resumable($url, $outFile) {
    $maxAttempts = 8
    $prevEAP = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'  # curl כותב את התקדמותו ל-stderr; עם 'Stop' זה היה הופך לשגיאה קטלנית
    for ($i = 1; $i -le $maxAttempts; $i++) {
        Log "curl attempt $i/$maxAttempts -> $outFile"
        & curl.exe -s -S -L --fail --retry 3 --retry-delay 5 -C - -o $outFile $url 2>$null
        if ($LASTEXITCODE -eq 0) { $ErrorActionPreference = $prevEAP; return }
        Log "curl exited with code $LASTEXITCODE, retrying..."
        Start-Sleep -Seconds 5
    }
    $ErrorActionPreference = $prevEAP
    Err "Failed to download $url after $maxAttempts attempts"
}

New-Item -ItemType Directory -Force $DEV         | Out-Null
New-Item -ItemType Directory -Force $ANDROID_DIR | Out-Null

# --- Step 1: Java 17 ---
Log "Checking Java..."
$javaOk = $false
try {
    $jv = java -version 2>&1 | Select-Object -First 1
    if ($jv -match "17\.|21\.") { $javaOk = $true }
} catch {}

if (-not $javaOk) {
    Log "Installing Java 17 via winget..."
    winget install --id Microsoft.OpenJDK.17 --accept-source-agreements --accept-package-agreements --silent
}

# Locate java.exe regardless of PATH (winget may not update current session PATH)
$javaExe = $null
$searchRoots = @(
    "C:\Program Files\Microsoft",
    "C:\Program Files\Eclipse Adoptium",
    "C:\Program Files\Java",
    "C:\Program Files\OpenJDK"
)
foreach ($root in $searchRoots) {
    if (Test-Path $root) {
        $found = Get-ChildItem $root -Filter "java.exe" -Recurse -ErrorAction SilentlyContinue |
                 Where-Object { $_.FullName -notmatch "jre" } |
                 Select-Object -First 1
        if ($found) { $javaExe = $found.FullName; break }
    }
}
if (-not $javaExe) {
    # Refresh PATH and try again
    $env:PATH = [System.Environment]::GetEnvironmentVariable("PATH","Machine") + ";" +
                [System.Environment]::GetEnvironmentVariable("PATH","User")
    $javaExe = (Get-Command java -ErrorAction SilentlyContinue).Source
}
if (-not $javaExe) { Err "Java not found. Run the script again from a new terminal." }

$env:JAVA_HOME = Split-Path (Split-Path $javaExe)
$env:PATH      = "$env:JAVA_HOME\bin;$env:PATH"
Ok "Java: $javaExe"

# --- Step 2: Flutter SDK ---
if (-not (Test-Path "$FLUTTER_DIR\bin\flutter.bat")) {
    $zipFlutter = "$DEV\flutter.zip"
    Log "Downloading Flutter SDK (~700MB)..."
    Download-Resumable $FLUTTER_URL $zipFlutter
    Log "Extracting Flutter..."
    Expand-Archive -Path $zipFlutter -DestinationPath $DEV -Force
    Remove-Item $zipFlutter
    Ok "Flutter extracted to $FLUTTER_DIR"
} else {
    Ok "Flutter already present"
}
$env:PATH = "$FLUTTER_DIR\bin;$env:PATH"

# --- Step 3: Android cmdline-tools ---
if (-not (Test-Path "$CMDTOOLS_DIR\bin\sdkmanager.bat")) {
    $zipTools = "$DEV\cmdtools.zip"
    Log "Downloading Android cmdline-tools (~150MB)..."
    Download-Resumable $CMDTOOLS_URL $zipTools
    Log "Extracting cmdline-tools..."
    $tmpDir = "$DEV\cmdtools-tmp"
    Expand-Archive -Path $zipTools -DestinationPath $tmpDir -Force
    New-Item -ItemType Directory -Force $CMDTOOLS_DIR | Out-Null
    Copy-Item "$tmpDir\cmdline-tools\*" "$CMDTOOLS_DIR\" -Recurse -Force
    Remove-Item $zipTools, $tmpDir -Recurse -Force
    Ok "Android cmdline-tools extracted"
} else {
    Ok "Android cmdline-tools already present"
}
$env:ANDROID_HOME = $ANDROID_DIR
$env:PATH = "$CMDTOOLS_DIR\bin;$ANDROID_DIR\platform-tools;$env:PATH"

# מכאן ואילך אנחנו קוראים בעיקר לתהליכים חיצוניים (sdkmanager, flutter) שכותבים
# פלט שגרתי (לא שגיאות אמיתיות) ל-stderr — עם 'Stop' זה הופך לשגיאה קטלנית מיד.
# עוברים ל-'Continue' ובודקים $LASTEXITCODE במפורש אחרי כל שלב קריטי במקום זאת.
$ErrorActionPreference = 'Continue'

# --- Step 4: קבל רישיונות ---
# הזרמת "y" בפייפ ל-sdkmanager.bat (עטיפת cmd סביב java) לא אמינה — קלט ה-stdin
# מגיע לפני שהתהליך מוכן לקרוא אותו, וההסכמה "לא נשמרת" בפועל בכל הרצה.
# הפתרון היציב: כותבים ישירות את קבצי ה-hash של הרישיונות הידועים תחת licenses\,
# בדיוק כמו ש-sdkmanager --licenses עצמו היה עושה לאחר אישור אינטראקטיבי.
Log "Accepting Android licenses..."
$licensesDir = "$ANDROID_DIR\licenses"
New-Item -ItemType Directory -Force $licensesDir | Out-Null
Set-Content -Path "$licensesDir\android-sdk-license" -Value "24333f8a63b6825ea9c5514f83c2829b004d1fee" -Encoding ASCII -NoNewline
Add-Content -Path "$licensesDir\android-sdk-license" -Value "`nd56f5187479451eabf01fb78af6dfcb131a6481e" -Encoding ASCII
Set-Content -Path "$licensesDir\android-sdk-preview-license" -Value "84831b9409646a918e30573bab4c9c91346d8abd" -Encoding ASCII -NoNewline
Ok "Licenses accepted"

# --- Step 5: SDK packages ---
if (-not (Test-Path "$ANDROID_DIR\build-tools\35.0.0")) {
    Log "Installing Android SDK packages..."
    & "$CMDTOOLS_DIR\bin\sdkmanager.bat" --sdk_root=$ANDROID_DIR `
        "platform-tools" "build-tools;35.0.0" "platforms;android-35" 2>$null
    if (-not (Test-Path "$ANDROID_DIR\build-tools\35.0.0")) { Err "Android SDK package install failed - build-tools;35.0.0 missing" }
    Ok "Android SDK packages installed"
} else {
    Ok "Android SDK packages already present"
}

# --- Step 6: Flutter project scaffold ---
if (-not (Test-Path "$PROJECT_DIR\android\build.gradle")) {
    Log "Creating Flutter project scaffold..."
    Set-Location $PSScriptRoot
    & "$FLUTTER_DIR\bin\flutter.bat" create `
        --org com.mapsapp `
        --project-name maps_gui_android `
        --no-pub `
        $PROJECT_DIR 2>$null
    if ($LASTEXITCODE -ne 0) { Err "flutter create failed" }
    Ok "Flutter scaffold created"
} else {
    Ok "Flutter scaffold already exists"
}

# --- Step 7: Copy source files ---
Log "Copying source files..."
Copy-Item "$PROJECT_SRC\pubspec.yaml" "$PROJECT_DIR\pubspec.yaml" -Force
# Use robocopy to merge lib/ contents without creating lib/lib/ duplication
# (PowerShell 5.1 Copy-Item with trailing backslash copies the dir *into* the dest)
robocopy "$PROJECT_SRC\lib" "$PROJECT_DIR\lib" /E /IS /IT | Out-Null
Copy-Item "$PROJECT_SRC\android_manifest.xml" `
    "$PROJECT_DIR\android\app\src\main\AndroidManifest.xml" -Force
# כלי המסלול הבליסטי (Chaquopy, FR-D-237): שלושת קבצי ה-Gradle/Kotlin האלה הם קוד-אמת-שחי
# ב--src (בניגוד ל-android/ הכללי שנוצר ע"י flutter create ונשאר רק בתיקיית ה-build) —
# אותו דפוס בדיוק כמו android_manifest.xml למעלה, רק עם 3 יעדים חדשים במקום אחד
Copy-Item "$PROJECT_SRC\android_build.gradle.kts" "$PROJECT_DIR\android\build.gradle.kts" -Force
Copy-Item "$PROJECT_SRC\android_app_build.gradle.kts" "$PROJECT_DIR\android\app\build.gradle.kts" -Force
Copy-Item "$PROJECT_SRC\android_settings.gradle.kts" "$PROJECT_DIR\android\settings.gradle.kts" -Force
New-Item -ItemType Directory -Force "$PROJECT_DIR\android\app\src\main\kotlin\com\mapsapp\maps_gui_android" | Out-Null
Copy-Item "$PROJECT_SRC\android_MainActivity.kt" `
    "$PROJECT_DIR\android\app\src\main\kotlin\com\mapsapp\maps_gui_android\MainActivity.kt" -Force
# נמצא בבנייה אמיתית (FR-D-237, לא קשור ל-Chaquopy בעצמו): flutter create מאפס את gradle-wrapper.properties
# לגרסת-Gradle המובנית בתוך ה-Flutter SDK המותקן (9.7.1) בכל הרצה — וזו שוברת את AGP 8.11.1 הקיים
# ("Gradle internal API that was removed in Gradle 9.6.0... use Gradle 9.5" — הודעת-השגיאה המדויקת).
# לכן גם קובץ זה חייב להיות מסונכרן מ--src בכל build, לא רק בהתקנה הראשונה.
Copy-Item "$PROJECT_SRC\android_gradle-wrapper.properties" `
    "$PROJECT_DIR\android\gradle\wrapper\gradle-wrapper.properties" -Force
# אייקון אפליקציה מקורי ("אללוף") במקום לוגו Flutter של התבנית — לוגו Flutter הוא סימן מסחר של Google (ביקורת רישוי)
foreach ($density in @('mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi')) {  # כל צפיפויות המסך שתבנית Flutter יוצרת
    Copy-Item "$PROJECT_SRC\android_res\mipmap-$density\ic_launcher.png" `
        "$PROJECT_DIR\android\app\src\main\res\mipmap-$density\ic_launcher.png" -Force  # דורס את אייקון התבנית שנוצר ע"י flutter create
}
# User guide asset (embedded in the APK, shown in-app): fresh copy of the Android user guide on every build, so the
# repo-root guide stays the single source of truth. Matched by an ASCII wildcard because this script has no BOM
# (PowerShell 5.1 would misread a Hebrew file name literal).
$guideFiles = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*-Android.md' -File)  # the Android user guide (the only *-Android.md)
if ($guideFiles.Count -ne 1) { Err "Expected exactly one *-Android.md user guide in the repo root, found $($guideFiles.Count)" }  # stop if missing/ambiguous
New-Item -ItemType Directory -Force "$PROJECT_DIR\assets" | Out-Null  # assets folder of the Flutter project
Copy-Item -LiteralPath $guideFiles[0].FullName "$PROJECT_DIR\assets\user_guide.md" -Force  # path declared in pubspec.yaml
# FR-D-325: the full manual (Word, with the worked examples and screenshots) ships in the APK; fresh copy on every build,
# so docs/manual/manual-he.docx stays the single source of truth (rebuilt by docs/manual/tools/build_docx.py).
$manualDocx = "$PSScriptRoot\docs\manual\manual-he.docx"  # FR-D-325: the built manual
if (-not (Test-Path -LiteralPath $manualDocx)) { Err "Full manual not found: $manualDocx (run docs/manual/tools/build_docx.py first)" }  # FR-D-325: stop rather than ship an APK whose button fails
Copy-Item -LiteralPath $manualDocx "$PROJECT_DIR\assets\manual-he.docx" -Force  # FR-D-325: path declared in pubspec.yaml (assets/manual-he.docx)
Ok "Source files copied"

# T28 (F-060): license gate before every APK build (CLAUDE.md: re-run the license audit before any APK build).
# Every package in pubspec.lock must be named in docs/DEPENDENCIES.md or THIRD_PARTY_NOTICES.md. Exempt: dev/test tooling
# that never ships in the APK, and Flutter SDK parts whose licenses Flutter collects itself. A new unregistered package stops the build.
$lockText = (Get-Content -LiteralPath "$PROJECT_SRC\pubspec.lock" -Raw) -replace "`r`n", "`n"  # pubspec.lock, LF-normalized
$licenseDocs = (Get-Content -LiteralPath "$PSScriptRoot\docs\DEPENDENCIES.md" -Raw -Encoding UTF8) + (Get-Content -LiteralPath "$PSScriptRoot\THIRD_PARTY_NOTICES.md" -Raw -Encoding UTF8)  # the two registries
$licenseExempt = @('flutter', 'sky_engine', 'flutter_web_plugins',  # Flutter SDK (BSD-3-Clause, collected by Flutter itself)
                   'flutter_test', 'flutter_lints', 'lints', 'boolean_selector', 'fake_async', 'leak_tracker', 'leak_tracker_flutter_testing',
                   'leak_tracker_testing', 'matcher', 'stack_trace', 'stream_channel', 'test_api', 'vm_service')  # dev/test tooling only, not in the APK
$lockPkgs = [regex]::Matches($lockText, '(?m)^  ([a-z0-9_]+):\n    dependency:') | ForEach-Object { $_.Groups[1].Value }  # package names
$unregistered = @($lockPkgs | Where-Object { ($licenseExempt -notcontains $_) -and ($licenseDocs -notmatch "(?<![\w-])$([regex]::Escape($_))(?![\w-])") })  # not named anywhere
if ($lockPkgs.Count -lt 5) { Err "License gate: could not read packages from pubspec.lock" }  # parsing sanity check
if ($unregistered.Count -gt 0) { Err "License gate: packages not registered in docs/DEPENDENCIES.md or THIRD_PARTY_NOTICES.md: $($unregistered -join ', '). Verify each license from a primary source and register it before building." }  # stop
Ok "License gate: all $($lockPkgs.Count) pubspec.lock packages are registered or exempt"  # passed

# --- Step 7b: תיקיית-גישור ל-Chaquopy (FR-D-237) ---
# Chaquopy סורק תיקייה שלמה לקבצי .py — אם נפנה אותו לשורש הפרויקט (D:\PY-IS\maps-gui) הוא
# ייכנס גם ל-.venv\ (עשרות-אלפי קבצים, מאות MB), מה שיהפוך את ה-build לאיטי-מאוד/כושל.
# הפתרון: תיקייה מבודדת וקטנה עם junction ל-mpm\/data\ ו-hardlink ל-mpm_api.py — לא עותקים
# (אין כפילות-אמת-יחידה), רק הצבעות-מערכת-קבצים. לא ב-git (ר' .gitignore) — נוצר כאן, אידמפוטנטי.
$ANDROID_PY_DIR = "$PSScriptRoot\android_python"
if (-not (Test-Path $ANDROID_PY_DIR)) { New-Item -ItemType Directory -Force $ANDROID_PY_DIR | Out-Null }
if (-not (Test-Path "$ANDROID_PY_DIR\mpm")) {
    cmd /c mklink /J "$ANDROID_PY_DIR\mpm" "$PSScriptRoot\mpm" | Out-Null
}
if (-not (Test-Path "$ANDROID_PY_DIR\data")) {
    cmd /c mklink /J "$ANDROID_PY_DIR\data" "$PSScriptRoot\data" | Out-Null
}
# ספריית פרופילי המכ"ם המובנית (FR-D-286) — junction כמו data\: radar_service.py קורא אותה ליד עצמו (radar-profiles\)
if (-not (Test-Path "$ANDROID_PY_DIR\radar-profiles")) {  # פעם אחת — junction תמיד מצביע על התוכן הנוכחי
    if (-not (Test-Path "$PSScriptRoot\radar-profiles")) { Err "Missing radar-profiles\ (built-in radar profile library)" }  # תיקייה חסרה = עצירה
    cmd /c mklink /J "$ANDROID_PY_DIR\radar-profiles" "$PSScriptRoot\radar-profiles" | Out-Null  # הצבעה לתיקייה במאגר
}
# קבצי ה-Python ברמת השורש מועתקים מחדש בכל בנייה (ולא hardlink): נמצא 26/11/2026 שה-hardlink ל-mpm_api.py
# נותק בשקט (עורך ששומר קובץ חדש במקום לעדכן את הקיים) — ה-APK קיבל עותק מ-9/11. העתקה טרייה = תמיד הגרסה הנוכחית.
# הקבצים: גשר ה-MPM + כלי בדיקת מעקב המכ"ם (שלב ג', MAPS-GUI_SRS.md FR-D-282) — כולם stdlib בלבד.
foreach ($pyFile in @('mpm_api.py', 'radar_android.py', 'radar_service.py', 'radar_physics.py', 'radar_track.py',
                      'radar_placement.py', 'rocket_model.py', 'elev_cache.py', 'area_fire.py', 'area_track.py', 'srtm_dem.py', 'met_cache.py')) {  # כל קובץ שהאפליקציה מייבאת (elev_cache.py: T23, מטמון גבהים קבוע; area_fire.py: A6, ירי מאזור לאזור; srtm_dem.py: גבהים מקומיים מ-SRTM; met_cache.py: FR-D-299, מטמון תחזית)
    if (-not (Test-Path "$PSScriptRoot\$pyFile")) { Err "Missing Python source for Android: $pyFile" }  # קובץ חסר = עצירה
    Remove-Item "$ANDROID_PY_DIR\$pyFile" -Force -ErrorAction SilentlyContinue  # מסיר hardlink/עותק ישן (גם אם נותק)
    Copy-Item "$PSScriptRoot\$pyFile" "$ANDROID_PY_DIR\$pyFile" -Force  # עותק טרי
}
Ok "android_python/ bridge directory ready (Chaquopy source root)"

# --- Step 8: flutter pub get ---
# הערה: $LASTEXITCODE אחרי flutter.bat pub get לא אמין תמיד על Windows (נצפה קוד שגיאה
# גם כשה-resolve בפועל הצליח לגמרי) — הקריטריון האמיתי להצלחה הוא קובץ pubspec.lock עדכני.
Set-Location $PROJECT_DIR
Log "Running flutter pub get..."
Remove-Item "$PROJECT_DIR\pubspec.lock" -ErrorAction SilentlyContinue
& "$FLUTTER_DIR\bin\flutter.bat" pub get 2>$null
if (-not (Test-Path "$PROJECT_DIR\pubspec.lock")) { Err "flutter pub get failed - pubspec.lock not created" }
Ok "pub get succeeded"

# --- Step 9: Build APK ---
# הערה: כמו ב-pub get, $LASTEXITCODE של flutter.bat לא תמיד אמין על Windows —
# לא בודקים אותו כתנאי עצירה; הקריטריון האמיתי הוא קובץ ה-APK עצמו, טרי מהבנייה הזו.
$buildStart = Get-Date
Log "Building release APK..."
& "$FLUTTER_DIR\bin\flutter.bat" build apk --release

$APK = "$PROJECT_DIR\build\app\outputs\flutter-apk\app-release.apk"
if ((Test-Path $APK) -and (Get-Item $APK).LastWriteTime -ge $buildStart) {
    $sizeMB = [math]::Round((Get-Item $APK).Length / 1MB, 1)
    Ok "===== APK built successfully ($sizeMB MB) ====="
    Write-Host $APK -ForegroundColor Yellow
    explorer (Split-Path $APK)
} else {
    Err "APK file not found - check errors above"
}
