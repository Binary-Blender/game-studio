# Dot-sourced by the other tools scripts: finds the pinned Godot and the repo.
#   $Repo          repo root
#   $GodotVersion  e.g. 4.7.2-stable (tools\versions.json)
#   $GodotExe      windowed editor/runtime
#   $GodotConsole  same binary with a console, for headless runs whose output we read

$Repo = Split-Path -Parent $PSScriptRoot
$GodotVersion = (Get-Content (Join-Path $PSScriptRoot 'versions.json') -Raw | ConvertFrom-Json).godot.version
$engineDir = Join-Path $PSScriptRoot ".engine\$GodotVersion"
$GodotExe = Join-Path $engineDir "Godot_v${GodotVersion}_win64.exe"
$GodotConsole = Join-Path $engineDir "Godot_v${GodotVersion}_win64_console.exe"

if (-not (Test-Path $GodotExe)) {
    Write-Host "Godot $GodotVersion isn't installed yet; running tools\setup.ps1 first."
    & (Join-Path $PSScriptRoot 'setup.ps1')
}

# Godot only loads resources that have been imported. A fresh clone has no .godot
# folder, so import once before the first run.
function Initialize-GodotProject([string]$dir) {
    if (-not (Test-Path (Join-Path $dir '.godot'))) {
        Write-Host "First run of $dir - importing assets..."
        & $GodotConsole --headless --path $dir --import 2>&1 | Out-Null
    }
}

function Resolve-Project([string]$name) {
    $dir = if ([IO.Path]::IsPathRooted($name)) { $name } else { Join-Path $Repo $name }
    if (-not (Test-Path (Join-Path $dir 'project.godot'))) { throw "No Godot project at $dir" }
    # ProviderPath, not Path: on the network share, Path comes back as
    # "Microsoft.PowerShell.Core\FileSystem::\\server\...", which Godot can't open.
    return (Resolve-Path $dir).ProviderPath
}
