#Requires -RunAsAdministrator
# Machine settings: no automatic updates, no sleep, fewer background programs.
$ErrorActionPreference = 'Continue'
Start-Transcript -Path "$env:TEMP\windows-node-setup.log" -Force

# Windows creates at most one restore point per 24 hours by default.
Enable-ComputerRestore -Drive "$env:SystemDrive\"
Checkpoint-Computer -Description 'Before windows-node-setup' -RestorePointType MODIFY_SETTINGS

function Set-Dword($Path, $Name, $Value) {
  if (-not (Test-Path $Path)) { New-Item $Path -Force | Out-Null }
  New-ItemProperty $Path -Name $Name -Value $Value -PropertyType DWord -Force | Out-Null
  "set $Path $Name=$Value"
}

# Updates happen only when started by hand
$wu = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
Set-Dword "$wu\AU" NoAutoUpdate 1
Set-Dword "$wu\AU" NoAutoRebootWithLoggedOnUsers 1
Set-Dword $wu ExcludeWUDriversInQualityUpdate 1
Set-Dword 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore' AutoDownload 2
Set-Dword 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' SearchOrderConfig 0
foreach ($service in 'edgeupdate', 'edgeupdatem') {
  Stop-Service $service -Force -ErrorAction SilentlyContinue
  Set-Service $service -StartupType Disabled
}
Get-ScheduledTask -TaskName 'MicrosoftEdgeUpdate*' -ErrorAction SilentlyContinue | Disable-ScheduledTask | Out-Null

# Widgets, Edge background mode, vendor auto-launchers (skipped if not present)
Set-Dword 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' AllowNewsAndInterests 0
Set-Dword 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' StartupBoostEnabled 0
Set-Dword 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' BackgroundModeEnabled 0
Get-ScheduledTask -TaskName 'AMDInstallLauncher', 'StartDVR' -ErrorAction SilentlyContinue | Disable-ScheduledTask | Out-Null
Remove-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -Name 'Logitech Download Assistant' -ErrorAction SilentlyContinue

# Power: never sleep or hibernate, power and sleep buttons do nothing
powercfg /setactive SCHEME_MIN
foreach ($setting in 'standby-timeout-ac', 'hibernate-timeout-ac', 'disk-timeout-ac') { powercfg /change $setting 0 }
powercfg /change monitor-timeout-ac 10
powercfg /hibernate off
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS PBUTTONACTION 0
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS SBUTTONACTION 0
powercfg /setactive SCHEME_CURRENT

# Remove the preinstalled copies so new accounts do not get the apps back
$apps = Get-Content "$PSScriptRoot\..\apps-to-remove.txt" | Where-Object { $_ -and $_ -notmatch '^\s*#' }
try {
  Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { $apps -contains $_.DisplayName } |
    ForEach-Object {
      Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction Stop | Out-Null
      "deprovisioned $($_.DisplayName)"
    }
}
catch { "SKIPPED removing preinstalled copies: $($_.Exception.Message)" }

Stop-Transcript
