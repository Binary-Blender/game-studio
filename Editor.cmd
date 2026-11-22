@echo off
rem  Editor.cmd                 opens the Arcade launcher in the Godot editor
rem  Editor.cmd games\<id>      opens a game
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\godot.ps1" %*
