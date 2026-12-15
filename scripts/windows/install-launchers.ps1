[CmdletBinding()]
param(
  [string]$RuntimeRoot = (Join-Path $HOME ".otak-atik\windows"),
  [string]$SourceRoot = ""
)

$ErrorActionPreference = "Stop"

$desktop = [Environment]::GetFolderPath("Desktop")
if (-not $desktop) {
  throw "Unable to resolve Desktop folder."
}

$target = Join-Path $desktop "OTAK-ATIK"
$advanced = Join-Path $target "ADVANCED"
New-Item -ItemType Directory -Force -Path $target | Out-Null
New-Item -ItemType Directory -Force -Path $advanced | Out-Null

# Remove only launcher names that this project itself created in older versions.
$legacyRootLaunchers = @(
  "01 - START REMOTE DESKTOP.bat",
  "02 - STATUS.bat",
  "03 - OPEN SETUP PAGES.bat",
  "04 - START BROWSER BRIDGE - OPTIONAL.bat",
  "05 - STOP REMOTE DESKTOP.bat",
  "06 - SETUP CODEX LOCAL MCP - NO REMOTE QUOTA.bat",
  "07 - WHICH MODE SHOULD I USE.bat"
)

foreach ($name in $legacyRootLaunchers) {
  $old = Join-Path $target $name
  if (Test-Path $old) {
    Remove-Item -LiteralPath $old -Force
  }
}

$premiumLauncher = Join-Path $RuntimeRoot "premium-launcher.ps1"

$startContent = @"
@echo off
setlocal
title LABA-LABA Desktop Setup
chcp 65001 >nul 2>&1
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "$premiumLauncher" -Mode Start %*
exit /b %ERRORLEVEL%
"@
Set-Content -Path (Join-Path $target "START.cmd") -Value $startContent -Encoding ASCII

$statusContent = @"
@echo off
setlocal
title OTAK-ATIK STATUS
chcp 65001 >nul 2>&1
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "$premiumLauncher" -Mode Status %*
exit /b %ERRORLEVEL%
"@
Set-Content -Path (Join-Path $target "STATUS.cmd") -Value $statusContent -Encoding ASCII

$repairContent = @"
@echo off
setlocal
title OTAK-ATIK REPAIR
chcp 65001 >nul 2>&1
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "$premiumLauncher" -Mode Repair %*
exit /b %ERRORLEVEL%
"@
Set-Content -Path (Join-Path $target "REPAIR.cmd") -Value $repairContent -Encoding ASCII

$advancedLaunchers = @(
  @{ Name = "START REMOTE DESKTOP.bat"; Script = "start-remote-desktop.ps1" },
  @{ Name = "LEGACY STATUS.bat"; Script = "status.ps1" },
  @{ Name = "OPEN SETUP PAGES.bat"; Script = "open-setup-pages.ps1" },
  @{ Name = "START BROWSER BRIDGE - OPTIONAL.bat"; Script = "start-browser-bridge.ps1" },
  @{ Name = "STOP REMOTE DESKTOP.bat"; Script = "stop-remote-desktop.ps1" },
  @{ Name = "SETUP CODEX LOCAL MCP.bat"; Script = "setup-codex-local-mcp.ps1" },
  @{ Name = "TRANSPORT GUIDE.bat"; Script = "show-transport-guide.ps1" }
)

foreach ($item in $advancedLaunchers) {
  $script = Join-Path $RuntimeRoot $item.Script
  $bat = Join-Path $advanced $item.Name

  $content = @"
@echo off
title OTAK-ATIK Advanced
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$script"
if errorlevel 1 pause
"@

  Set-Content -Path $bat -Value $content -Encoding ASCII
}

$readme = @"
LABA-LABA DESKTOP by OTAK-ATIK

Primary actions:
  START.cmd   - one-time full-access consent, setup, or reconnect
  STATUS.cmd  - runtime, 64-tool inventory, and secure-tunnel health
  REPAIR.cmd  - restart only LABA-LABA-owned components

START, STATUS, and REPAIR automatically open the premium OTAK-ATIK terminal UI
when Windows Terminal is available. CI/headless usage falls back safely to
plain PowerShell output.

The main folder is intentionally simple so a new user does not need
to understand MCP, ports, bearer authentication, or transport internals.

Advanced / historical utilities are kept under:
  ADVANCED\

Created by Rafdi D. Ulhaq - exxrawrrr
"@

Set-Content -Path (Join-Path $target "README.txt") -Value $readme -Encoding UTF8

Write-Host ("Desktop launchers ready: " + $target) -ForegroundColor Green
Write-Host "  START.cmd  STATUS.cmd  REPAIR.cmd" -ForegroundColor Cyan
Write-Host ("Advanced utilities: " + $advanced) -ForegroundColor DarkGray
