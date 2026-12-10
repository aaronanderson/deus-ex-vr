param([ValidateRange(12,30)][int]$Seconds=15)
$ErrorActionPreference='Stop'
$root=$PSScriptRoot;$system=Join-Path $root 'build\game-test\System';$report=Join-Path $root 'logs\comfort-benchmark'
New-Item -ItemType Directory -Force -Path $report | Out-Null
& (Join-Path $root 'prepare-game.ps1') -DesktopSimulation
$template=Get-Content (Join-Path $system 'DeusExVR-desktop.ini') -Raw
$results=@()
function Percentile($values,[double]$fraction){$sorted=@($values|Sort-Object);if(-not $sorted.Count){return 0};return [double]$sorted[[math]::Min($sorted.Count-1,[math]::Floor(($sorted.Count-1)*$fraction))]}
foreach($map in @('00_Training','01_NYC_UNATCOIsland')){foreach($resolution in @(@(2400,2400),@(2844,2900),@(3200,3200))){
    $name="$map-$($resolution[0])";$folder=Join-Path $report $name;New-Item -ItemType Directory -Force -Path $folder | Out-Null
    $ini=$template
    foreach($setting in @(@('StartMap',$map),@('TestSeconds',$Seconds),@('CaptureFrame',0),@('SimScenario',0),@('SimVisualScenario',0),@('SimMovementScenario',0),@('SimButtonScenario',0),@('EyeResolution',$resolution[0]),@('EyeResolutionHeight',$resolution[1]))){
        $key=$setting[0];$value=$setting[1];if($ini -match "(?im)^$key="){$ini=$ini -replace "(?im)^$key=.*$","$key=$value"}else{$ini+="`r`n$key=$value`r`n"}
    }
    $ini+="`r`nFrameTiming=1`r`n";Set-Content (Join-Path $system 'DeusExVR-benchmark.ini') $ini -Encoding ascii
    $process=Start-Process -FilePath (Join-Path $system 'deusex.exe') -WorkingDirectory $system -ArgumentList 'INI=DeusExVR-benchmark.ini','USERINI=VRDesktopUser.ini',"LOG=benchmark-$name.log",'-windowed','-localdata','-skipdialog' -WindowStyle Hidden -PassThru
    $started=$process.StartTime;if(-not $process.WaitForExit(($Seconds+15)*1000)){throw 'Benchmark did not exit; inspect it before retrying.'}
    $logPath=Join-Path $system "benchmark-$name.log";$log=Get-Content $logPath -Raw;Copy-Item $logPath $folder -Force
    $audit=Join-Path $system 'VR-frame-timing.csv';if(-not(Test-Path $audit) -or (Get-Item $audit).LastWriteTime -lt $started){throw 'No fresh frame timing audit.'};Copy-Item $audit $folder -Force
    $rows=@(Import-Csv $audit|Where-Object map -eq $map);$gpu=@($rows|Group-Object gpuSample|ForEach-Object {[double]$_.Group[-1].gpuMs});$cpu=@($rows|ForEach-Object {[double]$_.cpuRenderMs})
    if($process.ExitCode -ne 0 -or -not $log.Contains('Object subsystem successfully closed.') -or $log.Contains('[DeusExVR] Render error:') -or $rows.Count -lt 50 -or $gpu.Count -lt 20){throw "Benchmark failed validity checks: $name"}
    $row=[ordered]@{map=$map;width=$resolution[0];height=$resolution[1];cpuSamples=$cpu.Count;gpuSamples=$gpu.Count;cpuMedianMs=(Percentile $cpu .5);cpuP95Ms=(Percentile $cpu .95);gpuMedianMs=(Percentile $gpu .5);gpuP95Ms=(Percentile $gpu .95);headsetUsed=$false;cleanExit=$true}
    $results+=[pscustomobject]$row;$row|ConvertTo-Json|Set-Content (Join-Path $folder 'result.json') -Encoding utf8
    Write-Output "$name CPU p95=$($row.cpuP95Ms) ms; GPU p95=$($row.gpuP95Ms) ms"
}}
$results|ConvertTo-Json -Depth 5|Set-Content (Join-Path $report 'results.json') -Encoding utf8
$results|Export-Csv (Join-Path $report 'results.csv') -NoTypeInformation
