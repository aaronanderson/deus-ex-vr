param(
    [ValidatePattern('^[0-9]+\.[0-9]+\.[0-9]+(?:-[a-z0-9.-]+)?$')][string]$Version='0.1.0-alpha',
    [string]$GamePath='C:\Program Files (x86)\Steam\steamapps\common\Deus Ex'
)
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$stage=Join-Path $root ('build/release-stage/'+[guid]::NewGuid().ToString('N'))
$player=Join-Path $stage "DeusExVR-$Version-player"
$source=Join-Path $stage "DeusExVR-$Version-source"
$payload=Join-Path $player 'payload/System'
New-Item -ItemType Directory -Force -Path $payload,$source,(Join-Path $root 'dist') | Out-Null
Copy-Item -LiteralPath (Join-Path $root 'build/game-plugin/DeusExVR.dll') -Destination $payload
Copy-Item -LiteralPath (Join-Path $root 'external/openvr/bin/win32/openvr_api.dll') -Destination $payload
Get-ChildItem -LiteralPath (Join-Path $root 'input') -File | Where-Object Extension -In '.json','.ini' | Copy-Item -Destination $payload
foreach($file in @('Install.cmd','Install-DeusExVR.ps1')){Copy-Item -LiteralPath (Join-Path $root "installer/$file") -Destination $player}
foreach($file in @('README.md','LICENSE','THIRD-PARTY-NOTICES.txt')){Copy-Item -LiteralPath (Join-Path $root $file) -Destination $player;Copy-Item -LiteralPath (Join-Path $root $file) -Destination $source}
Copy-Item -LiteralPath (Join-Path $root 'docs/commands.md') -Destination (Join-Path $player 'COMMANDS.md')
foreach($target in @($player,$source)){
    New-Item -ItemType Directory -Force -Path (Join-Path $target 'docs') | Out-Null
    foreach($file in @('commands.md','building.md')){Copy-Item -LiteralPath (Join-Path $root "docs/$file") -Destination (Join-Path $target 'docs')}
}
# Source is an explicit export: no Git history, game files, personal data or local reports.
foreach($folder in @('src','input')){Copy-Item -LiteralPath (Join-Path $root $folder) -Destination $source -Recurse}
New-Item -ItemType Directory -Force -Path (Join-Path $source 'installer') | Out-Null
Get-ChildItem -LiteralPath (Join-Path $root 'installer') -File | Where-Object Extension -In '.cmd','.ps1' | Copy-Item -Destination (Join-Path $source 'installer')
Get-ChildItem -LiteralPath $root -File | Where-Object {$_.Extension -in '.ps1','.cmd' -or $_.Name -eq '.gitignore'} | Copy-Item -Destination $source
$gameFiles=@(foreach($file in @('System/deusex.exe','System/Core.dll','System/Engine.dll','System/Render.dll','System/Extension.dll','System/DeusEx.u')){
    [ordered]@{path=$file;sha256=(Get-FileHash -LiteralPath (Join-Path $GamePath $file) -Algorithm SHA256).Hash}
})
$manifestFiles=@(Get-ChildItem -LiteralPath $player -Recurse -File | ForEach-Object {
    [ordered]@{path=$_.FullName.Substring($player.Length+1).Replace('\','/');sha256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash}
})
[ordered]@{product='DeusExVR';version=$Version;builtAt=(Get-Date).ToUniversalTime().ToString('o');supportedGameFiles=$gameFiles;files=$manifestFiles} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $player 'package-manifest.json') -Encoding utf8
Add-Type -AssemblyName System.IO.Compression.FileSystem
foreach($kind in @('player','source')){
    $folder=if($kind -eq 'player'){$player}else{$source}
    $zip=Join-Path $root "dist/DeusExVR-$Version-$kind.zip"
    Compress-Archive -LiteralPath $folder -DestinationPath $zip -Force
    $archive=[IO.Compression.ZipFile]::OpenRead($zip)
    try {
        foreach($entry in $archive.Entries){
            if($entry.FullName -match '(?i)(^|/)(Save|Saves|game-test|logs|research|external)/|\.(dxs|usa|dx|utx|uax|umx|u|log|lnk)$'){throw "Unexpected game/private file in release: $($entry.FullName)"}
            if($kind -eq 'player' -and $entry.Name -match '(?i)^(deusex\.exe|Engine\.dll|Core\.dll|Render\.dll|Extension\.dll|VRUser\.ini|DeusExVR\.ini)$'){throw "Unexpected game/runtime profile in player ZIP: $($entry.FullName)"}
        }
    }finally{$archive.Dispose()}
    ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()+'  '+[IO.Path]::GetFileName($zip)) | Set-Content -LiteralPath ($zip+'.sha256') -Encoding ascii
    Get-Item -LiteralPath $zip | Select-Object FullName,Length
}
Write-Host 'Created local player and source ZIPs. Nothing was uploaded.'
