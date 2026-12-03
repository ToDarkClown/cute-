@echo off
setlocal
rem Default Godot path for this machine; an existing GODOT_BIN wins.
if not defined GODOT_BIN if exist "D:\godot\Godot_v4.7.2-stable_win64_console.exe" set "GODOT_BIN=D:\godot\Godot_v4.7.2-stable_win64_console.exe"
rem Pick an interpreter that has tkinter: py -3.12, then local 3.12, then python.
set "PYRUN=python"
if exist "%LOCALAPPDATA%\Programs\Python\Python312\python.exe" set "PYRUN=%LOCALAPPDATA%\Programs\Python\Python312\python.exe"
py -3.12 -c "import tkinter" >nul 2>&1 && set "PYRUN=py -3.12"
%PYRUN% "%~dp0game_workbench.py"
if errorlevel 1 pause
