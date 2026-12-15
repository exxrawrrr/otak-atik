# LABA-LABA Desktop: Phase 08 lifecycle acceptance

Date: 2026-12-15. Release gate: NO-GO. RC.7 remains the last packaged candidate.

## Isolated test

New fixture runtime with 99 dependencies installed; source-copy command routing changed only for fixture root, ports 29672-29674 and unique task names. Lower-level installer used scoped roots, marker held until scope set. No production credentials or cloud connection. Synthetic tunnel header and DPAPI file used for hash checks. Cold start exceeded first connector deadline, later inventory 64/64.

## Results

- Compatible dependency source update passed in 36.2 seconds: new marker installed; auth, runtime config, header and DPAPI hashes identical; zero remaining transactions.
- Deliberately failing supervisor exit 2: stopped-state rollback passed, previous source restored, rollback_verified=True, credential unchanged, STOP retained, ports free and zero transactions.
- Running-state rollback attempted twice. First connector timed out; second bounded diagnostic task exited 0xC00000FD before final output. Both independently verified prior source, bearer hash and authenticated inventory 64 restored, but each left one transaction directory. The directories were moved outside the product root into evidence after readback. Do not claim unattended rollback clean. Exact cause of diagnostic exit not established.
- Repair restored 64 tools and supervisor; first STATUS false and a later native Python stderr error exposed status/readiness bugs. Exact supervisor detection and native command error handling corrected; subsequent STATUS returned true/64. Full repair path after final changes still requires repeat validation.
- Foreign same-name dummy tunnel task rejected by uninstall; unrelated task and product preserved. WhatIf preserved product and task.
- KeepConfiguration uninstall removed app, venv, commands and task while retaining local bearer, header and DPAPI hashes. Reinstall recreated venv/task, reused key and returned authenticated inventory 64 and healthy STATUS.
- Full uninstall removed product root. Independent readback: no phase08 task or listener, sandbox preserved, production listener identities unchanged; controller ping passed. The initial full cleanup call reached connector timeout after printing successful results; independent verification confirmed outcome.

## Remediation

Compatible source update stages app and retains previous app until authenticated readiness. Dependency-changing updates rejected; no credential rotation. Interrupted transaction presence blocks subsequent update pending recovery. STOP validates task and process ownership before mutation, verifies ports free. KeepConfiguration retains bearer to avoid stale tunnel header. Repair waits for authenticated readiness. Native stderr handled without treating it as successful discovery. Destructive operations reject reparse-point paths/ancestors/descendants. Setup validates task ownership. Source self-copy guard added; last source-only changes require runtime revalidation.

## Release decision

RC.8 not built. Need durable transaction recovery and repeated running rollback with completed final report and zero residuals, plus a clean post-fix repair run. Real cloud credential reconnect, dependency-changing migration, fresh-user packaged full-access installation and reboot are outside this local fixture proof.

Evidence folder: phase08-20261215-162056. No production root, credentials, listener or GitHub main changed.
