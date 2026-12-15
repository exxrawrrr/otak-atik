import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import { spawnSync } from "node:child_process";

const productRoot = "scripts/windows/laba-laba";

function runPowerShell(args) {
  const env = { ...process.env };
  // pwsh exports a PowerShell 7 PSModulePath that can make Windows PowerShell
  // select incompatible inbox modules. Let powershell.exe rebuild its defaults.
  for (const key of Object.keys(env)) {
    if (key.toLowerCase() === "psmodulepath") delete env[key];
  }
  return spawnSync(
    "powershell.exe",
    ["-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass", ...args],
    { cwd: process.cwd(), encoding: "utf8", env }
  );
}

test("LABA-LABA Desktop ships complete lifecycle commands", () => {
  for (const file of [
    `${productRoot}/setup.ps1`,
    `${productRoot}/start.ps1`,
    `${productRoot}/status.ps1`,
    `${productRoot}/repair.ps1`,
    `${productRoot}/stop.ps1`,
    `${productRoot}/update.ps1`,
    `${productRoot}/uninstall.ps1`,
    `${productRoot}/acceptance.ps1`
  ]) {
    assert.equal(fs.existsSync(file), true, `missing ${file}`);
  }
});

test("non-interactive setup refuses implicit full access", { skip: process.platform !== "win32" }, () => {
  const result = runPowerShell([
    "-File",
    `${productRoot}/setup.ps1`,
    "-DryRun",
    "-NonInteractive",
    "-AsJson"
  ]);

  assert.notEqual(result.status, 0);
  assert.match(`${result.stdout}\n${result.stderr}`, /EnableFullAccess/);
});

test("recorded full-access consent supports non-interactive resume", { skip: process.platform !== "win32" }, () => {
  const result = runPowerShell(["-Command", String.raw`
    $ErrorActionPreference='Stop'
    $previous=$env:LOCALAPPDATA
    $dir=Join-Path ([IO.Path]::GetTempPath()) ('laba-consent-test-'+[guid]::NewGuid().ToString('N'))
    try {
      $env:LOCALAPPDATA=$dir
      . ./scripts/windows/laba-laba/common.ps1
      Save-LabaConsent -Paths (Get-LabaPaths)
      & ./scripts/windows/laba-laba/setup.ps1 -DryRun -NonInteractive -SkipAuthentication -AsJson
    } finally {
      $env:LOCALAPPDATA=$previous
      Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
    }
  `]);

  assert.equal(result.status, 0, result.stderr || result.stdout);
  const payload = JSON.parse(result.stdout.trim());
  assert.equal(payload.ok, true);
  assert.equal(payload.access_mode, "full");
  assert.equal(payload.mutated, false);
});

test("lifecycle lock serializes mutating product commands", { skip: process.platform !== "win32" }, () => {
  const result = runPowerShell(["-Command", String.raw`
    $ErrorActionPreference='Stop'
    $previous=$env:LOCALAPPDATA
    $dir=Join-Path ([IO.Path]::GetTempPath()) ('laba-lock-test-'+[guid]::NewGuid().ToString('N'))
    try {
      $env:LOCALAPPDATA=$dir
      . ./scripts/windows/laba-laba/common.ps1
      . ./scripts/windows/laba-laba/transaction.ps1
      $paths=Get-LabaPaths
      $first=Enter-LabaLifecycleLock $paths
      try {
        $blocked=$false
        try { $second=Enter-LabaLifecycleLock $paths }
        catch {
          if ($_.Exception.Message -notmatch 'already running') { throw }
          $blocked=$true
        }
        finally { if ($second) { $second.Dispose() } }
        if (-not $blocked) { throw 'Concurrent lifecycle operation was not blocked.' }
      } finally { $first.Dispose() }
      $after=Enter-LabaLifecycleLock $paths
      $after.Dispose()
    } finally {
      $env:LOCALAPPDATA=$previous
      Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
    }
  `]);

  assert.equal(result.status, 0, result.stderr || result.stdout);
});

test("full-access dry run is deterministic and requires no credentials", { skip: process.platform !== "win32" }, () => {
  const result = runPowerShell([
    "-File",
    `${productRoot}/setup.ps1`,
    "-DryRun",
    "-NonInteractive",
    "-EnableFullAccess",
    "-AsJson"
  ]);

  assert.equal(result.status, 0, result.stderr || result.stdout);
  const payload = JSON.parse(result.stdout.trim());
  assert.equal(payload.ok, true);
  assert.equal(payload.product, "LABA-LABA Desktop");
  assert.equal(payload.access_mode, "full");
  assert.equal(payload.gateway_port, 17573);
  assert.equal(payload.upstream_port, 17572);
  assert.equal(payload.runtime_task, "LABA-LABA Desktop Runtime");
  assert.equal(payload.tunnel_task, "LABA-LABA Desktop Secure Tunnel");
  assert.equal(payload.mutated, false);
});

test("runtime installer supports full access without rotating credentials on update", () => {
  const installer = fs.readFileSync(
    "scripts/windows/remote-growth-stable/install-runtime.ps1",
    "utf8"
  );

  assert.match(installer, /\[switch\]\$FullAccess/);
  assert.match(installer, /\[switch\]\$RotateCredential/);
  assert.match(installer, /Get-PSDrive[\s\S]*FileSystem/);
  assert.doesNotMatch(installer, /\$Force\s+-or\s+-not\s+\(Test-Path\s+-LiteralPath\s+\$AuthFile\)/);
});

test("secure tunnel forwards the local bearer without embedding it in the profile", () => {
  const productSetup = fs.readFileSync(`${productRoot}/setup.ps1`, "utf8");
  const tunnelSetup = fs.readFileSync(
    "scripts/windows/remote-growth-native/setup-tunnel.ps1",
    "utf8"
  );

  assert.match(productSetup, /McpAuthorizationFile/);
  assert.match(productSetup, /Bearer\s+\$localBearer/);
  assert.match(tunnelSetup, /TunnelClientVersion\s*=\s*'v0\.0\.23'/);
  const profileAuth = fs.readFileSync("scripts/windows/remote-growth-native/profile-auth.ps1", "utf8");
  assert.match(profileAuth, /mcp:[\s\S]*extra_headers:[\s\S]*Authorization:/);
  assert.match(profileAuth, /oauth_discovery:\s*disabled/);
  assert.match(tunnelSetup, /platform\.openai\.com\/settings\/organization\/tunnels/);
  assert.match(tunnelSetup, /platform\.openai\.com\/settings\/organization\/api-keys/);
});

test("Windows-MCP stateless mode uses its supported CLI flag", () => {
  const supervisor = fs.readFileSync(
    "runtime/remote-growth-stable/supervisor.ps1",
    "utf8"
  );
  assert.match(supervisor, /"--stateless-http"/);
  assert.match(supervisor, /"--exclude-tools",\$excludedTools/);
  assert.doesNotMatch(supervisor, /"--tools",\$tools/);
  assert.doesNotMatch(supervisor, /WINDOWS_MCP_STATELESS_HTTP/);
});

test("uninstall supports a side-effect-free WhatIf audit", { skip: process.platform !== "win32" }, () => {
  const uninstall = fs.readFileSync(`${productRoot}/uninstall.ps1`, "utf8");
  assert.match(uninstall, /SupportsShouldProcess/);
  assert.match(uninstall, /\$PSCmdlet\.ShouldProcess/);

  const result = runPowerShell([
    "-File",
    `${productRoot}/uninstall.ps1`,
    "-WhatIf",
    "-NonInteractive",
    "-AsJson"
  ]);
  assert.equal(result.status, 0, result.stderr || result.stdout);
  const payload = JSON.parse(result.stdout.trim().split(/\r?\n/).at(-1));
  assert.equal(payload.ok, true);
  assert.equal(payload.removed, false);
});

test("product documentation covers the complete user lifecycle", () => {
  const readme = fs.readFileSync("README.md", "utf8");
  for (const heading of [
    "LABA-LABA Desktop",
    "Quick installation",
    "Authentication",
    "Automatic startup",
    "Permissions and full access",
    "Troubleshooting",
    "Updating",
    "Uninstallation",
    "Security",
    "Known limitations",
    "Architecture"
  ]) {
    assert.match(readme, new RegExp(heading, "i"), `missing documentation: ${heading}`);
  }
  assert.match(readme, /Remote Desktop Commander/);
  assert.match(readme, /still works and remains useful/i);
  assert.match(readme, /Working paths may coexist/i);
});

test("packaged START dry run bypasses bootstrap", { skip: process.platform !== "win32" }, () => {
  const result = runPowerShell([
    "-File", "scripts/windows/premium-launcher.ps1",
    "-Mode", "Start", "-BootstrapRoot", ".",
    "-DryRun", "-NonInteractive", "-EnableFullAccess", "-AsJson"
  ]);
  assert.equal(result.status, 0, result.stderr || result.stdout);
  const payload = JSON.parse(result.stdout.trim());
  assert.equal(payload.mutated, false);
  assert.equal(payload.connected, false);
  assert.equal(payload.product, "LABA-LABA Desktop");
});

test("port ownership requires the exact installation path", { skip: process.platform !== "win32" }, () => {
  const result = runPowerShell(["-Command", String.raw`
    $ErrorActionPreference='Stop'
    . ./runtime/remote-growth-stable/port-ownership.ps1
    $foreign=[pscustomobject]@{ExecutablePath='C:\Other\windows-mcp.exe';CommandLine='C:\Other\windows-mcp.exe serve --port 29672'}
    $owned=[pscustomobject]@{ExecutablePath='C:\Python\python.exe';CommandLine='python.exe "C:\Test Root\windows-mcp.exe" serve --port 29672'}
    if (Test-InstanceProcessPath $foreign 'C:\Test Root\windows-mcp.exe') { throw 'Foreign process accepted' }
    if (-not (Test-InstanceProcessPath $owned 'C:\Test Root\windows-mcp.exe')) { throw 'Owned process rejected' }
    if (Test-InstanceProcessPath $owned 'C:\Test Root\windows-mcp') { throw 'Partial path accepted' }
  `]);
  assert.equal(result.status, 0, result.stderr || result.stdout);
});

test("product preflight precedes runtime installation and process stop", () => {
  const setup = fs.readFileSync(`${productRoot}/setup.ps1`, "utf8");
  const stop = fs.readFileSync(`${productRoot}/stop.ps1`, "utf8");
  assert.ok(setup.indexOf("Assert-LabaProductPorts -Paths") < setup.indexOf("Save-LabaConsent -Paths"));
  assert.match(setup, /if \(\$incomplete\) \{ \$runtimeInstallArgs\.Force = \$true \}/);
  assert.match(setup, /if \(\$AsJson\) \{ & \$runtimeInstaller @runtimeInstallArgs \*>\&1 \| Out-Null \}/);
  assert.ok(stop.indexOf("Assert-LabaProductPorts -Paths") < stop.indexOf("Stop-Process"));
});

test("launcher and runtime reject conflicts before bootstrap or dependency installation", () => {
  const launcher = fs.readFileSync("scripts/windows/premium-launcher.ps1", "utf8");
  const installer = fs.readFileSync("scripts/windows/remote-growth-stable/install-runtime.ps1", "utf8");
  assert.ok(launcher.indexOf("Assert-LabaProductPorts -Paths") < launcher.indexOf("& $bootstrap -NoOpenSetupPages"));
  assert.ok(installer.indexOf("Assert-InstancePorts -Endpoints") < installer.indexOf("& $winget install"));
});

test("authentication fixture validates references and DPAPI without cloud access", { skip: process.platform !== "win32" }, () => {
  const result = runPowerShell(["-Command", String.raw`
    $ErrorActionPreference='Stop'
    . ./scripts/windows/remote-growth-native/profile-auth.ps1
    $dir=Join-Path ([IO.Path]::GetTempPath()) ('laba-auth-test-'+[guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $dir|Out-Null
    try {
      $value='fixture-'+[guid]::NewGuid().ToString('N')
      $header=Join-Path $dir 'header.txt'
      [IO.File]::WriteAllText($header,'Bearer '+$value)
      Protect-TunnelCredentialFile $header
      Protect-TunnelCredentialFile $header
      $profile=@('control_plane:','  api_key: "env:CONTROL_PLANE_API_KEY"','mcp:','  server_urls: []') -join [Environment]::NewLine # example environment reference, not a secret
      $out=Set-TunnelProfileAuthReference $profile $value $header
      if ($out.Contains($value) -or [regex]::Matches($out,'(?m)^    Authorization: "file:').Count -ne 2) {throw 'Profile reference regression'}
      $file=Join-Path $dir 'test.dpapi'
      ConvertTo-SecureString $value -AsPlainText -Force | ConvertFrom-SecureString | Set-Content -LiteralPath $file -Encoding ASCII -NoNewline
      Protect-TunnelCredentialFile $file
      $decoded=(Get-Content -Raw -LiteralPath $file).Trim() | ConvertTo-SecureString
      $ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($decoded)
      try { if ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) -cne $value) {throw 'DPAPI mismatch'} } finally {[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)}
      if ((Get-Content -Raw -LiteralPath $file).Contains($value)) {throw 'Plaintext found'}
    } finally { Remove-Item -LiteralPath $dir -Recurse -Force }
  `]);
  assert.equal(result.status, 0, result.stderr || result.stdout);
});

test("tunnel readiness is bound to instance ownership and both health endpoints", () => {
  const run = fs.readFileSync("scripts/windows/remote-growth-native/run-tunnel.ps1", "utf8");
  assert.match(run, /Get-OwnedTunnelReadiness/);
  assert.match(run, /OwningProcess -notin/);
  assert.match(run, /health_url/);
  assert.match(run, /ready_url/);
  assert.match(run, /\.Trim\(\) \| ConvertTo-SecureString/);
});

test("supervisor preserves single-root scope as a JSON array", { skip: process.platform !== "win32" }, () => {
  const source = fs.readFileSync("runtime/remote-growth-stable/supervisor.ps1", "utf8");
  assert.match(source, /ConvertTo-Json -InputObject @\(\$Config\.allowedRoots\) -Compress/);
  const result = runPowerShell(["-Command", "ConvertTo-Json -InputObject @('C:\\Fixture') -Compress"]);
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(JSON.parse(result.stdout.trim()), ["C:\\Fixture"]);
});

test("workspace backup keeps its internal destination separate from public archive authorization", () => {
  const source = fs.readFileSync("runtime/remote-growth-stable/FILEOPS_ENGINE/fileops_engine.py", "utf8");
  assert.match(source, /def archive_create[\s\S]*?assert_allowed\(output, mutation=True\)/);
  assert.match(source, /def workspace_backup[\s\S]*?backup_dir\.mkdir\(parents=True, exist_ok=False\)/);
  assert.match(source, /def workspace_backup[\s\S]*?_archive_create_verified\(\[str\(source\)\], output\)/);
});

test("runtime startup uses a bounded watchdog and honors user stop marker", () => {
  const installer = fs.readFileSync("scripts/windows/remote-growth-stable/install-runtime.ps1", "utf8");
  const supervisor = fs.readFileSync("runtime/remote-growth-stable/supervisor.ps1", "utf8");
  const start = fs.readFileSync(`${productRoot}/start.ps1`, "utf8");
  const stop = fs.readFileSync(`${productRoot}/stop.ps1`, "utf8");
  const setup = fs.readFileSync(`${productRoot}/setup.ps1`, "utf8");
  assert.match(installer, /-ExecutionTimeLimit \(\[TimeSpan\]::Zero\)/);
  assert.match(installer, /-MultipleInstances IgnoreNew/);
  assert.match(installer, /-RepetitionInterval \(New-TimeSpan -Minutes 1\)/);
  assert.match(supervisor, /AbandonedMutexException/);
  assert.match(supervisor, /\$mutex\.ReleaseMutex\(\)/);
  assert.match(start, /\$Automatic -and \(Test-Path -LiteralPath \$marker\)/);
  assert.ok(stop.indexOf("'disabled.flag'") < stop.indexOf("Stop-Process"));
  assert.match(setup, /-NonInteractive -Automatic/);
});

test("system protection includes product ports and batches listener lookup", () => {
  const source = fs.readFileSync("runtime/remote-growth-stable/SYSTEMOPS_ENGINE/systemops_engine.py", "utf8");
  assert.match(source, /REMOTE_PORTS = \{17572, 17573, 17574,/);
  assert.match(source, /Where-Object LocalPort -in \$ports/);
  assert.match(source, /\$processCache\.ContainsKey\(\$owner\)/);
});

test("supervisor identity must match the PowerShell File argument", { skip: process.platform !== "win32" }, () => {
  const result = runPowerShell(["-Command", String.raw`
    $ErrorActionPreference='Stop'
    . ./runtime/remote-growth-stable/port-ownership.ps1
    $path='C:\Fixture Root\supervisor.ps1'
    $own=[pscustomobject]@{Name='powershell.exe';CommandLine='powershell.exe -NoProfile -File "C:\Fixture Root\supervisor.ps1"'}
    $foreign=[pscustomobject]@{Name='powershell.exe';CommandLine='powershell.exe -File "C:\Other\script.ps1" "C:\Fixture Root\supervisor.ps1"'}
    $wrongHost=[pscustomobject]@{Name='python.exe';CommandLine='python.exe -File "C:\Fixture Root\supervisor.ps1"'}
    if (-not (Test-InstanceSupervisorProcess $own $path)) { throw 'Owned supervisor rejected' }
    if (Test-InstanceSupervisorProcess $foreign $path) { throw 'Foreign script accepted' }
    if (Test-InstanceSupervisorProcess $wrongHost $path) { throw 'Foreign host accepted' }
  `]);
  assert.equal(result.status, 0, result.stderr || result.stdout);
});

test("scheduled runtime host uses the installed supervisor and honors STOP", () => {
  const host = fs.readFileSync("runtime/remote-growth-stable/task-host.py", "utf8");
  const installer = fs.readFileSync("scripts/windows/remote-growth-stable/install-runtime.ps1", "utf8");
  assert.match(host, /Path\(__file__\)\.resolve\(\)\.parent\.parent/);
  assert.match(host, /disabled\.flag/);
  assert.match(host, /subprocess\.CREATE_NO_WINDOW/);
  assert.match(host, /child\.wait\(\)/);
  assert.match(installer, /New-ScheduledTaskAction -Execute \$pythonw/);
  assert.match(installer, /Test-InstanceRuntimeTask/);
});

test("source update stages and verifies the runtime before discarding its previous app", () => {
  const update = fs.readFileSync(`${productRoot}/update.ps1`, "utf8");
  assert.match(update, /Dependency-changing updates require/);
  assert.match(update, /previous interrupted update transaction/);
  assert.ok(update.indexOf("Copy-Item -Path (Join-Path $source") < update.indexOf("Move-Item -LiteralPath $app -Destination $oldApp"));
  assert.match(update, /Wait-LabaRuntimeReady/);
  const recovery = fs.readFileSync(`${productRoot}/recover-update.ps1`, "utf8");
  assert.match(recovery, /Move-Item -LiteralPath \$oldApp -Destination \$app/);
  assert.match(update, /rollback_verified=/);
  assert.match(update, /Get-FileHash -LiteralPath \$auth/);
});

test("lifecycle rejects foreign tasks before stop and preserves retained bearer", () => {
  const stop = fs.readFileSync(`${productRoot}/stop.ps1`, "utf8");
  const uninstall = fs.readFileSync(`${productRoot}/uninstall.ps1`, "utf8");
  const repair = fs.readFileSync(`${productRoot}/repair.ps1`, "utf8");
  assert.ok(stop.indexOf("Assert-LabaOwnedTasks") < stop.indexOf("'disabled.flag'"));
  assert.match(stop, /CreationDate -eq/);
  assert.match(uninstall, /Assert-LabaNoReparseTree/);
  assert.match(uninstall, /Where-Object Name -ne 'auth.key'/);
  assert.match(repair, /Wait-LabaRuntimeReady/);
});

test("interrupted lifecycle update persists journal before mutations and recovers separately", () => {
  const journal = fs.readFileSync(`${productRoot}/transaction.ps1`, "utf8");
  const update = fs.readFileSync(`${productRoot}/update.ps1`, "utf8");
  const recover = fs.readFileSync(`${productRoot}/recover-update.ps1`, "utf8");
  const start = fs.readFileSync(`${productRoot}/start.ps1`, "utf8");
  assert.match(journal, /FileShare\]::None/);
  assert.match(journal, /\.Flush\(\$true\)/);
  assert.match(journal, /\[IO.File\]::Replace/);
  assert.ok(update.indexOf("$j.phase='mutating';Write-LabaTransaction") < update.indexOf("Move-Item -LiteralPath $app -Destination $oldApp"));
  assert.match(update, /Start-Process -FilePath \(Join-Path \$PSHOME 'powershell.exe'\)/);
  assert.match(recover, /Assert-LabaPreviousSource/);
  assert.match(recover, /\$j.phase='restored'/);
  assert.match(start, /Interrupted update requires recover-update.ps1/);
});

test("guided onboarding routes packaged START directly to wizard before legacy bootstrap", () => {
  const launcher = fs.readFileSync("scripts/windows/premium-launcher.ps1", "utf8");
  const setup = fs.readFileSync("scripts/windows/laba-laba/setup.ps1", "utf8");
  assert.ok(launcher.indexOf("Packaged START calls the product wizard directly") < launcher.indexOf("& $bootstrap -NoOpenSetupPages"));
  assert.match(setup, /CheckPrerequisites/);
  assert.match(setup, /Runtime API key \(hidden\)/);
  assert.match(setup, /chatgpt_paired = \$false/);
  assert.match(setup, /Wait-LabaRuntimeReady/);
  assert.match(setup, /Existing runtime found; no forced reinstall/);
  assert.doesNotMatch(setup, /-InstallPrerequisites -FullAccess -Force/);
});
