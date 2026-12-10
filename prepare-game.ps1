param(
    [string]$GamePath = 'C:\Program Files (x86)\Steam\steamapps\common\Deus Ex',
    [ValidatePattern('^[A-Za-z0-9_]*$')][string]$StartMap = '00_Training',
    [ValidateRange(0,600)][int]$TestSeconds = 0,
    [ValidateRange(0,100000)][int]$CaptureFrame = 0,
    [switch]$DesktopSimulation,
    [switch]$AimScenario,
    [switch]$MovementScenario,
    [switch]$VisualScenario,
    [switch]$ButtonScenario,
    [switch]$ReprojectTargetHUD
)
$ErrorActionPreference = 'Stop'
if($AimScenario -and -not $DesktopSimulation){throw 'AimScenario requires explicit DesktopSimulation.'}
if($MovementScenario -and (-not $DesktopSimulation -or $AimScenario)){throw 'MovementScenario requires DesktopSimulation and cannot be combined with AimScenario.'}
if($VisualScenario -and -not $DesktopSimulation){throw 'VisualScenario requires DesktopSimulation.'}
if($ButtonScenario -and (-not $DesktopSimulation -or $AimScenario -or $MovementScenario)){throw 'ButtonScenario requires standalone DesktopSimulation.'}
$root = $PSScriptRoot
$testRoot = Join-Path $root 'build\game-test'
$system = Join-Path $testRoot 'System'
if (-not (Test-Path -LiteralPath (Join-Path $GamePath 'System\Engine.dll'))) { throw 'Deus Ex installation not found.' }
if (@(Get-Process -Name deusex -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq (Join-Path $system 'deusex.exe') }).Count) { throw 'Close the isolated game before deploying a build.' }
if (-not (Test-Path -LiteralPath (Join-Path $system 'deusex.exe'))) {
    New-Item -ItemType Directory -Force -Path $testRoot | Out-Null
    & robocopy $GamePath $testRoot /E /R:1 /W:1 /NFL /NDL /NJH /NJS /XD Save /XF '*.log'
    if ($LASTEXITCODE -gt 7) { throw 'Copying the game failed.' }
}
Copy-Item -LiteralPath (Join-Path $root 'build\game-plugin\DeusExVR.dll') -Destination $system -Force
Copy-Item -LiteralPath (Join-Path $root 'external\openvr\bin\win32\openvr_api.dll') -Destination $system -Force
Get-ChildItem -LiteralPath (Join-Path $root 'input') -Filter '*.json' | Copy-Item -Destination $system -Force
if(-not(Test-Path -LiteralPath (Join-Path $system 'DeusExVR-controls.ini'))){Copy-Item -LiteralPath (Join-Path $root 'input/DeusExVR-controls.ini') -Destination $system}
Copy-Item -LiteralPath (Join-Path $root 'external\openvr\LICENSE') -Destination (Join-Path $system 'OpenVR-LICENSE.txt') -Force
$config = Get-Content -LiteralPath (Join-Path $GamePath 'System\DeusEx.ini') -Raw
foreach ($setting in @(
    @('GameRenderDevice','DeusExVR.VRRenderDevice'), @('WindowedRenderDevice','DeusExVR.VRRenderDevice'),
    @('StartupFullscreen','False'), @('WindowedViewportX','960'), @('WindowedViewportY','960'), @('WindowedColorBits','32')
)) { $config = $config -replace ('(?m)^'+[regex]::Escape($setting[0])+'=.*$'),($setting[0]+'='+$setting[1]) }
$sim=if($DesktopSimulation){1}else{0};$scenario=if($AimScenario){1}else{0}
$targetHUD=if($ReprojectTargetHUD){1}else{0}
$config += "`r`n[DeusExVR]`r`nRenderWidth=960`r`nRenderHeight=960`r`nTestSeconds=$TestSeconds`r`nCaptureFrame=$CaptureFrame`r`nStartMap=$StartMap`r`nDesktopSimulation=$sim`r`nSimScenario=$scenario`r`nSimEquipWeapon=1`r`n"
$config += "ReprojectTargetHUD=$targetHUD`r`n"
$config += "HeadRelativeMovement=1`r`nSenseMovement=1`r`nHudDistanceCm=200`r`n"
$config += "SimMovementScenario=$(if($MovementScenario){1}else{0})`r`n"
$config += "SimVisualScenario=$(if($VisualScenario){1}else{0})`r`n"
$config += "SimButtonScenario=$(if($ButtonScenario){1}else{0})`r`n"
$configName=if($DesktopSimulation){'DeusExVR-desktop.ini'}else{'DeusExVR.ini'}
$previousConfig=Join-Path $system $configName
if(Test-Path -LiteralPath $previousConfig){
    $previous=Get-Content -LiteralPath $previousConfig -Raw
    foreach($visualKey in @('EyeResolution','EyeResolutionHeight','TargetTextPercent','HudWidthPercent','UIPointFilter','HudDistanceCm','UIBrightnessPercent','HudDownDegrees','MenuDownDegrees','ViewModelScalePercent')){
        $saved=[regex]::Match($previous,'(?im)^'+$visualKey+'=(-?\d+)\s*$')
        if($saved.Success){
            $setting=$visualKey+'='+$saved.Groups[1].Value
            if($config -match ('(?im)^'+$visualKey+'=')){$config=$config -replace ('(?im)^'+$visualKey+'=.*$'),$setting}
            else{$config += "$setting`r`n"}
        }
    }
}
Set-Content -LiteralPath (Join-Path $system $configName) -Value $config -Encoding ascii
$userConfig = Join-Path $system $(if($DesktopSimulation){'VRDesktopUser.ini'}else{'VRUser.ini'})
if (-not (Test-Path -LiteralPath $userConfig)) { Copy-Item -LiteralPath (Join-Path $GamePath 'System\User.ini') -Destination $userConfig }
$bindings=Get-Content -LiteralPath $userConfig -Raw
$bindings=$bindings -replace '(?im)^Home=.*$','Home=VRRECENTER'
# Retire injected visual-tuning keys now that the comfort settings are settled.
# Restore only our own VR bindings; preserve unrelated user customizations.
$sourceBindings=Get-Content -LiteralPath (Join-Path $GamePath 'System\User.ini') -Raw
foreach($number in 2..11){
    $keyName='F'+$number
    $original=[regex]::Match($sourceBindings,'(?im)^'+$keyName+'=([^\r\n]*)')
    if($original.Success){
        $replacement=$keyName+'='+$original.Groups[1].Value
        $bindings=[regex]::Replace($bindings,'(?im)^'+$keyName+'=VR[^\r\n]*',[System.Text.RegularExpressions.MatchEvaluator]{param($match) $replacement})
    }
}
if($DesktopSimulation){foreach($binding in @(@('F5','VRSIMLEFT'),@('F6','VRSIMRIGHT'),@('F7','VRSIMUP'),@('F8','VRSIMDOWN'),@('F10','VRSIMNEUTRAL'))){$bindings=$bindings -replace ('(?im)^'+$binding[0]+'=.*$'),($binding[0]+'='+$binding[1])}}
Set-Content -LiteralPath $userConfig -Value $bindings -Encoding ascii
[ordered]@{ source=$GamePath; isolatedCopy=$testRoot; preparedOn=(Get-Date).ToString('o'); sourceExeSha256=(Get-FileHash -LiteralPath (Join-Path $GamePath 'System\deusex.exe')).Hash } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $testRoot 'vr-test-copy.json') -Encoding utf8
Write-Host "Prepared isolated game: $system"
