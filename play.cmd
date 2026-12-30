@echo off
setlocal
rem Normal player entry: direct Godot project startup. No Python, scene override,
rem test-user, developer profile, injected balance or inherited candidate slots.
rem Strip all inherited developer overrides; the normal game owns its profile.
for %%P in (GG_M14_ GG_M15_ GARDEN_GUARD_REPORT M13_ M14_ M15_ M45_ M67_) do (
  for /f "tokens=1 delims==" %%V in ('set %%P 2^>nul') do set "%%V="
)
set "engine=%GODOT_BIN%"
if not defined engine if exist "D:\godot\Godot_v4.7.2-stable_win64.exe" set "engine=D:\godot\Godot_v4.7.2-stable_win64.exe"
if not defined engine if exist "E:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" set "engine=E:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not defined engine for /f "delims=" %%G in ('where godot.exe 2^>nul') do if not defined engine set "engine=%%G"
if not defined engine goto :missing
if not exist "%engine%" goto :missing
if /i "%~1"=="--show-entry" (
  echo Project: "%~dp0game"
  echo Engine: "%engine%"
  exit /b 0
)
rem Do not kill an editor/game or contend for its window or save. The game's
rem bank still holds its own single-writer lock for simultaneous launches.
powershell -NoProfile -NonInteractive -Command "if (Get-Process -Name 'Godot*','GardenGuard*' -ErrorAction SilentlyContinue) {exit 3}; exit 0"
if errorlevel 1 (
  echo Godot or GardenGuard is already open, or the process check was unavailable.
  echo Close the other game first. In the editor use F5 for the project default, not F6 for a scene.
  pause
  exit /b 3
)
start "" "%engine%" --path "%~dp0game"
exit /b %errorlevel%
:missing
echo Godot 4.7.2 Standard was not found. Set GODOT_BIN to its executable.
pause
exit /b 1
