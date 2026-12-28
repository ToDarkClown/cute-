@echo off
setlocal
cd /d "%~dp0.."
set "M12_PY=python"
if exist "%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe" set "M12_PY=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
"%M12_PY%" -B -X utf8 tools\play_m12_forms.py %*
set "M12_EXIT=%errorlevel%"
if not "%M12_EXIT%"=="0" if "%~1"=="" pause
exit /b %M12_EXIT%
