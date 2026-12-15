[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$SourceRuntimeRoot,
  [string]$InstallRoot = (Join-Path $env:LOCALAPPDATA "otak-atik\remote-growth-stable"),
  [string]$TailscaleDnsName = "",
  [string]$TailscaleExe = "",
  [int]$GatewayPort = 18765,
  [int]$UpstreamPort = 18766,
  [ValidateSet(443,8443,10000)][int]$PublicHttpsPort = 443,
  [string]$TaskName = "OtakAtik Remote GROWTH Stable",
  [switch]$InstallPrerequisites,
  [switch]$FullAccess,
  [switch]$RotateCredential,
  [switch]$Force,
  [switch]$DryRun,
  [switch]$NoStart,
  [switch]$SkipAutoStartTask
)

$ErrorActionPreference = "Stop"

function Resolve-Exe {
  param([string]$Name, [string[]]$Fallbacks = @())
  $cmd = Get-Command $Name -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  foreach ($item in $Fallbacks) {
    if ($item -and (Test-Path -LiteralPath $item)) {
      return (Resolve-Path -LiteralPath $item).Path
    }
  }
  return $null
}

function New-BearerKey {
  $bytes = New-Object byte[] 32
  $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
  try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
  return [Convert]::ToBase64String($bytes).Replace("+","-").Replace("/","_").TrimEnd("=")
}

function Protect-CurrentUserFile {
  param([Parameter(Mandatory)][string]$Path)
  $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
  $acl = [IO.File]::GetAccessControl($Path,[Security.AccessControl.AccessControlSections]::Access)
  $acl.SetAccessRuleProtection($true,$false)
  foreach ($rule in @($acl.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]))) { [void]$acl.RemoveAccessRuleSpecific($rule) }
  $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($sid,'FullControl','Allow')))
  [IO.File]::SetAccessControl($Path,$acl)
}

function Get-PublicUrl {
  param([string]$DnsName, [int]$HttpsPort)
  if (-not $DnsName) { return "" }
  if ($HttpsPort -eq 443) { return "https://$DnsName/mcp" }
  return "https://$($DnsName):$HttpsPort/mcp"
}

if ([System.Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
  throw "Remote GROWTH Stable portable runtime currently supports Windows only."
}

if (-not (Test-Path -LiteralPath $SourceRuntimeRoot)) {
  throw "Runtime source not found: $SourceRuntimeRoot"
}

# Reject conflicts before dependency installation or any runtime mutation.
if (-not $DryRun) {
  . (Join-Path $SourceRuntimeRoot 'port-ownership.ps1')
  $candidateSupervisor = Join-Path $InstallRoot 'supervisor.ps1'
  Assert-InstancePorts -Endpoints @(
    @{Port=$GatewayPort;Path=(Join-Path $InstallRoot 'app\MCP_GATEWAY\gateway.py')},
    @{Port=$UpstreamPort;Path=(Join-Path $InstallRoot '.venv\Scripts\windows-mcp.exe')}
  )
  if (-not $SkipAutoStartTask) {
    $existingTask = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    if ($existingTask -and -not (Test-InstanceRuntimeTask -Task $existingTask -InstallRoot $InstallRoot)) {
      throw 'Scheduled task name already belongs to another installation.'
    }
  }
}

$winget = Resolve-Exe "winget.exe"
$uvFallbacks = @(
  (Join-Path $env:USERPROFILE ".local\bin\uv.exe"),
  (Join-Path $env:APPDATA "Python\Scripts\uv.exe")
)
$wingetPackages = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
if (Test-Path -LiteralPath $wingetPackages) {
  $wingetUv = Get-ChildItem -LiteralPath $wingetPackages -Filter "uv.exe" -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -match "astral-sh\.uv" } |
    Select-Object -First 1
  if ($wingetUv) { $uvFallbacks += $wingetUv.FullName }
}
$uv = Resolve-Exe "uv.exe" $uvFallbacks

if (-not $uv -and $InstallPrerequisites -and -not $DryRun) {
  if (-not $winget) { throw "winget is required for automatic uv installation." }
  & $winget install --id astral-sh.uv -e --accept-source-agreements --accept-package-agreements | Out-Host
  $uv = Resolve-Exe "uv.exe" $uvFallbacks
  if (-not $uv -and (Test-Path -LiteralPath $wingetPackages)) {
    $wingetUv = Get-ChildItem -LiteralPath $wingetPackages -Filter "uv.exe" -Recurse -ErrorAction SilentlyContinue |
      Where-Object { $_.FullName -match "astral-sh\.uv" } |
      Select-Object -First 1
    if ($wingetUv) { $uv = $wingetUv.FullName }
  }
  if (-not $uv) { throw "uv installation did not produce a discoverable executable." }
}
if (-not $uv -and -not $DryRun) {
  throw "uv is required. Re-run with -InstallPrerequisites."
}

if (-not $TailscaleExe) {
  $programFilesX86 = [Environment]::GetFolderPath("ProgramFilesX86")
  $fallbacks = @((Join-Path $env:ProgramFiles "Tailscale\tailscale.exe"))
  if ($programFilesX86) { $fallbacks += (Join-Path $programFilesX86 "Tailscale\tailscale.exe") }
  $TailscaleExe = Resolve-Exe "tailscale.exe" $fallbacks
}
if (-not $TailscaleExe) { $TailscaleExe = "" }

$AppRoot = Join-Path $InstallRoot "app"
$VenvRoot = Join-Path $InstallRoot ".venv"
$PythonExe = Join-Path $VenvRoot "Scripts\python.exe"
$WindowsMcpExe = Join-Path $VenvRoot "Scripts\windows-mcp.exe"
$AuthFile = Join-Path $InstallRoot "auth.key"
$ConfigPath = Join-Path $InstallRoot "config.json"
$SupervisorPath = Join-Path $InstallRoot "supervisor.ps1"

if ($DryRun) {
  Write-Host "Remote GROWTH Stable runtime dry run" -ForegroundColor Cyan
  Write-Host ("Source runtime : " + $SourceRuntimeRoot)
  Write-Host ("Install root   : " + $InstallRoot)
  Write-Host ("Gateway port   : " + $GatewayPort)
  Write-Host ("Upstream port  : " + $UpstreamPort)
  Write-Host ("Public HTTPS   : " + $PublicHttpsPort)
  Write-Host ("Tailscale DNS  : " + $(if ($TailscaleDnsName) { "<provided>" } else { "<not provided>" }))
  Write-Host "Would create an isolated Python 3.14 environment and install pinned dependencies."
  Write-Host "Would generate/preserve a local bearer key without printing it."
  Write-Host ("Access mode     : " + $(if ($FullAccess) { "FULL (all mounted filesystem drives)" } else { "SCOPED (user folders)" }))
  Write-Host $(if ($SkipAutoStartTask) { "Would skip auto-start task registration." } else { "Would create a current-user auto-start task." })
  Write-Host "Would require authenticated tools/list == 64 before reporting runtime ready."
  exit 0
}

New-Item -ItemType Directory -Force -Path $InstallRoot | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $InstallRoot "logs") | Out-Null

if ($Force -and (Test-Path -LiteralPath $AppRoot)) {
  Remove-Item -LiteralPath $AppRoot -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $AppRoot | Out-Null
Copy-Item -Path (Join-Path $SourceRuntimeRoot "*") -Destination $AppRoot -Recurse -Force

if (-not (Test-Path -LiteralPath $PythonExe)) {
  & $uv venv --python 3.14 $VenvRoot
  if ($LASTEXITCODE -ne 0) { throw "Unable to create the isolated Python runtime." }
}

$requirements = Join-Path $AppRoot "requirements.txt"
& $uv pip install --python $PythonExe -r $requirements
if ($LASTEXITCODE -ne 0) { throw "Remote GROWTH dependency installation failed." }

if (-not (Test-Path -LiteralPath $WindowsMcpExe)) {
  throw "windows-mcp executable was not created in the isolated runtime."
}

if ($RotateCredential -or -not (Test-Path -LiteralPath $AuthFile)) {
  New-BearerKey | Set-Content -NoNewline -LiteralPath $AuthFile -Encoding ASCII
  Protect-CurrentUserFile -Path $AuthFile
}

$roots = @()
$rootCandidates = if ($FullAccess) {
  @(Get-PSDrive -PSProvider FileSystem -ErrorAction Stop |
    Where-Object { $_.Root -and (Test-Path -LiteralPath $_.Root) } |
    ForEach-Object { $_.Root })
} else {
  @(
    $HOME,
    (Join-Path $HOME "Desktop"),
    (Join-Path $HOME "Documents"),
    (Join-Path $HOME "Downloads"),
    (Join-Path $HOME "OneDrive\Documents")
  )
}
foreach ($candidate in $rootCandidates) {
  if ($candidate -and (Test-Path -LiteralPath $candidate) -and $roots -notcontains $candidate) {
    $roots += $candidate
  }
}
if ($roots.Count -eq 0) { $roots = @($HOME) }

$fastLocalConfig = [ordered]@{
  version = 3
  roots = $roots
  cold_roots = @()
  exclude_dir_names = @(".git","node_modules",".venv","venv","__pycache__",".next","dist","build","coverage",".cache",'$RECYCLE.BIN',"System Volume Information")
  text_extensions = @(".txt",".md",".json",".jsonl",".csv",".tsv",".xml",".yaml",".yml",".toml",".ini",".cfg",".conf",".ps1",".bat",".cmd",".py",".js",".mjs",".cjs",".ts",".tsx",".jsx",".css",".scss",".html",".htm",".sql",".log")
  max_text_file_bytes = 1048576
  max_text_chars = 80000
  workspace_markers = @(".git","package.json","pyproject.toml","requirements.txt","go.mod","Cargo.toml","composer.json","pom.xml","build.gradle","build.gradle.kts","Gemfile")
}
$fastConfigPath = Join-Path $AppRoot "FAST_LOCAL_ENGINE\config.json"
$fastLocalConfig | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $fastConfigPath -Encoding UTF8

$publicUrl = Get-PublicUrl -DnsName $TailscaleDnsName -HttpsPort $PublicHttpsPort
$config = [ordered]@{
  schemaVersion = 1
  version = "0.7.0-portable"
  installRoot = $InstallRoot
  appRoot = $AppRoot
  pythonExe = $PythonExe
  windowsMcpExe = $WindowsMcpExe
  tailscaleExe = $TailscaleExe
  tailscaleDnsName = $TailscaleDnsName
  publicMcpUrl = $publicUrl
  gatewayPort = $GatewayPort
  upstreamPort = $UpstreamPort
  publicHttpsPort = $PublicHttpsPort
  taskName = $TaskName
  accessMode = $(if ($FullAccess) { "full" } else { "scoped" })
  allowedRoots = $roots
  expectedTools = 64
  createdAt = if (Test-Path -LiteralPath $ConfigPath) {
    try { [string]((Get-Content -Raw -LiteralPath $ConfigPath | ConvertFrom-Json).createdAt) } catch { (Get-Date).ToString("o") }
  } else { (Get-Date).ToString("o") }
  updatedAt = (Get-Date).ToString("o")
}
$config | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ConfigPath -Encoding UTF8

Copy-Item -LiteralPath (Join-Path $AppRoot "supervisor.ps1") -Destination $SupervisorPath -Force

if (-not $SkipAutoStartTask) {
  $identity = [Security.Principal.WindowsIdentity]::GetCurrent().Name
  $taskHost = Join-Path $AppRoot 'task-host.py'
  $pythonw = Join-Path $VenvRoot 'Scripts\pythonw.exe'
  if (-not (Test-Path -LiteralPath $pythonw) -or -not (Test-Path -LiteralPath $taskHost)) { throw 'Runtime task host is missing.' }
  $action = New-ScheduledTaskAction -Execute $pythonw -Argument ('"' + $taskHost + '"') -WorkingDirectory $InstallRoot
  $trigger = New-ScheduledTaskTrigger -AtLogOn -User $identity
  # IgnoreNew prevents duplicate supervisors. A periodic trigger covers unexpected
  # termination where Task Scheduler's RestartOnFailure does not fire.
  $watchdog = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1)
  $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
  $principal = New-ScheduledTaskPrincipal -UserId $identity -LogonType Interactive -RunLevel Limited
  Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger @($trigger,$watchdog) -Settings $settings -Principal $principal -Description "Starts the portable OTAK-ATIK Remote GROWTH Stable runtime at logon." -Force | Out-Null
}

if (-not $NoStart) {
  . (Join-Path $AppRoot 'port-ownership.ps1')
  $existing = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
    Test-InstanceSupervisorProcess -Process $_ -ExpectedPath $SupervisorPath
  })
  if ($existing.Count -eq 0) {
    if (-not $SkipAutoStartTask) {
      Start-ScheduledTask -TaskName $TaskName
    } else {
      $quotedSupervisor = '"' + $SupervisorPath.Replace('"','') + '"'
      Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile','-NonInteractive','-File',$quotedSupervisor)
    }
  }

  $verified = $false
  $verifyScript = Join-Path $AppRoot "verify_inventory.py"
  for ($i = 0; $i -lt 18; $i++) {
    Start-Sleep -Seconds 2
    $json = (& $PythonExe $verifyScript --url ("http://127.0.0.1:" + $GatewayPort + "/mcp") --auth-file $AuthFile --expected 64 2>$null | Select-Object -Last 1)
    if ($LASTEXITCODE -eq 0) {
      try {
        $result = $json | ConvertFrom-Json
        if ($result.inventory_match -and [int]$result.count -eq 64) {
          $verified = $true
          break
        }
      } catch {}
    }
  }
  if (-not $verified) {
    throw "Remote GROWTH started, but authenticated tools/list did not verify exactly 64 tools. Check local logs before exposing it."
  }
}

if ($NoStart) {
  Write-Host 'Remote GROWTH Stable local runtime: INSTALLED (startup and inventory not verified)' -ForegroundColor Cyan
} else {
  Write-Host 'Remote GROWTH Stable local runtime: READY (64 tools verified)' -ForegroundColor Green
}
Write-Host ("Install root: " + $InstallRoot)
Write-Host "Bearer key remains local and was not printed."
if ($publicUrl) {
  Write-Host ("Planned public MCP URL: " + $publicUrl)
}
