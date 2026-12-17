# Setup, compatibility, and recovery

## Compatibility model

Do not reduce compatibility to one executable string. The skill routes each installation by evidence from preflight, runtime status, doctor, and the advertised tool list. Read `version-compatibility.md` for the full route table.

The tested full Native/F5 target is:

- 64-bit Windows
- Activated 32-bit NI Multisim 14.3.3 Patch 3
- Product version `14.3.3.0` and `multisim.exe` file version `14.3.1500.0`
- Matching Native module fingerprints and `interact.dll` fingerprint for F5 automation
- Gateway: 64-bit Python 3.11 or newer
- Native and COM backends: 32-bit CPython 3.12

Other builds can still be candidates for:

- `native_base` when the installed Native backend explicitly reports `basic_ok: true` but F5 is unavailable;
- `native_f5_only` when Native base/F5 pass but the full COM + synchronized-transient combination does not;
- `com_candidate` when the 32-bit Multisim COM registration and pinned COM worker pass runtime diagnostics; it becomes the operating `com_only` route only after smoke-test operations pass;
- `offline_candidate` when gateway/COM tooling and resolved codec/Node or ngspice prerequisites exist; it becomes `offline_only` only after the advertised tool list and a disposable smoke operation pass.

The upstream full installer is intentionally restricted to `14.3.1500.0`, so it is not the setup path for arbitrary builds. Use the manual COM-only bootstrap in `version-compatibility.md` after authorization. Never modify or bypass activation, fingerprints, DLL validation, or other integrity checks.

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

The script does not install packages or edit configuration. It discovers standard NI installation folders, records all candidate `multisim.exe` builds, checks Python architecture/version and installation layout, probes the 32-bit `MultisimInterface.MultisimApp.1` registration, detects optional offline keys, and runs `--doctor` when installed.

- Exit code `0`: a route usable without another smoke gate was found (`full_native`, `native_f5_only`, or `native_base`).
- Exit code `2`: a candidate still requires its mandatory smoke test, or setup/a blocker remains. `summary.candidate_ready: true` distinguishes `com_candidate` / `offline_candidate` from missing setup.
- Start with `summary.route`, `summary.usable`, and `summary.candidate_ready`, then `compatibility.recommended`.
- `summary.ready` / `summary.full_native_ready` means Native base+F5 plus COM runtime and synchronized transient were all verified; they legitimately remain `false` on lower routes.

## Install and connect

### Tested full Native build

Only after user authorization, and only for the upstream-tested `14.3.1500.0` build:

```powershell
Set-Location .\vendor\multisim-mcp
.\install.ps1
.\.install\gateway\Scripts\multisim-unified-mcp.exe --config .\.install\multisim.local.toml --doctor
```

Pass `-Python64`, `-Python32`, `-InstallDir`, or `-MultisimPath` when automatic discovery is wrong. Re-running the installer updates pinned dependencies and the gateway while preserving an existing `multisim.local.toml`.

Merge the generated `[mcp_servers.multisim_unified]` block from `.install\multisim.client.toml` into `%USERPROFILE%\.codex\config.toml`, replacing an existing block of the same name. Reconnect or restart the MCP client, then check `gateway_status`.

### Other or unverified builds

Do not weaken `install.ps1` or Native validation. After authorization, use the manual gateway + 32-bit COM environment commands in `version-compatibility.md`, leave `[native]` unconfigured, and verify the resulting `com_candidate` route. Only after the disposable smoke test passes does it become the operating `com_only` route. Native can be added later only if an installed backend explicitly validates that build.

## Interpret doctor output

- Top-level `ok: false`: the full Native+F5+COM combination did not pass; inspect per-backend runtime fields before deciding whether another route is usable.
- `gateway.ok`: Windows, 64-bit Python, and Python version requirement.
- `backends.native.python`: 32-bit CPython 3.12 and required Native packages.
- `backends.native.runtime.basic_ok`: Native base runtime is usable.
- `backends.native.runtime.f5_logic_compatible`: F5 switches/indicators are supported. Base Native editing may still work when only F5 fails.
- `backends.native.runtime.basic_reason` / `f5_reason`: stable reason codes such as `native_build_incompatible`, `f5_profile_incompatible`, or `native_basic_unavailable`.
- `backends.com.runtime.ok`: the 32-bit COM worker reports compatible and the registration key exists. This does not instantiate Multisim or prove a project opens; pass the smoke test before calling an untested build `com_only`.
- `backends.com.runtime.synchronized_transient`: multi-channel synchronized transient support required for normal COM logic verification.

Route precedence:

1. Native `basic_ok`, `f5_logic_compatible`, COM runtime `ok`, and `synchronized_transient` all true: `full_native`.
2. Native `basic_ok` and `f5_logic_compatible` true but full COM combination absent: `native_f5_only`.
3. Native `basic_ok` true only: `native_base`.
4. COM runtime `ok` true without a Native base: `com_candidate` until its smoke test passes.
5. Installed file tooling plus resolved existing codec/Node or ngspice prerequisites with no live backend: `offline_candidate` until a disposable smoke operation passes.

Offline capability is tracked independently from the highest live route. A `full_native`, `native_f5_only`, `native_base`, or `com_only` session does not make codec/ngspice tools verified; they remain candidate-only until an applicable disposable offline operation succeeds.

Doctor does not open a circuit, run a simulation, or prove a user project is correct. On an unverified build, run the COM smoke test from `version-compatibility.md`.

## Gateway and backend state

`gateway_status` separates two facts:

- `available`: the backend stdio session is still connected.
- `reachable`: the backend answered an MCP ping within 0.5 seconds.

A busy backend can be `available: true` and `reachable: false`; that is not by itself a crash. After a backend truly disconnects and is repaired, restart the gateway because the current session retains its startup tool list. Calls to a disconnected backend return `backend_unavailable`.

If a required optional tool was not advertised at startup, calls return `tool_unavailable`. A missing optional dependency disables only the feature that needs it. Missing core tools disable the affected backend before mutation.

## Common failure decisions

| Symptom | Action |
| --- | --- |
| Multisim executable not found | Pass `-MultisimPath`; if using a nonstandard folder, rerun preflight |
| Build differs from `14.3.1500.0` | Do not stop at the version check: test COM/offline routes and only use Native if runtime explicitly validates it |
| Native `basic_ok: false` | Exclude Native editing/layout tools; continue through verified COM or offline route |
| F5 compatible false | Use Native base without `native_verify_f5_cases`; use COM or manual verification when possible |
| COM registered but install missing | Follow manual COM-only bootstrap after authorization, then smoke-test the `com_candidate` route |
| `com_candidate` with no circuit test yet | Run the mandatory COM open/enumerate/netlist/minimal-analysis smoke test; do not claim `com_only` before it passes |
| `offline_candidate` with valid config paths | Inspect advertised tools and run one disposable conversion/roundtrip before relying on `offline_only` |
| COM runtime false | Check 32-bit registration, 32-bit CPython 3.12 worker, pinned COM package, and doctor reason |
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
