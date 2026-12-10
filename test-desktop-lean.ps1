param([ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Name='desktop-head-lean')
$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'prepare-game.ps1') -DesktopSimulation -TestSeconds 30
$system=Join-Path $PSScriptRoot 'build/game-test/System'
Add-Content -LiteralPath (Join-Path $system 'DeusExVR-desktop.ini') -Value 'SimLeanScenario=1' -Encoding ascii
$output=Join-Path $PSScriptRoot "logs/$Name";New-Item -ItemType Directory -Force -Path $output | Out-Null
$process=Start-Process -FilePath (Join-Path $system 'deusex.exe') -ArgumentList 'INI=DeusExVR-desktop.ini','USERINI=VRDesktopUser.ini',"LOG=VR-$Name.log",'-windowed','-localdata','-skipdialog' -WorkingDirectory $system -WindowStyle Normal -PassThru
if(-not $process.WaitForExit(40000)){throw 'Head lean test timed out.'}
$rows=@(Import-Csv -LiteralPath (Join-Path $system 'VR-lean-audit.csv'))
$failures=[Collections.Generic.List[string]]::new()
if($rows.Count -ne 5){$failures.Add('Missing head lean phases.')}
else {
    if([math]::Abs([double]$rows[1].nativeLean-8.64) -gt .1){$failures.Add('Physical lean did not reach native command target.')}
    if([math]::Abs([double]$rows[1].cameraY-8.64) -gt .1){$failures.Add('Physical lean camera was doubled or misplaced.')}
    if([math]::Abs([double]$rows[3].nativeLean+9) -gt .1){$failures.Add('Head tilt did not lean left.')}
    if([math]::Abs([double]$rows[3].upY+.34202) -gt .01){$failures.Add('Native roll was added to physical head roll.')}
    foreach($index in @(2,4)){if([math]::Abs([double]$rows[$index].nativeLean) -gt .01){$failures.Add('Returning upright did not release lean.')}}
}
$log=Get-Content -LiteralPath (Join-Path $system "VR-$Name.log") -Raw
if($process.ExitCode -ne 0 -or -not $log.Contains('Synthetic head lean complete') -or -not $log.Contains('Object subsystem successfully closed.')){$failures.Add('Lean test did not exit cleanly.')}
Copy-Item -LiteralPath (Join-Path $system 'VR-lean-audit.csv'),(Join-Path $system "VR-$Name.log") -Destination $output -Force
$result=[ordered]@{passed=($failures.Count -eq 0);headsetUsed=$false;phases=$rows;failures=@($failures)}
$result | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $output 'result.json') -Encoding utf8
$result | ConvertTo-Json -Depth 5
if($failures.Count){throw 'Head lean regression failed.'}
