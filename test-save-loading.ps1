param([int[]]$Slots=@(2,3,193))
$ErrorActionPreference='Stop'
$system=Join-Path $PSScriptRoot 'build/game-test/System'
$monitor=Join-Path $PSScriptRoot 'build/game-plugin/crash_monitor.exe'
if(-not(Test-Path -LiteralPath $monitor)){& (Join-Path $PSScriptRoot 'build-diagnostics.ps1')}
$cases=@()
foreach($slot in $Slots){
    if($slot -lt 0 -or $slot -gt 9999){throw 'Save slot must be 0-9999.'}
    $folder=Join-Path $PSScriptRoot ('build/game-test/Save/Save{0:0000}' -f $slot)
    if(-not(Test-Path -LiteralPath (Join-Path $folder 'SaveInfo.dxs'))){throw "Import an owned save for slot $slot before running this test, or supply -Slots."}
    $hashes=@{};Get-ChildItem -LiteralPath $folder -File | ForEach-Object {$hashes[$_.FullName]=(Get-FileHash -LiteralPath $_.FullName).Hash}
    & (Join-Path $PSScriptRoot 'prepare-game.ps1') -DesktopSimulation -ButtonScenario -TestSeconds 20
    Add-Content -LiteralPath (Join-Path $system 'DeusExVR-desktop.ini') -Value "SimLoadSlot=$slot`r`nSimLoadRepeat=2" -Encoding ascii
    $output=Join-Path $PSScriptRoot "logs/save-load-regression/slot-$slot"
    & $monitor (Join-Path $system 'deusex.exe') $system $output
    $exitCode=$LASTEXITCODE
    $log=Get-Content -LiteralPath (Join-Path $system 'VR-save-load-debugger.log') -Raw
    Copy-Item -LiteralPath (Join-Path $system 'VR-save-load-debugger.log') -Destination $output -Force
    $debug=Get-Content -LiteralPath (Join-Path $output 'debug-stack.txt') -Raw
    $requests=@([regex]::Matches($log,'Save load test: LoadGame')).Count
    $resumed=@([regex]::Matches($log,'New world frame ready; controller input resumed')).Count
    foreach($path in $hashes.Keys){if((Get-FileHash -LiteralPath $path).Hash -ne $hashes[$path]){throw "Loading changed a save file: $path"}}
    $passed=$exitCode -eq 0 -and $requests -eq 2 -and $resumed -ge 3 -and -not $debug.Contains('Exception ') -and $log.Contains('Object subsystem successfully closed.')
    $cases+= [ordered]@{slot=$slot;passed=$passed;loads=$requests;resumedWorlds=$resumed;exceptionCaptured=$debug.Contains('Exception ');saveFilesUnchanged=$true}
    if(-not $passed){$cases | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'logs/save-load-regression/failure.json') -Encoding utf8;throw "Save load regression failed for slot $slot. Inspect $output."}
}
$result=[ordered]@{passed=$true;headsetUsed=$false;controllerPointingActive=$true;cases=$cases}
$result | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'logs/save-load-regression/result.json') -Encoding utf8
$result | ConvertTo-Json -Depth 6
