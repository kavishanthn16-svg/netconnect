@echo off
title NetConnect Client
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0start-client.ps1"
echo.
echo Client closed.
pause
