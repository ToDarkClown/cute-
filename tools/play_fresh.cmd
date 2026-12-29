@echo off
setlocal
cd /d "%~dp0.."
python -B -X utf8 "tools\play_level.py" --fresh %*
if errorlevel 1 pause
