@echo off
setlocal
cd /d "%~dp0.."
set "M9_PY=python"
if exist "%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe" set "M9_PY=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
"%M9_PY%" -B -X utf8 tools\play_m9.py %*
set "M9_EXIT=%errorlevel%"
if not "%M9_EXIT%"=="0" if "%~1"=="" pause
exit /b %M9_EXIT%
