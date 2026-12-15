[CmdletBinding()]
param([switch]$AsJson, [object]$LifecycleLock)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'transaction.ps1')
$paths=Get-LabaPaths
if (-not (Test-LabaOwnedRoot $paths.Root)) { throw 'Unverified product root.' }
Assert-LabaNoReparseTree $paths.Root
$ownsLifecycleLock = $null -eq $LifecycleLock
$lock = if ($ownsLifecycleLock) { Enter-LabaLifecycleLock $paths } else { $LifecycleLock }
try {
  $transactions=@(Get-ChildItem -LiteralPath $paths.Runtime -Directory -Filter 'update-*')
  if ($transactions.Count -gt 1) { throw 'Multiple pending transactions require review.' }
  if (-not $transactions.Count) { $result=[ordered]@{ok=$true;recovered=$false;remaining=0} }
  else {
    $txn=$transactions[0].FullName
    $j=Read-LabaTransaction $txn $paths
    if ($j.phase -in @('preparing','prepared','committed')) {
      # No runtime mutation in preparation; committed state has already passed readiness.
      if ($j.phase -ne 'committed') { Assert-LabaPreviousSource $paths $j }
      Remove-Item -LiteralPath $txn -Recurse -Force
    } else {
      $app=Join-Path $paths.Runtime 'app'
      $oldApp=Join-Path $txn 'previous-app'
      $rejected=Join-Path $txn 'rejected-app'
      $oldSupervisor=Join-Path $txn 'previous-supervisor.ps1'
      $oldCommands=Join-Path $txn 'previous-commands'
      if (-not (Test-Path -LiteralPath $oldSupervisor)) { throw 'Missing previous supervisor backup.' }
      if ($j.phase -eq 'restored' -and -not (Test-Path -LiteralPath $oldApp)) {
        Assert-LabaPreviousSource $paths $j
        if ($j.wasStopped) { & (Join-Path $PSScriptRoot 'stop.ps1') -AsJson -LifecycleLock $lock | Out-Null }
        else {
          & (Join-Path $PSScriptRoot 'start.ps1') -LifecycleTransaction $j.id -RuntimeOnly:([bool]$j.runtimeOnly) -NonInteractive -AsJson -LifecycleLock $lock | Out-Null
          [void](Wait-LabaRuntimeReady -Paths $paths -TimeoutSeconds 90)
        }
      } else {
      # Stop before any rename. If interrupted between renames, the marker and
      # free ports must still be present; ownership preflight uses cached source.
      & (Join-Path $PSScriptRoot 'stop.ps1') -AsJson -LifecycleLock $lock | Out-Null
      if (Test-Path -LiteralPath $oldApp) {
        if (Test-Path -LiteralPath $app) {
          if (Test-Path -LiteralPath $rejected) { throw 'Ambiguous recovery source; retained.' }
          Move-Item -LiteralPath $app -Destination $rejected
        }
        Move-Item -LiteralPath $oldApp -Destination $app
      }
      Copy-Item -LiteralPath $oldSupervisor -Destination (Join-Path $paths.Runtime 'supervisor.ps1') -Force
      Assert-LabaPreviousSource $paths $j
      if ($j.hadCommands) {
        if (-not (Test-Path -LiteralPath $oldCommands)) { throw 'Missing commands backup.' }
        New-Item -ItemType Directory -Path $paths.Commands -Force | Out-Null
        Copy-Item -Path (Join-Path $oldCommands '*') -Destination $paths.Commands -Recurse -Force
      }
      $j.phase='restored'
      Write-LabaTransaction $txn $j
      if (-not $j.wasStopped) {
        & (Join-Path $PSScriptRoot 'start.ps1') -LifecycleTransaction $j.id -RuntimeOnly:([bool]$j.runtimeOnly) -NonInteractive -AsJson -LifecycleLock $lock | Out-Null
        [void](Wait-LabaRuntimeReady -Paths $paths -TimeoutSeconds 90)
      }
      }
      # Verification is performed before cleanup; a crash here is resumable.
      Assert-LabaPreviousSource $paths $j
      Remove-Item -LiteralPath $txn -Recurse -Force
    }
    $result=[ordered]@{ok=$true;recovered=$true;remaining=0;previous_stop_state_preserved=[bool]$j.wasStopped}
  }
} finally { if ($ownsLifecycleLock) { $lock.Dispose() } }
if ($AsJson) { Write-LabaJson $result } else { $result | Format-List }
