@echo off
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0apply-chinese-permission-patch.ps1" -Setup -DryRun
echo.
pause
