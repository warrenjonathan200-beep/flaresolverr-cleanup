@echo off
rem Removes the cleanup. FlareSolverr itself is not touched.
net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
schtasks /Delete /TN "FlareSolverr cleanup" /F
if exist "%ProgramFiles%\FlareCleanup" rmdir /s /q "%ProgramFiles%\FlareCleanup"
pause
