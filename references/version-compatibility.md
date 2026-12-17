# Version and capability compatibility

Use capability evidence instead of assuming that only one Multisim build can work, or that every build supports every backend.

## Compatibility routes

| Route | Evidence | Allowed work | Do not claim or call |
| --- | --- | --- | --- |
| `full_native` | Doctor verifies Native `basic_ok: true`, `f5_logic_compatible: true`, COM runtime `ok: true`, and `synchronized_transient: true` | All advertised Native, F5, and live COM tools within their schemas; offline tools only after their independent smoke operation | Tools not advertised, results not actually observed, or untested offline engines |
| `native_f5_only` | Native `basic_ok: true` and `f5_logic_compatible: true`, but the full COM + synchronized-transient combination is not verified | Advertised Native editing, layout, F5, and numerical tools | `com_*` live calls unless a separate COM smoke test passes, or claiming full Native+COM readiness |
| `native_base` | Native `basic_ok: true`, but F5 `f5_logic_compatible: false` or probe failed | Advertised Native editing, layout, and numerical tools. COM is additive only after its smoke test passes | `native_verify_f5_cases` or automatic switch/indicator control |
| `com_candidate` | COM runtime `ok: true`, Native base unavailable or unverified, but no operational COM smoke test is recorded | Run the mandatory smoke test before bulk work; on success the operating route becomes `com_only` | Treating doctor success as proof that open/netlist/analysis works on this build |
| `com_only` | Operating route after a `com_candidate` smoke test passes | File-copy work through advertised live `com_*` analysis, netlist, and meter tools; offline tools only after their independent smoke operation | Native mutation/layout/F5 automation or Native-only visual proof |
| `offline_candidate` | Gateway/COM tooling and resolved existing codec/Node or ngspice prerequisites were found, but the advertised tool list or a smoke operation is not yet recorded | Confirm the advertised tools and run a disposable read-only conversion/roundtrip; on success the operating route becomes `offline_only` | Claiming offline tools work from configuration keys alone |
| `offline_only` | Operating route after an `offline_candidate` smoke operation passes | Advertised XML conversion, beautify, position/parameter edit, SPICE export, and ngspice jobs | Live editor control, COM open/simulation, or behavioral claims |
| `com_setup_required` | A 32-bit Multisim COM registration is present, but gateway/COM tooling is not ready | Authorized setup of the COM-only path | Running the upstream full installer unchanged on an untested build, or calling Native verified |
| `offline_setup_required` | Gateway/COM prerequisites exist without a verified live route or offline engines | Configure codec/ngspice or supply a licensed build with a runtime-verified backend | Claiming a working route |
| `blocked` | Missing 64-bit Windows, repository files, or other foundational prerequisite | Restore the prerequisite | Circuit mutation or compatibility claims |

`scripts/preflight.ps1` emits the highest route its static/runtime checks support. Exit code `0` means a route usable without a remaining smoke gate was found (`full_native`, `native_f5_only`, or `native_base`). Exit code `2` means either a candidate needs its mandatory smoke test or setup/a blocker remains. Check `summary.route`, `summary.usable`, and `summary.candidate_ready`, then `compatibility.recommended`. The agent upgrades `com_candidate` / `offline_candidate` to their operating route only after observing passing tool results in the current session.

## Sources of truth

Use evidence in this order:

1. **Exposed MCP tool list**: the model may call only tools actually advertised in the current session.
2. **Runtime status and doctor per backend**:
   - `native_runtime_status` / `doctor.backends.native.runtime` decide Native base and F5 compatibility.
   - `com_runtime_status` / `doctor.backends.com.runtime` decide COM worker/API readiness.
   - `gateway_status` reports session `available` and bounded-ping `reachable`.
3. **`preflight.ps1`**: fast static discovery of installations, Python, COM registration, installed tooling, and optional offline configuration. It cannot prove an editor operation or simulation will work.
4. **Version strings**: useful context, never proof of runtime compatibility.

Doctor top-level `ok` requires Native base, Native F5, COM runtime, and synchronized COM transient support. On `native_f5_only`, `native_base`, `com_candidate`, `com_only`, `offline_candidate`, or `offline_only`, top-level `ok` may legitimately be `false`; inspect the per-backend fields, complete the candidate smoke test, and inspect advertised tools.

## What changes by version

### Tested full Native target

The upstream project has real-machine evidence for 32-bit Multisim 14.3.3 Patch 3:

- Product `14.3.3.0`
- `multisim.exe` file version `14.3.1500.0`
- Matching Native module fingerprints and `interact.dll` for F5

If the current upstream runtime also accepts a newer or different build (`compatible: true` / `basic_ok: true`), trust that explicit runtime result rather than rejecting the build solely because its filename differs.

### Other 14.x or later builds

For another build:

- **Native** may be used only when the installed Native backend itself reports its base or F5 profile compatible. Do not modify its fingerprint tables, DLLs, package, or validation code to force a pass.
- **COM** is version-independent at the gateway layer, but real operation depends on the installed 32-bit Automation registration, the pinned COM worker, and `com_runtime_status` / doctor. Treat other builds as COM candidates until a smoke test passes.
- **Offline** operations act on saved `.ms14` files and do not launch Multisim, but codec support for arbitrary old/new file schemas is not universally proven. Reopen every generated file in the installed Multisim and verify netlist/behavior before delivery.
- **64-bit Multisim only** is outside the current Native/COM worker profiles unless a future backend explicitly reports support. Do not claim compatibility from the application version alone.

### Missing Native but working COM

The gateway can run with COM available and Native unavailable. Tools then appear only as `com_*`, plus gateway job helpers. Do not call `handoff_to_com`, because handoff requires an active verified Native document.

## Route playbooks

### `full_native`

Follow the main `SKILL.md` workflow and relevant layout/simulation references. Offline capability is independent: configured codec/ngspice paths remain `offline_candidate` until one applicable disposable operation in the current environment succeeds.

### `native_f5_only`

- Use advertised Native base, layout, F5, and Native numerical tools.
- Do not call COM live tools or claim COM is usable merely because a COM Python environment exists. A later passing COM smoke test can add COM numerically, but this preflight route remains `native_f5_only` without synchronized COM proof.

### `native_base`

- Use only advertised Native tools for editing, layout, numerical analysis, and file verification.
- If F5 compatibility is absent, do not call `native_verify_f5_cases` or automatic logic-I/O tools. Offer manual Multisim F5 verification, COM numerical verification after a COM smoke test when available, or report that F5 behavioral proof is unavailable.
- Routes describe the highest verified path, not an exclusive backend ban: a verified `native_base` session may also use independently smoke-tested COM tools if they are advertised. `handoff_to_com` is allowed only when advertised and its required native/COM tools are present; first complete the COM smoke test on a disposable copy.
- A Native network check still does not prove behavior; keep the evidence dimensions separate.

### `com_candidate`

- Treat this only as permission to run the smoke test below on a disposable `.ms14` copy, not as permission for bulk edits or long experiments.
- After `com_open_circuit`, enumeration, `com_report_netlist`, and one minimal finite analysis pass, record the operating route mentally as `com_only` and proceed with the playbook below. If any step fails, stay stopped and report the exact failed capability.

### `com_only`

- Work on an OS-level copy of the original `.ms14` in the task temp directory. Keep the original untouched.
- Use `com_open_circuit` on the task copy, then `com_enum_components`, `com_enum_inputs`, `com_enum_outputs`, and `com_report_netlist`.
- Use `com_run_dc_operating_point`, `com_run_transient`, `com_run_transient_outputs`, or `com_run_ac_sweep` as needed.
- Use `com_verify_logic_cases` for multi-output cases only when synchronized sampling is verified and `com_run_transient_outputs` is advertised. A single-output case can use the upstream fallback through `com_run_transient` when advertised; do not use the multi-output claim in that case. It verifies combinational cases with held inputs, not timing.
- `com_configure_lab_instrument`, codec conversion, beautification, offline position/parameter edits, SPICE export, and ngspice require their own advertised tools, resolved configured assets, and a passing disposable offline operation. Live COM smoke does not validate codec or ngspice.
- Do not claim Native routing, automatic F5 toggling, or Native image verification. If the deliverable requires them, report the capability gap or use the installed Multisim's own interface.
- Reopen any generated `.ms14` in the installed Multisim before calling it a verified deliverable.

### `offline_only`

- Use only advertised file-based tools with absolute paths and new outputs.
- Do not launch COM `open_circuit` or a simulation unless a later runtime check moves the route to `com_only`.
- Electrical or behavioral claims require a separate verified tool run and a reopened project in Multisim.

### `offline_candidate`

- Run only the advertised tool-list check and one disposable roundtrip/smoke operation first. After it succeeds, use the `offline_only` playbook.

## Manual COM-only setup for an untested build

Only run these steps after the user authorizes dependency installation. They deliberately leave Native unconfigured and do not bypass the upstream build guard.

```powershell
$repo = 'E:\multisim-mcp\vendor\multisim-mcp'
$install = Join-Path $repo '.install'

# 64-bit gateway
python -m venv (Join-Path $install 'gateway')
$gatewayPython = Join-Path $install 'gateway\Scripts\python.exe'
& $gatewayPython -m pip --disable-pip-version-check --timeout 45 install --no-deps --only-binary=:all: -r (Join-Path $repo 'requirements\gateway.txt')
& $gatewayPython -m pip --disable-pip-version-check --timeout 45 install --no-deps $repo
& $gatewayPython -m pip check

# 32-bit COM worker
py -3.12-32 -m venv (Join-Path $install 'com')
$comPython = Join-Path $install 'com\Scripts\python.exe'
& $comPython -m pip --disable-pip-version-check --timeout 45 install --no-deps --only-binary=:all: -r (Join-Path $repo 'requirements\com.txt')
& $comPython -m pip check
```

Create `$install\multisim.local.toml` with the actual absolute paths:

```toml
[com]
command = 'E:\multisim-mcp\vendor\multisim-mcp\.install\com\Scripts\python.exe'
args = ["-m", "multisim_mcp.server"]

[com.env]
MULTISIM_MCP_WORKER_PYTHON = 'E:\multisim-mcp\vendor\multisim-mcp\.install\com\Scripts\python.exe'
```

Create the MCP client fragment:

```toml
[mcp_servers.multisim_unified]
command = 'E:\multisim-mcp\vendor\multisim-mcp\.install\gateway\Scripts\multisim-unified-mcp.exe'
args = ['--config', 'E:\multisim-mcp\vendor\multisim-mcp\.install\multisim.local.toml']
```

Then run diagnostics:

```powershell
& (Join-Path $install 'gateway\Scripts\multisim-unified-mcp.exe') --config (Join-Path $install 'multisim.local.toml') --doctor
.\scripts\preflight.ps1
```

Expected preflight result before the smoke test:

- `backends.com.runtime.ok: true` and, when supported, `synchronized_transient: true`.
- `backends.native` may be unavailable or incompatible.
- Top-level doctor `ok` and preflight `summary.ready` remain `false`; preflight `summary.route` should be `com_candidate`, `summary.candidate_ready` should be `true`, and `summary.usable` should remain `false` until the smoke test passes.

Merge the client fragment into `%USERPROFILE%\.codex\config.toml`, reconnect the MCP client, and inspect the advertised tools.

## Smoke test an unverified build

The COM smoke test is mandatory before doing substantial work on a `com_candidate` route or adding COM to `native_base`:

1. Open a disposable `.ms14` copy with `com_open_circuit`.
2. Enumerate components and inputs/outputs; confirm the expected references and named signals.
3. Run `com_report_netlist` and compare against known evidence.
4. Run a minimal operating-point or transient analysis and inspect finite values/errors.
5. If multi-output logic verification is required, confirm synchronized output support and `com_run_transient_outputs`; run one known case. If only single-output verification is needed, confirm the `com_run_transient` fallback is advertised and works.
6. Reopen any produced file in the installed Multisim and confirm it loads and displays correctly.
7. Record which operations actually passed. Stop at the first failed prerequisite, downgrade to the last passing route, and do not infer success from the version string or doctor alone.

## Licensing and integrity boundary

Use an installation the user is authorized and licensed to run. A pirated copy does not change the technical compatibility rules, and this skill must not bypass license activation, fingerprint checks, DLL validation, or other integrity controls. When a route cannot be verified, report the exact capability gap and use only the legitimate COM/offline path that actually passes.
