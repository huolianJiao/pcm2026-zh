@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Check-Update.ps1"
set "result=%ERRORLEVEL%"
pause
exit /b %result%
