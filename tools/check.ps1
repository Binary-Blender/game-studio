# Imports every project headless and runs its tests (tests\run_tests.gd).
# Fails on any script or parse error. Run before every commit.
#   tools\check.ps1
param()

$ErrorActionPreference = 'Continue'   # native stderr must not throw; we read exit codes instead
. (Join-Path $PSScriptRoot '_engine.ps1')

$projects = @('launcher') + (Get-ChildItem (Join-Path $Repo 'games') -Directory |
    Where-Object { Test-Path (Join-Path $_.FullName 'project.godot') } |
    ForEach-Object { "games\$($_.Name)" })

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
    if (Test-Path (Join-Path $dir 'tests\run_tests.gd')) {
        $out = & $GodotConsole --headless --path $dir --script res://tests/run_tests.gd 2>&1 | Out-String
        $code = $LASTEXITCODE
        Write-Host $out.Trim()
        if ($code -ne 0 -or $out -match 'SCRIPT ERROR|Parse Error') { $failed += "$p (tests)" }
    }
}

if ($failed.Count) {
    Write-Host "`nFAILED: $($failed -join ', ')" -ForegroundColor Red
    exit 1
}
Write-Host "`nAll $($projects.Count) projects OK." -ForegroundColor Green
