# Starts the Arcade launcher from source (no export needed). Arcade.cmd calls this.
# From source, Arcade lists the games in games\ as well as the installed ones.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_engine.ps1')

$dir = Resolve-Project 'launcher'
Initialize-GodotProject $dir
Start-Process $GodotExe -ArgumentList @('--path', "`"$dir`"")
