<#
.SYNOPSIS
  Turns a fresh Windows 11 Pro PC into a clean, always-on build machine.
.DESCRIPTION
  Run from a normal (not elevated) PowerShell, signed in as the account that will use the PC.
  It cleans up that account first, then asks for administrator rights (UAC) for the machine settings.
#>
param(
  [switch]$KeepOneDrive
)
$ErrorActionPreference = 'Stop'

$identity = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if ($identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  Write-Warning 'Running elevated. Per-user cleanup applies to THIS account.'
}

& "$PSScriptRoot\scripts\cleanup-user.ps1" -KeepOneDrive:$KeepOneDrive

Write-Host 'Requesting administrator rights for the machine settings...'
$admin = "`"$PSScriptRoot\scripts\lockdown-admin.ps1`""
Start-Process powershell -Verb RunAs -Wait -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $admin

& "$PSScriptRoot\scripts\verify.ps1"
