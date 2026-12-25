@echo off
setlocal
cd /d "%~dp0.."
rem Prefer an existing interpreter, including an app-supplied Python on PCs
rem on which the global python command is absent. Do not install anything.
set "M32_PY=python"
if exist "%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe" set "M32_PY=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
"%M32_PY%" -B -X utf8 tools\play_m3_batch2.py %*
set "M32_EXIT=%errorlevel%"
if not "%M32_EXIT%"=="0" if "%~1"=="" pause
exit /b %M32_EXIT%
