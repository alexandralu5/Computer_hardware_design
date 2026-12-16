@echo off
cd /d "%~dp0"
wsl.exe -d Ubuntu-24.04 -- bash waves.sh gates
if errorlevel 1 pause
