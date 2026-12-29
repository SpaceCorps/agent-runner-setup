# ERASES a USB stick and writes an installer ISO to it. Run in an administrator PowerShell.
param(
  [Parameter(Mandatory)][string]$Iso,
  [Parameter(Mandatory)][int]$DiskNumber
)
$ErrorActionPreference = 'Stop'
$path = (Resolve-Path $Iso).Path
$disk = Get-Disk -Number $DiskNumber
if ($disk.BusType -ne 'USB' -or $disk.IsBoot -or $disk.IsSystem) { throw "Disk $DiskNumber is not a USB stick." }
"Disk $DiskNumber : $($disk.FriendlyName), $([math]::Round($disk.Size / 1GB, 1)) GB"
if ((Read-Host 'Everything on it will be erased. Type ERASE to go on') -cne 'ERASE') { throw 'Stopped.' }
Clear-Disk -Number $DiskNumber -RemoveData -RemoveOEM -Confirm:$false

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class Raw {
  [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
  public static extern SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
}
'@
$handle = [Raw]::CreateFile("\\.\PhysicalDrive$DiskNumber", [uint32]3221225472, 3, [IntPtr]::Zero, 3, 0, [IntPtr]::Zero)
if ($handle.IsInvalid) { throw "Cannot open the stick: error $([Runtime.InteropServices.Marshal]::GetLastWin32Error())" }
$device = New-Object IO.FileStream($handle, [IO.FileAccess]::ReadWrite, 4096)
$source = [IO.File]::OpenRead($path)
$chunk = 4MB
$head = 1MB
$buffer = New-Object byte[] $chunk

'Writing...'
# The first MB (the partition table) goes last, so Windows does not mount the stick halfway.
$source.Position = $head
$device.Position = $head
while (($read = $source.Read($buffer, 0, $chunk)) -gt 0) {
  $size = [int]([math]::Ceiling($read / 4096) * 4096)
  if ($size -gt $read) { [Array]::Clear($buffer, $read, $size - $read) }
  $device.Write($buffer, 0, $size)
}
$first = New-Object byte[] $head
$source.Position = 0
[void]$source.Read($first, 0, $head)
$device.Position = 0
$device.Write($first, 0, $head)
$device.Flush()

'Verifying...'
$sha = [Security.Cryptography.SHA256]::Create()
$device.Position = 0
$left = $source.Length
while ($left -gt 0) {
  $want = [int][math]::Min([long]$chunk, [long]$left)
  $ask = [int]([math]::Ceiling($want / 4096) * 4096)
  $got = 0
  while ($got -lt $ask) {
    $n = $device.Read($buffer, $got, $ask - $got)
    if ($n -le 0) { throw 'Short read from the stick.' }
    $got += $n
  }
  [void]$sha.TransformBlock($buffer, 0, $want, $buffer, 0)
  $left -= $want
}
[void]$sha.TransformFinalBlock($buffer, 0, 0)
$written = ($sha.Hash | ForEach-Object { $_.ToString('x2') }) -join ''
$source.Close()
$device.Close()
if ($written -ne (Get-FileHash $path -Algorithm SHA256).Hash.ToLower()) { throw 'The stick does not match the ISO.' }
'Done: the stick matches the ISO.'
