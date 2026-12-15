# Remote GROWTH Stable — Current Architecture and Native ChatGPT Track

Status: **ACTIVE / REAL-MACHINE VERIFIED / PHASE 10 RELEASE-LOCKED**  
Snapshot date: **2026-10-01**

## Why this exists

The original otak-atik question was:

> Can ChatGPT reach a real Windows computer, understand the local workspace, perform useful work, and verify the result?

Remote GROWTH Stable is the most concrete answer produced by the repository so far.

The project began with remote desktop and Windows-MCP primitives.

It now has two deliberately different surfaces:

1. a **64-tool operator gateway** used through Composio;
2. a **12-tool focused native facade** intended for direct ChatGPT MCP/plugin use.

## Current operator architecture

```text
ChatGPT
  ↓
Composio Custom MCP
  ↓
Remote GROWTH Stable Gateway v0.7.0
  ↓
┌────────────────────────────────────────────┐
│ 15 Windows primitives                      │
│  6 Fast Local tools                        │
│  6 Document tools                          │
│  9 Developer / Git tools                   │
│ 10 Safe FileOps tools                      │
│ 12 SystemOps tools                         │
│  6 Workflow tools                          │
└────────────────────────────────────────────┘
  ↓
GROWTH Windows workstation
```

Composio currently reports **64 available actions**.

## Why the system grew beyond Windows-MCP

Raw primitives are useful but expensive to reason about.

For example, “find the latest proposal, back up the workspace, modify files, run checks, checkpoint the repository, and show evidence” should not require a chat agent to improvise dozens of shell commands every time.

The newer engines move common work upward into typed operations.

### Fast Local Engine

Purpose:

- persistent local index;
- fast content/path search;
- workspace discovery;
- workspace summary;
- incremental refresh / health.

### Document Engine

Purpose:

- inspect documents;
- extract structured content;
- search inside documents;
- compare documents;
- controlled replacements.

### Developer / Git Engine

Purpose:

- locate repositories;
- inspect branch / working tree;
- summarize repositories;
- search code;
- inspect diffs;
- create local checkpoints;
- execute bounded checks;
- run repository quality workflows.

### Safe FileOps Engine

Purpose:

- storage analysis;
- duplicate discovery;
- hash manifests;
- archive creation/extraction;
- file batch planning;
- file batch execution;
- rollback;
- workspace backup.

Important semantics:

- destination conflict fails closed;
- mutations execute from a saved plan;
- preconditions are rechecked;
- delete uses quarantine semantics;
- rollback exists for supported operations.

### SystemOps Engine

Purpose:

- system health;
- process inspection;
- port ownership;
- service inspection;
- network inspection;
- Tailscale inspection;
- scheduled-task inspection;
- startup inspection;
- bounded planned system mutations.

Protected targets include Remote GROWTH runtime components, important connectivity services, Tailscale, and protected scheduled tasks.

### Workflow Engine

Purpose:

compose trusted local engines into higher-level tasks.

Current templates include:

- repo health;
- repo backup → quality → checkpoint;
- safe file batch;
- storage cleanup assessment;
- system health report;
- safe system action.

Workflow model:

```text
PLAN
  ↓
dependency / reference resolution
  ↓
mutation gate
  ↓
irreversible-action gate
  ↓
execute
  ↓
verify
  ↓
receipt
  ↓
rollback where supported
```

Arbitrary shell steps are intentionally not accepted inside workflow specifications.

## Native ChatGPT facade

The operator gateway is powerful, but it is intentionally not the API surface selected for the native ChatGPT plugin track.

The native facade instead exposes 12 high-level tools:

```text
remote_growth_health
search_local
find_workspace
summarize_workspace
inspect_document
inspect_repo
inspect_system_health
list_workflows
plan_workflow
execute_workflow
get_workflow_status
rollback_workflow
```

Deliberately absent:

- raw PowerShell;
- raw FileSystem mutation;
- raw process control;
- raw Click / Type / GUI automation.

The facade binds loopback-only on the GROWTH machine.

## Native plugin architecture

```text
ChatGPT private plugin / MCP app
       ↓
OpenAI Secure MCP Tunnel
       ↓
loopback-only native facade
       ↓
trusted Remote GROWTH engines
       ↓
GROWTH
```

This design avoids exposing the native facade as another public inbound service.

## Plugin package

The author's private package has now been finalized locally as v1.0.0 using the verified app-backed ChatGPT technical ID. That binding is intentionally not committed.

The public repository separately contains an identity-neutral template with:

- plugin manifest;
- five focused skills;
- onboarding metadata;
- local-development MCP metadata;
- compatibility metadata;
- evaluation cases;
- registration runbook.

Private/local and public-template validation performed:

- JSON parsing;
- skill count/frontmatter;
- onboarding path;
- secret scan;
- archive integrity.

No runtime API key, bearer token, private key, or private ChatGPT technical app credential belongs in the repository.

## Secure MCP Tunnel preparation

The official OpenAI tunnel client has been installed on the test machine and its downloaded archive was checksum verified.

The public repository should document the pattern, not the author's private tunnel ID or runtime API key.

## Reusable public bootstrap

The public repository includes:

```text
examples/remote-growth-native/
scripts/windows/remote-growth-native/
```

The bootstrap keeps account-specific state outside Git under the current user's LocalAppData directory.

It supports:

- official tunnel-client download with SHA256SUMS verification;
- user-owned tunnel initialization;
- runtime API key via process environment;
- optional current-user DPAPI-encrypted runtime-key cache;
- tunnel run/status/stop/doctor helpers;
- a plugin builder that injects the user's own verified app ID only into a generated local build;
- generated plugin secret scan and SHA-256 output.

The public source contains no live app binding and no author credential.

## Current Phase 10 acceptance target

Registration is now proven from the ChatGPT side:

- Secure MCP Tunnel session healthy/ready;
- private ChatGPT MCP app/plugin registered;
- exactly 12 native tools exposed;
- direct native calls from ChatGPT verified for health, workflow catalog, system health, and workspace discovery;
- native read-only acceptance verified across eight representative calls: health, local search, workspace discovery, workspace summary, repository status, system health, workflow catalog, and document inspection;
- mutation gate verified: mutating workflows fail closed without allow_mutations=true;
- irreversible gate verified: irreversible SystemOps steps fail closed without allow_irreversible=true before the action executes;
- isolated write verified: one disposable file copy completed with equivalent SHA-256 verification and was removed by workflow rollback while the source remained intact;
- protected-negative verification passed for gateway and Tailscale targets;
- runtime protection was expanded to native facade/tunnel ports and command patterns after CHAT 08 exposed the gap;
- post-patch regression kept the 64-tool gateway, 12-tool native facade, tunnel 200/200 state, and public HTTP 401 intact;
- warm reconnect verified by stopping the native facade, keeping the tunnel process alive, restarting the facade with a new PID, and successfully calling the native ChatGPT plugin again.

Phase 10 release state:

1. generated app technical ID captured/verified privately — complete;
2. private package mapping/archive finalized locally — complete;
3. full read-only acceptance suite — complete;
4. plan-only and permission-gate acceptance — complete;
5. isolated file write + rollback acceptance — complete;
6. protected-negative + regression acceptance — complete;
7. 64-tool operator gateway regression — complete;
8. warm native-backend reconnect — complete;
9. final release evidence — locked;
10. optional zero-touch cold tunnel restart/reboot enrollment — not enabled on the private machine.

Current cold-start contract: after a true loss of the tunnel-client process or full reboot, start the private tunnel manually and provide the runtime key, unless the user explicitly opts into local Windows Credential Manager + Scheduled Task enrollment.

## Acceptance philosophy

The project does not call “the plugin exists” a success by itself.

The useful success condition is:

```text
ChatGPT chooses the right high-level tool
+
read-only work stays read-only
+
mutation requires an explicit plan/gate
+
rollback works on a disposable fixture
+
protected targets fail closed
+
the original production operator path still works
```

## Security / publication rules

Never commit:

- bearer keys;
- tunnel runtime API keys;
- private keys;
- local credential stores;
- generated private app credentials;
- private machine-specific endpoint credentials.

Public documentation may describe architecture, safety semantics, tool classes, and verification evidence without publishing secrets.

## Relationship to historical docs

The original [LEGACY-REMOTE-GROWTH.md](LEGACY-REMOTE-GROWTH.md) is intentionally retained as a frozen transport-era evidence record.

This document is the current architecture snapshot.
