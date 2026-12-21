@echo off
setlocal
cd /d "%~dp0.."
python -B -X utf8 tools\play_m1_g134.py %*
if errorlevel 1 pause
