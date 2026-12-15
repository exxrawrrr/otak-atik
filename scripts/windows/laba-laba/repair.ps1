[CmdletBinding()]
param([switch]$AsJson)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
$paths = Get-LabaPaths
if (@(Get-ChildItem -LiteralPath $paths.Runtime -Directory -Filter 'update-*').Count) {
  & (Join-Path $PSScriptRoot 'recover-update.ps1') -AsJson | Out-Null
}
& (Join-Path $PSScriptRoot 'stop.ps1') -AsJson | Out-Null
$runtimeOnly = -not (Test-Path -LiteralPath (Join-Path $paths.Tunnel 'config.json'))
& (Join-Path $PSScriptRoot 'start.ps1') -RuntimeOnly:$runtimeOnly -NonInteractive -AsJson | Out-Null
[void](Wait-LabaRuntimeReady -Paths $paths)
& (Join-Path $PSScriptRoot 'status.ps1') -AsJson:$AsJson
