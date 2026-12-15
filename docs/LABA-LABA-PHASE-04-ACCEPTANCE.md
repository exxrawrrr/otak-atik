# LABA-LABA Desktop: Phase 04 acceptance checkpoint

Date: 2026-12-15. Local development checkpoint; not a public release.

## Verified

- Port collision with an existing listener: rejected before creating the candidate runtime directory; existing listener PIDs remained unchanged.
- Instance ownership: same-name executable from another location rejected; exact quoted installation path accepted; partial path rejected.
- Isolated lower-level runtime installation: Python 3.14.6 virtual environment, 99 resolved dependencies, new local credential, no tunnel or startup task.
- Separate loopback gateway/upstream ports: 29673 and 29672. File engine roots limited to a disposable fixture directory.
- Authenticated inventory: exactly 64 tools. Missing and invalid credentials each received HTTP 401.
- Six engine health calls succeeded across the initial smoke and fresh-session retries.
- Cleanup: six verified isolated processes stopped, test ports released, production listener PIDs unchanged.

## Findings and limits

- First dependency installation call exceeded the 55-second caller timeout after packages were installed; rerun completed.
- First shared-session engine smoke returned three successes and three errors/timeouts; independent sessions subsequently passed the three remaining health calls. Cold-start/session reliability requires additional testing.
- This checks the lower-level runtime, not a clean Windows user's complete installer/pairing flow. No live tunnel key, full-drive mutations, GUI actions, reboot, or production migration were tested.
- Fixed default product port conflicts are rejected; automatic port migration or selection is not implemented.
- Acceptance checks report inventory availability, not successful execution of every individual tool.

## Next gate

Validate isolated authenticated remote pairing, then run capability, recovery, lifecycle and clean-install acceptance before publishing.
