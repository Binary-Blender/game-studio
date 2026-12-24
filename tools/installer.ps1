# Wraps an exported Arcade (builds\arcade) in ArcadeSetup-<version>.exe, in builds\releases.
#   tools\export.ps1 launcher; tools\installer.ps1
# For a real release use `npm run release -- launcher` (stack/10-release.md), which calls both.
# Needs Inno Setup: tools\setup.ps1 -Installer
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Split-Path -Parent $PSScriptRoot)).ProviderPath
$pins = Get-Content (Join-Path $PSScriptRoot 'versions.json') -Raw | ConvertFrom-Json
$iscc = Join-Path $PSScriptRoot ".innosetup\$($pins.innosetup.version)\ISCC.exe"
if (-not (Test-Path $iscc)) { & (Join-Path $PSScriptRoot 'setup.ps1') -Installer }

$source = Join-Path $repo 'builds\arcade'
if (-not (Test-Path (Join-Path $source 'Arcade.exe'))) { throw "No $source\Arcade.exe; run tools\export.ps1 launcher first." }
if ((Get-Content (Join-Path $repo 'launcher\project.godot') -Raw) -notmatch 'config/version="(\d+\.\d+\.\d+)"') { throw 'No version in launcher\project.godot.' }
$version = $Matches[1]
$output = Join-Path $repo 'builds\releases'
New-Item -ItemType Directory -Force $output | Out-Null
& $iscc /Qp "/DVersion=$version" "/DSource=$source" "/DOutput=$output" (Join-Path $repo 'launcher\installer\arcade.iss')
if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed ($LASTEXITCODE)." }
Write-Host "Built $output\ArcadeSetup-$version.exe"
