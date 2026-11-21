# Looks at a web build the way a player would: opens the page in a throwaway headless
# Chrome (its own profile under builds\, never your real browser), waits, presses keys,
# and saves screenshots through the DevTools protocol.
#   tools\webshot.ps1 -Url http://localhost:8060/index.html -Out builds\web -Steps '45:title,Enter,6:game'
# Steps (comma-separated): "<seconds>:<name>" waits then saves <Out>-<name>.png;
# "Enter", "Escape" or "Space" presses that key.
param([string]$Url, [string]$Out, [string[]]$Steps)
$ErrorActionPreference = 'Stop'
$chrome = 'C:\Program Files\Google\Chrome\Application\chrome.exe'
$profile = Join-Path (Split-Path $PSScriptRoot) 'builds\chrome-tmp'
$p = Start-Process $chrome -PassThru -ArgumentList @('--headless=new', "--user-data-dir=$profile", '--no-first-run',
    '--remote-debugging-port=9333', '--remote-debugging-address=127.0.0.1', '--window-size=1280,720',
    '--autoplay-policy=no-user-gesture-required', 'about:blank')
try {
    Start-Sleep 3
    $target = (Invoke-RestMethod 'http://127.0.0.1:9333/json') | Where-Object { $_.type -eq 'page' } | Select-Object -First 1
    $ws = New-Object System.Net.WebSockets.ClientWebSocket
    $ws.ConnectAsync([Uri]$target.webSocketDebuggerUrl, [Threading.CancellationToken]::None).Wait()
    $script:id = 0
    function Send($method, $params) {
        $script:id++
        $msg = @{ id = $script:id; method = $method; params = $params } | ConvertTo-Json -Depth 6 -Compress
        $bytes = [Text.Encoding]::UTF8.GetBytes($msg)
        $ws.SendAsync([ArraySegment[byte]]$bytes, 'Text', $true, [Threading.CancellationToken]::None).Wait()
        $want = $script:id
        while ($true) {
            $sb = New-Object Text.StringBuilder
            do {
                $buf = New-Object byte[] 1048576
                $r = $ws.ReceiveAsync([ArraySegment[byte]]$buf, [Threading.CancellationToken]::None).Result
                [void]$sb.Append([Text.Encoding]::UTF8.GetString($buf, 0, $r.Count))
            } while (-not $r.EndOfMessage)
            $obj = $sb.ToString() | ConvertFrom-Json
            if ($obj.id -eq $want) { return $obj }
        }
    }
    [void](Send 'Page.enable' @{})
    [void](Send 'Page.navigate' @{ url = $Url })
    foreach ($step in ($Steps -join ",").Split(",")) {
        if ($step -match '^(\d+):(.+)$') {
            $wait = [int]$Matches[1]; $file = $Out + '-' + $Matches[2] + '.png'
            Start-Sleep $wait
            $shot = Send 'Page.captureScreenshot' @{ format = 'png' }
            [IO.File]::WriteAllBytes($file, [Convert]::FromBase64String($shot.result.data))
            Write-Host "saved $file"
        } else {
            $code = @{ Enter = 13; Escape = 27; Space = 32 }[$step]
            foreach ($type in 'keyDown', 'keyUp') {
                [void](Send 'Input.dispatchKeyEvent' @{ type = $type; key = $step; code = $step; windowsVirtualKeyCode = $code })
            }
            Start-Sleep -Milliseconds 400
        }
    }
    $logs = Send 'Runtime.evaluate' @{ expression = 'document.title' }
    Write-Host "title: $($logs.result.result.value)"
} finally {
    Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
    # Only the throwaway profile's processes, never the user's own Chrome.
    Get-CimInstance Win32_Process -Filter "Name='chrome.exe'" | Where-Object { $_.CommandLine -like '*chrome-tmp*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}
