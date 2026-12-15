[CmdletBinding()]
param([string]$RuntimeSourceRoot = '', [switch]$AsJson, [ValidateRange(5,120)][int]$ReadinessTimeoutSeconds=90)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'transaction.ps1')
$paths=Get-LabaPaths
$source=Get-LabaRuntimeSource -ExplicitPath $RuntimeSourceRoot
if (-not (Test-LabaOwnedRoot $paths.Root)) { throw 'Unverified product root.' }
Assert-LabaNoReparseTree $paths.Root
Assert-LabaNoReparseTree $source
Assert-LabaProductPorts -Paths $paths -RuntimeSourceRoot $source
Assert-LabaOwnedTasks -Paths $paths
$app=Join-Path $paths.Runtime 'app'
$supervisor=Join-Path $paths.Runtime 'supervisor.ps1'
$auth=Join-Path $paths.Runtime 'auth.key'
$marker=Join-Path $paths.Runtime 'disabled.flag'
foreach ($required in @($app,$supervisor,$auth,(Join-Path $paths.Runtime 'config.json'),(Join-Path $app 'task-host.py'))) {
  if (-not (Test-Path -LiteralPath $required)) { throw 'Update requires an installed RC.7-or-newer runtime.' }
}
foreach ($relative in @('supervisor.ps1','task-host.py','port-ownership.ps1','verify_inventory.py','requirements.txt','MCP_GATEWAY\gateway.py')) {
  if (-not (Test-Path -LiteralPath (Join-Path $source $relative) -PathType Leaf)) { throw ('Incomplete update source: '+$relative) }
}
if ((Get-FileHash (Join-Path $app 'requirements.txt')).Hash -ne (Get-FileHash (Join-Path $source 'requirements.txt')).Hash) { throw 'Dependency-changing updates require a separately validated migration.' }
$lock=Enter-LabaLifecycleLock $paths
$reason=$null
$txn=$null
try {
  if (@(Get-ChildItem -LiteralPath $paths.Runtime -Directory -Filter 'update-*').Count) { throw 'A previous interrupted update transaction requires recovery before another update.' }
  $id='update-'+[guid]::NewGuid().ToString('N')
  $txn=Join-Path $paths.Runtime $id
  $stage=Join-Path $txn 'stage'
  $oldApp=Join-Path $txn 'previous-app'
  $j=[pscustomobject]@{schema=1;id=$id;root=$paths.Runtime;phase='preparing';wasStopped=(Test-Path $marker);runtimeOnly=(-not (Test-Path (Join-Path $paths.Tunnel 'config.json')));hadCommands=(Test-Path $paths.Commands);authHash=(Get-FileHash -LiteralPath $auth).Hash;supervisorHash=(Get-FileHash -LiteralPath $supervisor).Hash;gatewayHash=(Get-FileHash -LiteralPath (Join-Path $app 'MCP_GATEWAY\gateway.py')).Hash}
  New-Item -ItemType Directory -Path $txn | Out-Null
  Write-LabaTransaction $txn $j
  New-Item -ItemType Directory -Path $stage | Out-Null
  Copy-Item -Path (Join-Path $source '*') -Destination $stage -Recurse -Force
  Copy-Item -LiteralPath (Join-Path $app 'FAST_LOCAL_ENGINE\config.json') -Destination (Join-Path $stage 'FAST_LOCAL_ENGINE\config.json') -Force
  Copy-Item -LiteralPath $supervisor -Destination (Join-Path $txn 'previous-supervisor.ps1')
  if ($j.hadCommands) { Copy-Item -LiteralPath $paths.Commands -Destination (Join-Path $txn 'previous-commands') -Recurse }
  $j.phase='prepared';Write-LabaTransaction $txn $j
  $j.phase='mutating';Write-LabaTransaction $txn $j
  & (Join-Path $PSScriptRoot 'stop.ps1') -AsJson -LifecycleLock $lock | Out-Null
  Move-Item -LiteralPath $app -Destination $oldApp
  Move-Item -LiteralPath $stage -Destination $app
  Copy-Item -LiteralPath (Join-Path $app 'supervisor.ps1') -Destination $supervisor -Force
  & (Join-Path $PSScriptRoot 'start.ps1') -LifecycleTransaction $id -RuntimeOnly -NonInteractive -AsJson -LifecycleLock $lock | Out-Null
  [void](Wait-LabaRuntimeReady -Paths $paths -TimeoutSeconds $ReadinessTimeoutSeconds)
  if ((Get-FileHash -LiteralPath $auth).Hash -ne $j.authHash) { throw 'Credential changed during update.' }
  if ($j.wasStopped) { & (Join-Path $PSScriptRoot 'stop.ps1') -AsJson -LifecycleLock $lock | Out-Null }
  elseif (-not $j.runtimeOnly) { & (Join-Path $PSScriptRoot 'start.ps1') -LifecycleTransaction $id -NonInteractive -AsJson -LifecycleLock $lock | Out-Null }
  New-Item -ItemType Directory -Path $paths.Commands -Force | Out-Null
  if ([IO.Path]::GetFullPath($PSScriptRoot) -ine [IO.Path]::GetFullPath($paths.Commands)) {
    Copy-Item -Path (Join-Path $PSScriptRoot '*.ps1') -Destination $paths.Commands -Force
  }
  $j.phase='committed';Write-LabaTransaction $txn $j
  Remove-Item -LiteralPath $txn -Recurse -Force
} catch {
  # Never carry the ErrorRecord into a nested recovery pipeline.
  $reason=[string]$_.Exception.Message
} finally { $lock.Dispose() }
if ($reason) {
  if (-not $txn -or -not (Test-Path -LiteralPath (Join-Path $txn 'journal.json'))) { throw $reason }
  # Recovery in a fresh PowerShell process, after the original catch unwinds.
  $recovery=Join-Path $PSScriptRoot 'recover-update.ps1'
  $proc=Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -ArgumentList @('-NoProfile','-NonInteractive','-File',('"' + $recovery + '"'),'-AsJson') -RedirectStandardOutput (Join-Path $paths.Runtime 'recovery-output.log') -RedirectStandardError (Join-Path $paths.Runtime 'recovery-error.log') -Wait -PassThru
  if ($proc.ExitCode -ne 0 -or (Test-Path -LiteralPath $txn)) { throw ('Update failed; recovery incomplete. Journal retained: '+$txn) }
  throw ('Update failed: '+$reason+'; rollback_verified=True')
}
$result=[ordered]@{ok=$true;product=$script:LabaProductName;updated=$true;credential_rotated=$false;previous_stop_state_preserved=[bool]$j.wasStopped}
if ($AsJson) { Write-LabaJson $result } else { Write-Host 'LABA-LABA Desktop update verified; local credential preserved.' }
