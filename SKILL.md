---
name: multisim-mcp
description: Operate the multisim_unified MCP server to create, edit, route, verify, simulate, and deliver NI Multisim .ms14 circuits. Use for schematic construction, layout audits, F5 logic checks, analog lab analyses, Grapher or instrument work, background experiments, and COM handoff; not for unrelated SPICE-only work.
metadata:
  short-description: Reliable NI Multisim circuit creation and verification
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

- Read [references/setup-and-recovery.md](references/setup-and-recovery.md) before installation, when a backend is unavailable, or when a tool reports incompatibility.
- Read [references/tool-routing.md](references/tool-routing.md) before choosing among Native, COM, offline, and queued tools or when managing project lifecycle.
- Read [references/layout-and-routing.md](references/layout-and-routing.md) before placement, wiring, or layout repair. If recreating a reference image, also read [references/reference-image-routing.md](references/reference-image-routing.md).
- Read [references/simulation-and-jobs.md](references/simulation-and-jobs.md) before interactive, numerical, Grapher, instrument, or background-job work.
- For the analog experiments described in the upstream quick start, also read [references/analog-lab-recipes.md](references/analog-lab-recipes.md).
- Run `scripts/preflight.ps1` for a read-only local readiness report. Do not run the installer until the user authorizes installation or explicitly asks for it.

## Gate 1: Establish the route and prerequisites

1. Inspect the MCP tools actually exposed in this session. Do not call an unlisted tool or assume an optional capability exists.
2. Prefer Native for schematic editing, layout inspection, F5 interactive checks, and supported numerical analyses. Use COM only for a required COM-only capability, an explicit request, a handoff, or an independent cross-check. Use offline tools for file conversion or batch jobs that do not need an open editor.
3. Confirm `gateway_status` and the relevant backend runtime status when starting a session or after an error. A disconnected backend cannot mutate the circuit. Restart the gateway after repairing a disconnected backend so the tool list can refresh.
4. Confirm the requested Multisim parts, models, analyses, and output formats are supported. The real-machine Native path targets 64-bit Windows with 32-bit NI Multisim 14.3.3 Patch 3 (`multisim.exe` file version `14.3.1500.0`).
5. Stop before editing if a required part/model, compatible backend, instrument asset, or output capability is missing. Report the precise dependency instead of substituting silently.

## Gate 2: Freeze the contract and evidence model

Before mutation, fix these items from the user's request and available artifacts:

- Exact deliverable path or directory, circuit function, required stock parts and variants, input/output labels, parameter values with units, analysis method, and acceptance checks.
- Whether the original file must remain untouched. Unless the user explicitly requests in-place edits, preserve it.
- Expected pin-level nets, source polarity, supply and reset separation, unused pins, and any requested reference style. Derive expected nets from the user's specification, textbook, or reference image independently; do not validate a file against a second export of itself.
- Any ambiguity that changes connectivity, part identity, parameter interpretation, or measured meaning. Resolve it from the symbol pinout or user evidence; never guess a consequential connection or unit.

Create or open exactly one task-scoped temporary working copy:

- For an existing project, use `native_open_copy` without `output_path` unless the user requested a specific working path.
- For a new project, use `native_create_circuit` without `output_path` for the draft, then save the finished deliverable to its final path.
- Keep all trial exports and checkpoints in that same task-owned temporary directory. Do not create a new scratch copy for every attempt.

## Gate 3: Build or modify incrementally

1. Search the Native library for the exact requested part. Preserve the returned part name, group, family, model identity, orientation, and hidden supplies. Use explicit SI values in tool arguments.
2. Place and orient parts from their actual pin positions before routing. Keep power and ground leads short, group stages by signal path, and reserve room for buses and branches.
3. Make one coherent edit batch at a time. Save a recoverable checkpoint before a bulk layout change. After each batch, inspect the affected pins/nets and the complete sheet drawing before continuing.
4. For layout work, always call `native_export_image` without `output_path` first and inspect the full schematic. Use `region` only for local detail. If the returned image is unavailable to the model, open the exported image with a viewer or mark visual review as pending.
5. Prefer previewing a temporary plan over direct mutation. Apply a plan only on the same working copy that produced its `plan_id`; any document change can make the plan stale. Apply does not save, and automatic rollback is a failure signal, not permission to force the edit.
6. Never repair a layout by guessing wire IDs, coordinates, junctions, or internal serialized fields. Re-read native state and regenerate the relevant plan.
7. For a COM handoff, an isolated comparison copy is not eligible. Save the task copy to the file you intend to hand off, close/discard the isolated scratch copy with its exact `discard_copy_path`, reopen the saved task file with `native_open_circuit`, confirm it is the active non-isolated document, and only then call `handoff_to_com`. A profile must expose `native_open_circuit`; the `daily` profile hides it.

## Gate 4: Verify all three dimensions

### Save and reopen first

Save the candidate deliverable to its final absolute `.ms14` path with `native_save_copy` and keep reopen verification enabled. The active scratch document is not the deliverable. If you are in comparison-copy mode, close/discard the isolated scratch copy with its exact `discard_copy_path`, then reopen the saved deliverable with `native_open_circuit`. If any later check fails, return to Gate 3 and repeat save, reopen, and affected verification.

### Electrical

- Verify actual native pins, nets, or netlist on the reopened saved deliverable.
- When exact expected groups are known, use `native_verify_schematic_nets` with the independently derived expected nets and exact matching where appropriate.
- Check for unintended joins, splits, missing pins, extra pins, floating control pins, hidden power mismatches, and VCC/GND or reset/supply shorts.
- Follow every requested input through to its outputs, then inspect power, feedback, clocks, and resets.

### Visual

- Inspect the complete native drawing at normal scale before delivery. Check labels, crossings, junction dots, crowded parallel lines, detached-looking wire segments, clipping, and readability.
- Use the same region and scale for before/after comparison. If an export or client image shows a suspicious gap or displacement, inspect the live schematic at that location and compare another export scale before changing wiring.
- Do not claim pixel identity or clean layout without actually inspecting the final saved project.

### Behavioral

- Run the requested verification from the final saved file. If only layout changed and component parameters plus pin-to-net assignments are unchanged, a prior behavioral result may be reused explicitly.
- Use `native_verify_f5_cases` or the interactive tools for live F5 logic, and Native numerical tools for operating point, transient, AC, DC sweep, waveform, or lab-response results. Stop interactive simulation before numerical analysis.
- Use COM numerical verification or handoff only when it is needed, requested, or serves as an independent cross-check. Reopen and inspect any file produced by a handoff before continuing Native edits.
- Record the observed values and units. Do not fill gaps from theory when the tool did not produce or measure them.

### Deliverable

- Keep one clearly named absolute `.ms14` deliverable filename stable across revisions and place only requested deliverables in the delivery directory.
- Confirm the final saved/reopened file exists and has a nonzero, plausible size.
- If not already closed during reopen or handoff, close any comparison scratch tab with `native_close_copy`, `save_changes: false`, and the exact absolute `discard_copy_path`. Remove only task-owned temporary files. Never delete the original or a client-supplied file unless cleanup is clearly authorized.

## Failure and recovery rules

- `available` is not the same as `reachable`: a busy backend may remain connected but miss the 0.5-second `gateway_status` ping. Do not launch a conflicting operation while a stateful call is still running.
- `backend_unavailable` or `tool_unavailable`: stop the affected path, check the diagnostic report and exposed tool list, and restart the gateway after repair.
- Incompatible build/fingerprint: do not bypass validation. Mark the affected capability unsupported and use only a separately supported path or report the blocker.
- Stale or rejected `plan_id`: discard it and generate a fresh preview from current native state.
- Rolled-back layout/edit: inspect terminal groups and layout findings, then correct placement or grouping. Do not reapply the same stale or failed operation unchanged.
- Timeout or cancellation during handoff/save: the partial step may have completed. Check the stage fields, files on disk, and active project before retrying.
- A missing optional dependency disables only the feature that needs it. Continue unrelated work only if it still satisfies the user's acceptance criteria.

## Final response

Report the exact delivered paths, what was checked electrically, visually, and behaviorally, the key measured results with units, and any remaining ambiguity or unverified behavior. Distinguish real Multisim evidence from repository unit tests.
