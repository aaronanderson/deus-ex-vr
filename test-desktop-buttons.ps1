param([ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Name='desktop-buttons')
$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'prepare-game.ps1') -DesktopSimulation -ButtonScenario -StartMap 00_Training -TestSeconds 45
$system=Join-Path $PSScriptRoot 'build\game-test\System'
$output=Join-Path $PSScriptRoot "logs\$Name"
New-Item -ItemType Directory -Force -Path $output | Out-Null
$process=Start-Process -FilePath (Join-Path $system 'deusex.exe') -ArgumentList 'INI=DeusExVR-desktop.ini','USERINI=VRDesktopUser.ini',"LOG=VR-test-$Name.log",'-windowed','-localdata','-skipdialog' -WorkingDirectory $system -WindowStyle Normal -PassThru
$started=$process.StartTime
if(-not $process.WaitForExit(60000)){throw 'Button test did not exit in time.'}
$logPath=Join-Path $system "VR-test-$Name.log"
$log=Get-Content $logPath -Raw
Copy-Item -LiteralPath $logPath -Destination $output -Force
$auditPath=Join-Path $system 'VR-button-audit.csv'
if(-not(Test-Path $auditPath) -or (Get-Item $auditPath).LastWriteTime -lt $started){throw 'No fresh button audit.'}
Copy-Item -LiteralPath $auditPath -Destination $output -Force
$rows=@(Import-Csv $auditPath | Group-Object tick | ForEach-Object {$_.Group[-1]})
$byTick=@{};foreach($row in $rows){$byTick[$row.tick]=$row}
$failures=[Collections.Generic.List[string]]::new()
if($rows.Count -ne 21){$failures.Add('Expected twenty-one button audit stages.')}
else {
    if([int]$byTick['80'].fire -le 0){$failures.Add('Held trigger did not assert bFire.')}
    if([int]$byTick['110'].fire -ne 0){$failures.Add('Released trigger did not clear bFire.')}
    if([int]$byTick['140'].uiReady -ne 0){$failures.Add('Inventory button did not open UI.')}
    if([int]$byTick['180'].uiReady -ne 1){$failures.Add('Escape did not close inventory while paused.')}
    if($byTick['230'].weapon -notlike 'WeaponCrowbar*'){$failures.Add('Next weapon did not equip crowbar.')}
    if($byTick['370'].weapon -notlike 'NanoKeyRing*'){$failures.Add('Forward cycling did not wrap to keyring.')}
        if([int]$byTick['420'].duck -le 0 -or [int]$byTick['450'].duck -ne 0){$failures.Add('Crouch toggle on/off failed.')}
    if([double]$byTick['485'].velocityZ -le 0){$failures.Add('Jump did not produce upward velocity.')}
    if([int]$byTick['560'].controllerAim -ne 1 -or [math]::Abs([int]$byTick['560'].aimYaw) -lt 100){$failures.Add('Controller ray did not redirect gameplay aim.')}
    if([double]$byTick['560'].cameraForwardX -lt .99 -or [math]::Abs([double]$byTick['560'].cameraForwardY) -gt .02){$failures.Add('Controller aim rotated the view.')}
    if([int]$byTick['600'].controllerAim -ne 0 -or $byTick['600'].aimYaw -ne $byTick['579'].aimYaw){$failures.Add('Releasing grip changed the retained aim.')}
    if([double]$byTick['600'].cameraForwardX -lt .99 -or [math]::Abs([double]$byTick['600'].cameraForwardY) -gt .02){$failures.Add('Releasing grip rotated the view.')}
    if(([int]$byTick['620'].aimYaw-[int]$byTick['600'].aimYaw) -ne 1820 -or [math]::Abs([double]$byTick['620'].cameraForwardY-.1736) -gt .02){$failures.Add('Normal body/mouse turn did not preserve the independent aim offset.')}
    if([int]$byTick['650'].controllerAim -ne 1 -or $byTick['650'].aimYaw -eq $byTick['620'].aimYaw){$failures.Add('Re-gripping did not redirect aim.')}
    if([math]::Abs([double]$byTick['650'].cameraForwardY-[double]$byTick['620'].cameraForwardY) -gt .02){$failures.Add('Re-gripping rotated the view.')}
    if([int]$byTick['680'].controllerAim -ne 0 -or $byTick['680'].aimYaw -ne $byTick['650'].aimYaw -or [math]::Abs([double]$byTick['680'].cameraForwardY-[double]$byTick['650'].cameraForwardY) -gt .02){$failures.Add('Second grip release changed aim or view.')}
    if([int]$byTick['710'].menuOpen -ne 1 -or [int]$byTick['735'].menuSelected -ne 4){$failures.Add('Right-stick selector did not open or navigate.')}
    if([int]$byTick['760'].menuOpen -ne 0 -or [int]$byTick['760'].uiReady -ne 0){$failures.Add('Selected objectives command did not open native UI.')}
    if([int]$byTick['800'].uiReady -ne 1){$failures.Add('Escape did not close selected native UI.')}

}
if(@([regex]::Matches($log,'Seated origin recentered')).Count -lt 3){$failures.Add('Either-button recenter was not applied independently.')}
if(-not $log.Contains('Control selector command=ShowGoalsWindow accepted=1')){$failures.Add('Native control selector command was not accepted.')}
if(-not $log.Contains('Synthetic controller button test complete')){$failures.Add('Button sequence did not complete.')}
if(-not $log.Contains('Synthetic menu pointer update=1')){$failures.Add('Native menu cursor positioning did not run successfully.')}
if($process.ExitCode -ne 0 -or -not $log.Contains('Object subsystem successfully closed.')){$failures.Add('Engine did not shut down cleanly.')}
Get-ChildItem -LiteralPath $system -Filter 'VR-control-selector-*.bmp' | Copy-Item -Destination $output -Force
$result=[ordered]@{mode='synthetic controller buttons, native game events';headsetUsed=$false;stages=$rows;passed=($failures.Count -eq 0);failures=@($failures)}
$result | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $output 'result.json') -Encoding utf8
$result | ConvertTo-Json -Depth 6
if($failures.Count){throw 'Controller button regression failed; see result.json.'}
