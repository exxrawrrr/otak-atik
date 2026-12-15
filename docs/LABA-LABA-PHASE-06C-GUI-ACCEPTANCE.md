# Phase 06C GUI acceptance supplement

2026-12-15. Reused isolated acceptance runtime on 29672/29673 with fixture-only FileOps root and two disposable tasks. No VM, no cloud pairing, no production credential or listener change.

Evidence phase06c-20261215-173200: first-results.json and retest-results.json. Snapshot positive: owned foreground fixture region inspected with UI tree. Screenshot positive: image returned and decoded with dimensions bounded by the fixture region; image not persisted. Move initial ToolError from invalid test argument duration (upstream requires drag=True when duration is specified). Corrected invocation to omit duration; retest blocked by foreground ownership. Click, Type, Scroll, Shortcut and Clipboard were not invoked because focus guard blocked them. A manual/other click counter is not attributed to MCP. Existing clipboard was not read or overwritten.

Historical cumulative positive functional coverage: 58/64; six still deferred. No full clean-user installation or real cloud pairing claimed. Cleanup verified zero fixture tasks/processes, ports 29672-29674 free, prior listener PIDs unchanged, controller alive; runtime retained stopped. RAM available at cleanup 1311 MB.

Corrected acceptance kit Move instructions, created LABA-LABA-09B-ACCEPTANCE-KIT-v2.zip; product preview itself unchanged. RC.9 not built.
