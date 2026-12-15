# Only accept a listener whose command line or executable identifies this exact installation.
function Test-InstanceProcessPath {
  param($Process, [Parameter(Mandatory)][string]$ExpectedPath)
  if (-not $Process) { return $false }
  $full = [IO.Path]::GetFullPath($ExpectedPath)
  if ([string]$Process.ExecutablePath -ieq $full) { return $true }
  $pattern = '(?:^|[\s"])' + [regex]::Escape($full) + '(?=$|[\s"])'
  return [bool]([string]$Process.CommandLine -match $pattern)
}

function Assert-InstancePorts {
  param([Parameter(Mandatory)][hashtable[]]$Endpoints)
  $ports = @($Endpoints | ForEach-Object { [int]$_.Port })
  if (@($ports | Select-Object -Unique).Count -ne $ports.Count -or @($ports | Where-Object { $_ -lt 1024 -or $_ -gt 65535 }).Count) {
    throw 'Instance ports must be distinct and between 1024 and 65535.'
  }
  $listeners = @(Get-NetTCPConnection -State Listen -ErrorAction Stop)
  foreach ($endpoint in $Endpoints) {
    foreach ($listener in @($listeners | Where-Object { $_.LocalPort -eq [int]$endpoint.Port })) {
      $process = Get-CimInstance Win32_Process -Filter ('ProcessId=' + $listener.OwningProcess) -ErrorAction SilentlyContinue
      if ($listener.LocalAddress -ne '127.0.0.1' -or -not (Test-InstanceProcessPath -Process $process -ExpectedPath $endpoint.Path)) {
        throw "Port $($endpoint.Port) is occupied by a foreign or unverified listener (PID $($listener.OwningProcess)). No process will be stopped."
      }
    }
  }
}

# Supervisor identity requires the script to be the actual -File argument.
function Test-InstanceSupervisorProcess {
  param($Process, [Parameter(Mandatory)][string]$ExpectedPath)
  if (-not $Process -or [string]$Process.Name -ine 'powershell.exe') { return $false }
  $full = [IO.Path]::GetFullPath($ExpectedPath)
  $quoted = '"' + [regex]::Escape($full) + '"'
  $bare = [regex]::Escape($full)
  $pattern = '(?i)(?:^|\s)-File\s+(?:' + $quoted + '|' + $bare + ')(?=\s|$)'
  return [bool]([string]$Process.CommandLine -match $pattern)
}

function Test-InstanceRuntimeTask {
  param($Task, [Parameter(Mandatory)][string]$InstallRoot)
  if (-not $Task -or @($Task.Actions).Count -ne 1) { return $false }
  $action = $Task.Actions[0]
  $root = [IO.Path]::GetFullPath($InstallRoot)
  $hostPath = Join-Path $root 'app\task-host.py'
  $pythonw = Join-Path $root '.venv\Scripts\pythonw.exe'
  if ([string]$action.Execute -ieq $pythonw) {
    return ([string]$action.Arguments -ieq ('"' + $hostPath + '"'))
  }
  $exe = [string]$action.Execute
  if ($exe -ine 'powershell.exe' -and $exe -ine (Join-Path $PSHOME 'powershell.exe')) { return $false }
  return (Test-InstanceSupervisorProcess ([pscustomobject]@{Name='powershell.exe';CommandLine=[string]$action.Arguments}) (Join-Path $root 'supervisor.ps1'))
}
