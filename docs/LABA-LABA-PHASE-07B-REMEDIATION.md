# LABA-LABA Desktop: Phase 07B supervisor remediation

Date: 2026-12-15. Release gate: NO-GO. RC.6 remains the last packaged candidate.

## Reproduction

- Windows status 0xC000013A is STATUS_CONTROL_C_EXIT. Source of termination is not established. TaskScheduler Operational log was disabled; no global audit setting was changed.
- Disposable heartbeat task with absolute Windows PowerShell executable, NonInteractive and explicit working directory: 8/8 heartbeats, exit 0.
- Runtime task with those invocation changes and one-minute repeat: initial startup and authenticated discovery of 64 tools passed.
- First forced supervisor termination: PID 8660 to 22052, replacement observed at 25.9 seconds, authenticated discovery returned 64.
- Second forced termination: PID 22052. No supervisor at 30.3 s; timed launch logged at 15:53:29 but task exited with 0xC000013A. Still no supervisor at 74.8 s. Child listeners remained available.
- No stable recovery across both cycles; do not infer that a listening gateway implies a healthy supervisor.

## Source changes (unreleased)

- Experimental task invocation uses absolute PowerShell path, explicit working directory and NonInteractive. It did not resolve the intermittent exit during the acceptance test.
- Exact PowerShell -File argument validation for supervisor detection; three synthetic identity cases passed.
- Supervisor checks all listeners for loopback binding and expected process path, and logs PID/session at startup and PID on controlled exit. These latest supervisor code changes were syntax checked but not exercised in a new runtime cycle.

## Cleanup

Both disposable tasks removed, six owned test processes stopped, test ports 29672/29673 free, production ports 17573/17574 retained listener identities. Production ping succeeded. No reboot, cloud pairing, or production migration.

## Release gate

Find the source of console termination in a dedicated Windows test environment with authorized diagnostics. Repeat recovery over multiple cycles with authenticated calls, verify Stop and reboot/logon behavior, then revisit packaging. Do not label RC.7 as accepted until the gate passes.
