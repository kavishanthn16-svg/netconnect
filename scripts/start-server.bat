@echo off
title NetConnect Server
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0start-server.ps1"
echo.
echo Server stopped.
pause
