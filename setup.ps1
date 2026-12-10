$ErrorActionPreference = 'Stop'
$sdk = Join-Path $PSScriptRoot 'external\openvr'
$revision = '0924064316de3effbcd1acf1e309182a2deb1c05'
if (-not (Test-Path $sdk)) {
    & git clone https://github.com/ValveSoftware/openvr.git $sdk
    if ($LASTEXITCODE -ne 0) { throw 'OpenVR download failed.' }
}
& git -C $sdk checkout --detach $revision
if ($LASTEXITCODE -ne 0) { throw 'Cannot select the pinned OpenVR revision.' }
