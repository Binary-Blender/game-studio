# Installs the pinned Godot editor into tools\.engine\<version>\ (self-contained:
# its settings and export templates live next to it, nothing goes to AppData).
#
#   tools\setup.ps1              editor only (~90 MB)
#   tools\setup.ps1 -Templates   also the Windows and web export templates (1.3 GB download,
#                                ~250 MB kept), needed by tools\export.ps1
#   tools\setup.ps1 -Blender     also portable Blender (tools\blender-version.txt) for the
#                                art pipeline: models rendered to cut-paper sprites
#
# Safe to re-run: anything already present is skipped.
param([switch]$Templates, [switch]$Blender)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is many times faster without the progress bar

$version = (Get-Content (Join-Path $PSScriptRoot 'godot-version.txt') -Raw).Trim()   # e.g. 4.7.2-stable
$engine  = Join-Path $PSScriptRoot ".engine\$version"
$base    = "https://github.com/godotengine/godot/releases/download/$version"
$exe     = Join-Path $engine "Godot_v${version}_win64.exe"

New-Item -ItemType Directory -Force $engine | Out-Null

if (Test-Path $exe) {
    Write-Host "Godot $version already installed."
} else {
    Write-Host "Downloading Godot $version editor..."
    $zip = Join-Path $env:TEMP "godot-$version-win64.zip"
    Invoke-WebRequest "$base/Godot_v${version}_win64.exe.zip" -OutFile $zip
    Expand-Archive $zip -DestinationPath $engine -Force
    Remove-Item $zip
}

# An empty "._sc_" file next to the exe switches Godot to self-contained mode.
New-Item -ItemType File -Force (Join-Path $engine '._sc_') | Out-Null

if ($Templates) {
    # Godot looks for templates in a folder named like "4.7.2.stable".
    $tplDir = Join-Path $engine ("editor_data\export_templates\" + ($version -replace '-', '.'))
    # Windows (the Arcade builds) and web (Harry's World, single-threaded so any
    # static host works without cross-origin isolation headers).
    $wanted = @('windows_release_x86_64.exe', 'web_nothreads_release.zip', 'web_nothreads_debug.zip')
    $missing = $wanted | Where-Object { -not (Test-Path (Join-Path $tplDir $_)) }
    if (-not $missing) {
        Write-Host 'Windows and web export templates already installed.'
    } else {
        Write-Host 'Downloading export templates (1.3 GB, this takes a while)...'
        $tpz = Join-Path $env:TEMP "godot-$version-templates.tpz"
        if (-not (Test-Path $tpz)) {
            Invoke-WebRequest "$base/Godot_v${version}_export_templates.tpz" -OutFile "$tpz.part"
            Move-Item "$tpz.part" $tpz
        }
        New-Item -ItemType Directory -Force $tplDir | Out-Null
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [System.IO.Compression.ZipFile]::OpenRead($tpz)
        try {
            # Keep only what our exports need; the archive holds every platform.
            foreach ($entry in $archive.Entries) {
                if ($entry.FullName -match '^templates/(windows_(debug|release)_x86_64(_console)?\.exe|web_nothreads_(debug|release)\.zip|version\.txt)$') {
                    $dest = Join-Path $tplDir $entry.Name
                    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $dest, $true)
                }
            }
        } finally { $archive.Dispose() }
        Remove-Item $tpz
    }
}

if ($Blender) {
    $bver = (Get-Content (Join-Path $PSScriptRoot 'blender-version.txt') -Raw).Trim()   # e.g. 5.2.4
    $bdir = Join-Path $PSScriptRoot ".blender\$bver"
    $bexe = Join-Path $bdir 'blender.exe'
    if (Test-Path $bexe) {
        Write-Host "Blender $bver already installed."
    } else {
        Write-Host "Downloading Blender $bver (~400 MB)..."
        $minor = ($bver -split '\.')[0..1] -join '.'
        $bzip = Join-Path $env:TEMP "blender-$bver.zip"
        Invoke-WebRequest "https://download.blender.org/release/Blender$minor/blender-$bver-windows-x64.zip" -OutFile $bzip
        $tmp = Join-Path $env:TEMP "blender-$bver-unzip"
        Expand-Archive $bzip -DestinationPath $tmp -Force
        New-Item -ItemType Directory -Force (Split-Path $bdir) | Out-Null
        Move-Item (Join-Path $tmp "blender-$bver-windows-x64") $bdir
        Remove-Item $bzip, $tmp -Recurse -Force
    }
    Write-Host "Blender ready: $bexe"
}

Write-Host "Ready: $exe"
