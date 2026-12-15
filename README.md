# OTAK-ATIK — LABA-LABA Desktop

LABA-LABA Desktop connects ChatGPT to a Windows computer through an authenticated OpenAI Secure MCP Tunnel. After one explicit full-access consent, it starts a local 64-tool operator runtime with PowerShell, filesystem, process, service, document, developer, system, and workflow capabilities.

This is the primary product path in OTAK-ATIK. It is intended for a computer and Windows account that the user owns or is authorized to administer.

Development preview: **v0.1.0-alpha.8-preview.1**. Experimental; not RC.9 or a stable release. See [acceptance status and Codex handoff](docs/LABA-LABA-CODEX-HANDOFF.md).

## Quick installation

1. For a disposable test Windows environment, download the Windows ZIP from [Releases](https://github.com/exxrawrrr/otak-atik/releases).
2. Extract the complete ZIP to a normal folder.
3. Double-click `START.cmd`.
4. Read the warning and type `FULL ACCESS` once to approve the installation.
5. Follow the browser guide and enter the Tunnel ID and hidden Runtime API Key locally, or type LOCAL at the Tunnel ID prompt for local-only setup.

The installer detects Windows x64, PowerShell and uv/WinGet, installs an isolated Python environment, and verifies exactly 64 authenticated local tools. The optional tunnel uses a checksum-verified client. ChatGPT pairing remains a separate account-side operation.

For managed deployment, an administrator can run:

```powershell
.\START.cmd -NonInteractive -EnableFullAccess -SkipAuthentication
```

Non-interactive setup refuses to proceed unless `-EnableFullAccess` is supplied explicitly. This command installs or resumes local-only mode. To configure the tunnel, rerun START interactively. Use START.cmd -CheckPrerequisites -AsJson for a read-only check.

After installation, local launchers are available under `%LOCALAPPDATA%\otak-atik\laba-laba-desktop`:

- `START.cmd` — install, start, or reconnect;
- `STATUS.cmd` — inspect runtime, inventory, and tunnel health;
- `REPAIR.cmd` — restart only LABA-LABA-owned components.

Git and Node.js are not required for the packaged Windows user path.

## Authentication

The local MCP gateway listens only on `127.0.0.1:17573` and requires a random bearer credential. That credential is generated locally, restricted to the current Windows user, never printed by normal setup, and preserved during updates.

Remote connectivity uses the official OpenAI Secure MCP Tunnel. Setup asks once for an OpenAI Tunnel ID (`tunnel_...`) and its Runtime API Key.

By default, the Runtime API Key is stored with Windows current-user DPAPI encryption so startup and reconnection do not prompt again. It is not committed to Git or written into the tunnel profile. Re-running an update does not rotate either local credential.

## Automatic startup

Setup registers the runtime task and, when persistent tunnel authentication is configured, the tunnel task:

- `LABA-LABA Desktop Runtime`;
- `LABA-LABA Desktop Secure Tunnel`.

They start at logon, start when available, run on battery, and retry after crashes. The runtime supervisor restarts its owned gateway and Windows-MCP child process. The secure tunnel task reuses the DPAPI-encrypted current-user credential.

Windows UAC, antivirus, corporate policy, account rights, and locked files still apply. LABA-LABA does not bypass operating-system controls.

## Permissions and full access

Full access means the runtime indexes and operates across every mounted filesystem drive visible to the current Windows account. Its tools can read, create, edit, move, and delete files; run PowerShell; inspect and manage processes and services; automate supported desktop actions; and execute higher-level workflows.

Consent is explicit and recorded locally in `%LOCALAPPDATA%\otak-atik\laba-laba-desktop\full-access-consent.json`. Routine tool calls do not repeat the product installation consent; START may ask for explicit consent again. Individual hosting clients or Windows itself may still impose their own confirmation or elevation boundary.

Use this mode only on a trusted personal or managed computer. Do not expose the loopback gateway directly to a LAN or the public internet.

## Architecture

```text
ChatGPT private app/plugin
        |
OpenAI Secure MCP Tunnel (authenticated, auto-reconnect)
        |
127.0.0.1:17573/mcp (random bearer credential)
        |
Remote GROWTH Stable gateway (64 tools)
        |
Windows-MCP + local file/document/developer/system/workflow engines
        |
Authorized Windows account and mounted drives
```

The gateway and upstream service bind to loopback only. The tunnel is the remote ingress. Foreign processes occupying configured ports are treated as a failure; recovery scripts operate only on processes and Scheduled Tasks identified as LABA-LABA-owned.

The earlier Remote Desktop Commander route still works and remains useful for compatible local workflows. Working paths may coexist: LABA-LABA is now the recommended ChatGPT-facing full-access reference, while historical Tailscale/Composio and restricted native-facade experiments remain under advanced scripts and documentation.

## Troubleshooting

Run `STATUS.cmd` first. A healthy installation reports access mode `full`, a running runtime, authenticated tool inventory `64`, and secure tunnel health/readiness HTTP `200`.

Then run `REPAIR.cmd`. Repair stops and restarts only the two LABA-LABA components. It does not reset Tailscale, kill arbitrary Python/PowerShell processes, or take over a foreign port owner.

Detailed checks are also available from the repository:

```powershell
.\scripts\windows\laba-laba\acceptance.ps1
.\scripts\windows\laba-laba\acceptance.ps1 -AsJson
```

Logs and machine-local state are stored under `%LOCALAPPDATA%\otak-atik\laba-laba-desktop`. Never post credentials from that directory in a public issue.

## Updating

From a new extracted release, run `START.cmd` again or invoke:

```powershell
.\scripts\windows\laba-laba\update.ps1
```

The compatible-source update stages new application files, journals the transaction and re-verifies 64 tools. Dependency-changing migrations are rejected pending separate validation. It preserves the local bearer credential, tunnel profile, Tunnel ID, and encrypted Runtime API Key. Credential rotation is a separate explicit operation in the lower-level runtime installer.

## Uninstallation

Run:

```powershell
.\scripts\windows\laba-laba\uninstall.ps1
```

Type `UNINSTALL LABA-LABA` when prompted. The uninstaller stops owned processes, unregisters the two exact Scheduled Tasks, and removes only `%LOCALAPPDATA%\otak-atik\laba-laba-desktop`. Use `-KeepConfiguration` to retain tunnel configuration and encrypted credentials for a later reinstall.

It does not uninstall Python, Git, Node.js, Tailscale, or unrelated applications and does not delete user documents.

## Security

- All MCP services bind to loopback.
- Local API access requires a random bearer key.
- Remote ingress uses OpenAI Secure MCP Tunnel authentication.
- Official tunnel binaries are checksum-verified before installation.
- Persisted Runtime API Keys use Windows DPAPI for the current user.
- Repository and release builds scan for secret files and machine-specific identity data.
- Updates preserve credentials; rotation is never an accidental side effect of `-Force`.
- Recovery and uninstall match exact product paths, profile names, and task names.

Security reports: see [SECURITY.md](SECURITY.md).

## Known limitations

- Windows is the only supported desktop operating system for the full product path.
- The one-time OpenAI Tunnel ID and Runtime API Key come from the user's OpenAI app/tunnel setup; OTAK-ATIK cannot create account credentials on the user's behalf.
- Windows UAC elevation may still require the user when an operation exceeds the installed account's rights.
- A password change, Windows profile migration, or DPAPI corruption can require re-authentication.
- “Full access” is bounded by the current Windows account and mounted/available drives.
- The project is prerelease software; test on non-critical data before broad deployment.

## Development and verification

```powershell
npm install
npm run validate
npm test
npm run check
npm run release:check
```

Build the user ZIP and SHA-256 sidecar:

```powershell
.\scripts\build-windows-bundle.ps1
```

Developer utilities include `otak-atik snapshot`, `otak-atik hygiene`, `otak-atik mcp-check`, `otak-atik skill-check`, `otak-atik handoff`, and `otak-atik diff-risk`. Node.js 20 or newer is required only for repository development.

## Repository map

- `scripts/windows/laba-laba/` — product lifecycle commands;
- `runtime/remote-growth-stable/` — portable 64-tool runtime;
- `scripts/windows/remote-growth-native/` — OpenAI Secure MCP Tunnel helpers;
- `docs/` — architecture, setup, evidence, and historical notes;
- `tests/` — cross-platform contract and Windows behavior tests;
- `PROJECT_STATE.md` — verified project state;
- `ROADMAP.md` — follow-up work.

## License

Apache-2.0. See [LICENSE](LICENSE), [NOTICE](NOTICE), [SOURCES.md](SOURCES.md), and [ATTRIBUTION.md](ATTRIBUTION.md).

Made by Rafdi D. Ulhaq / [@exxrawrrr](https://github.com/exxrawrrr).
