@echo off
title Remove the DLSS 5 fix for LMB 0.9.1
if not exist "%~dp0files\setup.ps1" (
  echo Some files are missing here.
  echo Download LMB-0.9.1-DLSS5-fix-v1.3.zip from Releases on GitHub,
  echo unzip the whole folder and run Uninstall.bat from there.
  pause
  exit /b 1
)
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0files\setup.ps1" %* -Remove
echo.
pause
