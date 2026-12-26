@echo off
setlocal
cd /d "%~dp0.."
set "M67_PY=python"
if exist "%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe" set "M67_PY=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
"%M67_PY%" -B -X utf8 tools\play_m67.py %*
set "M67_EXIT=%errorlevel%"
if not "%M67_EXIT%"=="0" if "%~1"=="" pause
exit /b %M67_EXIT%
