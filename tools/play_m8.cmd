@echo off
setlocal
cd /d "%~dp0.."
set "M8_PY=python"
if exist "%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe" set "M8_PY=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
"%M8_PY%" -B -X utf8 tools\play_m8.py %*
set "M8_EXIT=%errorlevel%"
if not "%M8_EXIT%"=="0" if "%~1"=="" pause
exit /b %M8_EXIT%
