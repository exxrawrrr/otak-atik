# Phase 09B integrated acceptance preparation

Date: 2026-12-15. READY FOR USER-PROVIDED ISOLATED TEST ENVIRONMENT; release gate remains open.

Acceptance kit prepared from staged Phase 09 source (tree 52b3919ac22bc4806389a636d0af47bde14a96de), with an acceptance-only Windows ZIP, SHA-256 manifest, read-only environment check, synthetic GUI fixture and 20-gate evidence checklist. Preview is NOT RC.9. No port/root/scope overrides in preview. Existing RC.8 remains unchanged.

Host guard tested on production: refused because current host is blocked and ports are occupied; archive hash passed, no mutation. GUI Python parsed successfully; no GUI execution. Preview dry-run passed with no mutation; archive inspected for private runtime artifacts. No real cloud tunnel, login, GUI call or clean guest install was performed. Windows Sandbox feature query requires elevation; no elevation or host feature change was attempted.

Use a separate Windows x64 VM or PC with a disposable test profile and no shared host disks or clipboard. Requires authorized independent test tunnel associated with target ChatGPT workspace and restricted runtime key entered only locally. User must supply VM/PC and resources. Run guided install, local and remote authenticated discovery/call, eight remaining GUI tools, resume/repair, guest reboot/logon and cleanup. Gate requires actual evidence, not checklist status alone. Public source package and Plugin Directory publication are separate; private tunnel acceptance does not demonstrate public plugin eligibility.

Evidence and kit: phase09b-20261215-172001. No production task, port, credential or GitHub main changed. RC.9 withheld.
