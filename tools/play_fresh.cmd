@echo off
setlocal
cd /d "%~dp0.."
python -B -X utf8 "tools\play_level.py" --fresh %*
set "run_rc=%ERRORLEVEL%"
if not "%run_rc%"=="0" if "%~1"=="" pause
exit /b %run_rc%
