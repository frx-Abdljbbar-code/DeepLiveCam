@echo off
setlocal EnableExtensions
cd /d "%~dp0"
title DeepLiveCam setup

echo.
echo === 1/5 Python 3.10 ===
call :find_python
if not defined PY310 (
    echo Python 3.10 was not found. Installing it with winget...
    winget install --id Python.Python.3.10 -e --source winget --accept-package-agreements --accept-source-agreements
    call :find_python
)
if not defined PY310 (
    echo ERROR: Python 3.10 is still missing. Install it from
    echo https://www.python.org/downloads/release/python-31011/ and run this file again.
    goto :failed
)
echo Using %PY310%

echo.
echo === 2/5 ffmpeg and Visual C++ runtime ===
where ffmpeg >nul 2>&1
if errorlevel 1 winget install --id Gyan.FFmpeg -e --source winget --accept-package-agreements --accept-source-agreements
if not exist "%SystemRoot%\System32\vcruntime140_1.dll" winget install --id Microsoft.VCRedist.2015+.x64 -e --source winget --accept-package-agreements --accept-source-agreements

echo.
echo === 3/5 Virtual environment ===
if not exist "venv\Scripts\python.exe" "%PY310%" -m venv venv
if not exist "venv\Scripts\python.exe" (
    echo ERROR: could not create the virtual environment.
    goto :failed
)
set "VPY=%~dp0venv\Scripts\python.exe"
"%VPY%" -m pip install --upgrade pip
if errorlevel 1 goto :failed

echo.
echo === 4/5 Python packages, several GB, this takes a while ===
"%VPY%" -m pip install -r requirements\requirements.txt
if errorlevel 1 (
    echo ERROR: installing the packages failed. The reason is in the lines above.
    goto :failed
)

echo.
echo === 5/5 Graphics card ===
set "ORT="
if /i "%~1"=="cuda" set "ORT=onnxruntime-gpu==1.16.3"
if /i "%~1"=="directml" set "ORT=onnxruntime-directml==1.16.3"
if /i "%~1"=="cpu" set "ORT=onnxruntime==1.16.3"
if defined ORT goto :install_ort

rem DirectML runs on any DirectX 12 card. CUDA is faster, but this CUDA 11.8
rem build does not support the RTX 50 series, so those cards use DirectML.
set "ORT=onnxruntime-directml==1.16.3"
set "SMI=nvidia-smi"
where nvidia-smi >nul 2>&1
if errorlevel 1 set "SMI=%SystemRoot%\System32\nvidia-smi.exe"
"%SMI%" --query-gpu=name --format=csv,noheader > "%TEMP%\dlc_gpu.txt" 2>nul
if errorlevel 1 goto :install_ort
type "%TEMP%\dlc_gpu.txt"
findstr /c:"RTX 5050" /c:"RTX 5060" /c:"RTX 5070" /c:"RTX 5080" /c:"RTX 5090" "%TEMP%\dlc_gpu.txt" >nul
if errorlevel 1 set "ORT=onnxruntime-gpu==1.16.3"

:install_ort
echo Installing %ORT%
rem These packages overwrite each other's files, so only one may stay installed.
"%VPY%" -m pip uninstall -y onnxruntime onnxruntime-gpu onnxruntime-directml
"%VPY%" -m pip install --no-deps %ORT%
if errorlevel 1 goto :failed
"%VPY%" -c "import torch, onnxruntime as o; print('Available:', o.get_available_providers())"
if errorlevel 1 goto :failed

"%VPY%" -c "import sys; from modules.utilities import ensure_ffmpeg; sys.exit(not ensure_ffmpeg())"
if errorlevel 1 (
    echo ERROR: ffmpeg is missing. Run this command, then run this file again:
    echo winget install --id Gyan.FFmpeg -e
    goto :failed
)

echo.
echo Setup finished. Close this window, then double-click run.bat.
echo The first start downloads about 600 MB of models.
pause
exit /b 0

:failed
echo.
echo Setup did not finish. Copy the messages above when asking for help.
pause
exit /b 1

:find_python
set "PY310="
for /f "delims=" %%P in ('py -3.10 -c "import sys; print(sys.executable)" 2^>nul') do set "PY310=%%P"
if defined PY310 exit /b 0
if exist "%LocalAppData%\Programs\Python\Python310\python.exe" set "PY310=%LocalAppData%\Programs\Python\Python310\python.exe"
if not defined PY310 if exist "%ProgramFiles%\Python310\python.exe" set "PY310=%ProgramFiles%\Python310\python.exe"
exit /b 0
