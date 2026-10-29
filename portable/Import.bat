@echo off
setlocal EnableExtensions
title LuminAMI portable import
set "HERE=%~dp0"
if not exist "%HERE%LuminAMI.exe" (
    echo LuminAMI.exe is not next to this file.
    echo Copy the whole LuminAMI-portable folder to your Desktop or a USB drive, then run Import.bat from there.
    pause
    exit /b 1
)
rem A folder still inside the ZIP (or on a read-only disc) cannot take the import files, so check before asking for administrator rights.
(echo test)> "%HERE%.write-test" 2>nul
if not exist "%HERE%.write-test" (
    echo This folder is read only, so the import files cannot be saved here.
    echo Copy the whole LuminAMI-portable folder to your Desktop or a USB drive, then run Import.bat from there.
    pause
    exit /b 1
)
del "%HERE%.write-test" >nul 2>&1
if not defined LUMINAMI_SKIP_ELEVATION (
    "%SystemRoot%\System32\fltmc.exe" >nul 2>&1
    if errorlevel 1 (
        echo Asking Windows for administrator rights...
        set "LUMINAMI_PORTABLE_BAT=%~f0"
        set "LUMINAMI_PORTABLE_ARG=%~1"
        rem Keeps a dragged export folder across the administrator relaunch.
        powershell.exe -NoProfile -Command "if ($env:LUMINAMI_PORTABLE_ARG) { Start-Process -FilePath $env:LUMINAMI_PORTABLE_BAT -ArgumentList ([char]34 + $env:LUMINAMI_PORTABLE_ARG + [char]34) -Verb RunAs } else { Start-Process -FilePath $env:LUMINAMI_PORTABLE_BAT -Verb RunAs }"
        if errorlevel 1 (
            echo Administrator rights were not granted, so nothing was changed.
            pause
        )
        exit /b
    )
)
rem The export folder to restore: one you dragged onto this file, otherwise the newest export-* folder here.
set "SRC="
if not "%~1"=="" (
    set "SRC=%~f1"
) else (
    for /f "delims=" %%d in ('dir /b /ad /o-d "%HERE%export-*" 2^>nul') do if not defined SRC set "SRC=%HERE%%%d"
)
if not defined SRC (
    echo No export folder was found. Run Export.bat first, or drag an export folder onto Import.bat.
    pause
    exit /b 1
)
if not exist "%SRC%\capture\capture.json" goto :missing
if not exist "%SRC%\BIOSSettings.txt" goto :missing
rem Everything stays in this folder: drivers, driver choice and results.
set "LUMINAMI_CONFIG_DIR=%HERE%state"
for /f "usebackq delims=" %%i in (`powershell.exe -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"`) do set "STAMP=%%i"
set "RUN=%HERE%import-%STAMP%"
mkdir "%RUN%"
if errorlevel 1 (
    echo Could not create "%RUN%". Copy the folder somewhere writable and try again.
    pause
    exit /b 1
)
echo Using settings from: "%SRC%"
echo To change settings, edit BIOSSettings.txt in that folder before continuing.
echo.
echo Checking the changes. This only reads files, nothing is written yet.
"%HERE%LuminAMI.exe" import --capture "%SRC%\capture" --script "%SRC%\BIOSSettings.txt" --output "%RUN%\plan.json" > "%RUN%\plan-log.txt" 2>&1
if errorlevel 1 goto :planfailed
echo.
echo These BIOS settings would change:
call :showplan "%RUN%\plan.json"
set "COUNT=%errorlevel%"
echo.
if "%COUNT%"=="0" (
    echo BIOSSettings.txt matches the BIOS already, so there is nothing to write.
    echo Nothing was written to the BIOS.
    pause
    exit /b 0
)
set "ANSWER="
set /p "ANSWER=Type APPLY and press Enter to write these settings to the BIOS, or just press Enter to stop: "
if /i not "%ANSWER%"=="APPLY" (
    echo Stopped. Nothing was written to the BIOS.
    pause
    exit /b 0
)
echo Writing settings. Do not turn off the PC.
"%HERE%LuminAMI.exe" import --install-drivers --non-interactive --capture "%SRC%\capture" --script "%SRC%\BIOSSettings.txt" --journal "%RUN%\journal.json" --report "%RUN%\result.json" > "%RUN%\import-log.txt" 2>&1
set "RESULT=%errorlevel%"
echo.
if "%RESULT%"=="0" (
    echo Import finished. The settings were written and read back.
    echo The journal is in "%RUN%\journal.json"
    pause
    exit /b 0
)
echo Import FAILED.
set "LAB_LIVE=1"
call :explain "%RUN%\import-log.txt"
echo.
echo Send these two files from "%RUN%":
echo   import-log.txt
echo   journal.json
pause
exit /b %RESULT%

:planfailed
echo.
echo The settings could not be checked.
set "LAB_LIVE="
call :explain "%RUN%\plan-log.txt"
echo Nothing was written to the BIOS.
echo Send plan-log.txt from "%RUN%".
pause
exit /b 1

:missing
echo "%SRC%" is not an export folder. It needs capture\capture.json and BIOSSettings.txt.
echo Nothing was written to the BIOS.
pause
exit /b 1

rem Prints each change from a plan file and returns how many there are.
:showplan
set "LAB_FILE=%~1"
powershell.exe -NoProfile -Command "$p = Get-Content -Raw -LiteralPath $env:LAB_FILE | ConvertFrom-Json; $n = @($p.patches).Count; foreach ($c in $p.patches) { '  {0}: {1} -> {2}' -f $c.name, $c.before, $c.after }; exit $n"
exit /b %errorlevel%

rem Prints why LuminAMI failed, read from its error line, and for a live import whether anything may have been written.
:explain
set "LAB_FILE=%~1"
powershell.exe -NoProfile -Command "$l = Get-Content -LiteralPath $env:LAB_FILE -ErrorAction SilentlyContinue | Where-Object { $_.Length -gt 1 -and $_.StartsWith('{') } | Select-Object -Last 1; if ($l) { $j = $l | ConvertFrom-Json; 'Reason: ' + $j.error; if ($env:LAB_LIVE -eq '1') { if ($j.firmware_writes_may_have_occurred) { 'WARNING: some settings may already have been written to the BIOS. Do not turn off the PC until you have sent journal.json.' } else { 'Nothing was written to the BIOS.' } } } else { 'LuminAMI gave no reason.'; if ($env:LAB_LIVE -eq '1') { 'It is not known whether anything was written, so send journal.json before changing anything else.' } }"
exit /b 0
