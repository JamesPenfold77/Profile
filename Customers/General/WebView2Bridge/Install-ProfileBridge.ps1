<#
.SYNOPSIS
    Install the WebView2 bridge into your ProfileLauncher folder.

.DESCRIPTION
    Copies Start-ProfileDebug.ps1, Invoke-ProfileDevTools.ps1 and bridge.html into the
    folder that holds your launcher's environments.json, then writes OpenBridge.macro.txt
    there with the file:/// URL of your bridge.html filled in. Paste that macro into Profile.

    Nothing outside -LauncherPath is changed. Re-run to update the files.

.EXAMPLE
    .\Install-ProfileBridge.ps1 -LauncherPath 'D:\Profile\ProfileLauncher'
#>
param(
    [Parameter(Mandatory)] [string]$LauncherPath
)
$ErrorActionPreference = 'Stop'
$KitDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }

$LauncherPath = (Resolve-Path $LauncherPath).Path
if (-not (Test-Path (Join-Path $LauncherPath 'environments.json'))) {
    throw "No environments.json in $LauncherPath. Point -LauncherPath at your ProfileLauncher folder."
}

foreach ($f in 'Start-ProfileDebug.ps1', 'Invoke-ProfileDevTools.ps1', 'bridge.html') {
    Copy-Item (Join-Path $KitDir $f) (Join-Path $LauncherPath $f) -Force
    "Copied $f"
}

$bridgeUrl = 'file:///' + ((Join-Path $LauncherPath 'bridge.html') -replace '\\', '/')
$macro = (Get-Content (Join-Path $KitDir 'OpenBridge.macro.txt') -Raw).Replace('{{BRIDGE_URL}}', $bridgeUrl)
$macroPath = Join-Path $LauncherPath 'OpenBridge.macro.txt'
Set-Content -Path $macroPath -Value $macro -Encoding UTF8
"Wrote $macroPath"
""
"Bridge URL: $bridgeUrl"
"Next: .\Start-ProfileDebug.ps1 -Id <local launcher Id>, log in, then run OpenBridge.macro.txt in Profile."
