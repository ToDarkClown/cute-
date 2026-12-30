@echo off
echo M19 isolated honors exhibit - NOT a normal player launch or complete formal QA.
setlocal
cd /d "%~dp0.."
python -B -X utf8 tools\play_m19_preview.py honors %*
if errorlevel 1 pause
