@echo off
rem Drag anime videos or whole folders onto this file. Each one gets a "[4K Real-ESRGAN]" copy next to it.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Upscale-Anime-4K.ps1" %*
echo.
pause
