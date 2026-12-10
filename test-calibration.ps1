$ErrorActionPreference='Stop'
$out=Join-Path $PSScriptRoot 'logs\calibration-selftest'
& (Join-Path $PSScriptRoot 'build\calibration\VRCalibration.exe') --self-test --resolution 1440 --capture $out
if($LASTEXITCODE -ne 0){throw 'Calibration rendering test failed.'}
foreach($eye in @('left','right')){
    $a=(Get-FileHash (Join-Path $out "calibration-60-$eye.bmp")).Hash
    $b=(Get-FileHash (Join-Path $out "calibration-120-$eye.bmp")).Hash
    $c=(Get-FileHash (Join-Path $out "calibration-180-$eye.bmp")).Hash
    if($a -ne $b){throw 'Head-relative chart pixels changed when only simulated head yaw changed.'}
    if($b -eq $c){throw 'World-fixed chart did not respond to simulated head yaw.'}
}
Add-Type -AssemblyName System.Drawing
$bright=[Drawing.Bitmap]::FromFile((Join-Path $out 'calibration-240-left.bmp'))
$dim=[Drawing.Bitmap]::FromFile((Join-Path $out 'calibration-300-left.bmp'))
$sumBright=0.0;$sumDim=0.0
try {
    for($y=[int]($bright.Height*.43);$y -lt [int]($bright.Height*.57);$y+=3){for($x=[int]($bright.Width*.35);$x -lt [int]($bright.Width*.65);$x+=3){
        $a=$bright.GetPixel($x,$y);$b=$dim.GetPixel($x,$y);$sumBright+=$a.R+$a.G+$a.B;$sumDim+=$b.R+$b.G+$b.B
    }}
} finally {$bright.Dispose();$dim.Dispose()}
$ratio=$sumDim/$sumBright
if($ratio -lt .70 -or $ratio -gt .80){throw "UI brightness gain did not match the 80% to 60% change: $ratio"}
[ordered]@{desktopOnly=$true;headsetSubmissions=0;captures=10;headRelativePixelInvariance=$true;worldFixedRespondsToYaw=$true;brightnessRatio=$ratio;passed=$true}|ConvertTo-Json|Set-Content (Join-Path $out 'result.json') -Encoding utf8
Get-Content (Join-Path $out 'result.json')
