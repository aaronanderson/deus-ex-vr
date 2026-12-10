$ErrorActionPreference='Stop'
$sdk=Join-Path $PSScriptRoot 'research\DeusExEchelonRenderer'
$revision='5c333f9a5522d0ada4c0a21d4b0790e892548579'
if (-not (Test-Path -LiteralPath $sdk)) {
    & git clone https://github.com/onnoj/DeusExEchelonRenderer.git $sdk
    if ($LASTEXITCODE -ne 0) { throw 'Downloading the SDK-bearing renderer repository failed.' }
}
& git -C $sdk checkout --detach $revision
if ($LASTEXITCODE -ne 0) { throw 'Cannot select the supported SDK revision.' }
