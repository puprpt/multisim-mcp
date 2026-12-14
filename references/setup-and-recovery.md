# Setup, compatibility, and recovery

## Supported environment

The tested Native/F5 target is:

- 64-bit Windows
- Activated 32-bit NI Multisim 14.3.3 Patch 3
- Product version `14.3.3.0` and `multisim.exe` file version `14.3.1500.0`
- Matching Native module fingerprints and `interact.dll` fingerprint for F5 automation
- Gateway: 64-bit Python 3.11 or newer
- Native and COM backends: 32-bit CPython 3.12

Earlier 14.3 builds are rejected by the installer and Native/F5 fingerprint checks. COM evidence exists for some other builds, but this project has not validated them end to end. Never modify or bypass fingerprint checks.

Offline instrument decoding/encoding and schematic generation additionally need Node.js plus the pinned `electronics-workbench-decoder` codec and local environment variables `MULTISIM_MCP_EWD` and `MULTISIM_MCP_EWE`. Schematic generation also needs `MULTISIM_MCP_TEMPLATE_DIR`. Offline ngspice needs `MULTISIM_MCP_NGSPICE`.

## Read-only preflight

Run from the skill root, the directory containing `SKILL.md`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\preflight.ps1
```

Useful overrides:

```powershell
.\scripts\preflight.ps1 `
  -RepoRoot 'C:\path\to\multisim-mcp' `
  -InstallDir 'C:\path\to\.install' `
  -MultisimPath 'C:\Program Files (x86)\National Instruments\Circuit Design Suite 14.3' `
  -Python64 'C:\path\to\python.exe' `
  -Python32 'C:\path\to\32-bit-python.exe'
```

The script does not install packages or edit configuration. It checks the executable build, interpreter architecture/version, installation layout, and, when present, runs the gateway `--doctor` report. Exit code `0` means every checked readiness item passed; `2` means one or more prerequisites or diagnostics failed.

## Install and connect

Only after user authorization:

```powershell
Set-Location .\vendor\multisim-mcp
.\install.ps1
.\.install\gateway\Scripts\multisim-unified-mcp.exe --config .\.install\multisim.local.toml --doctor
```

Pass `-Python64`, `-Python32`, `-InstallDir`, or `-MultisimPath` when automatic discovery is wrong. Re-running the installer updates pinned dependencies and the gateway while preserving an existing `multisim.local.toml`.

Merge the generated `[mcp_servers.multisim_unified]` block from `.install\multisim.client.toml` into `%USERPROFILE%\.codex\config.toml`, replacing an existing block of the same name. Reconnect or restart the MCP client, then check `gateway_status`.

## Interpret doctor output

- Top-level `ok: false`: at least one required check failed.
- `gateway.ok`: Windows, 64-bit Python, and Python version requirement.
- `backends.native.python`: 32-bit CPython 3.12 and required Native packages.
- `backends.native.runtime.basic_ok`: Native base runtime is usable.
- `backends.native.runtime.f5_logic_compatible`: F5 switches/indicators are supported. Base Native editing may still work when only F5 fails.
- `backends.native.runtime.basic_reason` / `f5_reason`: stable reason codes such as `native_build_incompatible`, `f5_profile_incompatible`, or `native_basic_unavailable`.
- `backends.com.runtime.ok`: 32-bit COM worker and registered Automation API are usable.
- `backends.com.runtime.synchronized_transient`: multi-channel synchronized transient support required for normal COM logic verification.

Doctor does not open a circuit, run a simulation, or prove a user project is correct.

## Gateway and backend state

`gateway_status` separates two facts:

- `available`: the backend stdio session is still connected.
- `reachable`: the backend answered an MCP ping within 0.5 seconds.

A busy backend can be `available: true` and `reachable: false`; that is not by itself a crash. After a backend truly disconnects and is repaired, restart the gateway because the current session retains its startup tool list. Calls to a disconnected backend return `backend_unavailable`.

If a required optional tool was not advertised at startup, calls return `tool_unavailable`. A missing optional dependency disables only the feature that needs it. Missing core tools disable the affected backend before mutation.

## Common failure decisions

| Symptom | Action |
| --- | --- |
| Multisim executable not found or build mismatch | Confirm exact path and file version; stop unsupported Native/F5 work |
| Gateway interpreter wrong bits/version | Use 64-bit Python 3.11+ |
| Backend interpreter wrong bits/version | Use 32-bit CPython 3.12 |
| `com_not_registered` | Validate the licensed 32-bit Multisim COM registration; do not patch registry blindly |
| `backend_unavailable` | Fix the backend, restart gateway, re-check status/tool list |
| Plan unknown/stale after preview | Generate a fresh plan on the same working copy |
| Plan apply rolls back | Inspect changed terminal groups/layout issues; correct the candidate rather than forcing it |
| Output exists without overwrite | Use a new absolute path. Pass `overwrite: true` only when that specific tool schema exposes it and replacement is intended; instrument/configuration, position/parameter edit, beautify, and SPICE outputs require unused destinations |
| Output/source path rejected | Use the required absolute suffix and a distinct destination |
| Simulation already running | Stop interactive simulation before numerical edits/analysis; stop workflows before task edits |
| Handoff/save timed out | Check `stage`, files, Native/COM active state, and recovery data before retrying |
| Unicode-path helper error | Check the error first; when a temporary ASCII bridge is required, set `MULTISIM_MCP_WORKDIR` to a writable ASCII directory |
| Active Native editor blocks a queued Native job | Finish/close the active editor, then submit or retry the job |

## Upstream references

- `vendor/multisim-mcp/INSTALL.md`: install steps and environment requirements.
- `vendor/multisim-mcp/QUICKSTART.md`: full bilingual examples, compatibility matrix, lab setup, jobs, and tests.
- `vendor/multisim-mcp/CHANGELOG.md`: version-specific capabilities.
- `vendor/multisim-mcp/src/multisim_unified_mcp/doctor.py`: exact diagnostic fields and reason codes.
