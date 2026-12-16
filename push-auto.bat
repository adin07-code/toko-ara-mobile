@echo off
powershell -ExecutionPolicy Bypass -File "%~dp0push-auto.ps1" %*
pause
