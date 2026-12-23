@echo off
setlocal
cd /d "%~dp0.."
python -B -X utf8 tools\play_m3.py %*
set "M3_RESULT=%errorlevel%"
if not "%M3_RESULT%"=="0" if "%~1"=="" pause
exit /b %M3_RESULT%
