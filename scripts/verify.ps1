# Read-only check of the settings. Safe to run at any time.
$ErrorActionPreference = 'SilentlyContinue'

function Show-Check($Label, $Ok) { '{0}  {1}' -f $(if ($Ok) { 'OK  ' } else { 'FAIL' }), $Label }

function Get-AcIndex($Sub, $Setting) {
  $line = powercfg /qh SCHEME_CURRENT $Sub $Setting | Select-String 'Current AC'
  if ($line) { [Convert]::ToInt32(($line.Line -split ':')[-1].Trim(), 16) }
}

$au = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
Show-Check 'Automatic Windows updates off' ($au.NoAutoUpdate -eq 1)
Show-Check 'Never sleeps' ((Get-AcIndex SUB_SLEEP STANDBYIDLE) -eq 0)
Show-Check 'Never hibernates' ((Get-AcIndex SUB_SLEEP HIBERNATEIDLE) -eq 0)
Show-Check 'Power button does nothing' ((Get-AcIndex SUB_BUTTONS PBUTTONACTION) -eq 0)
Show-Check 'Edge updater disabled' ((Get-Service edgeupdate).StartType -eq 'Disabled')

$apps = Get-Content "$PSScriptRoot\..\apps-to-remove.txt" | Where-Object { $_ -and $_ -notmatch '^\s*#' }
$left = @($apps | Where-Object { Get-AppxPackage -Name $_ })
Show-Check "Listed apps removed (left: $($left -join ', '))" ($left.Count -eq 0)

'Startup entries still present:'
Get-CimInstance Win32_StartupCommand | ForEach-Object { "  $($_.Name)" }
