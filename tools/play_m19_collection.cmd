@echo off
setlocal
cd /d "%~dp0.."
python -B -X utf8 tools\play_m19_preview.py collection %*
if errorlevel 1 pause
