@echo off
rem  Editor.cmd                         opens the launcher project
rem  Editor.cmd games\return-to-sender  opens a game
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\godot.ps1" %*
