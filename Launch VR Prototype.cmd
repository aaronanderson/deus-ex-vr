@echo off
cd /d "%~dp0build\x86"
if not exist DeusExVR.exe (
    echo Build the prototype first using build.ps1.
    pause
    exit /b 1
)
DeusExVR.exe
if errorlevel 1 pause
