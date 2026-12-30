@echo off
setlocal
pushd "%~dp0.."
python -X utf8 tools\play_m16r_corgi.py
set result=%errorlevel%
popd
if not "%result%"=="0" pause
exit /b %result%
