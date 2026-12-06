@echo off
setlocal
set "GODOT=%GODOT_EXE%"
if not defined GODOT set "GODOT=D:\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot was not found. Open project.godot in your Godot 4 editor.
  pause
  exit /b 1
)
start "" "%GODOT%" --editor --path "%~dp0."
exit /b
