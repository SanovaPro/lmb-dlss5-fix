@echo off
title Remove the DLSS 5 fix for LMB 0.9.0
if not exist "%~dp0files\setup.ps1" (
  echo Unzip the whole folder first, then run Uninstall.bat again.
  pause
  exit /b 1
)
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0files\setup.ps1" %* -Remove
echo.
pause
