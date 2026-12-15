[CmdletBinding()]
param([switch]$AsJson)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
$paths = Get-LabaPaths
$configPath = Join-Path $paths.Runtime 'config.json'
$installed = Test-Path -LiteralPath $configPath
$runtimeRunning = $false
$inventory = $null
if ($installed) {
  $config = Get-Content -Raw -LiteralPath $configPath | ConvertFrom-Json
  . (Join-Path $paths.Runtime 'app\port-ownership.ps1')
  $runtimeRunning = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction Stop | Where-Object { Test-InstanceSupervisorProcess $_ (Join-Path $paths.Runtime 'supervisor.ps1') }).Count -eq 1
  $verify = Join-Path $paths.Runtime 'app\verify_inventory.py'
  $auth = Join-Path $paths.Runtime 'auth.key'
  if ((Test-Path $verify) -and (Test-Path $auth) -and (Test-Path $config.pythonExe)) {
$previousErrorAction = $ErrorActionPreference
try {
  $ErrorActionPreference = 'Continue'
  $raw = & $config.pythonExe $verify --url "http://127.0.0.1:$script:LabaGatewayPort/mcp" --auth-file $auth --expected 64 --timeout 12 2>$null | Select-Object -Last 1
  $inventoryExit = $LASTEXITCODE
} finally { $ErrorActionPreference = $previousErrorAction }
    if ($inventoryExit -eq 0) { try { $inventory = $raw | ConvertFrom-Json } catch {} }
  }
}
$tunnelConfig = Join-Path $paths.Tunnel 'config.json'
$tunnelRunning = $false
$health = $null
$ready = $null
if (Test-Path $tunnelConfig) {
  $tc = Get-Content -Raw $tunnelConfig | ConvertFrom-Json
  $expectedExe = [IO.Path]::GetFullPath([string]$tc.tunnel_client_path)
  $owned = @(Get-LabaProcess -CommandFragment ([string]$tc.profile_dir) -Name 'tunnel-client.exe' | Where-Object { [string]$_.ExecutablePath -ieq $expectedExe -and [string]$_.CommandLine -match [regex]::Escape([string]$tc.profile_name) })
  $tunnelRunning = $owned.Count -gt 0
  $h = [uri]$tc.health_url; $r = [uri]$tc.ready_url
  if ($tunnelRunning -and $h.Host -eq '127.0.0.1' -and $r.Host -eq '127.0.0.1' -and $h.Port -eq $r.Port) {
    $listeners = @(Get-NetTCPConnection -LocalPort $h.Port -State Listen -ErrorAction SilentlyContinue)
    if ($listeners.Count -and -not @($listeners | Where-Object { $_.LocalAddress -ne '127.0.0.1' -or $_.OwningProcess -notin $owned.ProcessId }).Count) {
      try { $health = (Invoke-WebRequest $tc.health_url -UseBasicParsing -TimeoutSec 2).StatusCode } catch {}
      try { $ready = (Invoke-WebRequest $tc.ready_url -UseBasicParsing -TimeoutSec 2).StatusCode } catch {}
    }
  }
}
$result = [ordered]@{
  ok = [bool]($installed -and $runtimeRunning -and $inventory -and $inventory.inventory_match)
  product = $script:LabaProductName
  installed = $installed
  access_mode = if ($installed) { [string]$config.accessMode } else { $null }
  runtime_running = $runtimeRunning
  tool_count = if ($inventory) { [int]$inventory.count } else { 0 }
  tunnel_configured = Test-Path $tunnelConfig
  tunnel_running = $tunnelRunning
  tunnel_health_http = $health
  tunnel_ready_http = $ready
}
if ($AsJson) { Write-LabaJson $result } else { $result | Format-List }
if (-not $result.ok) { exit 1 }
