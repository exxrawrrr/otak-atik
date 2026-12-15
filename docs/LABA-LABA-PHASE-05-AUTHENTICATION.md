# LABA-LABA Desktop: Phase 05 authentication checkpoint

Date: 2026-12-15. Local acceptance only; cloud pairing remains a release gate.

## Verified on Windows

- Official tunnel-client v0.0.23 initialized a separate synthetic profile, without starting a tunnel.
- The generated profile uses an environment reference for the runtime key and file references for local MCP authorization. No literal synthetic credential was found in the transformed profile.
- Missing non-interactive inputs are rejected before creating the tunnel directory; literal keys and duplicate MCP auth settings are rejected.
- DPAPI round-trip succeeded under the current Windows account; the stored value was not plaintext.
- Both credential files had protected current-user-only DACLs. Reapplying the DACL succeeded without elevation.
- Production listener PIDs were unchanged. No production credential was read or reused.

## Changes

- Normalize Windows line endings before inserting authentication references.
- Save DPAPI material without a newline and trim legacy files on read.
- Modify only the file DACL, not auditing/owner metadata, to avoid privilege failures during updates.
- Require ownership of the configured tunnel listener and both health/readiness HTTP 200 checks before reporting readiness.

## First-user pairing (requires user-owned OpenAI resources)

1. Confirm the account/workspace supports custom MCP apps and Secure MCP Tunnel.
2. Create a new tunnel and a restricted runtime key using the official OpenAI dashboard. Do not paste the key into a chat or issue.
3. Run the extracted START.cmd locally. Complete the installer prompts and enter the runtime key in its hidden local input.
4. Verify STATUS and the tunnel readiness checks. In ChatGPT connector settings, create a custom MCP app using the new tunnel, then verify discovery and a harmless read-only tool call.
5. Verify the new instance after restarting the client. Do not reuse production credentials for a test instance.

Official references: https://github.com/openai/tunnel-client/blob/master/docs/onboarding.md and https://developers.openai.com/api/docs/guides/secure-mcp-tunnels.

## Remaining release blockers

Cloud tunnel establishment, real account pairing, fresh-user discovery, and reconnect have not been performed. A separate authorized tunnel and runtime key are required; the local synthetic profile is not a connected tunnel. The current product uses fixed default ports and rejects occupied ports. A clean machine or separate approved instance is necessary for end-to-end testing.
