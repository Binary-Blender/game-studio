# Installs the pinned tools into tools\ (self-contained: nothing goes to AppData).
# Versions and checksums come from tools\versions.json; every download is checked
# against its checksum before it's used, so everyone gets byte-for-byte the same tools.
#
#   tools\setup.ps1              Godot editor (~90 MB)
#   tools\setup.ps1 -Templates   also Godot's Windows export templates
#                                (1.3 GB download, ~200 MB kept), for tools\export.ps1
#   tools\setup.ps1 -Blender     also portable Blender, for the art scripts (~400 MB)
#   tools\setup.ps1 -Installer   also portable Inno Setup, which builds ArcadeSetup.exe (~15 MB)
#   tools\setup.ps1 -All         everything
#
# Safe to re-run: anything already present is skipped.
param([switch]$Templates, [switch]$Blender, [switch]$Installer, [switch]$All)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is many times faster without the progress bar
if ($All) { $Templates = $Blender = $Installer = $true }

$pins = Get-Content (Join-Path $PSScriptRoot 'versions.json') -Raw | ConvertFrom-Json

# Downloads a file and refuses it unless its checksum matches the pin.
function Get-Pinned([string]$url, [string]$algorithm, [string]$expected) {
    $file = Join-Path $env:TEMP ([IO.Path]::GetFileName($url))
    if (-not (Test-Path $file)) {
        Invoke-WebRequest $url -OutFile "$file.part"
        Move-Item "$file.part" $file
    }
    $actual = (Get-FileHash $file -Algorithm $algorithm).Hash.ToLower()
    if ($actual -ne $expected.ToLower()) {
        Remove-Item $file
        throw "Checksum mismatch for $url. Expected $expected, got $actual. Not installing it."
    }
    return $file
}

$version = $pins.godot.version
$engine = Join-Path $PSScriptRoot ".engine\$version"
$exe = Join-Path $engine "Godot_v${version}_win64.exe"
New-Item -ItemType Directory -Force $engine | Out-Null

if (Test-Path $exe) {
    Write-Host "Godot $version already installed."
} else {
    Write-Host "Downloading Godot $version editor..."
    $zip = Get-Pinned "$($pins.godot.url)/$($pins.godot.win64_zip)" SHA512 $pins.godot.win64_sha512
    Expand-Archive $zip -DestinationPath $engine -Force
    Remove-Item $zip
}
# An empty "._sc_" file next to the exe switches Godot to self-contained mode.
New-Item -ItemType File -Force (Join-Path $engine '._sc_') | Out-Null

if ($Templates) {
    # Godot looks for templates in a folder named like "4.7.2.stable".
    $tplDir = Join-Path $engine ("editor_data\export_templates\" + ($version -replace '-', '.'))
    $wanted = @('windows_release_x86_64.exe', 'windows_debug_x86_64.exe')
    $missing = $wanted | Where-Object { -not (Test-Path (Join-Path $tplDir $_)) }
    if (-not $missing) {
        Write-Host 'Windows export templates already installed.'
    } else {
        Write-Host 'Downloading export templates (1.3 GB, this takes a while)...'
        $tpz = Get-Pinned "$($pins.godot.url)/$($pins.godot.templates_tpz)" SHA512 $pins.godot.templates_sha512
        New-Item -ItemType Directory -Force $tplDir | Out-Null
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [System.IO.Compression.ZipFile]::OpenRead($tpz)
        try {
            # Keep only what our exports need; the archive holds every platform.
            foreach ($entry in $archive.Entries) {
                if ($entry.FullName -match '^templates/(windows_(debug|release)_x86_64(_console)?\.exe|version\.txt)$') {
                    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $tplDir $entry.Name), $true)
                }
            }
        } finally { $archive.Dispose() }
        Remove-Item $tpz
    }
}

if ($Blender) {
    $bver = $pins.blender.version
    $bdir = Join-Path $PSScriptRoot ".blender\$bver"
    $bexe = Join-Path $bdir 'blender.exe'
    if (Test-Path $bexe) {
        Write-Host "Blender $bver already installed."
    } else {
        Write-Host "Downloading Blender $bver (~400 MB)..."
        $bzip = Get-Pinned $pins.blender.url SHA256 $pins.blender.sha256
        $tmp = Join-Path $env:TEMP "blender-$bver-unzip"
        Expand-Archive $bzip -DestinationPath $tmp -Force
        New-Item -ItemType Directory -Force (Split-Path $bdir) | Out-Null
        Move-Item (Join-Path $tmp "blender-$bver-windows-x64") $bdir
        Remove-Item $bzip, $tmp -Recurse -Force
    }
    Write-Host "Blender ready: $bexe"
}

if ($Installer) {
    $idir = Join-Path $PSScriptRoot ".innosetup\$($pins.innosetup.version)"
    if (Test-Path (Join-Path $idir 'ISCC.exe')) {
        Write-Host "Inno Setup $($pins.innosetup.version) already installed."
    } else {
        Write-Host "Downloading Inno Setup $($pins.innosetup.version)..."
        $isetup = Get-Pinned $pins.innosetup.url SHA256 $pins.innosetup.sha256
        # Portable mode: files in this folder only, no registry entries or shortcuts.
        $run = Start-Process $isetup -ArgumentList @('/PORTABLE=1', '/CURRENTUSER', '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/DIR=`"$idir`"") -Wait -PassThru
        Remove-Item $isetup
        if (-not (Test-Path (Join-Path $idir 'ISCC.exe'))) { throw "Inno Setup didn't unpack (exit code $($run.ExitCode))." }
    }
}

Write-Host "Ready: $exe"
