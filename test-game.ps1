param(
    [ValidateRange(5,45)][int]$Seconds=25,
    [ValidatePattern('^[A-Za-z0-9_]+$')][string]$Map='00_Training',
    [ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Name='training'
)
$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot 'prepare-game.ps1') -StartMap $Map -TestSeconds $Seconds -CaptureFrame 600
$system=Join-Path $PSScriptRoot 'build\game-test\System'
$output=Join-Path $PSScriptRoot "logs\$Name"
New-Item -ItemType Directory -Force -Path $output | Out-Null
$process=Start-Process -FilePath (Join-Path $system 'deusex.exe') -ArgumentList 'INI=DeusExVR.ini','USERINI=VRUser.ini',"LOG=VR-test-$Name.log",'-windowed','-localdata','-skipdialog' -WorkingDirectory $system -WindowStyle Normal -PassThru
$testStarted=$process.StartTime
$exited=$process.WaitForExit(($Seconds+15)*1000)
if (-not $exited) { throw 'The isolated test did not exit in time; inspect its window and log before retrying.' }
$logPath=Join-Path $system "VR-test-$Name.log"
$log=Get-Content -LiteralPath $logPath -Raw
Copy-Item -LiteralPath $logPath -Destination $output -Force
$freshCaptures=0
foreach ($eye in @('left','right')) {
    $capture=Join-Path $system "DeusExVR-capture-$eye.bmp"
    if ((Test-Path -LiteralPath $capture) -and (Get-Item -LiteralPath $capture).LastWriteTime -ge $testStarted) { Copy-Item -LiteralPath $capture -Destination $output -Force; ++$freshCaptures }
}
$counts=[regex]::Match($log,'Exit frames=(\d+) stereoWorld=(\d+) submittedStereo=(\d+)')
$result=[ordered]@{ map=$Map; seconds=$Seconds; exitCode=$process.ExitCode; mapLoaded=$log.Contains("LoadMap: $Map"); cleanEngineExit=$log.Contains('Object subsystem successfully closed.'); frames=0; stereoWorldFrames=0; submittedStereoFrames=0; renderErrors=$log.Contains('[DeusExVR] Render error:'); eyeCapturesAvailable=($freshCaptures -eq 2) }
if ($counts.Success) { $result.frames=[int]$counts.Groups[1].Value; $result.stereoWorldFrames=[int]$counts.Groups[2].Value; $result.submittedStereoFrames=[int]$counts.Groups[3].Value }
$result | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $output 'result.json') -Encoding utf8
$result | ConvertTo-Json
if (-not $result.mapLoaded -or -not $result.cleanEngineExit -or $result.renderErrors -or $result.submittedStereoFrames -le 0 -or $result.submittedStereoFrames -ne $result.frames) { throw 'Native game test did not meet the success criteria.' }
