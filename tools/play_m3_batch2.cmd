@echo off
setlocal
cd /d "%~dp0.."
python -B -X utf8 tools\play_m3_batch2.py %*
set "M32_EXIT=%errorlevel%"
if not "%M32_EXIT%"=="0" if "%~1"=="" pause
exit /b %M32_EXIT%
