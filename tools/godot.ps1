# Opens a project in the pinned Godot editor.
#   tools\godot.ps1                              the launcher
#   tools\godot.ps1 games\return-to-sender       a game
#   tools\godot.ps1 games\return-to-sender -Run  play it without the editor
param([string]$Project = 'launcher', [switch]$Run)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_engine.ps1')

$dir = Resolve-Project $Project
Initialize-GodotProject $dir
$editorFlag = if ($Run) { @() } else { @('-e') }
Start-Process $GodotExe -ArgumentList ($editorFlag + @('--path', "`"$dir`""))
