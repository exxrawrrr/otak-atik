# LABA-LABA Desktop - development preview handoff

**Status: experimental preview, not RC.9, not stable.** Current source verification: 71 automated tests, 4 benchmarks and packaged START dry-run/rejection contracts; prior local authenticated discovery 64/64 and cumulative historical positive functional coverage 58/64 remain valid evidence. This is not a complete integrated acceptance of the exact preview.

## Verified locally
- Auth guard: missing/invalid bearer HTTP 401; valid bearer discovery 64.
- Runtime recovery, compatible-source in-place update, durable interrupted-update recovery, active/stopped rollback, repair/uninstall/reinstall.
- Scoped fresh-root installation and resume through START, with explicit consent and no forced reinstall.
- Recorded consent is user-bound and ACL-protected; interrupted first install resumes in place; mutating setup/start/stop/repair/update/recovery/uninstall operations share an exclusive lock.
- GitHub Actions failure causes were reproduced and fixed: stale packaged-START consent arguments, expected negative-test exit propagation, and inherited PowerShell 7 module paths. The PR candidate passes `linux-check`, `windows-smoke`, `fresh-user-bundle`, and the full Windows onboarding job.
- App, WaitFor, Snapshot and Screenshot positive GUI results on synthetic fixtures.

## Open gates for Codex
1. **Cloud**: authorized separate test tunnel/key, actual ChatGPT private app discovery and read-only call; tunnel readiness and pairing separately verified.
2. **GUI**: Move, Click, Type, Scroll, Shortcut, Clipboard with owned foreground fixture; never force input to unrelated windows. Move duration/from_loc only with drag=true. Preserve existing clipboard.
3. **Clean-user**: isolated Windows x64 VM/PC with unmodified package, missing prerequisite bootstrap, interactive browser/consent, reconnect and actual guest reboot/logon. Prior tests used same-account fixture overrides.
4. **Lifecycle**: initiating cause of PowerShell 0xC00000FD remains unknown; test additional interruption windows, real cross-process concurrency, dependency migrations and older installed launcher migration. The shared lock has synthetic regression coverage but still needs integrated lifecycle acceptance.
5. **UX**: measure/reduce cold-start latency and validate the real-install JSON stream, consent reuse, interrupted-install resume, tunnel ownership and detached reconnect on the clean-user target.
6. **CI**: keep all four PR jobs green on the exact release candidate and inspect any future failures without weakening contracts. Successful CI is not full desktop/cloud acceptance.
7. **Release**: no RC.9 until the integrated acceptance gates pass. Public GitHub source/preview is distinct from publication to the ChatGPT Plugins Directory.

Use only dedicated test credentials, never production keys. Do not bypass OS or workspace permissions. Keep evidence sanitized and run QA on the exact candidate commit. Local detailed acceptance checkpoints are documented in the Phase 04-09B notes.
