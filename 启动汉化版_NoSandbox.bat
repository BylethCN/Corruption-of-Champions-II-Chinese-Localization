@echo off
chcp 65001 >nul
setlocal
echo Launching COC2 CN (NoSandbox)...
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0translator\launch_cn_nosandbox.ps1"
if errorlevel 1 (
  echo.
  echo [ERROR] Launch failed. See translator\launch_cn.log for details.
  pause
  exit /b 1
)
