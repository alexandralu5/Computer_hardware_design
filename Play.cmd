@echo off
cd /d "%~dp0"
wsl.exe -d Ubuntu-24.04 -- bash run.sh play
if errorlevel 1 pause
