# LABA-LABA Desktop - development preview handoff

**Status: experimental preview, not RC.9, not stable.** Prior local acceptance: 69 automated tests, 4 benchmarks, local authenticated discovery 64/64; cumulative historical positive functional coverage 58/64. These are not a complete re-test of this exact preview.

## Verified locally
- Auth guard: missing/invalid bearer HTTP 401; valid bearer discovery 64.
- Runtime recovery, compatible-source in-place update, durable interrupted-update recovery, active/stopped rollback, repair/uninstall/reinstall.
- Scoped fresh-root installation and resume through START, with explicit consent and no forced reinstall.
- App, WaitFor, Snapshot and Screenshot positive GUI results on synthetic fixtures.

## Open gates for Codex
1. **Cloud**: authorized separate test tunnel/key, actual ChatGPT private app discovery and read-only call; tunnel readiness and pairing separately verified.
2. **GUI**: Move, Click, Type, Scroll, Shortcut, Clipboard with owned foreground fixture; never force input to unrelated windows. Move duration/from_loc only with drag=true. Preserve existing clipboard.
3. **Clean-user**: isolated Windows x64 VM/PC with unmodified package, missing prerequisite bootstrap, interactive browser/consent, reconnect and actual guest reboot/logon. Prior tests used same-account fixture overrides.
4. **Lifecycle**: initiating cause of PowerShell 0xC00000FD remains unknown; test additional interruption windows, concurrency across commands, dependency migrations and older installed launcher migration. Exclusive lock currently covers update/recovery only.
5. **UX**: reduce cold-start latency, avoid redundant consent where safe, improve strict JSON output and actionable interrupted-install recovery. Status tunnel ownership and detached tunnel reconnect require real validation.
6. **CI**: inspect actual Actions jobs and logs; fix failing legacy/new contracts without weakening tests. Do not equate successful CI with full desktop/cloud acceptance.
7. **Release**: no RC.9 until the integrated acceptance gates pass. Public GitHub source/preview is distinct from publication to the ChatGPT Plugins Directory.

Use only dedicated test credentials, never production keys. Do not bypass OS or workspace permissions. Keep evidence sanitized and run QA on the exact candidate commit. Local detailed acceptance checkpoints are documented in the Phase 04-09B notes.
