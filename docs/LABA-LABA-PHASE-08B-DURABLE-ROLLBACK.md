# LABA-LABA Desktop: Phase 08B durable lifecycle acceptance

Date: 2026-12-15. Local scoped lifecycle acceptance PASS; RC.8 approved for local packaging only.

## Diagnosis and remediation

Application Error event 1000 recorded powershell.exe, bcryptPrimitives.dll, exception 0xC00000FD (stack overflow) during Phase 08. The initiating cause is not established. Recovery was separated from the failed update catch into a fresh PowerShell process with independent output/error logs. A disk-flushed, atomically replaced journal records preparation, mutation, restoration and commit; update/recovery use an exclusive file lock. START blocks pending transactions; REPAIR can resume recovery. Credential bytes are not copied into the journal. File.Replace required a real backup path on Windows PowerShell; corrected and retested.

## Evidence (phase08b-20261215-164111)

| Gate | Outcome | Evidence |
|---|---|---|
| Preparation interrupted | PASS, previous app retained | preparation-recovery.json |
| Interrupted after previous app rename | PASS, restored and STOP preserved, zero transactions | interrupted-state.json; interrupted-recovery.json |
| Lock contention | PASS, second lock refused | interrupted-state.json |
| Initial active rollback | First PASS 60.5 s; second incomplete at restored state | rollback-1.json; rollback-2.json |
| Resume restored state | PASS, inventory 64, unchanged bearer, zero transactions | resumed-readback.json |
| Final active rollback 1 | PASS 71.3 s, verified rollback, old source and bearer retained, zero transactions | retest-1.json |
| Final active rollback 2 | PASS 68.8 s, verified rollback, old source and bearer retained, zero transactions | retest-2.json |
| Authenticated discovery | PASS 64/64 | retest-final-readiness.json |
| Clean repair | PASS, supervisor running, 64 tools, bearer unchanged, zero transactions | repair-final.json |
| Compatible source update | PASS 38.9 s, new source, unchanged bearer, zero transactions | success-update.json; success-update-readiness.json |
| Stopped rollback | PASS 32.4 s, old source and bearer retained, STOP preserved, zero transactions | stopped-update.json |
| Full uninstall | PASS, root removed, no test tasks/listeners; sandbox retained | final-uninstall.json; final-cleanup.json |

Phase 08 earlier successful KeepConfiguration uninstall/reinstall, synthetic tunnel credential preservation, foreign task rejection and WhatIf results remain in phase08-20261215-162056. These were not repeated as requested. The scoped phase08B installer was isolated by fixture root, ports and task names. No live cloud pairing or production credential was used.

## Safety and limitations

Independent readback after uninstall confirmed zero Phase08B tasks and no listeners on 29672-29674. Production ports 17573/17574 retained listener identities; production controller ping alive. Evidence folder intentionally retained. No production change, reboot or GitHub push.

Local acceptance covers tested compatible-source updates, two consecutive final active rollbacks, one stopped rollback and explicit resumption of interrupted states. It does not prove recovery from every possible power loss or concurrent external action. A later preview change shares one exclusive lock across mutating lifecycle commands and has synthetic lock regression coverage; integrated concurrency still remains open. The initial stack overflow trigger remains unconfirmed. Dependency-changing migrations, cloud reconnect, GUI acceptance, physical reboot/logon, fresh-user packaged install and public release gates remain open.
