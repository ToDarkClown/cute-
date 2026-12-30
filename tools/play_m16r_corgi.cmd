@echo off
echo M16R isolated Corgi visual exhibit - NOT a normal player launch or complete formal QA.
setlocal
pushd "%~dp0.."
python -X utf8 tools\play_m16r_corgi.py
set result=%errorlevel%
popd
if not "%result%"=="0" pause
exit /b %result%
