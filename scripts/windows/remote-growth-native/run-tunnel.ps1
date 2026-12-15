param(
  [switch]$Detached,
  [string]$LocalRoot = (Join-Path $env:LOCALAPPDATA 'otak-atik\remote-growth-native'),
  [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'
$ConfigPath = Join-Path $LocalRoot 'config.json'
$SecretPath = Join-Path $LocalRoot 'secrets\runtime-api-key.dpapi'

if (-not (Test-Path $ConfigPath)) {
  throw 'Native tunnel is not configured. Run setup-tunnel.ps1 first.'
}

$Config = Get-Content -Raw $ConfigPath | ConvertFrom-Json
$Exe = $Config.tunnel_client_path
if (-not (Test-Path $Exe)) { throw 'Configured tunnel-client.exe is missing.' }

# Bind readiness to the exact configured instance, not merely a matching name.
$expectedExe = [IO.Path]::GetFullPath([string]$Exe)
$profileDir = [IO.Path]::GetFullPath([string]$Config.profile_dir)
$profileToken = '(?:^|[\s"])' + [regex]::Escape([string]$Config.profile_name) + '(?=$|[\s"])'
$dirToken = '(?:^|[\s"])' + [regex]::Escape($profileDir) + '(?=$|[\s"])'
$Existing = @(Get-CimInstance Win32_Process | Where-Object {
  [string]$_.ExecutablePath -ieq $expectedExe -and [string]$_.CommandLine -match '(?:^|\s)run(?:\s|$)' -and
  [string]$_.CommandLine -match $profileToken -and [string]$_.CommandLine -match $dirToken
})
function Get-OwnedTunnelReadiness {
  param([int[]]$ProcessIds)
  $healthUri = [uri]$Config.health_url; $readyUri = [uri]$Config.ready_url
  if ($healthUri.Host -ne '127.0.0.1' -or $readyUri.Host -ne '127.0.0.1' -or $healthUri.Port -ne $readyUri.Port) { throw 'Invalid loopback health endpoints.' }
  $listeners = @(Get-NetTCPConnection -LocalPort $healthUri.Port -State Listen -ErrorAction SilentlyContinue)
  if (-not $listeners.Count) { return $false }
  if (@($listeners | Where-Object { $_.LocalAddress -ne '127.0.0.1' -or $_.OwningProcess -notin $ProcessIds }).Count) { throw 'Tunnel health port belongs to a foreign process.' }
  try {
    return ((Invoke-WebRequest $Config.health_url -UseBasicParsing -TimeoutSec 2).StatusCode -eq 200 -and (Invoke-WebRequest $Config.ready_url -UseBasicParsing -TimeoutSec 2).StatusCode -eq 200)
  } catch { return $false }
}
if ($Existing.Count -gt 0) {
  if (-not (Get-OwnedTunnelReadiness -ProcessIds @($Existing.ProcessId))) { throw 'Existing tunnel process is not ready. Check STATUS before retrying.' }
  [pscustomobject]@{ok=$true;status='ALREADY_RUNNING';process_count=$Existing.Count;health_http=200;ready_http=200} | ConvertTo-Json
  exit 0
}
$healthPort = ([uri]$Config.health_url).Port
if (Get-NetTCPConnection -LocalPort $healthPort -State Listen -ErrorAction SilentlyContinue) { throw 'Tunnel health port is already occupied; no process started.' }

if (Test-Path $SecretPath) {
  $Secure = (Get-Content -Raw -LiteralPath $SecretPath).Trim() | ConvertTo-SecureString
} else {
  if ($NonInteractive) { throw 'No encrypted Runtime API key is available. Re-run setup and allow encrypted current-user credential storage.' }
  $Secure = Read-Host 'OpenAI Runtime API Key (hidden; memory only)' -AsSecureString
}

$Ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure)
$Plain = $null
try {
  $Plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($Ptr)
  if ([string]::IsNullOrWhiteSpace($Plain)) { throw 'Runtime API key is empty.' }
  $env:CONTROL_PLANE_API_KEY = $Plain

  $Args = @('run','--profile',[string]$Config.profile_name,'--profile-dir',[string]$Config.profile_dir)

  if ($Detached) {
    $quotedArgs = @($Args | ForEach-Object { '"' + $_.Replace('"','\"') + '"' })
    $Process = Start-Process -FilePath $Exe -ArgumentList ($quotedArgs -join ' ') -WindowStyle Hidden -PassThru

    $Deadline = (Get-Date).AddSeconds(45)
    $Health = $null
    $Ready = $null
    while ((Get-Date) -lt $Deadline) {
      if ($Process.HasExited) { throw 'Tunnel process exited before readiness.' }
      if (Get-OwnedTunnelReadiness -ProcessIds @($Process.Id)) { $Health=200; $Ready=200; break }
      Start-Sleep -Seconds 1
    }

    if ($Health -ne 200 -or $Ready -ne 200) {
      throw 'Tunnel process started but health/readiness did not reach HTTP 200.'
    }

    [pscustomobject]@{
      ok = $true
      status = 'RUNNING'
      pid = $Process.Id
      health_http = $Health
      ready_http = $Ready
    } | ConvertTo-Json
  } else {
    & $Exe @Args
    exit $LASTEXITCODE
  }
}
finally {
  $env:CONTROL_PLANE_API_KEY = $null
  $Plain = $null
  $Secure = $null
  if ($Ptr -ne [IntPtr]::Zero) {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($Ptr)
  }
}
