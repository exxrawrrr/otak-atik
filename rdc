@echo off
setlocal DisableDelayedExpansion
set "RDC_SETUP_SELF=%~f0"
set "RDC_SETUP_PREVIEW="
set "RDC_SETUP_VERIFY="
if /i "%~1"=="--verify-download" set "RDC_SETUP_VERIFY=1"
if /i "%~1"=="--preview" set "RDC_SETUP_PREVIEW=1"
title EXXRAWRRR // RDC Setup 1.1
powershell.exe -NoLogo -NoProfile -Command "$raw=[IO.File]::ReadAllText($env:RDC_SETUP_SELF); $parts=[regex]::Split($raw,'(?m)^:__POWERSHELL__\r?$'); if($parts.Count -ne 2){throw 'Invalid setup payload'}; & ([scriptblock]::Create($parts[1]))"
set "RDC_SETUP_EXIT=%ERRORLEVEL%"
echo.
if not "%RDC_SETUP_EXIT%"=="0" echo Setup did not finish normally. Review the message above.
echo Press any key to close this window.
if not defined RDC_SETUP_VERIFY pause >nul
exit /b %RDC_SETUP_EXIT%
:__POWERSHELL__
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false) } catch {}
$ProgressPreference = 'Continue'
$version = '0.1.32'
$uri = 'https://github.com/desktop-commander/dc-launcher-public-releases/releases/download/v0.1.32/Desktop-Commander-Setup-0.1.32-x64.msi'
$sha = '1da78fcabcf12f4084a076a4127a3fbd2dc4be2a5215ce04b5df663acdad4ded'
$dashboard = 'https://mcp.desktopcommander.app/'
$plugin = 'https://chatgpt.com/plugins/plugin_asdk_app_6a057d268ebc81919918d37eec718425?category=developer-tools'
$help = 'https://desktopcommander.app/help/devices/launcher-faq'
$work = $null
$log = $null
$rebootNeeded = $false
$esc=[string][char]27
$ansi= -not [string]::IsNullOrEmpty($env:WT_SESSION)
$uiWidth=76
try { $uiWidth=[Math]::Max(54,[Math]::Min(86,$Host.UI.RawUI.WindowSize.Width-5)) } catch {}
function Ink([string]$s,[string]$rgb,[ConsoleColor]$fallback='Gray',[switch]$Inline) {
    if($ansi){$s=$esc+'[38;2;'+$rgb+'m'+$s+$esc+'[0m'}
    if($Inline){Write-Host $s -ForegroundColor $fallback -NoNewline}else{Write-Host $s -ForegroundColor $fallback}
}
function Line { Ink ('  '+([string][char]0x2500)*$uiWidth) '100;75;43' DarkYellow }
function Bar([int]$pct,[string]$caption='OVERALL') {
    $fill=[Math]::Floor($pct/4)
    $solid=([string][char]0x2588)*$fill
    $empty=([string][char]0x2591)*(25-$fill)
    Ink ('  | '+$caption+'  [') '160;167;180' Gray -Inline
    Ink $solid '250;190;72' Yellow -Inline
    Ink $empty '66;75;88' DarkGray -Inline
    Ink (']  {0,3}%' -f $pct) '239;151;55' DarkYellow
}
function Stage([int]$n,[string]$name,[string]$detail) {
    Write-Host ''
    Line
    Ink ('  | STEP {0:00}/05  {1}' -f $n,$name) '248;207;105' Yellow
    Ink ('  | '+$detail) '172;185;199' Gray
    Bar (($n-1)*20)
    Line
}
function OK([string]$s) { Ink '  | [OK] ' '89;202;159' Green -Inline; Write-Host $s -ForegroundColor Gray }
function Note([string]$s) { Ink '  | [..] ' '96;187;207' Cyan -Inline; Write-Host $s -ForegroundColor Gray }
function Warn([string]$s) { Ink '  | [!]  ' '248;183;77' Yellow -Inline; Write-Host $s -ForegroundColor Gray }
function Header {
    try { $Host.UI.RawUI.WindowTitle='EXXRAWRRR // RDC Setup 1.1' } catch {}
    Clear-Host
    $pixels=@(
    '11111011011011011011110001110011011011110011110011110',
    '11000011011011011011011011011011011011011011011011011',
    '11000001110001110011011011011011011011011011011011011',
    '11110000100000100011110011111011011011110011110011110',
    '11000001110001110011100011011011111011100011100011100',
    '11000011011011011011010011011011111011010011010011010',
    '11111011011011011011011011011001010011011011011011011'
    )
    $pixels=@($pixels[0]) + $pixels + @($pixels[6],'0'*$pixels[0].Length)
    $palette=@('255;231;148','255;219;109','247;190;72','237;148;46','213;111;36')
    $fallback=@('Yellow','Yellow','Yellow','DarkYellow','DarkYellow')
    for($i=0;$i -lt 10;$i+=2){
        $r=[Text.StringBuilder]::new()
        for($j=0;$j -lt $pixels[0].Length;$j++){
            $a=$pixels[$i][$j] -eq '1'; $b=$pixels[$i+1][$j] -eq '1'
            $ch=if($a -and $b){[char]0x2588}elseif($a){[char]0x2580}elseif($b){[char]0x2584}else{' '}
            [void]$r.Append($ch)
        }
        Ink ('  '+$r.ToString()) $palette[($i/2)] $fallback[($i/2)]
    }
    Ink '  R E M O T E   D E S K T O P   /   O N E - C L I C K' '242;207;120' Yellow
    Ink ('  by EXXRAWRRR  |  Windows x64  |  setup 1.1 / launcher '+$version) '179;191;205' Gray
    Ink '  Independent setup helper. Desktop Commander is a third-party product.' '137;151;169' Gray
    Write-Host ''
    Line
}
function OpenPage([string]$url,[string]$label) {
    try { Start-Process -FilePath $url -ErrorAction Stop; OK ($label+' opened in default browser.') }
    catch { Warn ($label+': open this URL manually: '+$url) }
}
function FindLauncher {
    $roots = @(
        [Environment]::GetFolderPath('Programs'),
        [Environment]::GetFolderPath('CommonPrograms')
    )
    foreach ($root in $roots) {
        if ($root -and (Test-Path -LiteralPath $root)) {
            $link = Get-ChildItem -LiteralPath $root -Filter '*.lnk' -Recurse -ErrorAction SilentlyContinue |
                Where-Object { $_.BaseName -match '^Desktop Commander( Launcher)?$' } | Select-Object -First 1
            if ($link) { return $link.FullName }
        }
    }
    return $null
}
try {
    Header
    if ($env:RDC_SETUP_PREVIEW -eq '1') {
        Ink '  | PREVIEW SESSION / NO INSTALLATION' '97;199;208' Cyan
        Ink '  | Demonstration only. All stage outcomes below are simulated.' '238;151;80' Yellow
        Line
        Stage 1 'SYSTEM CHECK' 'Windows architecture / existing installation'
        OK 'Demo: Windows x64 detected'
        Stage 2 'OFFICIAL DOWNLOAD' 'Official MSI / SHA-256 integrity check'
        Note 'Demo: package verification'
        Stage 3 'LAUNCHER INSTALLATION' 'Official MSI wizard'
        Note 'Demo: launcher installation'
        Stage 4 'ACCOUNT & CHATGPT' 'Browser onboarding / user authorization'
        Note 'Demo: account and plugin pages'
        Stage 5 'VERIFY CONNECTION' 'Read-only device test / restart acceptance'
        Note 'Demo: user verification required'
        Bar 100
        Line
        Ink '  PREVIEW COMPLETE / Nothing downloaded or installed.' '248;207;105' Yellow
        exit 0
    }
    Ink '  | SESSION / USER CONSENT' '103;203;215' Cyan
    Ink '  | AI access to local files and terminal requires your permission.' '201;210;222' Gray
    Ink '  | Use only a computer you own or are authorized to manage.' '201;210;222' Gray
    Ink '  | Sign-in and ChatGPT authorization remain under your control.' '201;210;222' Gray
    Ink '  | No credential collection. No antivirus changes or custom services.' '153;167;184' Gray
    Line
    Ink '  | WORKFLOW / 05 STAGES' '248;207;105' Yellow
    Ink '  | 01  System check       02  Official download' '179;191;205' Gray
    Ink '  | 03  Install launcher   04  Account & ChatGPT' '179;191;205' Gray
    Ink '  | 05  Verify connection' '179;191;205' Gray
    Bar 0
    Line
    if ($env:RDC_SETUP_VERIFY -ne '1') {
    $agree = Read-Host '  Continue with official installation? [Y/N]'
    if ($agree -notmatch '^(y|yes)$') { Note 'Cancelled. No installation started.'; exit 0 }

    } else { Note 'Verification only: no MSI or browser will be started.' }
    Stage 1 'SYSTEM CHECK' 'Operating system, CPU architecture and existing setup'
    if ($env:OS -ne 'Windows_NT' -or [Environment]::OSVersion.Version.Major -lt 10) { throw 'This helper requires Windows 10/11.' }
    $arch = $env:PROCESSOR_ARCHITEW6432
    if (-not $arch) { $arch = $env:PROCESSOR_ARCHITECTURE }
    if ($arch -ne 'AMD64') { throw ('This helper supports Windows x64 only. Detected: '+$arch) }
    OK 'Windows x64 detected.'
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    if ($env:RDC_SETUP_VERIFY -ne '1' -and $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Warn 'An elevated console was detected. Normal user mode is recommended.'
        Warn 'If you used a different administrator account, cancel and run as your own Windows user.'
        if ((Read-Host '  Continue under the current Windows account? [Y/N]') -notmatch '^(y|yes)$') { exit 0 }
    }
    $existing = @(Get-ItemProperty -Path @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*') -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match '^Desktop Commander( Launcher)?$' })
    $skip = $false
    if ($env:RDC_SETUP_VERIFY -ne '1' -and $existing.Count -gt 0) {
        foreach ($item in $existing) { Note ('Existing installation: '+$item.DisplayName+' '+$item.DisplayVersion) }
        $choice = Read-Host '  Keep installed version and go directly to account setup? [Y/N]'
        $skip = $choice -match '^(y|yes)$'
    }
    if ($env:RDC_SETUP_VERIFY -ne '1') {
    Warn 'If you use an older terminal-based RDC agent, stop it and disable its old startup entry before switching.'
    Warn 'Do not stop your only remote access session. This helper never stops an existing agent automatically.'
    if ((Read-Host '  Continue with setup? [Y/N]') -notmatch '^(y|yes)$') { exit 0 }

    }
    Stage 2 'OFFICIAL DOWNLOAD' 'Pinned GitHub release and SHA-256 integrity check'
    if (-not $skip) {
        $work = Join-Path ([IO.Path]::GetTempPath()) ('RDC-Setup-'+[guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $work | Out-Null
        $msi = Join-Path $work 'Desktop-Commander-Setup-x64.msi'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Note ('Downloading official v'+$version+' (approximately 181 MB).')
        $req = [Net.HttpWebRequest]::Create($uri)
        $req.UserAgent = 'RDC-Setup-Helper/1.0'
        $req.Timeout = 120000
        $req.ReadWriteTimeout = 120000
        $req.AllowAutoRedirect = $true
        $response = $null; $stream = $null; $output = $null
        try {
            $response = $req.GetResponse()
            if ($response.ResponseUri.Scheme -ne 'https') { throw 'Unexpected non-HTTPS download destination.' }
            $total = $response.ContentLength
            $stream = $response.GetResponseStream()
            $output = [IO.File]::Open($msi,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
            $buffer = New-Object byte[] 65536
            $done = [long]0
            $watch = [Diagnostics.Stopwatch]::StartNew()
            while (($count = $stream.Read($buffer,0,$buffer.Length)) -gt 0) {
                $output.Write($buffer,0,$count); $done += $count
                if ($watch.ElapsedMilliseconds -ge 250) {
                    $status = '{0:N1} MB received' -f ($done/1MB)
                    if ($total -gt 0) {
                        $pct = [int][Math]::Min(100,[Math]::Floor(100.0*$done/$total))
                        Write-Progress -Activity 'Downloading official MSI' -Status $status -PercentComplete $pct
                    } else { Write-Progress -Activity 'Downloading official MSI' -Status $status }
                    $watch.Restart()
                }
            }
            if ($total -gt 0 -and $done -ne $total) { throw 'Incomplete download.' }
        } finally {
            if ($output) { $output.Dispose() }; if ($stream) { $stream.Dispose() }; if ($response) { $response.Dispose() }
            Write-Progress -Activity 'Downloading official MSI' -Completed
        }
        $actual = (Get-FileHash -LiteralPath $msi -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -ne $sha) { throw 'SHA-256 mismatch. Installation blocked. Do not run this file.' }
        OK 'Official published SHA-256 matched.'
        if ($env:RDC_SETUP_VERIFY -eq '1') { OK 'DOWNLOAD VERIFIED / NO INSTALLATION'; exit 0 }
    } else { Note 'Download skipped at your request.' }

    if ($env:RDC_SETUP_VERIFY -eq '1') { throw 'Verification mode reached an unexpected state' }
    Stage 3 'LAUNCHER INSTALLATION' 'Official MSI wizard / no silent access grants'
    if (-not $skip) {
        $logDir = Join-Path $env:LOCALAPPDATA 'RDC-Setup-Helper'
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
        $log = Join-Path $logDir ('install-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.log')
        Note 'Complete the official installer window. Approve Windows UAC only if requested by the installer.'
        $arguments = '/i "'+$msi+'" /norestart /L*v "'+$log+'"'
        $proc = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\msiexec.exe') -ArgumentList $arguments -Wait -PassThru
        if ($proc.ExitCode -eq 1602) { throw 'Installation cancelled by user.' }
        if ($proc.ExitCode -notin @(0,3010,1641)) { throw ('MSI installation failed with exit code '+$proc.ExitCode) }
        if ($proc.ExitCode -in @(3010,1641)) { $rebootNeeded = $true; Warn 'Windows restart required by installer.' }
        OK ('MSI completed (exit code '+$proc.ExitCode+').')
    } else { Note 'Kept existing installation; no MSI executed.' }
    if (-not $rebootNeeded) {
        $link = FindLauncher
        if ($link) {
            try { Start-Process -FilePath $link -ErrorAction Stop; OK 'Launcher Start menu shortcut opened.' }
            catch { Warn 'Open Desktop Commander manually from the Start menu.' }
        } else { Note 'If Launcher is not open, search Desktop Commander in the Start menu.' }
    }

    Stage 4 'ACCOUNT & CHATGPT' 'Open official account dashboard and plugin page'
    OpenPage $dashboard 'Desktop Commander dashboard'
    OpenPage $plugin 'ChatGPT plugin page'
    Write-Host '  1. In Launcher, follow its own sign-in/pairing flow.' -ForegroundColor White
    Write-Host '  2. Use your own Desktop Commander account in both flows.' -ForegroundColor White
    Write-Host '  3. In ChatGPT, click Connect and approve the requested access.' -ForegroundColor White
    Write-Host '  4. In Launcher tray > Device, wait for the green indicator.' -ForegroundColor White
    if ($rebootNeeded) { Warn 'Restart Windows before completing device pairing if necessary.' }
    Note 'Browser pages may open as tabs. Authentication may open an additional browser window.'
    [void](Read-Host '  Press Enter to view the final connection test')

    Stage 5 'VERIFY YOUR CONNECTION' 'Read-only test and restart acceptance check'
    Write-Host '  In a ChatGPT chat using Remote Desktop Commander, send:' -ForegroundColor Gray
    Write-Host '  List the files in my Downloads folder. Read-only, do not modify anything.' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '  Restart Windows, sign in, and repeat the same read-only test.' -ForegroundColor Gray
    Write-Host '  Launcher should start automatically after Windows sign-in.' -ForegroundColor Gray
    Write-Host '  If the tray icon stays red, open Device > Restart after internet is ready.' -ForegroundColor Gray
    Write-Host '  No supported auto-start before Windows user sign-in.' -ForegroundColor Gray
    Write-Host '  Launcher is beta. Connection availability can depend on your ChatGPT plan.' -ForegroundColor DarkGray
    Line
    Bar 100
    Ink '  HELPER STEPS COMPLETE / CONNECTION TEST REQUIRED' '248;207;105' Yellow
    if ($skip) { Note 'Installed version was retained; installation integrity was not rechecked.' }
    if ($rebootNeeded) { Warn 'Windows restart pending.' }
    Warn 'Account pairing, live access and post-restart connection are NOT verified by this helper.'
    Write-Host ('  Help: '+$help) -ForegroundColor DarkGray
    if ($log) { Write-Host ('  Local MSI log: '+$log) -ForegroundColor DarkGray }
    exit 0
} catch {
    Write-Host ''
    Write-Host ('  [ERROR] '+$_.Exception.Message) -ForegroundColor Red
    if ($log) { Write-Host ('  Local MSI log: '+$log) -ForegroundColor Gray }
    Write-Host ('  Official help: '+$help) -ForegroundColor Gray
    exit 1
} finally {
    if ($work -and (Test-Path -LiteralPath $work)) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
