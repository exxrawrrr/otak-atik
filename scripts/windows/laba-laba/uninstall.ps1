[CmdletBinding(SupportsShouldProcess)]
param([switch]$KeepConfiguration, [switch]$NonInteractive, [switch]$AsJson)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'transaction.ps1')
$paths = Get-LabaPaths
if (-not (Test-LabaOwnedRoot -Path $paths.Root)) { throw "Refusing unexpected uninstall root: $($paths.Root)" }
Assert-LabaNoReparseTree -Path $paths.Root
if (-not $NonInteractive) {
  $answer = Read-Host 'Type UNINSTALL LABA-LABA to remove its tasks, processes, and local runtime'
  if ($answer -cne 'UNINSTALL LABA-LABA') { throw 'Uninstall cancelled; no files were removed.' }
}
$removed = $false
if ($PSCmdlet.ShouldProcess($paths.Root, 'Stop LABA-LABA, unregister its two Scheduled Tasks, and remove product-owned files')) {
  $lock = Enter-LabaLifecycleLock $paths
  try {
  & (Join-Path $PSScriptRoot 'stop.ps1') -AsJson -LifecycleLock $lock | Out-Null
  Assert-LabaOwnedTasks -Paths $paths
  foreach ($taskName in @($script:LabaRuntimeTask,$script:LabaTunnelTask)) {
    if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {
      Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
    }
  }
  if ($KeepConfiguration) {
    # Keep local bearer with tunnel references; reinstall uses the same credential.
    if (Test-Path -LiteralPath $paths.Runtime) {
      foreach ($item in @(Get-ChildItem -LiteralPath $paths.Runtime -Force | Where-Object Name -ne 'auth.key')) {
        Remove-Item -LiteralPath $item.FullName -Recurse -Force
      }
    }
    foreach ($target in @($paths.Commands,$paths.Logs)) {
      if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
    }
  } elseif (Test-Path -LiteralPath $paths.Root) {
    Remove-Item -LiteralPath $paths.Root -Recurse -Force
  }
  $removed = $true
  } finally { $lock.Dispose() }
}
$result = [ordered]@{ok=$true;product=$script:LabaProductName;removed=$removed;configuration_kept=[bool]$KeepConfiguration}
if ($AsJson) { Write-LabaJson $result } elseif ($removed) { Write-Host 'LABA-LABA Desktop was removed.' -ForegroundColor Green } else { Write-Host 'No files removed.' }
