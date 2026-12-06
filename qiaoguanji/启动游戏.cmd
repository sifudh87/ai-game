@echo off
setlocal
set "PROJECT_DIR=%~dp0."
set "GODOT=%GODOT_EXE%"
if not defined GODOT if exist "D:\godot\Godot_v4.7.2-stable_win64.exe" set "GODOT=D:\godot\Godot_v4.7.2-stable_win64.exe"
if not defined GODOT for /f "delims=" %%I in ('where.exe godot.exe 2^>nul') do if not defined GODOT set "GODOT=%%I"
if not defined GODOT goto :missing_godot
if not exist "%GODOT%" goto :missing_godot

set "IMPORT_LOG=%~dp0.godot\launcher-import.log"
echo Preparing Godot resources. The first launch may take a moment.
start "" /wait "%GODOT%" --headless --path "%PROJECT_DIR%" --import --log-file "%IMPORT_LOG%"
if errorlevel 1 goto :import_failed
if not exist "%IMPORT_LOG%" goto :import_failed
"%SystemRoot%\System32\findstr.exe" /B /C:"ERROR:" /C:"SCRIPT ERROR:" "%IMPORT_LOG%" >nul
if errorlevel 2 goto :import_failed
if not errorlevel 1 goto :import_failed

start "" /wait "%GODOT%" --path "%PROJECT_DIR%" %*
exit /b %ERRORLEVEL%

:missing_godot
echo Godot 4.7.2 was not found. Set GODOT_EXE to its executable path, or open project.godot in the Godot editor.
pause
exit /b 1

:import_failed
echo Godot could not finish importing the project.
echo Import log: "%IMPORT_LOG%"
pause
exit /b 1
