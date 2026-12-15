[CmdletBinding()]
param([switch]$AsJson)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'transaction.ps1')
$paths = Get-LabaPaths
$lock = Enter-LabaLifecycleLock $paths
try {
if (@(Get-ChildItem -LiteralPath $paths.Runtime -Directory -Filter 'update-*').Count) {
  & (Join-Path $PSScriptRoot 'recover-update.ps1') -AsJson -LifecycleLock $lock | Out-Null
}
& (Join-Path $PSScriptRoot 'stop.ps1') -AsJson -LifecycleLock $lock | Out-Null
$runtimeOnly = -not (Test-Path -LiteralPath (Join-Path $paths.Tunnel 'config.json'))
& (Join-Path $PSScriptRoot 'start.ps1') -RuntimeOnly:$runtimeOnly -NonInteractive -AsJson -LifecycleLock $lock | Out-Null
[void](Wait-LabaRuntimeReady -Paths $paths)
& (Join-Path $PSScriptRoot 'status.ps1') -AsJson:$AsJson
} finally { $lock.Dispose() }
