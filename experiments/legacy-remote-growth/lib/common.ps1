
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:LegacyRemoteDefaultInstallRoot = Join-Path $env:LOCALAPPDATA 'OtakAtik\LegacyRemote'
$script:LegacyRemoteDefaultTaskName = 'OtakAtik Legacy Remote AutoStart'
$script:LegacyRemoteDefaultPort = 18765
$script:LegacyRemoteDefaultPublicHttpsPort = 8443

function Assert-LegacyWindows {
    $isWindowsHost = $false

    $isWindowsVariable = Get-Variable -Name IsWindows -ErrorAction SilentlyContinue
    if ($isWindowsVariable) {
        $isWindowsHost = [bool]$isWindowsVariable.Value
    } elseif ($env:OS -eq 'Windows_NT' -or $PSVersionTable.PSEdition -eq 'Desktop') {
        $isWindowsHost = $true
    }

    if (-not $isWindowsHost) {
        throw 'Legacy Remote currently supports Windows only.'
    }
}

function Get-LegacyCurrentIdentity {
    return [Security.Principal.WindowsIdentity]::GetCurrent().Name
}

function Resolve-LegacyExecutable {
    param(
        [Parameter(Mandatory)][string]$Name,
        [string[]]$Fallbacks = @()
    )
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($candidate in $Fallbacks) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }
    return $null
}

function Get-LegacyWingetPath {
    return Resolve-LegacyExecutable -Name 'winget.exe'
}

function Get-LegacyUvPath {
    $fallbacks = @(
        (Join-Path $env:USERPROFILE '.local\bin\uv.exe'),
        (Join-Path $env:APPDATA 'Python\Scripts\uv.exe')
    )
    $versioned = Get-ChildItem -Path (Join-Path $env:APPDATA 'Python\Python*\Scripts\uv.exe') -File -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
    if ($versioned) { $fallbacks += $versioned.FullName }
    return Resolve-LegacyExecutable -Name 'uv.exe' -Fallbacks $fallbacks
}

function Get-LegacyWindowsMcpPath {
    return Resolve-LegacyExecutable -Name 'windows-mcp.exe' -Fallbacks @(
        (Join-Path $env:USERPROFILE '.local\bin\windows-mcp.exe')
    )
}

function Get-LegacyTailscalePath {
    $programFilesX86 = [Environment]::GetFolderPath('ProgramFilesX86')
    $fallbacks = @((Join-Path $env:ProgramFiles 'Tailscale\tailscale.exe'))
    if ($programFilesX86) {
        $fallbacks += (Join-Path $programFilesX86 'Tailscale\tailscale.exe')
    }
    return Resolve-LegacyExecutable -Name 'tailscale.exe' -Fallbacks $fallbacks
}

function New-LegacyBearerKey {
    $bytes = New-Object byte[] 32
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $rng.GetBytes($bytes)
    } finally {
        $rng.Dispose()
    }
    return [Convert]::ToBase64String($bytes).Replace('+','-').Replace('/','_').TrimEnd('=')
}

function Protect-LegacySecretFile {
    param([Parameter(Mandatory)][string]$Path)
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $acl = New-Object Security.AccessControl.FileSecurity
    $acl.SetAccessRuleProtection($true, $false)
    $rule = New-Object Security.AccessControl.FileSystemAccessRule(
        $identity,
        [Security.AccessControl.FileSystemRights]::FullControl,
        [Security.AccessControl.AccessControlType]::Allow
    )
    $acl.AddAccessRule($rule)
    Set-Acl -LiteralPath $Path -AclObject $acl
}

function Test-LegacyTcpPort {
    param([int]$Port, [int]$TimeoutMs = 800)
    try {
        $client = New-Object Net.Sockets.TcpClient
        $async = $client.BeginConnect('127.0.0.1', $Port, $null, $null)
        if (-not $async.AsyncWaitHandle.WaitOne($TimeoutMs)) {
            $client.Close()
            return $false
        }
        $client.EndConnect($async)
        $client.Close()
        return $true
    } catch {
        return $false
    }
}

function Get-LegacyPortOwnerPid {
    param([int]$Port)
    $conn = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($conn) { return [int]$conn.OwningProcess }
    return $null
}

function Get-LegacyProcessCommandLine {
    param([int]$ProcessId)
    $process = Get-CimInstance Win32_Process -Filter "ProcessId=$ProcessId" -ErrorAction SilentlyContinue
    if ($process) { return [string]$process.CommandLine }
    return ''
}

function Test-LegacyWindowsMcpIdentity {
    param(
        [Parameter(Mandatory)][int]$Port,
        [Parameter(Mandatory)][string]$AuthKey
    )
    if (-not (Test-LegacyTcpPort -Port $Port)) { return $false }
    $ownerPid = Get-LegacyPortOwnerPid -Port $Port
    if (-not $ownerPid) { return $false }
    $ownerCommand = Get-LegacyProcessCommandLine -ProcessId $ownerPid
    if ($ownerCommand -notmatch 'windows-mcp') { return $false }

    $payload = @{
        jsonrpc = '2.0'
        id = 1
        method = 'initialize'
        params = @{
            protocolVersion = '2025-06-18'
            capabilities = @{}
            clientInfo = @{
                name = 'otak-atik-legacy-remote-healthcheck'
                version = '1.0'
            }
        }
    } | ConvertTo-Json -Depth 8 -Compress

    try {
        Add-Type -AssemblyName System.Net.Http -ErrorAction SilentlyContinue
        $client = New-Object System.Net.Http.HttpClient
        $client.Timeout = [TimeSpan]::FromSeconds(8)
        $request = New-Object System.Net.Http.HttpRequestMessage([System.Net.Http.HttpMethod]::Post, "http://127.0.0.1:$Port/mcp")
        $request.Headers.Authorization = New-Object System.Net.Http.Headers.AuthenticationHeaderValue('Bearer', $AuthKey)
        $request.Headers.Accept.Add((New-Object System.Net.Http.Headers.MediaTypeWithQualityHeaderValue('application/json')))
        $request.Headers.Accept.Add((New-Object System.Net.Http.Headers.MediaTypeWithQualityHeaderValue('text/event-stream')))
        $request.Content = New-Object System.Net.Http.StringContent($payload, [Text.Encoding]::UTF8, 'application/json')
        $response = $client.SendAsync($request).GetAwaiter().GetResult()
        $ok = [int]$response.StatusCode -eq 200
        $response.Dispose()
        $request.Dispose()
        $client.Dispose()
        return $ok
    } catch {
        return $false
    }
}

function Get-LegacyTailscaleStatus {
    param([Parameter(Mandatory)][string]$TailscaleExe)
    try {
        $raw = (& $TailscaleExe status --json 2>$null) -join [Environment]::NewLine
        if (-not $raw) { return $null }
        return $raw | ConvertFrom-Json
    } catch {
        return $null
    }
}

function Get-LegacyTailscaleDnsName {
    param([Parameter(Mandatory)]$StatusObject)
    $dns = [string]$StatusObject.Self.DNSName
    if ([string]::IsNullOrWhiteSpace($dns)) { return $null }
    return $dns.TrimEnd('.')
}

function Get-LegacyPublicMcpUrl {
    param(
        [Parameter(Mandatory)][string]$DnsName,
        [Parameter(Mandatory)][int]$PublicHttpsPort
    )
    if ($PublicHttpsPort -eq 443) { return "https://$DnsName/mcp" }
    return "https://$($DnsName):$PublicHttpsPort/mcp"
}

function Read-LegacyConfig {
    param([Parameter(Mandatory)][string]$InstallRoot)
    $path = Join-Path $InstallRoot 'config.json'
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Config not found: $path"
    }
    return (Get-Content -Raw -LiteralPath $path | ConvertFrom-Json)
}

function Write-LegacyConfig {
    param(
        [Parameter(Mandatory)][string]$InstallRoot,
        [Parameter(Mandatory)]$Config
    )
    New-Item -ItemType Directory -Force -Path $InstallRoot | Out-Null
    $path = Join-Path $InstallRoot 'config.json'
    $Config | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $path -Encoding UTF8
}

function Get-LegacyAuthKey {
    param([Parameter(Mandatory)][string]$InstallRoot)
    $path = Join-Path $InstallRoot 'auth.key'
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Auth key not found: $path"
    }
    return (Get-Content -Raw -LiteralPath $path).Trim()
}

function Get-LegacyFunnelStatusText {
    param([Parameter(Mandatory)][string]$TailscaleExe)
    try {
        return ((& $TailscaleExe funnel status 2>&1) -join [Environment]::NewLine)
    } catch {
        return [string]$_
    }
}

function Test-LegacyFunnelPublicPortInUse {
    param(
        [Parameter(Mandatory)][string]$TailscaleExe,
        [Parameter(Mandatory)][int]$PublicHttpsPort
    )
    $text = Get-LegacyFunnelStatusText -TailscaleExe $TailscaleExe
    if ($text -match 'No serve config') { return $false }
    if ($PublicHttpsPort -eq 443) {
        return ($text -match 'https://[^\s/]+(?:/|\s)')
    }
    return ($text -match [regex]::Escape(":$PublicHttpsPort"))
}

function Get-LegacyHttpStatusCode {
    param(
        [Parameter(Mandatory)][string]$Url,
        [ValidateSet('GET','POST')][string]$Method = 'GET',
        [string]$BearerToken = '',
        [string]$Body = ''
    )
    try {
        Add-Type -AssemblyName System.Net.Http -ErrorAction SilentlyContinue
        $client = New-Object System.Net.Http.HttpClient
        $client.Timeout = [TimeSpan]::FromSeconds(20)
        $httpMethod = if ($Method -eq 'POST') { [System.Net.Http.HttpMethod]::Post } else { [System.Net.Http.HttpMethod]::Get }
        $request = New-Object System.Net.Http.HttpRequestMessage($httpMethod, $Url)
        if ($BearerToken) {
            $request.Headers.Authorization = New-Object System.Net.Http.Headers.AuthenticationHeaderValue('Bearer', $BearerToken)
        }
        $request.Headers.Accept.Add((New-Object System.Net.Http.Headers.MediaTypeWithQualityHeaderValue('application/json')))
        $request.Headers.Accept.Add((New-Object System.Net.Http.Headers.MediaTypeWithQualityHeaderValue('text/event-stream')))
        if ($Method -eq 'POST') {
            $request.Content = New-Object System.Net.Http.StringContent($Body, [Text.Encoding]::UTF8, 'application/json')
        }
        $response = $client.SendAsync($request).GetAwaiter().GetResult()
        $status = [int]$response.StatusCode
        $response.Dispose()
        $request.Dispose()
        $client.Dispose()
        return $status
    } catch {
        return $null
    }
}

function Test-LegacyPublicAuthGuard {
    param([Parameter(Mandatory)][string]$Url)
    $status = Get-LegacyHttpStatusCode -Url $Url -Method GET
    return ($status -eq 401)
}

function Get-LegacySupervisorProcesses {
    param([Parameter(Mandatory)][string]$SupervisorPath)
    $escaped = [regex]::Escape($SupervisorPath)
    return @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -eq 'powershell.exe' -and [string]$_.CommandLine -match $escaped
    })
}

function Register-LegacyAutoStartTask {
    param(
        [Parameter(Mandatory)][string]$TaskName,
        [Parameter(Mandatory)][string]$StartScript
    )
    $identity = Get-LegacyCurrentIdentity
    $argument = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $StartScript + '"'
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $argument
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $identity
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
    $principal = New-ScheduledTaskPrincipal -UserId $identity -LogonType Interactive -RunLevel Limited
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Description 'Starts the otak-atik Legacy Remote MCP bridge at Windows logon.' -Force | Out-Null
}

function Write-LegacyHeading {
    param([string]$Text)
    Write-Host ''
    Write-Host "=== $Text ===" -ForegroundColor Cyan
}
