@echo off
setlocal
cd /d "%~dp0.."
echo Garden Guard - T4 / T5 - 25 min
echo 1. G017   2. G134
choice /C 12 /N /M "Map [1/2] "
if errorlevel 2 (set "MAP=G134") else (set "MAP=G017")
python -X utf8 tools\play_t45.py %MAP%
if errorlevel 1 pause
