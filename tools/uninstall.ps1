# Removes an installed game from the Arcade library on this PC. The player's saves and
# settings (%APPDATA%\BinaryBlender\<Exe>) are kept; delete them by hand if you mean to.
#   tools\uninstall.ps1 -Id <id>
param([Parameter(Mandatory)][ValidatePattern('^[a-z0-9]+(-[a-z0-9]+)*$')][string]$Id)

$ErrorActionPreference = 'Stop'
$dest = Join-Path $env:LOCALAPPDATA "BinaryBlender\Library\$Id"
if (-not (Test-Path (Join-Path $dest 'game.json'))) {
    Write-Host "$Id isn't installed (no $dest\game.json)."
    exit 1
}
Remove-Item $dest -Recurse -Force
Write-Host "Removed $dest. Press F5 in Arcade to refresh."
