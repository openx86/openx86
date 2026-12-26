@echo off
rem OpenX86 Emulator Native - one-click WSLg launcher for Windows hosts.
setlocal EnableExtensions
chcp 65001 >nul

set "REPO=%~dp0.."
set "WSL_REPO="
for /f "delims=" %%W in ('wsl.exe -e wslpath -a -u "%REPO%" 2^>nul') do set "WSL_REPO=%%W"

if not defined WSL_REPO (
    echo [emulator_native] ERROR: WSL is not available or cannot map this directory.
    echo Install WSL2 with Ubuntu and WSLg ^(Windows 11^), then try again.
    pause
    exit /b 1
)

echo [emulator_native] Opening native GUI in WSL: %WSL_REPO%
set "ARGS=%*"
if defined WSL_DISTRO (
    wsl.exe -d %WSL_DISTRO% -e bash -lc "cd '%WSL_REPO%' && exec ./emulator_native/launch.sh %ARGS%"
) else (
    wsl.exe -e bash -lc "cd '%WSL_REPO%' && exec ./emulator_native/launch.sh %ARGS%"
)
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" (
    echo [emulator_native] Exited with code %RC%
    pause
)
exit /b %RC%
