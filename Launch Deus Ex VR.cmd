@echo off
cd /d "%~dp0build\game-test\System"
if not exist DeusExVR.dll (
    echo Build the game module and run prepare-game.ps1 first.
    pause
    exit /b 1
)
start "" deusex.exe INI=DeusExVR.ini USERINI=VRUser.ini LOG=DeusExVR-play.log -localdata -skipdialog -windowed
