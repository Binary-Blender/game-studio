# The Godot half of `npm run check`, for Windows without Node: imports the launcher,
# every game and every template headless and runs its tests (tests\run_tests.tscn).
# Fails on any script or parse error. `npm run check` (repo rules + this) is the gate.
#   tools\check.ps1
param()

$ErrorActionPreference = 'Continue'   # native stderr must not throw; we read exit codes instead
. (Join-Path $PSScriptRoot '_engine.ps1')

$projects = @('launcher') + @(foreach ($group in 'games', 'templates') {
    if (-not (Test-Path (Join-Path $Repo $group))) { continue }
    Get-ChildItem (Join-Path $Repo $group) -Directory |
        Where-Object { Test-Path (Join-Path $_.FullName 'project.godot') } |
        ForEach-Object { "$group\$($_.Name)" }
})

$failed = @()
foreach ($p in $projects) {
    $dir = Join-Path $Repo $p
    Write-Host "== $p"
    $out = & $GodotConsole --headless --path $dir --import 2>&1 | Out-String
    if ($out -match 'SCRIPT ERROR|Parse Error|Failed to load script') {
        Write-Host $out
        $failed += "$p (import)"
        continue
    }
    $out = & $GodotConsole --headless --path $dir 'res://tests/run_tests.tscn' 2>&1 | Out-String
    $code = $LASTEXITCODE
    Write-Host $out.Trim()
    if ($code -ne 0 -or $out -match 'SCRIPT ERROR|Parse Error') { $failed += "$p (tests)" }
}

if ($failed.Count) {
    Write-Host "`nFAILED: $($failed -join ', ')" -ForegroundColor Red
    exit 1
}
Write-Host "`nAll $($projects.Count) projects OK." -ForegroundColor Green
