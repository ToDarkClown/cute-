@echo off
setlocal
cd /d "%~dp0.."
set "M11_PY=python"
if exist "%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe" set "M11_PY=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
"%M11_PY%" -B -X utf8 tools\play_m11_fx.py %*
set "M11_RC=%errorlevel%"
if not "%M11_RC%"=="0" if "%~1"=="" pause
exit /b %M11_RC%
