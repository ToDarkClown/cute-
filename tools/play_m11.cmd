@echo off
setlocal
cd /d "%~dp0.."
set "M11_PY=python"
if exist "%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe" set "M11_PY=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
"%M11_PY%" -B -X utf8 tools\play_m11.py %*
set "M11_EXIT=%errorlevel%"
if not "%M11_EXIT%"=="0" if "%~1"=="" pause
exit /b %M11_EXIT%
