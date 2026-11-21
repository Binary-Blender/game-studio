# Builds a Windows release of a game or of the launcher into builds\.
#   tools\export.ps1 games\return-to-sender            -> builds\return-to-sender\
#   tools\export.ps1 games\return-to-sender -Install   ...and installs it into the Arcade library
#   tools\export.ps1 launcher -Install                 Arcade.exe + Start menu and desktop shortcuts
#   tools\export.ps1 games\return-to-sender -Web       browser build -> builds\<id>-web\index.html
#
# Needs the export templates: tools\setup.ps1 -Templates
param([Parameter(Mandatory)][string]$Project, [switch]$Install, [switch]$Web)

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot '_engine.ps1')

$dir = Resolve-Project $Project
$isLauncher = (Split-Path $dir -Leaf) -eq 'launcher'

if ($isLauncher) {
    $id = 'arcade'; $exeName = 'Arcade.exe'; $title = 'Arcade'
} else {
    $manifest = Get-Content (Join-Path $dir 'game.json') -Raw | ConvertFrom-Json
    $id = $manifest.id; $exeName = $manifest.exe; $title = $manifest.title
}

if ($Web) {
    # A browser build for Harry's World: index.html + .wasm + .pck, served by any static host.
    $out = Join-Path $Repo "builds\$id-web"
    if (Test-Path $out) { Remove-Item $out -Recurse -Force }
    New-Item -ItemType Directory -Force $out | Out-Null
    Write-Host "Exporting $title for the web..."
    $log = & $GodotConsole --headless --path $dir --export-release 'Web' (Join-Path $out 'index.html') 2>&1 | Out-String
    if (-not (Test-Path (Join-Path $out 'index.html'))) {
        Write-Host $log
        Write-Host 'Web export failed: no index.html was written.' -ForegroundColor Red
        exit 1
    }
    Get-ChildItem $out | ForEach-Object { '{0,-40} {1,8:N1} MB' -f $_.Name, ($_.Length / 1MB) }
    Write-Host "Built $out"
    exit 0
}

$out = Join-Path $Repo "builds\$id"
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory -Force $out | Out-Null

Write-Host "Exporting $title..."
$log = & $GodotConsole --headless --path $dir --export-release 'Windows Desktop' (Join-Path $out $exeName) 2>&1 | Out-String
if (-not (Test-Path (Join-Path $out $exeName))) {
    Write-Host $log
    Write-Host "Export failed: no $exeName was written." -ForegroundColor Red
    exit 1
}

if (-not $isLauncher) {
    # The launcher reads the manifest and cover from next to the exe.
    Copy-Item (Join-Path $dir 'game.json') $out
    if ($manifest.cover) { Copy-Item (Join-Path $dir $manifest.cover) $out }
}
Write-Host "Built $out"

if (-not $Install) { exit 0 }

$base = Join-Path $env:LOCALAPPDATA 'BinaryBlender'
if ($isLauncher) {
    $dest = Join-Path $base 'Arcade'
    New-Item -ItemType Directory -Force $dest | Out-Null
    Copy-Item (Join-Path $out '*') $dest -Recurse -Force
    # Tells the installed launcher where the source games are, so it can run dev builds.
    "[paths]`nrepo_dir=`"$($Repo -replace '\\', '/')`"`n" | Set-Content (Join-Path $dest 'arcade.cfg') -Encoding ASCII
    $shell = New-Object -ComObject WScript.Shell
    foreach ($folder in @([Environment]::GetFolderPath('Programs'), [Environment]::GetFolderPath('Desktop'))) {
        $lnk = $shell.CreateShortcut((Join-Path $folder 'Arcade.lnk'))
        $lnk.TargetPath = Join-Path $dest $exeName
        $lnk.WorkingDirectory = $dest
        $lnk.Save()
    }
} else {
    $dest = Join-Path $base "Library\$id"
    if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
    New-Item -ItemType Directory -Force $dest | Out-Null
    Copy-Item (Join-Path $out '*') $dest -Recurse -Force
}
Write-Host "Installed to $dest"
