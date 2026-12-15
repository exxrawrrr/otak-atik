# Phase 05/06 supplemental acceptance — 2026-12-15

Evidence: phase06b-20261215-165858. Isolated previously installed acceptance runtime, updated supervisor/ownership/task host, scoped fixture root, unique no-trigger task. No production credential used.

## Authentication readback

Missing bearer HTTP 401, synthetic wrong bearer HTTP 401, valid isolated local bearer authenticated discovery 64, read-only fileops_health PASS. Real cloud tunnel and separate ChatGPT app pairing remain NOT_TESTED. Requires independently authorized test tunnel ID, restricted runtime key supplied locally, appropriate workspace permissions, and actual discovery/call through ChatGPT. Official reference: https://developers.openai.com/api/docs/guides/secure-mcp-tunnels.

## GUI supplemental acceptance

App launch_executable PASS twice: dedicated synthetic Tk fixture created and exact HWND/PID verified. WaitFor text_exists PASS in 2.96 seconds, unique fixture title observed without desktop input. Other eight GUI tools (Snapshot, Screenshot, Click, Type, Scroll, Move, Shortcut, Clipboard) remain deferred: foreground ownership guard rejected the two attempted sequences, including after targeted App switch. No mouse/keyboard/clipboard mutation or screenshot was performed by those deferred tests. No user clipboard content read. This is not a functional failure of those eight tools; no positive calls were made. Cumulative historical positive tool coverage is 56/64, not a full RC.8 retest of all 64.

## Cleanup

Fixture task and GUI processes remaining 0; acceptance ports 29672-29674 free; production ports 17573/17574 retained listener identities; controller ping alive. Existing isolated runtime retained stopped. No new release candidate, no production migration or GitHub push.
