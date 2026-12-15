# LABA-LABA Desktop: Phase 09 onboarding acceptance

Date: 2026-12-15. Scoped local fresh-install acceptance PASS; full clean-user/cloud gate remains open. RC.8 remains the last packaged candidate.

## Changes

- Packaged START invokes setup directly before legacy bootstrap, preserving explicit access consent. Read-only prerequisite check detects Windows x64, PowerShell, uv and WinGet; Git and Node are not needed for the Windows user path.
- Six numbered setup stages; browser guide and hidden SecureString key prompt before installation mutation. Local-only mode can be chosen. Missing credentials fail before installing.
- Fresh install caches runtime source and Windows helpers under the owned product root and writes local START, STATUS and REPAIR launchers. START on an existing installation resumes rather than replacing its app/venv. Compatible updates use the separate update workflow.
- Authenticated local readiness checked before the optional tunnel. Distinct local_ready, tunnel_ready and chatgpt_paired flags; installer never claims ChatGPT pairing automatically. Updated README and bundle first-run instructions.

## Evidence: phase09-20261215-170727

- Actual START.cmd prerequisite check, explicit consent rejection and missing authentication rejection: PASS, no root or task created (negative-gates.json).
- New fixture root, unique task/ports and a test-only override of FileOps roots in the lower-level installer; no production credentials or global prerequisite installation. Non-interactive local-only START.cmd passed in 140.9 seconds; authenticated 64 tools, local_ready true, tunnel_ready false, chatgpt_paired false (setup-result.json). This was a source-layout fixture, not a new Windows account or unmodified release ZIP.
- Installed launchers, cached source/helpers and exact fixture root verified. Installed START resumed without changing bearer/config/supervisor hashes or venv creation time (installed-launchers.json, resume-result.json). STATUS returned ok=true, runtime_running=true, tool_count=64.
- Guided authentication mock verified the two official dashboard URL calls, hidden SecureString prompt, empty credential rejection and no product mutation. Mock scope was corrected after the initial harness failure. No real browser navigation or cloud request (guided-auth-mock.json).
- Full uninstall removed fixture root, no test task or listener remained, sandbox retained and production listener identities unchanged (cleanup.json).

## Remaining gates

Clean Windows account or machine, actual missing-uv/WinGet bootstrap, interactive consent/resume UX, real browser login and authorized test tunnel pairing, packaged normal installation without fixture overrides, GUI acceptance, actual reboot, and migration from older installed launchers remain untested. A later preview change reuses validated user-bound consent, resumes a partial first install, and suppresses nested output for `-AsJson`; these still need real clean-user validation. Cold startup was slow on this host. Local full-access label describes the requested mode; the fixture specifically restricts FileOps roots and is not an OS sandbox. RC.9 is withheld until the specified clean-user acceptance gate passes. No production credential or release change.

References: https://developers.openai.com/api/docs/guides/secure-mcp-tunnels and https://developers.openai.com/api/docs/guides/custom-mcp-server.
