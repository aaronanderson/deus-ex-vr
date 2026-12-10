param(
    [string]$GamePath,
    [string]$Destination = (Join-Path $PSScriptRoot 'DeusExVR')
)
$ErrorActionPreference='Stop'
function FullPath([string]$Value){[IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables($Value)).TrimEnd('\')}
function IsWithin([string]$Child,[string]$Parent){$Child.Equals($Parent,[StringComparison]::OrdinalIgnoreCase) -or $Child.StartsWith($Parent+'\',[StringComparison]::OrdinalIgnoreCase)}
function FileHash([string]$Path){
    $stream=[IO.File]::OpenRead($Path);$algorithm=[Security.Cryptography.SHA256]::Create()
    try{[BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-','')}finally{$stream.Dispose();$algorithm.Dispose()}
}
try {
    $package=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'package-manifest.json') -Raw | ConvertFrom-Json
    foreach($file in $package.files){
        $path=Join-Path $PSScriptRoot $file.path
        if(-not(Test-Path -LiteralPath $path -PathType Leaf) -or (FileHash $path) -ne $file.sha256){throw "Package verification failed: $($file.path). Extract the entire ZIP again."}
    }
    if(-not $GamePath){
        $candidates=[Collections.Generic.List[string]]::new()
        $steam=(Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
        if($steam){
            $candidates.Add((Join-Path $steam 'steamapps/common/Deus Ex'))
            $libraries=Join-Path $steam 'steamapps/libraryfolders.vdf'
            if(Test-Path -LiteralPath $libraries){foreach($match in [regex]::Matches((Get-Content -LiteralPath $libraries -Raw),'"path"\s+"([^"]+)"')){
                $candidates.Add((Join-Path ($match.Groups[1].Value.Replace('\\','\')) 'steamapps/common/Deus Ex'))
            }}
        }
        $candidates.Add('C:\Program Files (x86)\Steam\steamapps\common\Deus Ex')
        $GamePath=$candidates | Where-Object {Test-Path -LiteralPath (Join-Path $_ 'System/DeusEx.u')} | Select-Object -First 1
        if(-not $GamePath){$GamePath=(Read-Host 'Enter your Deus Ex GOTY game folder (containing System and Maps)').Trim('"')}
    }
    $GamePath=FullPath $GamePath;$Destination=FullPath $Destination
    if((IsWithin $Destination $GamePath) -or (IsWithin $GamePath $Destination)){throw 'Choose an install folder separate from the original game folder.'}
    foreach($gameFile in $package.supportedGameFiles){
        $path=Join-Path $GamePath $gameFile.path
        if(-not(Test-Path -LiteralPath $path -PathType Leaf) -or (FileHash $path) -ne $gameFile.sha256){
            throw "Unsupported game build: $($gameFile.path). This alpha requires the tested original Steam GOTY files. Use a separate clean GOTY installation; do not overwrite your modded game."
        }
    }
    $system=Join-Path $Destination 'System';$marker=Join-Path $Destination 'DeusExVR-install.json'
    if(@(Get-Process deusex -ErrorAction SilentlyContinue | Where-Object {$_.Path -eq (Join-Path $system 'deusex.exe')}).Count){throw 'Close the VR game before installing or updating.'}
    if((Test-Path -LiteralPath $Destination) -and -not(Test-Path -LiteralPath $marker) -and @(Get-ChildItem -LiteralPath $Destination -Force).Count){throw 'The destination is not an existing Deus Ex VR installation. Choose an empty folder.'}
    if(Test-Path -LiteralPath $marker){$previous=Get-Content -LiteralPath $marker -Raw | ConvertFrom-Json
        if($previous.product -ne 'DeusExVR' -or -not $previous.source.Equals($GamePath,[StringComparison]::OrdinalIgnoreCase)){throw 'This destination belongs to a different source installation.'}}
    New-Item -ItemType Directory -Force -Path $Destination | Out-Null
    [ordered]@{product='DeusExVR';version=$package.version;source=$GamePath;state='installing'} | ConvertTo-Json | Set-Content -LiteralPath $marker -Encoding utf8
    Write-Host 'Copying your own game files into the separate VR folder. Saves are not imported automatically.'
    foreach($folder in @('System','Maps','Textures','Sounds','Music','GOTY_1')){
        $source=Join-Path $GamePath $folder
        if(Test-Path -LiteralPath $source){
            & robocopy $source (Join-Path $Destination $folder) /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP /XD Save Cache /XF '*.log' | Out-Null
            if($LASTEXITCODE -gt 7){throw "Game copy failed for $folder (robocopy $LASTEXITCODE). Run the installer again to resume."}
        }elseif($folder -ne 'GOTY_1'){throw "Game folder is missing $folder."}
    }
    Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'payload/System') -File | ForEach-Object {
        $target=Join-Path $system $_.Name
        if($_.Name -ne 'DeusExVR-controls.ini' -or -not(Test-Path -LiteralPath $target)){Copy-Item -LiteralPath $_.FullName -Destination $target -Force}
    }
    $ini=Join-Path $system 'DeusExVR.ini'
    if(-not(Test-Path -LiteralPath $ini)){
        $config=Get-Content -LiteralPath (Join-Path $GamePath 'System/DeusEx.ini') -Raw
        foreach($setting in @(@('GameRenderDevice','DeusExVR.VRRenderDevice'),@('WindowedRenderDevice','DeusExVR.VRRenderDevice'),@('StartupFullscreen','False'),@('WindowedViewportX','960'),@('WindowedViewportY','960'),@('WindowedColorBits','32'))){
            $config=$config -replace ('(?im)^'+$setting[0]+'=.*$'),($setting[0]+'='+$setting[1])
        }
        $config+="`r`n[DeusExVR]`r`nRenderWidth=960`r`nRenderHeight=960`r`nTestSeconds=0`r`nCaptureFrame=0`r`nStartMap=`r`nDesktopSimulation=0`r`nSimScenario=0`r`nSimMovementScenario=0`r`nSimVisualScenario=0`r`nSimButtonScenario=0`r`nSimLeanScenario=0`r`nHeadRelativeMovement=1`r`nSenseMovement=1`r`nEyeResolution=2400`r`nEyeResolutionHeight=2400`r`nTargetTextPercent=135`r`nHudWidthPercent=126`r`nUIPointFilter=1`r`nHudDistanceCm=200`r`nUIBrightnessPercent=100`r`nHudDownDegrees=0`r`nMenuDownDegrees=0`r`nViewModelScalePercent=100`r`n"
        Set-Content -LiteralPath $ini -Value $config -Encoding ascii
    }
    $user=Join-Path $system 'VRUser.ini'
    if(-not(Test-Path -LiteralPath $user)){
        $bindings=Get-Content -LiteralPath (Join-Path $GamePath 'System/User.ini') -Raw
        $bindings=$bindings -replace '(?im)^Home=.*$','Home=VRRECENTER'
        Set-Content -LiteralPath $user -Value $bindings -Encoding ascii
    }
    @'
@echo off
cd /d "%~dp0System"
start "" deusex.exe INI=DeusExVR.ini USERINI=VRUser.ini LOG=DeusExVR-play.log -localdata -skipdialog -windowed
'@ | Set-Content -LiteralPath (Join-Path $Destination 'Launch Deus Ex VR.cmd') -Encoding ascii
    foreach($doc in @('README.md','COMMANDS.md','THIRD-PARTY-NOTICES.txt','LICENSE')){if(Test-Path -LiteralPath (Join-Path $PSScriptRoot $doc)){Copy-Item -LiteralPath (Join-Path $PSScriptRoot $doc) -Destination $Destination -Force}}
    [ordered]@{product='DeusExVR';version=$package.version;source=$GamePath;state='complete';installedAt=(Get-Date).ToString('o')} | ConvertTo-Json | Set-Content -LiteralPath $marker -Encoding utf8
    Write-Host "Installed successfully: $Destination"
    Write-Host 'Start SteamVR, then double-click Launch Deus Ex VR.cmd in that folder.'
    Write-Host 'Your original game and saves were not changed. No compiler or Git is needed.'
    exit 0
}catch{Write-Error $_;exit 1}
