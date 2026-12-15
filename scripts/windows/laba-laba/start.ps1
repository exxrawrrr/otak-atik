[CmdletBinding()]
param([switch]$RuntimeOnly, [switch]$NonInteractive, [switch]$AsJson, [switch]$Automatic, [string]$LifecycleTransaction = "", [object]$LifecycleLock)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'transaction.ps1')
$paths = Get-LabaPaths
$runtimeConfig = Join-Path $paths.Runtime 'config.json'
if (-not (Test-Path -LiteralPath $runtimeConfig)) { throw 'LABA-LABA is not installed. Run setup.ps1 first.' }

Assert-LabaProductPorts -Paths $paths
Assert-LabaOwnedTasks -Paths $paths
$pending=@(Get-ChildItem -LiteralPath $paths.Runtime -Directory -Filter 'update-*')
if ($pending.Count -and ($pending.Count -ne 1 -or $pending[0].Name -cne $LifecycleTransaction)) {
  if ($Automatic) { if ($AsJson) { Write-LabaJson ([ordered]@{ok=$false;runtime='update_recovery_required'}) }; exit 0 }
  throw 'Interrupted update requires recover-update.ps1 or REPAIR before START.'
}
# An explicit START resumes a previously stopped instance.
$marker = Join-Path $paths.Runtime 'disabled.flag'
if ($Automatic -and (Test-Path -LiteralPath $marker)) {
  if ($AsJson) { Write-LabaJson ([ordered]@{ok=$true;product=$script:LabaProductName;runtime='stopped_by_user';tunnel='skipped'}) }
  exit 0
}
$ownsLifecycleLock = $null -eq $LifecycleLock
if ($ownsLifecycleLock) { $LifecycleLock = Enter-LabaLifecycleLock $paths }
try {
if (-not $Automatic) { Remove-Item -LiteralPath $marker -ErrorAction SilentlyContinue }
$supervisor = Join-Path $paths.Runtime 'supervisor.ps1'
. (Join-Path $paths.Runtime 'app\port-ownership.ps1')
$runtimeProcesses = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { Test-InstanceSupervisorProcess -Process $_ -ExpectedPath $supervisor })
if ($runtimeProcesses.Count -eq 0) {
  $task = Get-ScheduledTask -TaskName $script:LabaRuntimeTask -ErrorAction SilentlyContinue
  if ($task) { if (-not (Test-InstanceRuntimeTask -Task $task -InstallRoot $paths.Runtime)) { throw 'Runtime task belongs to another installation.' }; Start-ScheduledTask -TaskName $script:LabaRuntimeTask } else {
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + $supervisor + '"'))
  }
}

$tunnelStatus = 'skipped'
if (-not $RuntimeOnly) {
  $runTunnel = Resolve-LabaWindowsScript -RelativePath 'remote-growth-native\run-tunnel.ps1'
  try {
    & $runTunnel -LocalRoot $paths.Tunnel -Detached -NonInteractive:$NonInteractive | Out-Null
    $tunnelStatus = 'running'
  } catch {
    if ($NonInteractive) { throw }
    throw
  }
}

$result = [ordered]@{ok=$true;product=$script:LabaProductName;runtime='starting_or_running';tunnel=$tunnelStatus}
if ($AsJson) { Write-LabaJson $result } else { Write-Host 'LABA-LABA Desktop is starting/running.' -ForegroundColor Green }
} finally { if ($ownsLifecycleLock) { $LifecycleLock.Dispose() } }
