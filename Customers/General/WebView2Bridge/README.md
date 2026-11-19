# Profile WebView2 bridge kit

Lets a script or Claude Code call `external.Profile` in a local Profile client, through the
client's own WebView2 browser and its DevTools port. Local instances and demo databases only.

| File | Purpose |
|---|---|
| `Install-ProfileBridge.ps1` | Copies the files below into your ProfileLauncher folder and writes your macro |
| `Start-ProfileDebug.ps1` | Starts a Profile client with the DevTools port on, for that process only |
| `Invoke-ProfileDevTools.ps1` | Runs JavaScript in the bridge page and prints the result |
| `bridge.html` | Landing page Profile opens in WebView2. Shows whether `external.Profile` is reachable |
| `OpenBridge.macro.txt` | Macro template. The installer writes a copy with your `bridge.html` URL filled in |
| `CLAUDE.md.template` | Rules for Claude Code. Copy it to your Profile app root as `CLAUDE.md` |
| `settings.json.example` | Claude Code permissions. Copy it to `<app root>\.claude\settings.json` |

## Install

```powershell
.\Install-ProfileBridge.ps1 -LauncherPath '<your ProfileLauncher folder>'
```

## Each session

1. `.\Start-ProfileDebug.ps1 -Id <local launcher Id>` (run it from your ProfileLauncher folder)
2. Log in.
3. Run `OpenBridge.macro.txt` in that client. The page should say "Connected".
4. Make your calls with `Invoke-ProfileDevTools.ps1`, or ask Claude Code.
