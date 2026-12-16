@echo off
cd /d "%~dp0"
wsl.exe -d Ubuntu-24.04 -- bash waves.sh mode
if errorlevel 1 pause
