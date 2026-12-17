# Tool routing and project lifecycle

The gateway exposes `native_*`, `com_*`, gateway helpers, and optionally queued/offline tools. Tool profiles such as `daily` may hide advanced names, so inspect the current session before use. The upstream source of truth is `vendor/multisim-mcp/src/multisim_unified_mcp/__init__.py`.

## Backend choice

| Need | Preferred path | Key boundary |
| --- | --- | --- |
| Create/edit `.ms14`, inspect pins, route, save, or run supported analyses | Native | Default path for schematic work and F5 checks |
| COM-only API, explicit COM request, synchronized multi-channel check, or independent numerical cross-check | COM or `handoff_to_com` | Handoff requires the saved task file reopened with `native_open_circuit` as a non-isolated Native document; it then stops/saves/releases Native and opens that same file in COM |
| Decode/encode XML, edit positions or parameters offline, beautify, export SPICE, or ngspice simulation | `com_*` offline tools or durable job queue | No live editor required; paths are absolute; do not overwrite the source unless intended |
| Long parameter simulation or recoverable multi-stage design run | `native_start_experiment`, analysis/workflow jobs, or `submit_job` | Each Native session runs one experiment at a time; monitor/cancel/retry through job tools |

Do not use COM merely because a Native preview is inconvenient. Do not assume Native and COM share the same active document; they operate on files.

## Route-gated tool access

Use the route from `preflight.ps1` and runtime status:

- `full_native`: all advertised Native, F5, and live COM tools; offline tools require their own passing disposable offline smoke operation.
- `native_f5_only`: advertised Native/F5 tools; COM live tools require a separate passing smoke test.
- `native_base`: advertised Native tools and non-F5 capabilities; fully smoke-tested COM tools may be added when advertised, and offline tools remain independent candidates until smoke-tested. Do not call `native_verify_f5_cases` or logic-I/O tools.
- `com_candidate`: run the mandatory smoke test first; after it passes, operate as `com_only` using only advertised `com_*` and gateway job tools.
- `com_only`: advertised live `com_*` and eligible gateway job tools. Use an OS-level copy for mutation, `com_open_circuit` for live work, and `com_report_netlist` plus COM analyses for evidence. Offline codec/ngspice tools still need a separate disposable smoke operation. `handoff_to_com` is unavailable because it must start from a verified active Native document.
- `offline_candidate` / `offline_only`: confirm advertised file tools and pass one disposable smoke operation; then use only file tools and offline jobs, with no live `com_open_circuit`, `com_run_*`, or Native calls.

`setup_required` or `blocked` routes require remediation before circuit mutation. Never infer tool availability from a product version number.

## Tool groups

### Status and discovery

- `gateway_status`: gateway/backend availability and bounded ping.
- `native_runtime_status`, `com_runtime_status`: backend capability/version checks.
- `native_list_projects`, `native_attach`: find and select an existing editor instance when multiple projects are open.
- `native_get_circuit_state`: authoritative active-sheet component, pin, hidden-supply, and sheet state.

### One working copy and lifecycle

- `native_open_copy`: open an existing file as a comparison working copy; omit `output_path` for a gateway-managed temp file.
- `native_open_circuit`: open an existing `.ms14` directly as a non-isolated Native document. Use it to reopen a saved task copy before `handoff_to_com` or final-file verification. It is hidden by the `daily` tool profile, so use a profile that exposes it for those workflows.
- `native_create_circuit`: create a blank native design; omit `output_path` for a scratch draft.
- `native_save_copy`: save an explicit absolute `.ms14` while stopped; with verification enabled, it reopens/checks the result.
- `native_save_source`: save directly to the active source when in-place saving is actually intended.
- `native_close_copy`: close and optionally discard the exact scratch copy. For cleanup use `save_changes: false` plus exact absolute `discard_copy_path`.
- `native_undo`, `native_redo`: step back/forward within the active edit history.
- `native_list_sheets`, `native_select_sheet`: target the active sheet in multi-sheet designs.

### Parts, models, and parameters

- `native_search_library`: discover exact installed stock parts by model text. Use returned group/family identity in `native_place_component`.
- `native_copy_component`, `native_replace_component`, `native_transform_component`, `native_rename_component`, `native_move_component`: structured component edits.
- `native_get_parameters`, `native_set_parameter`: inspect/change explicit SI values.
- `native_get_model`, `native_set_model_text`: inspect or replace a model while preserving the model identity when required.
- `native_configure_capacitor_initial_voltage`: set capacitor IC for analyses that honor initial conditions.
- `native_prepare_components`: prepare component libraries/models when that workflow is exposed.

Never silently swap a requested model or package variant. If a part is absent, report the exact missing model and the blocking capability.

### Editing and connectivity

- `native_edit_batch`: preferred multi-operation structural edit using upstream-supported batch actions.
- `native_connect_endpoints`, `native_split_wire`, `native_label_wire`, `native_add_text`, `native_delete_object`: focused edits when a batch is unnecessary.
- `native_move_component_label`, `native_upright_labels`: clean annotations after geometry is stable.
- `native_get_connectivity`, `native_check_netlist`, `native_verify_schematic_nets`: electrical evidence. Prefer full pin/net evidence over visual inference.

### Layout and plan lifecycle

- Read `layout-and-routing.md` before using this group.
- `native_export_image`: omit `output_path` for inline full-sheet review; use `region` for detail and explicit path only when a file is needed.
- `native_check_layout`: wire collisions, crossings, clearance, label hints, and crowded regions.
- Preview/plan tools include `native_plan_sheet_layout`, `native_plan_local_placement`, `native_plan_local_routing`, `native_preview_ordered_wiring`, `native_preview_reference_routing`, `native_plan_wire_route`, `native_apply_layout_plan`, plus simplify/trunk/component-group helpers.
- `native_auto_route_wire`, `native_simplify_wiring`, `native_simplify_branches`, `native_plan_parallel_trunk`: local geometry edits or previews; some support `apply`.

Plans are document-specific. A `plan_id` is one-shot and stale after a document change. `native_apply_layout_plan` applies as one undoable edit, checks expected terminals/layout, can roll back on mismatch, and does not save.

### Interactive simulation and F5

- `native_configure_interactive`, `native_control_interactive`, `native_interactive_status`: configure/start/pause/stop/read interactive state.
- `native_set_logic_input`, `native_read_logic_indicators`: individual switch/indicator operations.
- `native_verify_f5_cases`: structured truth-table verification using the tested interactive digital constant and red probe components.
- `native_export_interactive_image`: capture the live interactive editor.

See `simulation-and-jobs.md` for supported parts, timing, and cleanup rules.

### Numerical analysis, plots, and instruments

- Native: `native_run_analysis`, `native_run_ac_sweep`, `native_run_dc_sweep`, `native_run_parameter_sweep`, `native_start_analysis`, `native_analysis_status`, `native_control_analysis`.
- Results: `native_read_waveform`, `native_measure_waveform`, `native_verify_waveform`, `native_measure_lab_response`, `native_read_waveform_cursors`, `native_read_lab_meter`, `native_plot_waveform`.
- Saved Grapher: `native_simulation_settings`, `native_configure_grapher_outputs`, `native_configure_grapher_sweep_values`, `native_run_grapher`, `native_export_grapher`, `native_set_grapher_cursors`, `native_export_grapher_cursor_table`.
- Live panels/meters: `native_capture_lab_panel`, `native_read_multimeter_panel`, `native_set_lab_dip_switch`, `native_read_schematic_meter`.

### COM and handoff

- `handoff_to_com` and the bullets below apply only when Native base is verified, COM has passed its smoke test, and the handoff tool plus required native/COM tools are advertised. On `com_only`, call `com_open_circuit` directly on the task copy.
- Before `handoff_to_com`, save the task file, close/discard the isolated scratch copy with its exact `discard_copy_path`, reopen the saved task file with `native_open_circuit`, and verify the active Native path. `handoff_to_com` rejects an isolated working copy.
- `handoff_to_com`: validates the active non-isolated source, stops/saves/releases Native, connects COM, and opens the same file. Inspect returned `stage`, confirmation fields, `saved_path`, `opened_path`, and `recovery` on partial failure.
- `com_open_circuit`, `com_connect`, `com_disconnect`, `com_enum_components`, `com_enum_inputs`, `com_enum_outputs`: COM session and inventory.
- `com_run_transient`, `com_run_transient_outputs`, `com_run_ac_sweep`, `com_run_dc_operating_point`, `com_report_netlist`, `com_verify_logic_cases`: numerical checks.
- `com_decode_ms14_file`, `com_encode_ms14_file`, `com_create_schematic_from_netlist`, `com_list_lab_instruments`, `com_configure_lab_instrument`, `com_configure_ac_indicators`, `com_beautify_schematic`, `com_list_component_positions`, `com_set_component_positions`, `com_update_component_params`, `com_export_ms14_spice`, `com_simulate_ms14`: offline or COM-specific functions.

Disconnect COM before returning to Native editing. A timed-out handoff may have completed a step; re-check the active session and files before retrying.

### Background and durable jobs

- Native experiments: `native_start_experiment`, `native_experiment_status`, `native_list_experiments`, `native_cancel_experiment`, `native_retry_experiment`, `native_export_experiment_report`.
- Native analyses/workflows: `native_start_analysis`, `native_analysis_status`, `native_control_analysis`, `native_run_workflow`, `native_workflow_status`, `native_control_workflow`.
- Durable gateway queue: `submit_job`, `get_job`, `list_jobs`, `cancel_job`, `retry_job`; requires a saved absolute `.ms14`, takes an input snapshot, and controls reserved output/save fields.
- COM experiment queue: `com_submit_circuit_experiment`, `com_submit_experiment_sweep`, `com_get_experiment_job`, `com_list_experiment_jobs`, `com_cancel_experiment_job`, `com_retry_experiment_job`, plus report/artifact tools.

Keep job IDs. Cancel and wait for parameter restoration before editing the same circuit again. On gateway restart, durable queue jobs left in `running` are automatically reset to `queued` and continued; do not call `retry_job` for a queued/running job. Native background-experiment records are different: after a service restart, inspect an interrupted Native experiment and retry it deliberately.

## Safe call sequence

1. Run preflight when available; establish the route from runtime status and the advertised tool list.
2. Read current project state through a tool the route actually offers.
3. On Native routes, create/open one Native working copy. On COM/offline routes, make one task-owned OS file copy.
4. Apply only edits supported by that route, one coherent change at a time.
5. Check the strongest electrical and visual evidence the route provides; mark unavailable dimensions as pending instead of guessing.
6. Save/write the candidate to its absolute deliverable path. Native routes use `native_save_copy`; COM/offline tools must write to a new requested output.
7. Reopen through `native_open_circuit`, `com_open_circuit`, or the installed Multisim GUI according to the verified route.
8. Run behavioral checks supported by the route or document a justified reuse/limitation.
9. Disconnect COM/close scratch state, then report the exact route, paths, evidence, and remaining gaps.
