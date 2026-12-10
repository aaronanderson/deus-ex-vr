$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'Visual Studio C++ build tools were not found.' }
& (Join-Path $vs 'Common7\Tools\Launch-VsDevShell.ps1') -Arch x86 -HostArch amd64 -SkipAutomaticLocation | Out-Null
$sdk = Join-Path $root 'research\DeusExEchelonRenderer'
$out = Join-Path $root 'build\game-plugin'
New-Item -ItemType Directory -Path $out -Force | Out-Null
$includes = @("/I$root\external\openvr\headers")
foreach ($package in @('Core','Engine')) { $includes += "/I$sdk\INCLUDE\DeusEx\$package\Inc" }
$includes += "/I$sdk\INCLUDE\DeusEx\Render\Src"
Push-Location $out
try {
    foreach($packing in @(4,8)){
        $abiDefines=@(if($packing -eq 4){'/DEXPECT_PACK4'})
        & cl.exe /nologo /std:c++17 /EHsc /W4 /O2 /MT "/Zp$packing" @abiDefines "/I$root\external\openvr\headers" "$root\src\openvr_abi_test.cpp" "/Fe:openvr_abi_pack$packing.exe"
        if($LASTEXITCODE -ne 0){throw 'OpenVR ABI test compilation failed.'}
        & ".\openvr_abi_pack$packing.exe"
        if($LASTEXITCODE -ne 0){throw 'OpenVR ABI test failed.'}
    }
    & cl.exe /nologo /std:c++17 /EHsc /W3 /O2 /MT /Zp4 /Zc:wchar_t- /D_UNICODE /DUNICODE /DWIN32 /D_WIN32_WINNT=0x0A00 /DDO_GUARD=0 /DDO_CHECK=0 /DWINDOWS_IGNORE_PACKING_MISMATCH @includes "$root\src\game\texture_pixels_test.cpp" /Fe:texture_pixels_test.exe
    if ($LASTEXITCODE -ne 0) { throw 'Texture palette tests did not compile.' }
    & .\texture_pixels_test.exe
    if ($LASTEXITCODE -ne 0) { throw 'Texture palette tests failed.' }
    & cl.exe /nologo /c /std:c++17 /EHsc /W3 /O2 /MT /Zp4 /Zc:wchar_t- /D_UNICODE /DUNICODE /DWIN32 /D_WIN32_WINNT=0x0A00 /DDO_GUARD=0 /DDO_CHECK=0 /DWINDOWS_IGNORE_PACKING_MISMATCH @includes "$root\src\game\renderer.cpp"
    if ($LASTEXITCODE -ne 0) { throw 'Engine bridge compilation failed.' }
    & cl.exe /nologo /c /std:c++17 /EHsc /W4 /O2 /MT /DUNICODE /D_UNICODE "/I$root\external\openvr\headers" "$root\src\game\gpu.cpp"
    if ($LASTEXITCODE -ne 0) { throw 'Game GPU backend compilation failed.' }
    & link.exe /nologo /DLL /OUT:DeusExVR.dll renderer.obj gpu.obj "/LIBPATH:$root\external\openvr\lib\win32" "/LIBPATH:$sdk\LIB\DeusEx\Core\Lib" "/LIBPATH:$sdk\LIB\DeusEx\Engine\Lib" "/LIBPATH:$sdk\LIB\DeusEx\Render\Lib" Core.lib Engine.lib Render.lib openvr_api.lib user32.lib gdi32.lib d3d11.lib dxgi.lib d3dcompiler.lib
    if ($LASTEXITCODE -ne 0) { throw "Game module compilation failed: $LASTEXITCODE" }
    & cl.exe /nologo /std:c++17 /EHsc /W4 /O2 /MT "$root\src\tracking_math_test.cpp" /Fe:tracking_math_test.exe
    if ($LASTEXITCODE -ne 0) { throw 'Camera math tests did not compile.' }
    & .\tracking_math_test.exe
    if ($LASTEXITCODE -ne 0) { throw 'Camera math tests failed.' }
    & cl.exe /nologo /std:c++17 /EHsc /W4 /O2 /MT "$root\src\aim_math_test.cpp" /Fe:aim_math_test.exe
    if ($LASTEXITCODE -ne 0) { throw 'Aim tests did not compile.' }
    & .\aim_math_test.exe
    if ($LASTEXITCODE -ne 0) { throw 'Aim separation tests failed.' }
} finally { Pop-Location }
