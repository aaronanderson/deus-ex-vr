param([ValidateRange(15,45)][int]$Seconds=25,[ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Name='desktop-aim',[switch]$ReprojectTargetHUD,[switch]$VisualScenario)
$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'prepare-game.ps1') -DesktopSimulation -AimScenario -StartMap 00_Training -TestSeconds $Seconds -ReprojectTargetHUD:$ReprojectTargetHUD -VisualScenario:$VisualScenario
$system=Join-Path $PSScriptRoot 'build\game-test\System'
$output=Join-Path $PSScriptRoot "logs\$Name"
New-Item -ItemType Directory -Force -Path $output | Out-Null
$process=Start-Process -FilePath (Join-Path $system 'deusex.exe') -ArgumentList 'INI=DeusExVR-desktop.ini','USERINI=VRDesktopUser.ini',"LOG=VR-test-$Name.log",'-windowed','-localdata','-skipdialog','-hax0r' -WorkingDirectory $system -WindowStyle Normal -PassThru
$started=$process.StartTime
if(-not $process.WaitForExit(($Seconds+15)*1000)){throw 'The desktop test did not exit; inspect its log/window before retrying.'}
$logPath=Join-Path $system "VR-test-$Name.log"
$log=Get-Content -LiteralPath $logPath -Raw
Copy-Item -LiteralPath $logPath -Destination $output -Force
$auditPath=Join-Path $system 'VRAim-audit.csv'
if(-not (Test-Path -LiteralPath $auditPath) -or (Get-Item -LiteralPath $auditPath).LastWriteTime -lt $started){throw 'No fresh aim audit was produced.'}
Copy-Item -LiteralPath $auditPath -Destination $output -Force
Get-ChildItem -LiteralPath $system -Filter 'VRAim-*.bmp' | Where-Object {$_.LastWriteTime -ge $started} | Copy-Item -Destination $output -Force
$audit=@(Import-Csv -LiteralPath $auditPath)
$failures=[System.Collections.Generic.List[string]]::new()
if($process.ExitCode -ne 0 -or -not $log.Contains('Object subsystem successfully closed.')){$failures.Add('Game did not exit cleanly.')}
if(-not $log.Contains('DESKTOP SIMULATION: synthetic poses; no runtime or headset submission')){$failures.Add('Desktop simulation was not explicitly enabled.')}
if(-not $log.Contains('LoadMap: 00_Training')){$failures.Add('Training map was not loaded.')}
if($audit.Count -ne 8){$failures.Add("Expected 8 pose cases, got $($audit.Count).")}
if($log.Contains('[DeusExVR] Render error:')){$failures.Add('Renderer reported an error.')}
if($audit.Count){
    $baseline=$audit[0]
    foreach($row in $audit){
        if([int]$row.aimMutations -ne 0){$failures.Add("Renderer changed gameplay rotation in $($row.name).")}
        if([double]$row.cameraMathError -gt 0.25){$failures.Add("Engine camera and independent view math disagree in $($row.name).")}
        foreach($field in @('aimPitch','aimYaw','aimRoll')){if($row.$field -ne $baseline.$field){$failures.Add("Head movement changed $field in $($row.name).")}}
        foreach($field in @('aimX','aimY','aimZ','originX','originY','originZ','hitX','hitY','hitZ')){if([math]::Abs([double]$row.$field-[double]$baseline.$field) -gt 0.05){$failures.Add("Head movement changed $field in $($row.name).")}}
        if($row.diagnosticTarget -eq 'None' -or $row.frobTarget -ne $row.diagnosticTarget){$failures.Add("The game did not retain the diagnostic interaction target in $($row.name).")}
        if($row.weapon -eq 'None'){$failures.Add("No equipped weapon in $($row.name).")}
    }
    $right=$audit | Where-Object name -eq 'look_right';$left=$audit | Where-Object name -eq 'look_left'
    if(-not $right -or -not $left -or [double]$right.reticleX -ge [double]$baseline.reticleX -or [double]$left.reticleX -le [double]$baseline.reticleX){$failures.Add('Reticle did not move opposite simulated head yaw.')}
    if([int64]$audit[-1].reticleDraws -le 0){$failures.Add('Body-aim reticle was not rendered.')}
    if([int64]$audit[-1].weaponDraws -le 0){$failures.Add('Equipped-weapon rendering path was not exercised.')}
}
$counts=[regex]::Match($log,'Exit frames=(\d+) stereoWorld=(\d+) submittedStereo=(\d+) desktopSimulation=1')
if(-not $counts.Success -or [int]$counts.Groups[3].Value -ne 0){$failures.Add('Desktop run must not claim headset submissions.')}
$hudCounts=[regex]::Match($log,'targetHudHookFrames=(\d+) targetHudDraws=(\d+)')
if($VisualScenario){
    foreach($resolution in @(1440,1920,960,2844,3200,2400)){if(-not $log.Contains("Visual settings: VR: $resolution px/eye")){$failures.Add("Live eye resize to $resolution was not exercised.")}}
    if(-not $log.Contains('(2844x2900)')){$failures.Add('Native-aspect higher preset was not exercised.')}
    if(@([regex]::Matches($log,'Visual settings: VR:')).Count -lt 7){$failures.Add('Expected initialization plus six live visual changes.')}
}
$renderMetrics=@([regex]::Matches($log,'HUD plane=(\d+) nativeCrosshairSuppressed=(\d+) inputTicks=(\d+)'))
$itemMetrics=@([regex]::Matches($log,'Item HUD hookFrames=(\d+) drawEvents=(\d+) eyeTiles=(\d+) labelTiles=(\d+)'))
if(-not $itemMetrics.Count -or [int64]$itemMetrics[-1].Groups[3].Value -le 0 -or [int64]$itemMetrics[-1].Groups[4].Value -le 0){$failures.Add('World-attached item highlight and label paths were not exercised.')}
if(-not $renderMetrics.Count -or [int64]$renderMetrics[-1].Groups[1].Value -le 0 -or [int64]$renderMetrics[-1].Groups[2].Value -le 0 -or [int64]$renderMetrics[-1].Groups[3].Value -le 0){$failures.Add('HUD plane, native crosshair suppression, or verified input hook was not exercised.')}
if($ReprojectTargetHUD -and (-not $hudCounts.Success -or [int64]$hudCounts.Groups[2].Value -le 0)){$failures.Add('Selection HUD correction was requested but intercepted no tile draws; its alignment remains unverified.')}
$result=[ordered]@{mode='desktop simulation';headsetUsed=$false;poseCases=$audit.Count;frames=$(if($counts.Success){[int]$counts.Groups[1].Value}else{0});headsetSubmissions=0;cleanExit=$log.Contains('Object subsystem successfully closed.');reticleDraws=$(if($audit.Count){[int64]$audit[-1].reticleDraws}else{0});weaponMeshDraws=$(if($audit.Count){[int64]$audit[-1].weaponDraws}else{0});maxCameraMathError=$(if($audit.Count){[double]($audit.cameraMathError | Measure-Object -Maximum).Maximum}else{0});passed=($failures.Count -eq 0);failures=@($failures)}
if($renderMetrics.Count){$result['hudPlaneDraws']=[int64]$renderMetrics[-1].Groups[1].Value;$result['nativeCrosshairSuppressed']=[int64]$renderMetrics[-1].Groups[2].Value;$result['inputHookTicks']=[int64]$renderMetrics[-1].Groups[3].Value}
$result | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $output 'result.json') -Encoding utf8
$result | ConvertTo-Json -Depth 4
if($failures.Count){throw 'Desktop aim regression failed; see result.json and VRAim-audit.csv.'}
