param(
  [string]$McpServerUrl = 'http://127.0.0.1:18768/mcp',
  [string]$ProfileName = 'remote-growth-native',
  [string]$TunnelClientVersion = 'v0.0.23',
  [string]$LocalRoot = (Join-Path $env:LOCALAPPDATA 'otak-atik\remote-growth-native'),
  [string]$HealthListenAddress = '127.0.0.1:18769',
  [string]$TunnelId = '',
  [securestring]$RuntimeApiKey,
  [string]$McpAuthorizationFile = '',
  [switch]$NonInteractive,
  [switch]$NoOpenBrowser,
  [switch]$PersistEncryptedRuntimeKey
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'profile-auth.ps1')
$BinDir = Join-Path $LocalRoot 'bin'
$ProfileDir = Join-Path $LocalRoot 'profiles'
$SecretDir = Join-Path $LocalRoot 'secrets'
$DownloadDir = Join-Path $LocalRoot 'downloads'
$ConfigPath = Join-Path $LocalRoot 'config.json'
$SecretPath = Join-Path $SecretDir 'runtime-api-key.dpapi'

# Reject missing unattended inputs before creating or changing files.
if ($NonInteractive -and (-not $TunnelId -or -not $RuntimeApiKey)) { throw 'TunnelId and RuntimeApiKey are required in non-interactive mode.' }
if ($TunnelId -and $TunnelId -notmatch '^tunnel_[A-Za-z0-9_-]+$') { throw 'Tunnel ID format is invalid.' }
if ($ProfileName -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$') { throw 'Invalid profile name.' }
if ($McpAuthorizationFile -and -not (Test-Path -LiteralPath $McpAuthorizationFile -PathType Leaf)) { throw 'MCP authorization reference file does not exist.' }
if ($McpServerUrl -notmatch '^http://127\.0\.0\.1:[0-9]+/mcp$' -or $HealthListenAddress -notmatch '^127\.0\.0\.1:[0-9]+$') { throw 'Only loopback MCP and health endpoints are supported by this Windows setup.' }
New-Item -ItemType Directory -Force -Path $LocalRoot,$BinDir,$ProfileDir,$SecretDir,$DownloadDir | Out-Null

$Exe = Join-Path $BinDir 'tunnel-client.exe'
if (-not (Test-Path $Exe)) {
  $ZipName = "tunnel-client-$TunnelClientVersion-windows-amd64.zip"
  $Base = "https://github.com/openai/tunnel-client/releases/download/$TunnelClientVersion"
  $ZipPath = Join-Path $DownloadDir $ZipName
  $SumsPath = Join-Path $DownloadDir 'SHA256SUMS.txt'
  $ExtractDir = Join-Path $DownloadDir 'extract'

  Write-Host "Downloading official OpenAI tunnel-client $TunnelClientVersion..." -ForegroundColor Cyan
  Invoke-WebRequest -Uri "$Base/$ZipName" -OutFile $ZipPath -UseBasicParsing -TimeoutSec 180
  Invoke-WebRequest -Uri "$Base/SHA256SUMS.txt" -OutFile $SumsPath -UseBasicParsing -TimeoutSec 60

  $Entry = Get-Content $SumsPath | Where-Object { $_ -match [regex]::Escape($ZipName) } | Select-Object -First 1
  if (-not $Entry) { throw 'Official checksum entry not found.' }

  $Expected = (($Entry -split '\s+')[0]).ToUpperInvariant()
  $Actual = (Get-FileHash $ZipPath -Algorithm SHA256).Hash.ToUpperInvariant()
  if ($Expected -ne $Actual) { throw 'tunnel-client archive checksum mismatch.' }

  Remove-Item $ExtractDir -Recurse -Force -ErrorAction SilentlyContinue
  Expand-Archive -LiteralPath $ZipPath -DestinationPath $ExtractDir -Force
  $DownloadedExe = Get-ChildItem $ExtractDir -Recurse -File -Filter 'tunnel-client.exe' | Select-Object -First 1
  if (-not $DownloadedExe) { throw 'tunnel-client.exe not found in verified archive.' }
  Copy-Item $DownloadedExe.FullName $Exe -Force
}

if (-not $TunnelId -and -not $NonInteractive -and -not $NoOpenBrowser) {
  Write-Host 'Opening OpenAI Tunnels and Runtime API Keys. Create/select a tunnel and a restricted runtime key with Tunnels Read + Use.' -ForegroundColor Cyan
  Start-Process 'https://platform.openai.com/settings/organization/tunnels'
  Start-Process 'https://platform.openai.com/settings/organization/api-keys'
}

if (-not $TunnelId) {
  if ($NonInteractive) { throw 'TunnelId is required in non-interactive mode.' }
  $TunnelId = Read-Host 'OpenAI Tunnel ID (tunnel_...)'
}
if ($TunnelId -notmatch '^tunnel_[A-Za-z0-9_-]+$') {
  throw 'Tunnel ID format is invalid.'
}

$RuntimeSecure = $RuntimeApiKey
if (-not $RuntimeSecure) {
  if ($NonInteractive) { throw 'RuntimeApiKey is required in non-interactive mode.' }
  $RuntimeSecure = Read-Host 'OpenAI Runtime API Key (hidden; never committed)' -AsSecureString
}
$Ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($RuntimeSecure)
$RuntimePlain = $null

try {
  $RuntimePlain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($Ptr)
  if ([string]::IsNullOrWhiteSpace($RuntimePlain)) { throw 'Runtime API key is empty.' }

  $env:CONTROL_PLANE_API_KEY = $RuntimePlain

  & $Exe init --sample sample_mcp_remote_no_auth --profile $ProfileName --profile-dir $ProfileDir --tunnel-id $TunnelId --mcp-server-url $McpServerUrl --health-listen-addr $HealthListenAddress --control-plane-api-key-ref 'env:CONTROL_PLANE_API_KEY' --force
  if ($LASTEXITCODE -ne 0) { throw "tunnel-client init failed with exit code $LASTEXITCODE." }

  $ProfilePath = Join-Path $ProfileDir "$ProfileName.yaml"
  if (-not (Test-Path $ProfilePath)) { throw 'Tunnel profile was not created.' }

  $ProfileText = Get-Content -Raw $ProfilePath
  $ProfileText = Set-TunnelProfileAuthReference -ProfileText $ProfileText -RuntimePlain $RuntimePlain -McpAuthorizationFile $McpAuthorizationFile
  [IO.File]::WriteAllText($ProfilePath,$ProfileText,(New-Object Text.UTF8Encoding($false)))

  if ($PersistEncryptedRuntimeKey) {
    $RuntimeSecure | ConvertFrom-SecureString | Set-Content -LiteralPath $SecretPath -Encoding ASCII -NoNewline
    Protect-TunnelCredentialFile -Path $SecretPath
  } else {
    Remove-Item $SecretPath -Force -ErrorAction SilentlyContinue
  }

  $Config = [ordered]@{
    profile_name = $ProfileName
    profile_dir = $ProfileDir
    tunnel_client_path = $Exe
    mcp_server_url = $McpServerUrl
    health_url = "http://$HealthListenAddress/healthz"
    ready_url = "http://$HealthListenAddress/readyz"
    encrypted_runtime_key_saved = [bool]$PersistEncryptedRuntimeKey
  }
  $Config | ConvertTo-Json -Depth 4 | Set-Content $ConfigPath -Encoding UTF8

  & $Exe doctor --profile $ProfileName --profile-dir $ProfileDir --explain --json
  if ($LASTEXITCODE -ne 0) { throw "tunnel-client doctor failed with exit code $LASTEXITCODE." }

  [pscustomobject]@{
    ok = $true
    profile = $ProfileName
    mcp_server_url = $McpServerUrl
    tunnel_id_saved_locally = $true
    runtime_key_saved_encrypted = [bool]$PersistEncryptedRuntimeKey
    runtime_key_written_to_profile = $false
    local_root = $LocalRoot
  } | ConvertTo-Json -Depth 4
}
finally {
  $env:CONTROL_PLANE_API_KEY = $null
  $RuntimePlain = $null
  $RuntimeSecure = $null
  if ($Ptr -ne [IntPtr]::Zero) {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($Ptr)
  }
}
