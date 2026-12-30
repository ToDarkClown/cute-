@echo off
echo Offline map review workbench (historical candidate comparison) - NOT a normal player launch or complete formal QA.
chcp 65001 >nul
cd /d "%~dp0.."
python -X utf8 tools\m45_review.py %*
if errorlevel 1 pause
