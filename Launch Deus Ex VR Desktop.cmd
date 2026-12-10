@echo off
cd /d "%~dp0build\game-test\System"
if not exist DeusExVR-desktop.ini (
    echo Run prepare-game.ps1 -DesktopSimulation first.
    pause
    exit /b 1
)
start "" deusex.exe INI=DeusExVR-desktop.ini USERINI=VRDesktopUser.ini LOG=DeusExVR-desktop-play.log -localdata -skipdialog -windowed
