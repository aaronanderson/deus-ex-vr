param([ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Name='desktop-movement')
$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'prepare-game.ps1') -DesktopSimulation -MovementScenario -StartMap 00_Training -TestSeconds 20
$system=Join-Path $PSScriptRoot 'build\game-test\System'
$output=Join-Path $PSScriptRoot "logs\$Name"
New-Item -ItemType Directory -Force -Path $output | Out-Null
$process=Start-Process -FilePath (Join-Path $system 'deusex.exe') -ArgumentList 'INI=DeusExVR-desktop.ini','USERINI=VRDesktopUser.ini',"LOG=VR-test-$Name.log",'-windowed','-localdata','-skipdialog' -WorkingDirectory $system -WindowStyle Normal -PassThru
$started=$process.StartTime
if(-not $process.WaitForExit(35000)){throw 'Movement test did not exit in time; inspect the game before retrying.'}
$logPath=Join-Path $system "VR-test-$Name.log"
$log=Get-Content -LiteralPath $logPath -Raw
Copy-Item -LiteralPath $logPath -Destination $output -Force
$auditPath=Join-Path $system 'VR-movement-audit.csv'
if(-not (Test-Path $auditPath) -or (Get-Item $auditPath).LastWriteTime -lt $started){throw 'No fresh movement audit.'}
Copy-Item -LiteralPath $auditPath -Destination $output -Force
$rows=@(Import-Csv $auditPath)
$failures=[Collections.Generic.List[string]]::new()
if($rows.Count -ne 3){$failures.Add('Expected three actual-pawn movement cases.')}
else {
    if([double]$rows[0].deltaX -lt 1 -or [math]::Abs([double]$rows[0].deltaY) -gt [math]::Abs([double]$rows[0].deltaX)*.1){$failures.Add('Neutral headset forward movement did not follow world +X.')}
    if([double]$rows[1].deltaY -lt 1 -or [math]::Abs([double]$rows[1].deltaX) -gt [math]::Abs([double]$rows[1].deltaY)*.1){$failures.Add('Headset yaw 90 forward movement did not follow world +Y.')}
    foreach($row in $rows | Select-Object -First 2){if([int]$row.aimMutation){$failures.Add('Movement changed gameplay aim rotation.')}}
    if([double]$rows[2].deltaX -lt 1 -or [math]::Abs([double]$rows[2].deltaY) -gt [math]::Abs([double]$rows[2].deltaX)*.1){$failures.Add('Controller-directed aim changed head-relative walking direction.')}
    if([int]$rows[2].aimMutation -ne 1){$failures.Add('Decoupled walking test did not exercise a changed controller aim.')}
}
if(-not $log.Contains('Synthetic movement diagnostic complete')){$failures.Add('Movement sequence was not completed.')}
if($process.ExitCode -ne 0 -or -not $log.Contains('Object subsystem successfully closed.')){$failures.Add('Game did not exit cleanly.')}
if(-not $log.Contains('DESKTOP SIMULATION: synthetic poses; no runtime or headset submission')){$failures.Add('Explicit desktop simulation was not enabled.')}
$result=[ordered]@{mode='synthetic stick, actual game locomotion';headsetUsed=$false;cases=$rows;passed=($failures.Count -eq 0);failures=@($failures)}
$result | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $output 'result.json') -Encoding utf8
$result | ConvertTo-Json -Depth 5
if($failures.Count){throw 'Head-relative movement regression failed; see result.json.'}
