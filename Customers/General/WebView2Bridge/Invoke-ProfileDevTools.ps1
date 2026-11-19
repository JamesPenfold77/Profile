<#
.SYNOPSIS
    Talk to a Profile client's WebView2 page over the DevTools protocol.

.DESCRIPTION
    Use with a client started by Start-ProfileDebug.ps1 that has the bridge page open
    (OpenBridge macro). Two modes:

      -Expression  Runs JavaScript in the page and prints the value it returns.
                   external.Profile is chrome.webview.hostObjects.sync.external.Profile.
      -Method      Sends a raw DevTools command (e.g. Page.navigate) and prints the JSON reply.

.EXAMPLE
    .\Invoke-ProfileDevTools.ps1 -Expression 'chrome.webview.hostObjects.sync.external.Profile.FullVersion'

.EXAMPLE
    .\Invoke-ProfileDevTools.ps1 -Method Page.navigate -ParamsJson '{"url":"file:///C:/path/to/ProfileLauncher/bridge.html"}'
#>
[CmdletBinding(DefaultParameterSetName = 'Eval')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Eval', Position = 0)] [string]$Expression,
    [Parameter(Mandatory, ParameterSetName = 'Raw')] [string]$Method,
    [Parameter(ParameterSetName = 'Raw')] [string]$ParamsJson = '{}',
    [int]$Port = 9222,
    [int]$TimeoutSec = 60
)
$ErrorActionPreference = 'Stop'

try {
    $pages = (Invoke-WebRequest "http://127.0.0.1:$Port/json/list" -UseBasicParsing -TimeoutSec 5).Content | ConvertFrom-Json
} catch {
    throw "Nothing listening on DevTools port $Port. Start the client with Start-ProfileDebug.ps1 and run the OpenBridge macro in it."
}
$page = @($pages) | ForEach-Object { $_ } | Where-Object { $_.type -eq 'page' } | Select-Object -First 1
if (-not $page) { throw "No WebView2 page on port $Port. Run the OpenBridge macro in Profile first." }

if ($PSCmdlet.ParameterSetName -eq 'Eval') {
    $Method = 'Runtime.evaluate'
    $ParamsJson = @{ expression = $Expression; returnByValue = $true; awaitPromise = $true } | ConvertTo-Json -Compress
}

$ws = New-Object System.Net.WebSockets.ClientWebSocket
$cts = New-Object System.Threading.CancellationTokenSource ([TimeSpan]::FromSeconds($TimeoutSec))
try {
    $ws.ConnectAsync([Uri]$page.webSocketDebuggerUrl, $cts.Token).Wait()
    $msg = '{"id":1,"method":"' + $Method + '","params":' + $ParamsJson + '}'
    $bytes = [Text.Encoding]::UTF8.GetBytes($msg)
    $ws.SendAsync([ArraySegment[byte]]$bytes, 'Text', $true, $cts.Token).Wait()

    $buf = New-Object byte[] 1048576
    $reply = $null
    while (-not $reply) {
        $sb = New-Object Text.StringBuilder
        do {
            $r = $ws.ReceiveAsync([ArraySegment[byte]]$buf, $cts.Token).Result
            [void]$sb.Append([Text.Encoding]::UTF8.GetString($buf, 0, $r.Count))
        } while (-not $r.EndOfMessage)
        $txt = $sb.ToString()
        if ($txt -match '"id":1[,}]') { $reply = $txt }   # skip DevTools events
    }
} finally { $ws.Dispose(); $cts.Dispose() }

if ($PSCmdlet.ParameterSetName -eq 'Raw') { return $reply }

$res = $reply | ConvertFrom-Json
if ($res.error) { throw "DevTools error: $($res.error.message)" }
if ($res.result.exceptionDetails) { throw "JavaScript error: $($res.result.exceptionDetails.exception.description)" }
$res.result.result.value
