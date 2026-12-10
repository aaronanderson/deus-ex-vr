param([ValidateSet('x86','x64')][string]$Architecture = 'x86')
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'Visual Studio C++ build tools were not found.' }
$sdk = Join-Path $root 'external\openvr'
if (-not (Test-Path "$sdk\headers\openvr.h")) { throw 'Run setup.ps1 to download the pinned OpenVR SDK first.' }
$out = Join-Path $root "build\$Architecture"
New-Item -ItemType Directory -Force -Path $out | Out-Null
$platform = if ($Architecture -eq 'x86') { 'win32' } else { 'win64' }
$developerShell = Join-Path $vs 'Common7\Tools\Launch-VsDevShell.ps1'
& $developerShell -Arch $Architecture -HostArch amd64 -SkipAutomaticLocation | Out-Null
Push-Location $out
try {
    & cl.exe /nologo /std:c++17 /EHsc /W4 /O2 /MT /DUNICODE /D_UNICODE /DWIN32_LEAN_AND_MEAN /DNOMINMAX "/I$sdk\headers" "$root\src\prototype.cpp" /Fe:DeusExVR.exe /link "/LIBPATH:$sdk\lib\$platform" openvr_api.lib d3d11.lib dxgi.lib d3dcompiler.lib user32.lib
    if ($LASTEXITCODE -ne 0) { throw "Compiler failed: $LASTEXITCODE" }
    Copy-Item -LiteralPath "$sdk\bin\$platform\openvr_api.dll" -Destination $out -Force
    Copy-Item -LiteralPath "$sdk\LICENSE" -Destination "$out\OpenVR-LICENSE.txt" -Force
    & cl.exe /nologo /std:c++17 /EHsc /W4 /O2 /MT "$root\src\tracking_math_test.cpp" /Fe:tracking_math_test.exe
    if ($LASTEXITCODE -ne 0) { throw 'Tracking tests did not compile.' }
    & .\tracking_math_test.exe
    if ($LASTEXITCODE -ne 0) { throw 'Tracking math tests failed.' }
} finally { Pop-Location }
Write-Host "Built $out\DeusExVR.exe"
