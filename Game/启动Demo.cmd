@echo off
setlocal
if not defined GODOT_EXE set "GODOT_EXE=E:\FileProgramsE\Godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT_EXE%" (
  echo Godot 4.7.2 was not found at:
  echo %GODOT_EXE%
  echo Please update GODOT_EXE in this file to your existing Godot path.
  pause
  exit /b 1
)
if not exist "%~dp0..\test\results\logs" mkdir "%~dp0..\test\results\logs"
start "" "%GODOT_EXE%" --path "%~dp0." --log-file "%~dp0..\test\results\logs\play.log"
