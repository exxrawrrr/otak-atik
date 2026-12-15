[CmdletBinding()]
param(
  [switch]$EnableFullAccess,
  [bool]$PersistEncryptedRuntimeKey = $true,
  [string]$TunnelId = '',
  [securestring]$RuntimeApiKey,
  [string]$RuntimeSourceRoot = '',
  [switch]$SkipAuthentication,
  [switch]$NoOpenBrowser,
  [switch]$NonInteractive,
  [switch]$DryRun,
  [switch]$AsJson,
  [switch]$CheckPrerequisites
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'transaction.ps1')

function Show-SetupStep {
  param([int]$Number,[string]$Message)
  if (-not $AsJson) { Write-Host ("[{0}/6] {1}" -f $Number,$Message) -ForegroundColor Cyan }
}
function Get-SetupPrerequisites {
  $uv = Get-Command uv.exe -ErrorAction SilentlyContinue
  $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
  $fallback = @((Join-Path $env:USERPROFILE '.local\bin\uv.exe'),(Join-Path $env:APPDATA 'Python\Scripts\uv.exe'))
  $uvFound = [bool]$uv -or [bool]($fallback | Where-Object { Test-Path -LiteralPath $_ })
  if (-not $uvFound) {
    $packages=Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
    if (Test-Path -LiteralPath $packages) { $uvFound=[bool](Get-ChildItem -LiteralPath $packages -Filter uv.exe -Recurse -ErrorAction SilentlyContinue | Where-Object FullName -match 'astral-sh\.uv' | Select-Object -First 1) }
  }
  [ordered]@{windows=([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT);amd64=($env:PROCESSOR_ARCHITECTURE -eq 'AMD64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'AMD64');powershell_51=($PSVersionTable.PSVersion -ge [version]'5.1');uv=$uvFound;winget=[bool]$winget;git_required=$false;node_required=$false}
}
if ($CheckPrerequisites) {
  $checks=Get-SetupPrerequisites
  $checks.ok=$checks.windows -and $checks.amd64 -and $checks.powershell_51 -and ($checks.uv -or $checks.winget)
  $checks.mutated=$false
  if ($AsJson) { Write-LabaJson $checks } else { $checks | Format-List }
  if (-not $checks.ok) { exit 2 }
  exit 0
}
$paths = Get-LabaPaths
$savedConsent = Test-LabaConsent -Paths $paths
Show-SetupStep 1 $(if ($savedConsent) { 'Reuse recorded full-access consent' } else { 'Review access and consent' })
if (-not $EnableFullAccess -and -not $savedConsent) {
  if ($NonInteractive) {
    throw 'EnableFullAccess is required for non-interactive installation. Review the warning, then pass -EnableFullAccess explicitly.'
  }
  Write-Host ''
  Write-Host 'LABA-LABA DESKTOP — FULL ACCESS CONSENT' -ForegroundColor Yellow
  Write-Host 'This grants the agent command execution plus read/write access to every mounted filesystem drive permitted to your Windows account.'
  Write-Host 'It does not bypass Windows UAC, corporate policy, antivirus, or permissions owned by another account.'
  $answer = Read-Host 'Type FULL ACCESS to continue'
  if ($answer -cne 'FULL ACCESS') { throw 'Full access was not accepted. No changes were made.' }
  $EnableFullAccess = $true
}

$plan = [ordered]@{
  ok = $true
  product = $script:LabaProductName
  access_mode = 'full'
  gateway_port = $script:LabaGatewayPort
  upstream_port = $script:LabaUpstreamPort
  runtime_task = $script:LabaRuntimeTask
  tunnel_task = $script:LabaTunnelTask
  authentication = $(if ($SkipAuthentication) { 'skipped' } else { 'openai-secure-tunnel' })
  encrypted_runtime_key = [bool]$PersistEncryptedRuntimeKey
  install_root = $paths.Root
  connected = $false
  local_ready = $false
  tunnel_ready = $false
  chatgpt_paired = $false
  mutated = $false
}

if ($DryRun) {
  if ($AsJson) { Write-LabaJson $plan } else { $plan | Format-List }
  exit 0
}

if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
  throw 'LABA-LABA Desktop currently supports Windows only.'
}

Show-SetupStep 2 'Check Windows, prerequisites and installation ownership'
$checks=Get-SetupPrerequisites
if (-not $checks.amd64 -or -not $checks.powershell_51) { throw 'Windows x64 and Windows PowerShell 5.1 or newer are required. Use a supported PC.' }
if (-not $checks.uv -and -not $checks.winget) { throw 'Install Microsoft App Installer (WinGet) or uv from https://docs.astral.sh/uv/getting-started/installation/ then run START again.' }
$source = Get-LabaRuntimeSource -ExplicitPath $RuntimeSourceRoot
$runtimeInstaller = Resolve-LabaWindowsScript -RelativePath 'remote-growth-stable\install-runtime.ps1'

Assert-LabaNoReparseTree $paths.Root
$runtimeConfig = Join-Path $paths.Runtime 'config.json'
$existing = Test-Path -LiteralPath $runtimeConfig
$incomplete = -not $existing -and (Test-Path -LiteralPath (Join-Path $paths.Runtime 'app'))
$savedTunnel = (Test-Path -LiteralPath (Join-Path $paths.Tunnel 'config.json')) -and (Test-Path -LiteralPath (Join-Path $paths.Tunnel 'secrets\runtime-api-key.dpapi'))
if ($NonInteractive -and -not $SkipAuthentication -and -not $savedTunnel -and (-not $TunnelId -or -not $RuntimeApiKey)) { throw 'Provide a separate TunnelId and RuntimeApiKey locally, or use -SkipAuthentication for local-only setup.' }
if (-not $SkipAuthentication -and -not $savedTunnel -and -not $NonInteractive) {
  if (-not $NoOpenBrowser) {
    try { Start-Process 'https://platform.openai.com/settings/organization/tunnels'; Start-Process 'https://platform.openai.com/settings/organization/api-keys' } catch { Write-Warning 'Browser could not open. Use the links printed below.' }
  }
  Write-Host '1. Sign in to your intended OpenAI organization/workspace.'
  Write-Host '2. Create a tunnel at https://platform.openai.com/settings/organization/tunnels'
  Write-Host '3. Create a restricted runtime key (Tunnels Read + Use) at https://platform.openai.com/settings/organization/api-keys'
  Write-Host 'Never send the key to chat. Type it only in the hidden prompt below.'
  if (-not $TunnelId) { $TunnelId=Read-Host 'Tunnel ID (tunnel_...) or LOCAL for local-only setup' }
  if ($TunnelId -ceq 'LOCAL') { $SkipAuthentication=$true; $plan.authentication='skipped' }
  if (-not $SkipAuthentication -and $TunnelId -notmatch '^tunnel_[A-Za-z0-9_-]+$') { throw 'Invalid Tunnel ID. Copy the tunnel_ identifier from the OpenAI dashboard and rerun START.' }
  if (-not $SkipAuthentication -and -not $RuntimeApiKey) { $RuntimeApiKey=Read-Host 'Runtime API key (hidden)' -AsSecureString }
}
if (-not $SkipAuthentication -and -not $savedTunnel -and ($TunnelId -notmatch '^tunnel_[A-Za-z0-9_-]+$' -or -not $RuntimeApiKey -or $RuntimeApiKey.Length -eq 0)) { throw 'Invalid or missing tunnel credentials. No installation changes were made.' }
$lock = Enter-LabaLifecycleLock $paths
try {
Assert-LabaProductPorts -Paths $paths -RuntimeSourceRoot $source
Assert-LabaOwnedTasks -Paths $paths
Show-SetupStep 3 'Install or resume the local runtime'
if (-not $existing) {
  New-Item -ItemType Directory -Force -Path $paths.Root,$paths.Commands,$paths.Logs | Out-Null
  $cache=Join-Path $paths.Root 'runtime-source\remote-growth-stable'
  New-Item -ItemType Directory -Force -Path $cache | Out-Null
  if ([IO.Path]::GetFullPath($source) -ine [IO.Path]::GetFullPath($cache)) { Copy-Item -Path (Join-Path $source '*') -Destination $cache -Recurse -Force }
  $helpers=Join-Path $paths.Root 'helpers'
  foreach ($name in @('remote-growth-stable','remote-growth-native')) {
    $helperName=if ($name -eq 'remote-growth-stable') {'install-runtime.ps1'} else {'setup-tunnel.ps1'}
    $from=Split-Path -Parent (Resolve-LabaWindowsScript -RelativePath ($name+'\'+$helperName))
    $to=Join-Path $helpers $name
    New-Item -ItemType Directory -Force -Path $to | Out-Null
    if ([IO.Path]::GetFullPath($from) -ine [IO.Path]::GetFullPath($to)) { Copy-Item -Path (Join-Path $from '*.ps1') -Destination $to -Force }
  }
  Save-LabaConsent -Paths $paths
  $plan.mutated=$true

  $runtimeInstallArgs = @{
    SourceRuntimeRoot = $source
    InstallRoot = $paths.Runtime
    GatewayPort = $script:LabaGatewayPort
    UpstreamPort = $script:LabaUpstreamPort
    TaskName = $script:LabaRuntimeTask
    InstallPrerequisites = $true
    FullAccess = $true
    NoStart = $true
  }
  if ($incomplete) { $runtimeInstallArgs.Force = $true }
  if ($AsJson) { & $runtimeInstaller @runtimeInstallArgs *>&1 | Out-Null }
  else { & $runtimeInstaller @runtimeInstallArgs }
  if ($LASTEXITCODE -ne 0) { throw "Runtime installation failed with exit code $LASTEXITCODE. Review installer output and use REPAIR or uninstall before retrying." }
} else {
  if (-not $savedConsent) {
    Save-LabaConsent -Paths $paths
    $plan.mutated=$true
  }
  if (-not $AsJson) { Write-Host 'Existing runtime found; no forced reinstall or credential rotation.' }
}
New-Item -ItemType Directory -Force -Path $paths.Commands | Out-Null
if ([IO.Path]::GetFullPath($PSScriptRoot) -ine [IO.Path]::GetFullPath($paths.Commands)) {
  Copy-Item -Path (Join-Path $PSScriptRoot '*.ps1') -Destination $paths.Commands -Force
}
$entrypoints = [ordered]@{START='setup.ps1';STATUS='status.ps1';REPAIR='repair.ps1'}
foreach ($name in $entrypoints.Keys) {
  $line = 'powershell.exe -NoLogo -NoProfile -File "%~dp0commands\' + $entrypoints[$name] + '" %*'
  $launcher = Join-Path $paths.Root ($name+'.cmd')
  @('@echo off','setlocal',$line,'exit /b %ERRORLEVEL%') | Set-Content -LiteralPath $launcher -Encoding ASCII
}
Show-SetupStep 4 'Start and verify authenticated local runtime'
& (Join-Path $PSScriptRoot 'start.ps1') -RuntimeOnly -NonInteractive -AsJson -LifecycleLock $lock | Out-Null
[void](Wait-LabaRuntimeReady -Paths $paths -TimeoutSeconds 90)
$plan.local_ready=$true
$plan.mutated=$true
Show-SetupStep 5 'Configure the optional OpenAI tunnel'
if (-not $SkipAuthentication -and $savedTunnel) {
  & (Join-Path $PSScriptRoot 'start.ps1') -NonInteractive -AsJson -LifecycleLock $lock | Out-Null
  $plan.tunnel_ready=$true
  $plan.connected=$true
} elseif (-not $SkipAuthentication) {
  $tunnelSetup = Resolve-LabaWindowsScript -RelativePath 'remote-growth-native\setup-tunnel.ps1'
  $localBearer = (Get-Content -Raw -LiteralPath (Join-Path $paths.Runtime 'auth.key')).Trim()
  if (-not $localBearer) { throw 'The local runtime bearer credential is empty.' }
  $tunnelSecretDir = Join-Path $paths.Tunnel 'secrets'
  $mcpAuthorizationFile = Join-Path $tunnelSecretDir 'mcp-authorization.header'
  New-Item -ItemType Directory -Force -Path $tunnelSecretDir | Out-Null
  "Bearer $localBearer" | Set-Content -NoNewline -LiteralPath $mcpAuthorizationFile -Encoding ASCII
  Protect-LabaCurrentUserFile -Path $mcpAuthorizationFile
  $localBearer = $null
  $tunnelArgs = @{
    LocalRoot = $paths.Tunnel
    McpServerUrl = "http://127.0.0.1:$script:LabaGatewayPort/mcp"
    HealthListenAddress = "127.0.0.1:$script:LabaHealthPort"
    ProfileName = 'laba-laba-desktop'
    McpAuthorizationFile = $mcpAuthorizationFile
    PersistEncryptedRuntimeKey = [switch]$PersistEncryptedRuntimeKey
  }
  if ($TunnelId) { $tunnelArgs.TunnelId = $TunnelId }
  if ($RuntimeApiKey) { $tunnelArgs.RuntimeApiKey = $RuntimeApiKey }
  if ($NonInteractive) { $tunnelArgs.NonInteractive = $true }
  $tunnelArgs.NoOpenBrowser = $true
  $tunnelArgs.NonInteractive = $true
  try {
    if ($AsJson) { & $tunnelSetup @tunnelArgs *>&1 | Out-Null }
    else { & $tunnelSetup @tunnelArgs | Out-Host }
  } catch { throw 'Tunnel setup failed. Check organization, tunnel ID, key permissions and outbound HTTPS. Local runtime remains installed; rerun START after correcting the issue.' }

  $startScript = Join-Path $paths.Commands 'start.ps1'
  if ($PersistEncryptedRuntimeKey) {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $startScript + '" -NonInteractive -Automatic')
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $identity
    $watchdog = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1)
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RestartCount 10 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
    $principal = New-ScheduledTaskPrincipal -UserId $identity -LogonType Interactive -RunLevel Limited
    Register-ScheduledTask -TaskName $script:LabaTunnelTask -Action $action -Trigger @($trigger,$watchdog) -Settings $settings -Principal $principal -Description 'Starts and reconnects the LABA-LABA OpenAI Secure MCP Tunnel.' -Force | Out-Null
    & $startScript -NonInteractive -AsJson -LifecycleLock $lock | Out-Null
    $plan.connected = $true
    $plan.tunnel_ready = $true
  } else {
    Write-Warning 'Tunnel configuration is complete, but unattended startup is disabled because encrypted credential persistence was declined.'
  }
}

Show-SetupStep 6 'Pair in ChatGPT and verify a read-only call'
if ($plan.tunnel_ready) {
  if (-not $NoOpenBrowser -and -not $NonInteractive) { try { Start-Process 'https://chatgpt.com/' } catch { Write-Warning 'Open https://chatgpt.com/ manually.' } }
  if (-not $AsJson) {
    Write-Host 'Open ChatGPT plugin/app settings for the intended workspace; create a custom MCP app.'
    Write-Host 'Choose Tunnel and select the same tunnel. Confirm workspace permissions and test a read-only tool.'
    Write-Host 'Guide: https://developers.openai.com/api/docs/guides/custom-mcp-server'
    Write-Host 'Pairing is NOT yet verified by this installer.' -ForegroundColor Yellow
  }
}
$plan.mutated = $true
if ($AsJson) { Write-LabaJson $plan } else {
  Write-Host 'LABA-LABA local runtime verified. ChatGPT pairing is a separate step.' -ForegroundColor Green
  Write-Host "Runtime: http://127.0.0.1:$script:LabaGatewayPort/mcp (64 tools, bearer protected)"
  if ($SkipAuthentication) { Write-Host 'OpenAI authentication was skipped; run setup again to connect the secure tunnel.' -ForegroundColor Yellow }
}
} finally { $lock.Dispose() }
