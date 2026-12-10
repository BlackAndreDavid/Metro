@echo off
setlocal
if not defined GODOT_EXE for /f "delims=" %%I in ('where.exe Godot_v4.7.2-stable_win64.exe 2^>nul') do if not defined GODOT_EXE set "GODOT_EXE=%%I"
if not defined GODOT_EXE for /f "delims=" %%I in ('where.exe godot.exe 2^>nul') do if not defined GODOT_EXE set "GODOT_EXE=%%I"
if not exist "%GODOT_EXE%" (
  echo Godot 4.7.2 was not found. Set GODOT_EXE to its full executable path
  echo or add the Godot directory to PATH.
  pause
  exit /b 1
)
set "UV_OFFLINE=1"
set "UV_PYTHON_DOWNLOADS=never"
set "GODOT_AI_DISABLE_TELEMETRY=true"
if not exist "%~dp0..\test\results\logs" mkdir "%~dp0..\test\results\logs"
start "" "%GODOT_EXE%" --editor --path "%~dp0." --log-file "%~dp0..\test\results\logs\editor.log"
