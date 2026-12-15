[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

$InstallRoot = $PSScriptRoot
. (Join-Path $InstallRoot 'app\port-ownership.ps1')
$ConfigPath = Join-Path $InstallRoot "config.json"
$AuthFile = Join-Path $InstallRoot "auth.key"
$LogRoot = Join-Path $InstallRoot "logs"
$SupervisorLog = Join-Path $LogRoot "supervisor.log"
$UpstreamOut = Join-Path $LogRoot "windows-mcp.out.log"
$UpstreamErr = Join-Path $LogRoot "windows-mcp.err.log"
$GatewayOut = Join-Path $LogRoot "gateway.out.log"
$GatewayErr = Join-Path $LogRoot "gateway.err.log"

New-Item -ItemType Directory -Force -Path $LogRoot | Out-Null

function Write-SupervisorLog {
  param([string]$Message)
  Add-Content -LiteralPath $SupervisorLog -Value ("{0}  {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $Message) -Encoding UTF8
}

function Trim-Log {
  param([string]$Path, [int]$MaxBytes = 2097152)
  if (-not (Test-Path -LiteralPath $Path)) { return }
  $item = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
  if (-not $item -or $item.Length -le $MaxBytes) { return }
  $tail = Get-Content -LiteralPath $Path -Tail 800 -ErrorAction SilentlyContinue
  $tail | Set-Content -LiteralPath $Path -Encoding UTF8
}

function Get-PortOwner {
  param([int]$Port)
  $conn = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($conn) { return [int]$conn.OwningProcess }
  return $null
}

function Get-CommandLine {
  param([int]$ProcessId)
  $proc = Get-CimInstance Win32_Process -Filter ("ProcessId=" + $ProcessId) -ErrorAction SilentlyContinue
  if ($proc) { return [string]$proc.CommandLine }
  return ""
}

function Test-OwnedPort {
  param(
    [int]$Port,
    [string]$ExpectedPath
  )

  $listeners = @(Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue)
  if (-not $listeners.Count) { return $false }
  foreach ($listener in $listeners) {
    if ($listener.LocalAddress -ne '127.0.0.1') { return $false }
    $proc = Get-CimInstance Win32_Process -Filter ('ProcessId=' + $listener.OwningProcess) -ErrorAction SilentlyContinue
    if (-not (Test-InstanceProcessPath -Process $proc -ExpectedPath $ExpectedPath)) { return $false }
  }
  return $true
}

function Start-Upstream {
  param($Config, [string]$AuthKey)

  $port = [int]$Config.upstreamPort
  $owner = Get-PortOwner -Port $port
  if ($owner) {
    if (Test-OwnedPort -Port $port -ExpectedPath ([string]$Config.windowsMcpExe)) {
      return $true
    }
    Write-SupervisorLog "ERROR: upstream port $port is owned by an unrelated process; refusing to replace it."
    return $false
  }

  $env:WINDOWS_MCP_AUTH_KEY = $AuthKey
  $env:ANONYMIZED_TELEMETRY = "false"
  $env:FASTMCP_HTTP_HOST_ORIGIN_PROTECTION = "true"
  $env:FASTMCP_HTTP_ALLOWED_HOSTS = '["localhost","localhost:*","127.0.0.1","127.0.0.1:*"]'

  # windows-mcp 0.8.6 can terminate with native exit -1 when its long explicit
  # allowlist is supplied on some Windows/Python 3.14 hosts. Registering the
  # supported default inventory and excluding the five non-product primitives
  # yields the same stable 15-tool upstream and preserves the 64-tool contract.
  $excludedTools = "MultiEdit,MultiSelect,Notification,Registry,Scrape"
  $args = @(
    "serve",
    "--transport","streamable-http",
    "--host","127.0.0.1",
    "--port",[string]$port,
    "--stateless-http",
    "--exclude-tools",$excludedTools
  )

  Write-SupervisorLog "Starting Windows-MCP upstream on 127.0.0.1:$port."
  $child = Start-Process -FilePath ([string]$Config.windowsMcpExe) -ArgumentList $args -WindowStyle Hidden -RedirectStandardOutput $UpstreamOut -RedirectStandardError $UpstreamErr -PassThru
  $deadline = [DateTime]::UtcNow.AddSeconds(90)
  while ([DateTime]::UtcNow -lt $deadline) {
    Start-Sleep -Milliseconds 500
    if (Test-OwnedPort -Port $port -ExpectedPath ([string]$Config.windowsMcpExe)) {
      return $true
    }
    $child.Refresh()
    if ($child.HasExited) {
      Write-SupervisorLog "ERROR: Windows-MCP upstream exited before binding port $port."
      return $false
    }
  }
  Write-SupervisorLog "ERROR: Windows-MCP upstream did not bind port $port within the startup window."
  return $false
}

function Start-Gateway {
  param($Config, [string]$AuthKey)

  $port = [int]$Config.gatewayPort
  $owner = Get-PortOwner -Port $port
  if ($owner) {
    if (Test-OwnedPort -Port $port -ExpectedPath (Join-Path ([string]$Config.appRoot) "MCP_GATEWAY\gateway.py")) {
      return $true
    }
    Write-SupervisorLog "ERROR: gateway port $port is owned by an unrelated process; refusing to replace it."
    return $false
  }

  $appRoot = [string]$Config.appRoot
  $gateway = Join-Path $appRoot "MCP_GATEWAY\gateway.py"

  $env:REMOTE_GROWTH_ROOT = $appRoot
  $env:REMOTE_GROWTH_AUTH_FILE = $AuthFile
  $env:REMOTE_GROWTH_PYTHON = [string]$Config.pythonExe
  $env:REMOTE_GROWTH_TAILSCALE_EXE = [string]$Config.tailscaleExe
  $dnsName = [string]$Config.tailscaleDnsName
  $allowedHosts = @("localhost","localhost:*","127.0.0.1","127.0.0.1:*")
  if ($dnsName) {
    $allowedHosts = @($dnsName, ($dnsName + ":*")) + $allowedHosts
  }
  $env:REMOTE_GROWTH_ALLOWED_HOSTS = ($allowedHosts -join ",")
  $env:REMOTE_GROWTH_ALLOWED_ROOTS_JSON = (ConvertTo-Json -InputObject @($Config.allowedRoots) -Compress)
  $env:REMOTE_GROWTH_PROTECTED_ROOTS_JSON = (@(
    $env:WINDIR,
    $env:ProgramFiles,
    [Environment]::GetFolderPath("ProgramFilesX86"),
    $env:ProgramData,
    (Split-Path -Parent $InstallRoot)
  ) | Where-Object { $_ } | ConvertTo-Json -Compress)

  $gatewayArg = '"' + $gateway.Replace('"','') + '"'
  $args = @(
    $gatewayArg,
    "--host","127.0.0.1",
    "--port",[string]$port,
    "--upstream-port",[string]$Config.upstreamPort
  )

  Write-SupervisorLog "Starting 64-tool gateway on 127.0.0.1:$port."
  $child = Start-Process -FilePath ([string]$Config.pythonExe) -ArgumentList $args -WindowStyle Hidden -RedirectStandardOutput $GatewayOut -RedirectStandardError $GatewayErr -PassThru
  $deadline = [DateTime]::UtcNow.AddSeconds(90)
  while ([DateTime]::UtcNow -lt $deadline) {
    Start-Sleep -Milliseconds 500
    if (Test-OwnedPort -Port $port -ExpectedPath (Join-Path ([string]$Config.appRoot) "MCP_GATEWAY\gateway.py")) {
      return $true
    }
    $child.Refresh()
    if ($child.HasExited) {
      Write-SupervisorLog "ERROR: 64-tool gateway exited before binding port $port."
      return $false
    }
  }
  Write-SupervisorLog "ERROR: 64-tool gateway did not bind port $port within the startup window."
  return $false
}

if (-not (Test-Path -LiteralPath $ConfigPath)) {
  Write-SupervisorLog "ERROR: config.json missing."
  exit 2
}
if (-not (Test-Path -LiteralPath $AuthFile)) {
  Write-SupervisorLog "ERROR: auth.key missing."
  exit 2
}

try {
  $config = Get-Content -Raw -LiteralPath $ConfigPath | ConvertFrom-Json
  $authKey = (Get-Content -Raw -LiteralPath $AuthFile).Trim()
} catch {
  Write-SupervisorLog ("ERROR: unable to load local configuration: " + $_.Exception.Message)
  exit 2
}

$mutexName = "Local\OtakAtikRemoteGrowthStableSupervisor-$([int]$config.gatewayPort)"
$mutex = New-Object Threading.Mutex($false, $mutexName)
try { $acquired = $mutex.WaitOne(0, $false) } catch [Threading.AbandonedMutexException] { $acquired = $true }
if (-not $acquired) { $mutex.Dispose(); exit 0 }

if (Test-Path -LiteralPath (Join-Path $InstallRoot 'disabled.flag')) {
  $mutex.ReleaseMutex(); $mutex.Dispose(); exit 0
}
Write-SupervisorLog ("Supervisor started. PID={0}; session={1}" -f $PID, (Get-Process -Id $PID).SessionId)

try {
while ($true) {
  foreach ($path in @($SupervisorLog,$UpstreamOut,$UpstreamErr,$GatewayOut,$GatewayErr)) {
    Trim-Log -Path $path
  }

  if (Test-Path -LiteralPath (Join-Path $InstallRoot "disabled.flag")) {
    Write-SupervisorLog "Supervisor disabled by local marker."
    exit 0
  }

  if (-not (Test-Path -LiteralPath ([string]$config.windowsMcpExe))) {
    Write-SupervisorLog ("ERROR: Windows-MCP executable missing: " + [string]$config.windowsMcpExe)
    Start-Sleep -Seconds 20
    continue
  }
  if (-not (Test-Path -LiteralPath ([string]$config.pythonExe))) {
    Write-SupervisorLog ("ERROR: Python runtime missing: " + [string]$config.pythonExe)
    Start-Sleep -Seconds 20
    continue
  }

  try {
  $upstreamReady = Start-Upstream -Config $config -AuthKey $authKey
  if ($upstreamReady) {
    Start-Sleep -Seconds 2
    [void](Start-Gateway -Config $config -AuthKey $authKey)
  }

  } catch {
    Write-SupervisorLog ("ERROR: supervision cycle failed: " + $_.Exception.GetType().Name)
  }
  Start-Sleep -Seconds 8
}
} finally {
  Write-SupervisorLog ("Supervisor exiting. PID={0}" -f $PID)
  $mutex.ReleaseMutex()
  $mutex.Dispose()
}
