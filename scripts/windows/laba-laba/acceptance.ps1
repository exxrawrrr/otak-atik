[CmdletBinding()]
param([switch]$AsJson)
$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'common.ps1')
$statusRaw = & (Join-Path $PSScriptRoot 'status.ps1') -AsJson 2>$null
$statusCode = $LASTEXITCODE
$status = $null
try { $status = $statusRaw | ConvertFrom-Json } catch {}
$checks = @(
  [ordered]@{name='installed';ok=[bool]($status -and $status.installed)},
  [ordered]@{name='full_access';ok=[bool]($status -and $status.access_mode -eq 'full')},
  [ordered]@{name='runtime_inventory';ok=[bool]($status -and $status.tool_count -eq 64)},
  [ordered]@{name='runtime_process';ok=[bool]($status -and $status.runtime_running)},
  [ordered]@{name='tunnel_readiness';ok=[bool]($status -and $status.tunnel_running -and $status.tunnel_health_http -eq 200 -and $status.tunnel_ready_http -eq 200)}
)
$ok = $statusCode -eq 0 -and @($checks | Where-Object { -not $_.ok }).Count -eq 0
$result = [ordered]@{ok=$ok;product=$script:LabaProductName;checked_at=(Get-Date).ToUniversalTime().ToString('o');checks=$checks;status=$status}
if ($AsJson) { Write-LabaJson $result } else { $result | ConvertTo-Json -Depth 8 }
if (-not $ok) { exit 1 }
