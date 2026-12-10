$ErrorActionPreference='Stop'
$where=Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
$vs=& $where -latest -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if(-not $vs){throw 'Visual Studio C++ build tools were not found.'}
& (Join-Path $vs 'Common7/Tools/Launch-VsDevShell.ps1') -Arch x86 -HostArch amd64 -SkipAutomaticLocation | Out-Null
$output=Join-Path $PSScriptRoot 'build/game-plugin';New-Item -ItemType Directory -Force -Path $output | Out-Null
& cl.exe /nologo /std:c++17 /EHsc /O2 /MT /DUNICODE /D_UNICODE (Join-Path $PSScriptRoot 'src/diagnostics/crash_monitor.cpp') "/Fe:$output/crash_monitor.exe" "/Fo:$output/crash_monitor.obj" /link dbghelp.lib
if($LASTEXITCODE -ne 0){throw 'Crash monitor compilation failed.'}
