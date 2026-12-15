@echo off
setlocal
title LABA-LABA Desktop Setup
chcp 65001 >nul 2>&1
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\windows\premium-launcher.ps1" -Mode Start -BootstrapRoot "%~dp0." %*
exit /b %ERRORLEVEL%
