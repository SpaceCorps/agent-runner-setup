# Per-user cleanup: bundled apps, startup entries, suggestions, OneDrive.
param(
  [switch]$KeepOneDrive
)
$ErrorActionPreference = 'Continue'

$apps = Get-Content "$PSScriptRoot\..\apps-to-remove.txt" | Where-Object { $_ -and $_ -notmatch '^\s*#' }
foreach ($name in $apps) {
  $package = Get-AppxPackage -Name $name.Trim()
  if ($package) {
    try { $package | Remove-AppxPackage -ErrorAction Stop; "removed $name" }
    catch { "FAILED $name : $($_.Exception.Message.Split("`n")[0])" }
  }
}

# Ads, suggestions and silent app installs
$cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
foreach ($value in 'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled',
  'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled', 'SubscribedContent-310093Enabled',
  'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled') {
  Set-ItemProperty $cdm -Name $value -Value 0 -Type DWord -Force
}

# Startup entries. Edge can re-add its own while it is running, so close it first.
Stop-Process -Name msedge -Force -ErrorAction SilentlyContinue
$run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
(Get-Item $run).Property |
  Where-Object { $_ -like 'MicrosoftEdgeAutoLaunch*' -or (-not $KeepOneDrive -and $_ -eq 'OneDrive') } |
  ForEach-Object { Remove-ItemProperty $run -Name $_; "startup removed: $_" }

if (-not $KeepOneDrive) {
  # Files already in the OneDrive folder stay on disk.
  Stop-Process -Name OneDrive -Force -ErrorAction SilentlyContinue
  winget uninstall --id Microsoft.OneDrive --silent --accept-source-agreements | Select-Object -Last 1
}
