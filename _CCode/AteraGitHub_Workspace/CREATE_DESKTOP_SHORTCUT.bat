@echo off
title Atera GitHub - create desktop icon
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0launcher\install_shortcut.ps1"
if errorlevel 1 pause
