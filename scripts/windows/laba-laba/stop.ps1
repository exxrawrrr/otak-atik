[CmdletBinding()]
param([switch]$AsJson, [object]$LifecycleLock)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'transaction.ps1')
$paths = Get-LabaPaths
$ownsLifecycleLock = $null -eq $LifecycleLock
if ($ownsLifecycleLock) { $LifecycleLock = Enter-LabaLifecycleLock $paths }
try {
Assert-LabaProductPorts -Paths $paths
Assert-LabaOwnedTasks -Paths $paths
$helper = Join-Path $paths.Runtime 'app\port-ownership.ps1'
if (-not (Test-Path -LiteralPath $helper)) { $helper = Join-Path (Get-LabaRuntimeSource) 'port-ownership.ps1' }
. $helper
if (Test-Path -LiteralPath $paths.Runtime) { New-Item -ItemType File -Path (Join-Path $paths.Runtime 'disabled.flag') -Force | Out-Null }
foreach ($taskName in @($script:LabaRuntimeTask,$script:LabaTunnelTask)) {
  $task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
  if ($task -and $task.State -eq 'Running') { Stop-ScheduledTask -TaskName $taskName }
}
$supervisor = Join-Path $paths.Runtime 'supervisor.ps1'
$upstream = Join-Path $paths.Runtime '.venv\Scripts\windows-mcp.exe'
$gateway = Join-Path $paths.Runtime 'app\MCP_GATEWAY\gateway.py'
$tunnel = Join-Path $paths.Tunnel 'bin\tunnel-client.exe'
function Test-Own($pr) {
  return ((Test-InstanceSupervisorProcess $pr $supervisor) -or
    ($pr.Name -in @('python.exe','windows-mcp.exe') -and ((Test-InstanceProcessPath $pr $upstream) -or (Test-InstanceProcessPath $pr $gateway))) -or
    ($pr.Name -eq 'tunnel-client.exe' -and [string]$pr.ExecutablePath -ieq $tunnel))
}
$stopped = @()
foreach ($pr in @(Get-CimInstance Win32_Process | Where-Object { Test-Own $_ })) {
  $current = Get-CimInstance Win32_Process -Filter ('ProcessId=' + $pr.ProcessId) -ErrorAction SilentlyContinue
  if ($current -and $current.CreationDate -eq $pr.CreationDate -and (Test-Own $current)) {
    Stop-Process -Id $current.ProcessId -Force -ErrorAction Stop
    $stopped += $current.ProcessId
  }
}
Start-Sleep -Milliseconds 800
if (@(Get-NetTCPConnection -State Listen | Where-Object LocalPort -in @($script:LabaGatewayPort,$script:LabaUpstreamPort,$script:LabaHealthPort)).Count) { throw 'Product ports still occupied; stop incomplete.' }
$result = [ordered]@{ok=$true;product=$script:LabaProductName;stopped_process_ids=$stopped}
if ($AsJson) { Write-LabaJson $result } else { Write-Host 'LABA-LABA Desktop stopped.' }
} finally { if ($ownsLifecycleLock) { $LifecycleLock.Dispose() } }
