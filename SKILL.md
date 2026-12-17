---
name: multisim-mcp
description: Operate multisim_unified MCP tools across runtime-verified capability routes to create, edit, route, verify, simulate, or inspect NI Multisim .ms14 circuits, using compact rail-and-column layouts for analog schematics. Use for Native editing, F5 logic, COM analysis, instrument work, or offline jobs across compatible Multisim builds; not for unrelated SPICE-only work or bypassing licensing or integrity checks.
metadata:
  short-description: Version-adaptive NI Multisim workflow with compact, verified layouts
  upstream-repository: https://github.com/zixuanguo89/multisim-mcp
  upstream-commit: 671eefcc36f0f4ab24cc6650badb37e77a8d744a
---

# Multisim MCP workflow

Use the connected `multisim_unified` MCP tools to complete the requested circuit work and prove the result on the saved deliverable. The complete upstream repository snapshot is in `vendor/multisim-mcp/`; it contains the installer, source, tests, and full bilingual manuals.

## Evidence rule

Do not treat one signal as proof of another:

- A schematic screenshot proves appearance, not connectivity.
- A netlist or pin check proves connectivity, not visual fidelity or behavior.
- A returned `running` flag, red LED pixels, or an export artifact does not prove live simulation.
- Unit tests prove repository code, not behavior of the user's circuit in Multisim.

Base consequential edits on actual pins, net groups, saved state, and tool results. Keep visual match, electrical connectivity, and simulation behavior as separate acceptance checks.

## Load only the guidance needed

- Read [references/version-compatibility.md](references/version-compatibility.md) at the start of version-sensitive work or whenever Native, COM, Python, or a tool is reported incompatible or unavailable.
- Read [references/setup-and-recovery.md](references/setup-and-recovery.md) before installation, when a backend is unavailable, or when a tool reports incompatibility.
- Read [references/tool-routing.md](references/tool-routing.md) before choosing among Native, COM, offline, and queued tools or when managing project lifecycle.
- Read [references/concise-layout-style.md](references/concise-layout-style.md) before laying out or reviewing any analog/discrete circuit, or whenever the user says the wiring is too long, excessive, or messy. Inspect its compact reference and overwired anti-pattern images.
- Read [references/layout-and-routing.md](references/layout-and-routing.md) before placement, wiring, or layout repair. If recreating a reference image, also read [references/reference-image-routing.md](references/reference-image-routing.md).
- Read [references/simulation-and-jobs.md](references/simulation-and-jobs.md) before interactive, numerical, Grapher, instrument, or background-job work.
- For the analog experiments described in the upstream quick start, also read [references/analog-lab-recipes.md](references/analog-lab-recipes.md).
- Run `scripts/preflight.ps1` for a read-only local readiness report. Do not run the installer until the user authorizes installation or explicitly asks for it.

## Gate 1: Establish the route and prerequisites

1. When filesystem access is available, run `scripts/preflight.ps1` and start with its `summary.route`. Read `version-compatibility.md` whenever the route is not `full_native` or the installed build differs from the tested target.
2. Inspect the MCP tools actually exposed in this session. Never call an unlisted tool or assume an optional capability exists.
3. Confirm `gateway_status` and per-backend runtime status when starting or after an error. Use the route rules:
   - `full_native`: Native base/F5, COM runtime, and synchronized COM transient are verified; use advertised Native, F5, and live COM tools. Offline tools require a separate disposable offline smoke operation.
   - `native_f5_only`: Native base and F5 are verified but the full COM combination is not; use advertised Native/F5 tools and add COM only after an independent smoke test.
   - `native_base`: use advertised Native editing/layout/numerical tools; do not claim F5 automation. COM is additive only after its mandatory smoke test and only when advertised.
   - `com_candidate`: before bulk work, run the COM smoke test in `version-compatibility.md` on a disposable copy. Only after it passes operate as `com_only` using advertised live `com_*` tools; offline codec/ngspice tools still require their own disposable smoke operation. Never call Native mutation/layout/F5 tools or `handoff_to_com` in a COM-only session.
   - `offline_candidate`: confirm the advertised offline tools and pass one disposable smoke operation before operating as `offline_only`; do not make live editor or behavioral claims.
   - `com_setup_required`, `offline_setup_required`, `setup_required`, or `blocked`: do not mutate a circuit until the missing prerequisite is installed/configured or the user accepts a narrower verified route that still meets the task.
4. Treat runtime results as stronger than version names. A newer or different build may use Native tools if the current backend explicitly reports them compatible; conversely, a matching version filename does not replace actual runtime checks.
5. Prefer Native on Native-capable routes. Use COM for COM-only capability, an explicit request, an independent cross-check, or the entire workflow when it is the highest verified route. Use offline tools for file conversion and batch work that need no live editor.
6. Stop before editing if a required part/model, backend capability, instrument asset, or output format is missing. Report the exact gap instead of substituting silently or pretending a lower route provides the missing proof.
7. Use an authorized, licensed installation. Never bypass activation, module fingerprints, DLL validation, or other integrity controls.

## Gate 2: Freeze the contract and evidence model

Before mutation, fix these items from the user's request and available artifacts:

- Exact deliverable path or directory, circuit function, required stock parts and variants, input/output labels, parameter values with units, analysis method, and acceptance checks.
- Whether the original file must remain untouched. Unless the user explicitly requests in-place edits, preserve it.
- Expected pin-level nets, source polarity, supply and reset separation, unused pins, and any requested reference style. Derive expected nets from the user's specification, textbook, or reference image independently; do not validate a file against a second export of itself.
- Any ambiguity that changes connectivity, part identity, parameter interpretation, or measured meaning. Resolve it from the symbol pinout or user evidence; never guess a consequential connection or unit.

Create or open exactly one task-scoped temporary working copy:

- On Native-capable routes, open an existing project with `native_open_copy` without `output_path`; create a new draft with `native_create_circuit` without `output_path`.
- On `com_candidate` / `com_only` or `offline_candidate` / `offline_only` routes, copy the original `.ms14` into the task temp directory at the OS level and operate only on that copy. Do not invent Native scratch-copy calls.
- Keep all trial exports and checkpoints in that same task-owned temporary directory. Do not create a new scratch copy for every attempt.

## Gate 3: Build or modify incrementally

On Native-capable routes:

1. Search the Native library for the exact requested part. Preserve the returned part name, group, family, model identity, orientation, and hidden supplies. Use explicit SI values in tool arguments.
2. Place and orient parts from their actual pin positions before routing. For discrete analog sheets, default to the user's compact ladder style: supply across the top, ground across the bottom, one left-to-right signal chain, stages aligned in columns, series parts on the signal corridor, loads/biases on short vertical branches, and instruments in an open right-side margin. Do not scatter parts around the perimeter.
3. Make one coherent edit batch at a time. Save a recoverable checkpoint before a bulk layout change. After each batch, inspect the affected pins/nets and the complete sheet drawing before continuing.
4. For layout work, always call `native_export_image` without `output_path` first and inspect the full schematic. Use `region` only for local detail. Reject a candidate that wraps a signal around the bottom/perimeter, encloses a large empty rectangle, runs long unrelated parallel lanes, or adds more bends than a simple column layout. If the returned image is unavailable to the model, open the exported image with a viewer or mark visual review as pending.
5. Prefer previewing a temporary plan over direct mutation. Apply a plan only on the same working copy that produced its `plan_id`; any document change can make the plan stale. Apply does not save, and automatic rollback is a failure signal, not permission to force the edit.
6. Never repair a layout by guessing wire IDs, coordinates, junctions, or internal serialized fields. Re-read native state and regenerate the relevant plan.
7. For a COM handoff, an isolated comparison copy is not eligible. Save the task copy to the file you intend to hand off, close/discard the isolated scratch copy with its exact `discard_copy_path`, reopen the saved task file with `native_open_circuit`, confirm it is the active non-isolated document, and only then call `handoff_to_com`. A profile must expose `native_open_circuit`; the `daily` profile hides it.

On `com_candidate` / `com_only` or `offline_candidate` / `offline_only` routes:

- Make only changes supported by the advertised tool schema and verified route. Use new absolute output paths; preserve the original file.
- COM can inspect/netlist/simulate an existing saved design. `com_create_schematic_from_netlist` is available only when its tool, codec, and local template pack are configured; validate the generated `.ms14` in Multisim before treating it as a schematic deliverable.
- COM-only operation does not provide Native placement planning, reference routing, automatic F5 toggling, or Native image inspection. If those are required, report the gap or use the installed Multisim interface explicitly.

## Gate 4: Verify all three dimensions

### Save and reopen first

- Native routes: save the candidate to its final absolute `.ms14` path with `native_save_copy` and keep reopen verification enabled. The active scratch document is not the deliverable. If in comparison-copy mode, close/discard the isolated scratch copy with its exact `discard_copy_path`, then reopen the saved deliverable with `native_open_circuit`.
- COM routes (after the candidate smoke gate passes): write final outputs to their requested new absolute paths, reopen the `.ms14` with `com_open_circuit`, and inspect the returned file/state. Disconnect COM after use.
- Offline routes (after the candidate smoke gate passes): ensure each tool wrote a distinct final path, but do not claim live reopen verification until the file is opened in a verified COM or Native route.
- If any later check fails, return to the build/edit step and repeat output/reopen/verification.

### Electrical

- On Native routes, verify actual native pins, nets, or netlist on the reopened saved deliverable. When exact expected groups are known, use `native_verify_schematic_nets` with independently derived expected nets and exact matching where appropriate.
- On `com_only` routes, use `com_report_netlist` and enumerate components/inputs/outputs on the reopened task copy. On `offline_only` routes, an encode/beautify success is not electrical proof.
- Check for unintended joins, splits, missing pins, extra pins, floating control pins, hidden power mismatches, and VCC/GND or reset/supply shorts.
- Follow every requested input through to its outputs, then inspect power, feedback, clocks, and resets.

### Visual

- On Native-capable routes, inspect the complete drawing at normal scale before delivery. Check labels, crossings, junction dots, crowded parallel lines, detached-looking wire segments, clipping, and readability.
- Use the same region and scale for before/after comparison. If an export or client image shows a suspicious gap or displacement, inspect the live schematic at that location and compare another export scale before changing wiring.
- On COM/offline-only routes, inspect any real image produced by an advertised tool or the installed Multisim interface. If none exists, state that visual review is pending; do not claim clean layout from a netlist or encoded file.
- Compare every analog/discrete sheet against the compact reference: top/bottom rails, monotonic left-to-right signal flow, aligned stages, local branches, and instruments outside the wiring corridors. A netlist-equivalent but peripherally wrapped drawing is not an acceptable final layout when a compact placement is possible.

### Behavioral

- Run the requested verification from the final saved file. If only layout changed and component parameters plus pin-to-net assignments are unchanged, a prior behavioral result may be reused explicitly.
- On `full_native` or `native_f5_only`, use `native_verify_f5_cases` or interactive tools for live logic when advertised and Native numerical tools for supported analyses. On `native_base`, use only the advertised non-F5 Native analyses and do not claim automatic F5 verification.
- On `com_only`, use `com_run_dc_operating_point`, `com_run_transient`, `com_run_transient_outputs`, `com_run_ac_sweep`, and `com_verify_logic_cases` only when advertised and supported by runtime checks.
- On `offline_only`, ngspice results describe the extracted/extruded netlist job, not verified Multisim GUI behavior. Report that limitation.
- Reopen and inspect any file produced by a handoff before continuing Native edits.
- Record the observed values and units. Do not fill gaps from theory when the tool did not produce or measure them.

### Deliverable

- Keep one clearly named absolute `.ms14` deliverable filename stable across revisions and place only requested deliverables in the delivery directory.
- Confirm the final saved/reopened file exists and has a nonzero, plausible size.
- If not already closed during reopen or handoff, close any comparison scratch tab with `native_close_copy`, `save_changes: false`, and the exact absolute `discard_copy_path`. Remove only task-owned temporary files. Never delete the original or a client-supplied file unless cleanup is clearly authorized.

## Failure and recovery rules

- `available` is not the same as `reachable`: a busy backend may remain connected but miss the 0.5-second `gateway_status` ping. Do not launch a conflicting operation while a stateful call is still running.
- `backend_unavailable` or `tool_unavailable`: stop the affected path, check the diagnostic report and exposed tool list, and restart the gateway after repair.
- Incompatible build/fingerprint: do not bypass validation. A failed higher route may downgrade only to `native_base`, `com_candidate`, or `offline_candidate`; promote a candidate to its operating `com_only` / `offline_only` route only after observing the corresponding smoke evidence. Otherwise report the blocker.
- A version not listed in the upstream compatibility table is not automatically dead: route it through preflight, runtime status, and the smoke test in `version-compatibility.md`. Equally, do not promote it to Native/F5 from version appearance alone.
- Do not silently narrow the user's required proof. If a COM/offline route cannot supply the requested F5, layout, or visual verification, state that gap and stop at unverified delivery if the user still wants the partial artifact.
- Stale or rejected `plan_id`: discard it and generate a fresh preview from current native state.
- Rolled-back layout/edit: inspect terminal groups and layout findings, then correct placement or grouping. Do not reapply the same stale or failed operation unchanged.
- Timeout or cancellation during handoff/save: the partial step may have completed. Check the stage fields, files on disk, and active project before retrying.
- A missing optional dependency disables only the feature that needs it. Continue unrelated work only if it still satisfies the user's acceptance criteria.

## Final response

Report the operating route (`full_native`, `native_f5_only`, `native_base`, `com_only`, or `offline_only`), any candidate smoke evidence that raised a candidate route, the exact delivered paths, what was checked electrically, visually, and behaviorally, the key measured results with units, and any remaining ambiguity or unverified behavior. Distinguish real Multisim evidence from repository unit tests.
