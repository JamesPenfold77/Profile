<#
.SYNOPSIS
    Start a Profile client with WebView2 DevTools debugging enabled.

.DESCRIPTION
    Looks up the environment in the launcher's environments.json and starts Profile.exe
    with the same -endpoint args as the launcher. WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS is
    set for this process only, so other apps using WebView2 are not affected.
    Local environments only (Server = "Local").

    Paths are worked out, not hard-coded:
      - environments.json : -LauncherPath, else this script's folder.
      - App root          : -AppPath, else AppPath in the launcher's settings.json,
                            else the parent of the launcher folder.

    After starting: log in, then run the OpenBridge macro.

.EXAMPLE
    .\Start-ProfileDebug.ps1 -Id demonz
#>
param(
    [Parameter(Mandatory)] [string]$Id,
    [int]$Port = 9222,
    [string]$LauncherPath,
    [string]$AppPath
)
$ErrorActionPreference = 'Stop'
$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $LauncherPath) { $LauncherPath = $ScriptDir }

$envFile = Join-Path $LauncherPath 'environments.json'
if (-not (Test-Path $envFile)) { throw "environments.json not found in $LauncherPath. Pass -LauncherPath <your ProfileLauncher folder>." }

if (-not $AppPath) {
    $settingsFile = Join-Path $LauncherPath 'settings.json'
    if (Test-Path $settingsFile) {
        try { $AppPath = (Get-Content $settingsFile -Raw | ConvertFrom-Json).AppPath } catch {}
    }
    if (-not $AppPath) { $AppPath = Split-Path -Parent (Resolve-Path $LauncherPath) }
}

$envs = Get-Content $envFile -Raw | ConvertFrom-Json
$target = @($envs) | ForEach-Object { $_ } | Where-Object { $_.Id -eq $Id -and $_.Server -eq 'Local' } | Select-Object -First 1
if (-not $target) { throw "No local environment with Id '$Id' in $envFile." }

$listening = Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue
if ($listening) { throw "Port $Port is already in use (PID $($listening[0].OwningProcess)). Close that client or pass -Port." }

$exe = Join-Path (Join-Path $AppPath $target.Folder) 'Profile.exe'
if (-not (Test-Path $exe)) { throw "Not found: $exe. Pass -AppPath <folder that contains the instance folders>." }

$psi = New-Object System.Diagnostics.ProcessStartInfo -ArgumentList $exe, "-endpoint=$($target.EndpointArgs)"
$psi.UseShellExecute = $false
$psi.WorkingDirectory = Split-Path $exe
$psi.EnvironmentVariables['WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS'] = "--remote-debugging-port=$Port"
$p = [System.Diagnostics.Process]::Start($psi)
"Started $Id ($exe) as PID $($p.Id). DevTools port $Port opens once a WebView2 page is shown."
