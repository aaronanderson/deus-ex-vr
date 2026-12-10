param(
    [ValidatePattern('^[0-9]+\.[0-9]+\.[0-9]+(?:-[a-z0-9.-]+)?$')][string]$Version='0.1.0-alpha',
    [string]$GamePath='C:\Program Files (x86)\Steam\steamapps\common\Deus Ex'
)
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$test=Join-Path $root ('build/clean-install-tests/'+[guid]::NewGuid().ToString('N'))
$output=Join-Path $root 'logs/clean-install'
New-Item -ItemType Directory -Force -Path $test,$output | Out-Null
Expand-Archive -LiteralPath (Join-Path $root "dist/DeusExVR-$Version-player.zip") -DestinationPath $test
$package=Join-Path $test "DeusExVR-$Version-player"
$installer=Join-Path $package 'Install-DeusExVR.ps1'
$destination=Join-Path $test 'Installed VR with spaces'
$critical=@('System/deusex.exe','System/Core.dll','System/Engine.dll','System/Render.dll','System/Extension.dll','System/DeusEx.u','System/DeusEx.ini','System/User.ini')
$before=@{};foreach($name in $critical){$before[$name]=(Get-FileHash -LiteralPath (Join-Path $GamePath $name) -Algorithm SHA256).Hash}
function RunInstaller([string]$Source,[string]$Target,[string]$Name,[bool]$ExpectSuccess){
    $stdout=Join-Path $output "$Name-output.txt";$stderr=Join-Path $output "$Name-error.txt"
    $arguments=@('-NoProfile','-ExecutionPolicy','Bypass','-File',('"'+$installer+'"'),'-GamePath',('"'+$Source+'"'),'-Destination',('"'+$Target+'"'))
    $p=Start-Process -FilePath 'powershell.exe' -ArgumentList $arguments -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
    if(-not $p.WaitForExit(60000)){throw "Installer $Name timed out; inspect its process before retrying."}
    if(($p.ExitCode -eq 0) -ne $ExpectSuccess){Get-Content -LiteralPath $stdout,$stderr;throw "Unexpected installer result for $Name ($($p.ExitCode))."}
}
RunInstaller $GamePath $destination 'fresh-install' $true
$system=Join-Path $destination 'System'
if(Test-Path -LiteralPath (Join-Path $destination 'Save')){throw 'Fresh install unexpectedly imported saves.'}
if((Get-FileHash -LiteralPath (Join-Path $system 'DeusExVR.dll')).Hash -ne (Get-FileHash -LiteralPath (Join-Path $root 'build/game-plugin/DeusExVR.dll')).Hash){throw 'Installed DLL differs from packaged build.'}
$nativeIni=Join-Path $system 'DeusExVR.ini';$native=Get-Content -LiteralPath $nativeIni -Raw
if($native -notmatch 'DesktopSimulation=0' -or $native -notmatch 'EyeResolution=2400' -or $native -notmatch 'TestSeconds=0'){throw 'Incorrect fresh VR defaults.'}
$native=$native -replace 'HudWidthPercent=126','HudWidthPercent=131';Set-Content -LiteralPath $nativeIni -Value $native -Encoding ascii
Add-Content -LiteralPath (Join-Path $system 'DeusExVR-controls.ini') -Value '; preserve custom controls on update' -Encoding ascii
Add-Content -LiteralPath (Join-Path $system 'VRUser.ini') -Value '; preserve custom keys on update' -Encoding ascii
$save=Join-Path $destination 'Save/preservation-check.txt';New-Item -ItemType Directory -Force -Path (Split-Path $save) | Out-Null
Set-Content -LiteralPath $save -Value 'Existing VR save content must not be overwritten.' -Encoding ascii
$preserved=@{};foreach($path in @($nativeIni,(Join-Path $system 'VRUser.ini'),(Join-Path $system 'DeusExVR-controls.ini'),$save)){$preserved[$path]=(Get-FileHash -LiteralPath $path).Hash}
RunInstaller $GamePath $destination 'reinstall' $true
foreach($path in $preserved.Keys){if((Get-FileHash -LiteralPath $path).Hash -ne $preserved[$path]){throw "Update overwrote $path."}}
RunInstaller $package (Join-Path $test 'unsupported-game') 'unsupported-game' $false
$occupied=Join-Path $test 'Occupied folder';New-Item -ItemType Directory -Path $occupied | Out-Null;Set-Content -LiteralPath (Join-Path $occupied 'keep.txt') -Value 'untouched'
RunInstaller $GamePath $occupied 'occupied-folder' $false
if((Get-Content -LiteralPath (Join-Path $occupied 'keep.txt') -Raw).Trim() -ne 'untouched'){throw 'Occupied destination was changed.'}
$nested=Join-Path $GamePath ('VR-rejection-test-'+[guid]::NewGuid().ToString('N'))
RunInstaller $GamePath $nested 'nested-destination' $false
if(Test-Path -LiteralPath $nested){throw 'Nested destination was created in original game.'}
$payloadDll=Join-Path $package 'payload/System/DeusExVR.dll';$originalDll=[IO.File]::ReadAllBytes($payloadDll)
try{[IO.File]::AppendAllText($payloadDll,'corruption-test');RunInstaller $GamePath (Join-Path $test 'corrupt-package') 'corrupt-package' $false}
finally{[IO.File]::WriteAllBytes($payloadDll,$originalDll)}
# Run the installed precompiled binary, using a separate bounded desktop INI.
$desktop=$native -replace 'DesktopSimulation=0','DesktopSimulation=1' -replace 'SimButtonScenario=0','SimButtonScenario=1' -replace 'TestSeconds=0','TestSeconds=45' -replace '(?m)^StartMap=.*$','StartMap=00_Training' -replace 'EyeResolution=2400','EyeResolution=960' -replace 'EyeResolutionHeight=2400','EyeResolutionHeight=960'
Set-Content -LiteralPath (Join-Path $system 'DeusExVR-clean-test.ini') -Value $desktop -Encoding ascii
Copy-Item -LiteralPath (Join-Path $system 'VRUser.ini') -Destination (Join-Path $system 'VRCleanTestUser.ini')
$cleanKeys=Get-Content -LiteralPath (Join-Path $system 'VRCleanTestUser.ini') -Raw
Set-Content -LiteralPath (Join-Path $system 'VRCleanTestUser.ini') -Value ($cleanKeys -replace '(?im)^bToggleCrouch=.*$','bToggleCrouch=True') -Encoding ascii
$p=Start-Process -FilePath (Join-Path $system 'deusex.exe') -ArgumentList 'INI=DeusExVR-clean-test.ini','USERINI=VRCleanTestUser.ini','LOG=VR-clean-install.log','-localdata','-skipdialog','-windowed' -WorkingDirectory $system -WindowStyle Normal -PassThru
if(-not $p.WaitForExit(60000)){throw 'Installed binary smoke test timed out.'}
$log=Get-Content -LiteralPath (Join-Path $system 'VR-clean-install.log') -Raw
if($p.ExitCode -ne 0 -or -not $log.Contains('Synthetic controller button test complete') -or -not $log.Contains('Object subsystem successfully closed.') -or -not $log.Contains('Control selector command=ShowGoalsWindow accepted=1')){throw 'Installed binary smoke test failed.'}
$rows=@(Import-Csv -LiteralPath (Join-Path $system 'VR-button-audit.csv') | Group-Object tick | ForEach-Object {$_.Group[-1]})
$ticks=@{};foreach($row in $rows){$ticks[$row.tick]=$row}
if($ticks['420'].duck -ne '1' -or $ticks['450'].duck -ne '0' -or [double]$ticks['485'].velocityZ -le 0 -or $ticks['710'].menuOpen -ne '1' -or $ticks['760'].uiReady -ne '0' -or $ticks['600'].aimYaw -ne $ticks['579'].aimYaw){throw 'Installed control behavior differs from expected controls.'}
foreach($name in $critical){if((Get-FileHash -LiteralPath (Join-Path $GamePath $name)).Hash -ne $before[$name]){throw "Original game file changed: $name"}}
foreach($path in $preserved.Keys){if((Get-FileHash -LiteralPath $path).Hash -ne $preserved[$path]){throw "Installed gameplay test changed preserved file: $path"}}
Copy-Item -LiteralPath (Join-Path $system 'VR-clean-install.log'),(Join-Path $system 'VR-button-audit.csv') -Destination $output -Force
$result=[ordered]@{passed=$true;version=$Version;installerRuntime='Windows PowerShell';compilerUsedByInstaller=$false;headsetUsed=$false;originalFilesUnchanged=$true;savesImportedAutomatically=$false;preservedSettingsAndSaves=$true;rejected=@('unsupported game','occupied folder','nested destination','corrupted payload');installedControlsPassed=$true;installation=$destination}
$result | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $output 'result.json') -Encoding utf8
$result | ConvertTo-Json -Depth 5
