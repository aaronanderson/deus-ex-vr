$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$install=& "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if(-not $install){throw 'Visual Studio C++ tools not found.'}
& (Join-Path $install 'Common7\Tools\Launch-VsDevShell.ps1') -Arch x86 -HostArch amd64 -SkipAutomaticLocation | Out-Null
$out=Join-Path $root 'build\calibration';New-Item -ItemType Directory -Force -Path $out | Out-Null
Push-Location $out
try {
    & cl.exe /nologo /std:c++17 /EHsc /W4 /O2 /MT /DUNICODE /D_UNICODE "/I$root\external\openvr\headers" "$root\src\calibration.cpp" "$root\src\game\gpu.cpp" "/Fe:VRCalibration.exe" /link "/LIBPATH:$root\external\openvr\lib\win32" openvr_api.lib user32.lib gdi32.lib d3d11.lib dxgi.lib d3dcompiler.lib
    if($LASTEXITCODE -ne 0){throw 'Calibration build failed.'}
    Copy-Item (Join-Path $root 'external\openvr\bin\win32\openvr_api.dll') $out -Force
    Copy-Item (Join-Path $root 'external\openvr\LICENSE') (Join-Path $out 'OpenVR-LICENSE.txt') -Force
} finally {Pop-Location}
