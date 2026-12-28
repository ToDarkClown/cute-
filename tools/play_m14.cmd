@echo off
setlocal
cd /d "%~dp0.."
python -B -X utf8 "tools\play_m14.py" %*
if errorlevel 1 pause
