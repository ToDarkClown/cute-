@echo off
setlocal
cd /d "%~dp0.."
set "M10_PY=python"
if exist "%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe" set "M10_PY=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
"%M10_PY%" -B -X utf8 tools\play_m10.py %*
set "M10_EXIT=%errorlevel%"
if not "%M10_EXIT%"=="0" if "%~1"=="" pause
exit /b %M10_EXIT%
