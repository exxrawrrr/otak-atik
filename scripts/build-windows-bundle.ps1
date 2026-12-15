[CmdletBinding()]
param(
  [string]$OutputRoot = "",
  [string]$Version = ""
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not $Version) {
  $manifest = Get-Content -Raw -LiteralPath (Join-Path $repoRoot "package.json") | ConvertFrom-Json
  $Version = [string]$manifest.version
}
if (-not $OutputRoot) {
  $OutputRoot = Join-Path $repoRoot "dist"
}

$bundleName = "OTAK-ATIK-Windows-v$Version"
$stage = Join-Path $OutputRoot $bundleName
$zip = Join-Path $OutputRoot ($bundleName + ".zip")
$shaFile = $zip + ".sha256"

if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
if (Test-Path -LiteralPath $shaFile) { Remove-Item -LiteralPath $shaFile -Force }

New-Item -ItemType Directory -Force -Path $stage | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $stage "scripts") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $stage "config\browser-bridge") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $stage "runtime") | Out-Null

foreach ($name in @("START.cmd","STATUS.cmd","REPAIR.cmd","LICENSE","NOTICE")) {
  Copy-Item -LiteralPath (Join-Path $repoRoot $name) -Destination (Join-Path $stage $name) -Force
}

Copy-Item -LiteralPath (Join-Path $repoRoot "scripts\install.ps1") -Destination (Join-Path $stage "scripts\install.ps1") -Force
Copy-Item -LiteralPath (Join-Path $repoRoot "scripts\windows") -Destination (Join-Path $stage "scripts\windows") -Recurse -Force
Copy-Item -LiteralPath (Join-Path $repoRoot "runtime\remote-growth-stable") -Destination (Join-Path $stage "runtime\remote-growth-stable") -Recurse -Force
Copy-Item -LiteralPath (Join-Path $repoRoot "config\default.json") -Destination (Join-Path $stage "config\default.json") -Force
Copy-Item -LiteralPath (Join-Path $repoRoot "config\browser-bridge\mcp-superassistant.json") -Destination (Join-Path $stage "config\browser-bridge\mcp-superassistant.json") -Force

@"
OTAK-ATIK — LABA-LABA Desktop
Version $Version

OTAK-ATIK Desktop

FIRST TIME
1. Extract this ZIP to a normal folder.
2. Double-click START.cmd.
3. Read the full-access warning and type FULL ACCESS once if you agree.
4. Enter your OpenAI Tunnel ID and Runtime API Key when prompted.

INSTALLATION EXPERIENCE
- START opens the product wizard directly in PowerShell.
- Six numbered stages show progress; no Git or Node.js is required.
- START.cmd -CheckPrerequisites -AsJson checks Windows and uv/WinGet without installing.
- Choose LOCAL at the Tunnel ID prompt if you want to configure the tunnel later.
- Local runtime readiness is separate from tunnel readiness and ChatGPT pairing.

AFTER SETUP
START.cmd  = install, resume, or reconnect LABA-LABA Desktop
STATUS.cmd = check the runtime and secure tunnel
REPAIR.cmd = restart only LABA-LABA-owned components
Installed launchers are saved in the product's local application data directory.

Security rules:
- setup requires one explicit full-access consent;
- the local Remote GROWTH bearer credential stays local;
- the OpenAI Runtime API Key is stored only when protected with current-user Windows DPAPI;
- the gateway binds to loopback and remote ingress uses OpenAI Secure MCP Tunnel;
- OTAK-ATIK will not kill unrelated processes that own its configured ports;
- readiness requires an authenticated inventory of exactly 64 tools.

After the first START, the installer creates START.cmd, STATUS.cmd and REPAIR.cmd
under %LOCALAPPDATA%\otak-atik\laba-laba-desktop. Keep the extracted ZIP for recovery.
Pairing guide: https://developers.openai.com/api/docs/guides/secure-mcp-tunnels
"@ | Set-Content -LiteralPath (Join-Path $stage "README-FIRST.txt") -Encoding UTF8

Set-Content -LiteralPath (Join-Path $stage "VERSION.txt") -Value $Version -Encoding ASCII

$forbiddenNames = @("auth.key","composio.json","setup-state.json",".env")
$forbiddenPatterns = @(
  '[A-Z]:\\{1,2}[A-Z0-9_-]+_DATA\b',
  'C:\\{1,2}Users\\{1,2}User\b',
  '\btail[0-9a-f]{6,}\b',
  '\b[A-Z0-9._%+-]+@(?:gmail|yahoo|outlook|hotmail)\.com\b',
  '\bgrowth-(?!(?:stable|native|git)\b)[a-z0-9_-]{4,}\b',
  '\b[a-z0-9-]+\.co\.id\b'
)

$badNames = @(Get-ChildItem -LiteralPath $stage -Recurse -Force -File | Where-Object {
  $forbiddenNames -contains $_.Name
})
if ($badNames.Count -gt 0) {
  throw ("Release bundle contains forbidden runtime/secret files: " + (($badNames.FullName) -join ", "))
}

$findings = @()
Get-ChildItem -LiteralPath $stage -Recurse -File | ForEach-Object {
  $path = $_.FullName
  foreach ($pattern in $forbiddenPatterns) {
    $match = Select-String -LiteralPath $path -Pattern $pattern -ErrorAction SilentlyContinue
    if ($match) { $findings += $match }
  }
}
if ($findings.Count -gt 0) {
  $findings | Format-Table Path,LineNumber -AutoSize
  throw "Release bundle contains machine-specific or private identity data."
}

Compress-Archive -Path (Join-Path $stage "*") -DestinationPath $zip -CompressionLevel Optimal -Force
$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLowerInvariant()
Set-Content -LiteralPath $shaFile -Value ($hash + "  " + (Split-Path -Leaf $zip)) -Encoding ASCII

$result = [ordered]@{
  version = $Version
  bundle = $zip
  sha256 = $hash
  files = @(Get-ChildItem -LiteralPath $stage -Recurse -File).Count
  size_bytes = (Get-Item -LiteralPath $zip).Length
}

$result | ConvertTo-Json -Compress
