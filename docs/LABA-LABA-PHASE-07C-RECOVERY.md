# LABA-LABA Desktop: Phase 07C console lifecycle remediation

Date: 2026-12-15. Local recovery acceptance PASS; public release remains gated.

## Diagnostics

Phase 07B TaskScheduler Operational log was disabled; original sender of STATUS_CONTROL_C_EXIT is not established. No global diagnostic or protection setting was changed. A current-user task host was tested with no inherited console (GetConsoleCP=0), in the same interactive Windows session 2.

Three diagnostic supervisor crash cycles recovered: PID 22052 -> 9244 (20.2 s), 9244 -> 15784 (42.2 s), 15784 -> 12252 (56.0 s). Authenticated inventory verified after every cycle. Each forced termination was recorded as 0xFFFFFFFF; no unexpected control-C exit observed.

## Integrated installation

Added task-host.py to runtime source; installer registers the host with logon and repeating trigger. Host runs only the supervisor in its own installation, logs exit status, and honors disabled.flag. Task ownership helper rejects foreign script paths. Existing credential hash was preserved by the isolated installer run. Task action and both triggers verified.

Two further forced crash cycles using the installed host: PID 21380 -> 18944 (25.8 s), 18944 -> 11020 (52.8 s). Authenticated inventory 64 after each. Controlled stop returned exit 0 and a subsequent trigger honored the stop marker. These five cycles demonstrate local mitigation, not definitive proof of the original signal source.

## Safety and limits

Both fixture tasks removed, acceptance ports 29672/29673 free, production listener identities unchanged, controller ping passed. No reboot, production credentials, or production migration. Existing test runtime retained with stop marker. The product START/STOP changes are source-checked; the actual fixed-default-port product commands were not run against production. New-user installation, physical logon/reboot, longer endurance, cloud reconnect and GUI acceptance remain release gates. RC.7 is a local candidate, not a public release.

Evidence folder: phase07c-20261215-160828. Measurements are times to observed recovery, not exact startup durations.
