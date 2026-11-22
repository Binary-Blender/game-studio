# Opens a project in the pinned Godot editor, or runs it.
#   tools\godot.ps1                      the Arcade launcher, in the editor
#   tools\godot.ps1 games\<id>           a game, in the editor
#   tools\godot.ps1 games\<id> -Run      play it from source without the editor
param([string]$Project = 'launcher', [switch]$Run)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_engine.ps1')

$dir = Resolve-Project $Project
Initialize-GodotProject $dir
$editorFlag = if ($Run) { @() } else { @('-e') }
Start-Process $GodotExe -ArgumentList ($editorFlag + @('--path', "`"$dir`""))
