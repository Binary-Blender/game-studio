# Starts a new game from templates\godot-game: a working Godot project with a
# controllable placeholder, settings, demo arguments, its tests, the Windows export
# preset, a CHANGELOG and the design and architecture docs to fill in. It passes
# `npm run check` from the first minute.
#
#   tools\new-game.ps1 -Id rust-belt -Title "Rust Belt" -Tagline "Salvage a city that forgot you."
#
# Id: lowercase letters, digits and dashes; it becomes the folder, the Arcade id and
# the release name. It never changes after the first release (saves and installs use it).
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-z][a-z0-9]*(-[a-z0-9]+)*$')][string]$Id,
    [Parameter(Mandatory)][string]$Title,
    [string]$Tagline = ''
)
$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot
$src = Join-Path $repo 'templates\godot-game'
$dest = Join-Path $repo "games\$Id"
if (Test-Path $dest) { throw "games\$Id already exists. Pick another id." }

# "Rust Belt" -> "RustBelt", for the .exe and the save folder (%APPDATA%\BinaryBlender\RustBelt).
$exeName = (($Title -replace "[^A-Za-z0-9 ]", '') -split ' ' | Where-Object { $_ } | ForEach-Object { $_.Substring(0, 1).ToUpper() + $_.Substring(1) }) -join ''
if (-not $exeName) { $exeName = $Id }

Copy-Item $src $dest -Recurse
# The template's Godot cache and uid files must not be shared between games.
Get-ChildItem $dest -Recurse -Force | Where-Object { $_.Name -eq '.godot' -or $_.Extension -eq '.uid' } | Remove-Item -Recurse -Force

$utf8 = New-Object System.Text.UTF8Encoding $false
Get-ChildItem $dest -Recurse -File -Include *.godot, *.json, *.cfg, *.md, *.gd, *.tscn | ForEach-Object {
    $text = [IO.File]::ReadAllText($_.FullName)
    $new = $text.Replace('__ID__', $Id).Replace('__TITLE__', $Title).Replace('__TAGLINE__', $Tagline).Replace('__EXE_NAME__', $exeName)
    if ($new -ne $text) { [IO.File]::WriteAllText($_.FullName, $new, $utf8) }
}

Write-Host "Made games\$Id ($Title, $exeName.exe)."
Write-Host 'Next: write docs\design.md (stack/06-making-a-game.md), then npm run check.'
