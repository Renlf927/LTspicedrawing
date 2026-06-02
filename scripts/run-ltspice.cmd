@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0run-ltspice.ps1" %*
exit /b %ERRORLEVEL%
