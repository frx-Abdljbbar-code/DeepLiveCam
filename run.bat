@echo off
cd /d "%~dp0"
if not exist "venv\Scripts\python.exe" (
    echo Run setup_deep_live_cam.bat first.
    pause
    exit /b 1
)
"venv\Scripts\python.exe" run.py %*
pause
