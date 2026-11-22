# Builds a Windows release of a game, or of the Arcade launcher, into builds\.
#   tools\export.ps1 games\<id>             -> builds\<id>\<Exe>.exe + game.json + cover
#   tools\export.ps1 games\<id> -Install    ...and installs it into the Arcade library on this PC
#   tools\export.ps1 launcher -Install      Arcade.exe into %LOCALAPPDATA%\BinaryBlender\Arcade
#                                           (+ a Start menu shortcut)
#
# For a versioned, packaged release use `npm run release -- games/<id>` (stack/10-release.md),
# which calls this and adds build-info.json, a zip and its checksum.
# Needs the export templates: tools\setup.ps1 -Templates
param([Parameter(Mandatory)][string]$Project, [switch]$Install)

$ErrorActionPreference = 'Continue'   # Godot writes warnings to stderr; we check the output file instead
. (Join-Path $PSScriptRoot '_engine.ps1')

$dir = Resolve-Project $Project
$isLauncher = (Split-Path $dir -Leaf) -eq 'launcher'
if ($isLauncher) {
    $id = 'arcade'; $exeName = 'Arcade.exe'; $title = 'Arcade'
} else {
    $manifest = Get-Content (Join-Path $dir 'game.json') -Raw | ConvertFrom-Json
    $id = $manifest.id; $exeName = $manifest.exe; $title = $manifest.title
}

$out = Join-Path $Repo "builds\$id"
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory -Force $out | Out-Null

Initialize-GodotProject $dir
Write-Host "Exporting $title..."
$log = & $GodotConsole --headless --path $dir --export-release 'Windows Desktop' (Join-Path $out $exeName) 2>&1 | Out-String
if (-not (Test-Path (Join-Path $out $exeName))) {
    Write-Host $log
    Write-Host "Export failed: no $exeName was written." -ForegroundColor Red
    exit 1
}
if (-not $isLauncher) {
    # Arcade reads the manifest and the cover from next to the exe (stack/02-launcher-contract.md).
    Copy-Item (Join-Path $dir 'game.json') $out
    if ($manifest.cover) { Copy-Item (Join-Path $dir $manifest.cover) $out }
}
Get-ChildItem $out | ForEach-Object { '  {0,-36} {1,8:N1} MB' -f $_.Name, ($_.Length / 1MB) }
Write-Host "Built $out"

if (-not $Install) { exit 0 }

$base = Join-Path $env:LOCALAPPDATA 'BinaryBlender'
if ($isLauncher) {
    $dest = Join-Path $base 'Arcade'
    New-Item -ItemType Directory -Force $dest | Out-Null
    Copy-Item (Join-Path $out '*') $dest -Recurse -Force
    # Tells the installed launcher where the source games are, so it can run them from source.
    "[paths]`nrepo_dir=`"$($Repo -replace '\\', '/')`"`n" | Set-Content (Join-Path $dest 'arcade.cfg') -Encoding ASCII
    $shell = New-Object -ComObject WScript.Shell
    $lnk = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Programs')) 'Arcade.lnk'))
    $lnk.TargetPath = Join-Path $dest $exeName
    $lnk.WorkingDirectory = $dest
    $lnk.Save()
} else {
    $dest = Join-Path $base "Library\$id"
    if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
    New-Item -ItemType Directory -Force $dest | Out-Null
    Copy-Item (Join-Path $out '*') $dest -Recurse -Force
}
Write-Host "Installed to $dest"
