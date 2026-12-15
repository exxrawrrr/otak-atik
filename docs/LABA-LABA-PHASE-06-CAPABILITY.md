# LABA-LABA Desktop: Phase 06 capability acceptance

Date: 2026-12-15. Local RC.4 acceptance and remediation; not a release approval.

64 tools discovered over authenticated local MCP; 54 distinct tools passed a bounded positive call; 10 desktop/clipboard tools deferred. 57 recorded functional attempts include one original workspace_backup failure and two successful retests. A pass proves the tested mode, not all modes or inputs.

## Remediation

- workspace_backup previously routed its fixed internal output through public archive mutation policy, which correctly blocked protected runtime paths. The internal backup now has a unique engine-owned destination, while public archive authorization remains intact.
- Single-item PowerShell allowedRoots serialization previously emitted a JSON string and the FileOps parser fell back to its default user root. The supervisor now emits an array. Retest: exact fixture root and denial of a synthetic outside-root path.
- Same-session six-engine health retry passed after the isolated restart. System calls were slower than local file calls; a grouped system test hit its caller timeout despite nine successful individual responses. Cold-start/ownership diagnostics require further endurance testing.

## Limits

- No cloud tunnel, real ChatGPT pairing, or clean Windows user installation was exercised.
- Fixture file operations, one DOCX, dummy Git repository, and a disposable no-trigger task were used. Task disabled and rolled back, then removed. No production task, service, or process was mutated.
- PowerShell and upstream filesystem are not OS-sandboxed merely by configuring FileOps roots. All test inputs were explicitly confined to disposable fixtures. No screenshots, keyboard, mouse, clipboard or active application actions were executed.
- Positive tool calls below validate only the specific tested modes; code_quality was planning only, Process was list only, and system actions used only a dummy scheduled task.

## Tool-level matrix

| Tool | Status | Attempts | Last call seconds |
|---|---|---:|---:|
| local_search | PASS | 1 | 0.86 |
| file_find | PASS | 1 | 0.9 |
| workspace_find | PASS | 1 | 0.75 |
| workspace_summary | PASS | 1 | 0.85 |
| local_index_health | PASS | 1 | 2.35 |
| local_index_refresh | PASS | 1 | 1.13 |
| document_engine_health | PASS | 1 | 7.86 |
| document_inspect | PASS | 1 | 1.86 |
| document_extract | PASS | 1 | 1.68 |
| document_search | PASS | 1 | 1.75 |
| document_compare | PASS | 1 | 1.62 |
| document_replace | PASS | 1 | 1.92 |
| developer_engine_health | PASS | 1 | 1.7 |
| repo_find | PASS | 1 | 0.31 |
| repo_status | PASS | 1 | 1.06 |
| repo_summary | PASS | 1 | 1.52 |
| repo_search | PASS | 1 | 0.51 |
| repo_diff | PASS | 1 | 0.83 |
| repo_checkpoint | PASS | 1 | 2.7 |
| code_run_check | PASS | 1 | 2.08 |
| code_quality | PASS | 1 | 0.74 |
| fileops_health | PASS | 1 | 0.79 |
| storage_analyze | PASS | 1 | 0.29 |
| duplicate_find | PASS | 1 | 0.32 |
| hash_manifest | PASS | 1 | 0.27 |
| archive_create | PASS | 1 | 0.3 |
| archive_extract | PASS | 1 | 0.31 |
| file_batch_plan | PASS | 1 | 0.35 |
| file_batch_execute | PASS | 1 | 0.32 |
| file_operation_rollback | PASS | 1 | 0.29 |
| workspace_backup | PASS | 3 | 1.2 |
| systemops_health | PASS | 1 | 1.02 |
| system_health | PASS | 1 | 18.46 |
| process_inspect | PASS | 1 | 13.53 |
| port_inspect | PASS | 1 | 11.74 |
| service_inspect | PASS | 1 | 6.9 |
| network_inspect | PASS | 1 | 22.45 |
| tailscale_inspect | PASS | 1 | 3.97 |
| scheduled_task_inspect | PASS | 1 | 3.82 |
| startup_inspect | PASS | 1 | 1.39 |
| system_action_plan | PASS | 1 | 4.36 |
| system_action_execute | PASS | 1 | 6.22 |
| system_action_rollback | PASS | 1 | 10.71 |
| workflow_engine_health | PASS | 1 | 1.48 |
| workflow_catalog | PASS | 1 | 0.32 |
| workflow_plan | PASS | 1 | 0.4 |
| workflow_execute | PASS | 1 | 0.93 |
| workflow_status | PASS | 1 | 0.42 |
| workflow_rollback | PASS | 1 | 0.65 |
| App | DEFERRED_GUI | 0 |  |
| DisplayInventory | PASS | 1 | 0.14 |
| PowerShell | PASS | 1 | 1.85 |
| FileSystem | PASS | 2 | 0.1 |
| Snapshot | DEFERRED_GUI | 0 |  |
| Screenshot | DEFERRED_GUI | 0 |  |
| Click | DEFERRED_GUI | 0 |  |
| Type | DEFERRED_GUI | 0 |  |
| Scroll | DEFERRED_GUI | 0 |  |
| Move | DEFERRED_GUI | 0 |  |
| Shortcut | DEFERRED_GUI | 0 |  |
| Wait | PASS | 1 | 1.27 |
| WaitFor | DEFERRED_GUI | 0 |  |
| Clipboard | DEFERRED_GUI | 0 |  |
| Process | PASS | 1 | 0.66 |
