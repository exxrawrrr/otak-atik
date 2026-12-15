# LABA-LABA Desktop: Phase 07 local recovery checkpoint

Date: 2026-12-15. Local RC.5 test with remediation. Supervisor scheduler stability remains a release blocker.

## Evidence

- Authenticated inventory 64; 12 sequential health calls in one MCP session, 12/12 passed, median 0.358 s, maximum 0.520 s. Short repeatability check only.
- Gateway listener crash: PID 12728 to 20384, verified owned listener after 12.88 s; authenticated inventory returned 64.
- Upstream listener crash: PID 16436 to 11740, verified owned listener after 14.30 s; authenticated inventory returned 64.
- Disposable task registered with logon trigger, three restart retries at one minute, zero execution time limit and IgnoreNew. First manual start exited 0xC000013A; second start ran and recovered both child listeners.
- Forced supervisor termination: no replacement after 92.9 s despite RestartOnFailure.
- Added one-minute repeating time trigger. First timed launch created supervisor PID 11784 and adopted existing listeners. After another forced termination the next scheduled launch was observed in the log, but exited 0xC000013A. Durable scheduler recovery is NOT established.
- User stop marker: manual supervisor launch exited successfully without binding either test port. All fixture task and owned processes cleaned up; production listener identities unchanged.

## Remediation

- Explicit unlimited task duration, IgnoreNew and periodic watchdog for runtime. Tunnel scheduling has an automatic start path respecting stop marker; actual cloud reconnect is untested.
- Handle abandoned mutex and release/dispose it on exit. Use elapsed-time startup deadline and refresh child status before reading exit state.
- SystemOps protection now includes product ports 17572-17574. Listener lookup batched; per-PID process lookup cached within port inspection.
- One paired measurement: process_inspect 4.513 s before / 3.032 s after; port_inspect 2.155 s before / 2.329 s after. No statistically established speedup.

## Remaining gates

Root cause of intermittent task exit 0xC000013A, longer endurance, real logon/reboot, cloud tunnel reconnect, GUI acceptance and fresh-user installation. No real reboot or logoff was performed. No production credential was read and no production process or task was changed.
