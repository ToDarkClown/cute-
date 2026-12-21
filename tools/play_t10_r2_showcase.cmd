@echo off
setlocal
cd /d "%~dp0.."
python -B -X utf8 tools\play_rework.py --r2 --showcase %*
if errorlevel 1 pause
