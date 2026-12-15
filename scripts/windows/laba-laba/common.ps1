$script:LabaProductName = 'LABA-LABA Desktop'
$script:LabaGatewayPort = 17573
$script:LabaUpstreamPort = 17572
$script:LabaHealthPort = 17574
$script:LabaRuntimeTask = 'LABA-LABA Desktop Runtime'
$script:LabaTunnelTask = 'LABA-LABA Desktop Secure Tunnel'

function Get-LabaPaths {
  $root = Join-Path $env:LOCALAPPDATA 'otak-atik\laba-laba-desktop'
  [pscustomobject]@{
    Root = $root
    Runtime = Join-Path $root 'runtime'
    Tunnel = Join-Path $root 'tunnel'
    Commands = Join-Path $root 'commands'
    Logs = Join-Path $root 'logs'
    Consent = Join-Path $root 'full-access-consent.json'
  }
}

function Get-LabaRepositoryRoot {
  $candidate = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
  if (Test-Path -LiteralPath (Join-Path $candidate 'runtime\remote-growth-stable')) {
    return $candidate
  }
  return $null
}

function Get-LabaRuntimeSource {
  param([string]$ExplicitPath = '')
  if ($ExplicitPath) {
    if (-not (Test-Path -LiteralPath $ExplicitPath -PathType Container)) { throw 'Explicit runtime source does not exist.' }
    return (Resolve-Path -LiteralPath $ExplicitPath).Path
  }
  $repo = Get-LabaRepositoryRoot
  if ($repo) { return (Join-Path $repo 'runtime\remote-growth-stable') }
  $ownedCache = Join-Path (Get-LabaPaths).Root 'runtime-source\remote-growth-stable'
  if (Test-Path -LiteralPath $ownedCache) { return $ownedCache }
  $cached = Join-Path $env:LOCALAPPDATA 'otak-atik\runtime-source\remote-growth-stable'
  if (Test-Path -LiteralPath $cached) { return $cached }
  throw 'LABA-LABA runtime source was not found. Re-run START.cmd from the release bundle.'
}

function Resolve-LabaWindowsScript {
  param([Parameter(Mandatory)][string]$RelativePath)
  $candidates = @(
    (Join-Path (Join-Path (Get-LabaPaths).Root 'helpers') $RelativePath),
    [IO.Path]::GetFullPath((Join-Path $PSScriptRoot ('..\' + $RelativePath))),
    (Join-Path (Join-Path $HOME '.otak-atik\windows') $RelativePath)
  )
  foreach ($candidate in $candidates) {
    if (Test-Path -LiteralPath $candidate) { return $candidate }
  }
  throw "Required Windows helper was not found: $RelativePath"
}

function Assert-LabaProductPorts {
  param([Parameter(Mandatory)]$Paths, [string]$RuntimeSourceRoot = '')
  $helper = Join-Path $Paths.Runtime 'app\port-ownership.ps1'
  if ($RuntimeSourceRoot -or -not (Test-Path -LiteralPath $helper)) { $helper = Join-Path (Get-LabaRuntimeSource -ExplicitPath $RuntimeSourceRoot) 'port-ownership.ps1' }
  . $helper
  Assert-InstancePorts -Endpoints @(
    @{Port=$script:LabaGatewayPort;Path=(Join-Path $Paths.Runtime 'app\MCP_GATEWAY\gateway.py')},
    @{Port=$script:LabaUpstreamPort;Path=(Join-Path $Paths.Runtime '.venv\Scripts\windows-mcp.exe')},
    @{Port=$script:LabaHealthPort;Path=(Join-Path $Paths.Tunnel 'bin\tunnel-client.exe')}
  )
}

function Write-LabaJson {
  param([Parameter(Mandatory)]$Value, [int]$Depth = 8)
  $Value | ConvertTo-Json -Depth $Depth -Compress
}

function Save-LabaConsent {
  param([Parameter(Mandatory)]$Paths)
  New-Item -ItemType Directory -Force -Path $Paths.Root | Out-Null
  [ordered]@{
    schema_version = 1
    product = $script:LabaProductName
    access_mode = 'full'
    accepted_by = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    accepted_at = (Get-Date).ToUniversalTime().ToString('o')
    warning = 'Allows command execution and access to every mounted filesystem drive permitted to this Windows account.'
  } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $Paths.Consent -Encoding UTF8
  Protect-LabaCurrentUserFile -Path $Paths.Consent
}

function Test-LabaConsent {
  param([Parameter(Mandatory)]$Paths)
  if (-not (Test-Path -LiteralPath $Paths.Consent -PathType Leaf)) { return $false }
  try {
    $consent = Get-Content -Raw -LiteralPath $Paths.Consent | ConvertFrom-Json
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    return [bool](
      [int]$consent.schema_version -eq 1 -and
      [string]$consent.product -ceq $script:LabaProductName -and
      [string]$consent.access_mode -ceq 'full' -and
      [string]$consent.accepted_by -ceq $identity -and
      [datetime]::Parse([string]$consent.accepted_at).ToUniversalTime() -le [datetime]::UtcNow
    )
  } catch { return $false }
}

function Protect-LabaCurrentUserFile {
  param([Parameter(Mandatory)][string]$Path)
  $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
  $acl = [IO.File]::GetAccessControl($Path,[Security.AccessControl.AccessControlSections]::Access)
  $acl.SetAccessRuleProtection($true,$false)
  foreach ($rule in @($acl.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]))) { [void]$acl.RemoveAccessRuleSpecific($rule) }
  $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($sid,'FullControl','Allow')))
  [IO.File]::SetAccessControl($Path,$acl)
}

function Test-LabaOwnedRoot {
  param([Parameter(Mandatory)][string]$Path)
  $expected = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'otak-atik\laba-laba-desktop')).TrimEnd('\')
  $actual = [IO.Path]::GetFullPath($Path).TrimEnd('\')
  return $actual.Equals($expected, [StringComparison]::OrdinalIgnoreCase)
}

function Get-LabaProcess {
  param([Parameter(Mandatory)][string]$CommandFragment, [string]$Name = '')
  $escaped = [regex]::Escape($CommandFragment)
  @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
    (-not $Name -or $_.Name -ieq $Name) -and [string]$_.CommandLine -match $escaped
  })
}


function Assert-LabaOwnedTasks {
  param($Paths)
  $helper = Join-Path $Paths.Runtime 'app\port-ownership.ps1'
  if (-not (Test-Path -LiteralPath $helper)) { $helper = Join-Path (Get-LabaRuntimeSource) 'port-ownership.ps1' }
  . $helper
  $task = Get-ScheduledTask -TaskName $script:LabaRuntimeTask -ErrorAction SilentlyContinue
  if ($task -and -not (Test-InstanceRuntimeTask $task $Paths.Runtime)) { throw 'Runtime task belongs to another installation.' }
  $tunnel = Get-ScheduledTask -TaskName $script:LabaTunnelTask -ErrorAction SilentlyContinue
  if ($tunnel) {
    $actions = @($tunnel.Actions)
    if ($actions.Count -ne 1) { throw 'Unverified tunnel task.' }
    $action = $actions[0]
    $allowed = @((Join-Path $Paths.Commands 'start.ps1'), (Join-Path $HOME '.otak-atik\windows\laba-laba\start.ps1'))
    $valid = $false
    if ([string]$action.Execute -ieq 'powershell.exe' -or [string]$action.Execute -ieq (Join-Path $PSHOME 'powershell.exe')) {
      foreach ($path in $allowed) {
        if (Test-InstanceSupervisorProcess ([pscustomobject]@{Name='powershell.exe';CommandLine=[string]$action.Arguments}) $path) { $valid = $true }
      }
    }
    if (-not $valid) { throw 'Tunnel task belongs to another installation.' }
  }
}

function Wait-LabaRuntimeReady {
  param($Paths, [int]$TimeoutSeconds = 60)
  $config = Get-Content -Raw -LiteralPath (Join-Path $Paths.Runtime 'config.json') | ConvertFrom-Json
  $verify = Join-Path $Paths.Runtime 'app\verify_inventory.py'
  $auth = Join-Path $Paths.Runtime 'auth.key'
  $deadline = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
  do {
    if (Get-NetTCPConnection -LocalPort $script:LabaGatewayPort -State Listen -ErrorAction SilentlyContinue) {
      Assert-LabaProductPorts -Paths $Paths
$previousErrorAction = $ErrorActionPreference
try {
  $ErrorActionPreference = 'Continue'
  $raw = & $config.pythonExe $verify --url "http://127.0.0.1:$script:LabaGatewayPort/mcp" --auth-file $auth --expected 64 --timeout 10 2>$null | Select-Object -Last 1
  $inventoryExit = $LASTEXITCODE
} finally { $ErrorActionPreference = $previousErrorAction }
      if ($inventoryExit -eq 0) {
        try { $result = $raw | ConvertFrom-Json; if ($result.inventory_match -and $result.count -eq 64) {
          . (Join-Path $Paths.Runtime 'app\port-ownership.ps1')
          if (@(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction Stop | Where-Object { Test-InstanceSupervisorProcess $_ (Join-Path $Paths.Runtime 'supervisor.ps1') }).Count -eq 1) { return $result }
        } } catch {}
      }
    }
    Start-Sleep -Seconds 2
  } while ([DateTime]::UtcNow -lt $deadline)
  throw 'Authenticated runtime readiness deadline exceeded.'
}

function Assert-LabaNoReparseTree {
  param([string]$Path)
  $full = [IO.Path]::GetFullPath($Path)
  $ancestor = $full
  while ($ancestor) {
    if (Test-Path -LiteralPath $ancestor) {
      $item = Get-Item -LiteralPath $ancestor -Force -ErrorAction Stop
      if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Refusing a reparse-point path or ancestor.' }
    }
    $parent = [IO.Directory]::GetParent($ancestor)
    $ancestor = if ($parent) { $parent.FullName } else { $null }
  }
  if (-not (Test-Path -LiteralPath $full)) { return }
  $pending = New-Object 'System.Collections.Generic.Stack[string]'
  $pending.Push($full)
  while ($pending.Count) {
    foreach ($child in @(Get-ChildItem -LiteralPath ($pending.Pop()) -Force -ErrorAction Stop)) {
      if ($child.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Refusing a product tree containing reparse points.' }
      if ($child.PSIsContainer) { $pending.Push($child.FullName) }
    }
  }
}
