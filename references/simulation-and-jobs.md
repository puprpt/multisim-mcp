# Simulation, instruments, and background jobs

## Before any simulation

- Use the route from `preflight.ps1`, runtime status, and any mandatory candidate smoke test. `full_native` can run Native F5 and Native numerical tools; `native_f5_only` can run advertised Native/F5 tools; `native_base` must skip F5 automation; `com_candidate` must smoke-test before `com_only` analyses; `offline_candidate` must verify tools/smoke before `offline_only` jobs. Never claim live Multisim behavior from offline jobs.
- Prefer the final saved deliverable or a verified working copy whose pins and parameters match it.
- Stop interactive simulation before numerical analysis, settings changes that require stopped state, or editing.
- Confirm units and definitions before substituting amplitudes, frequencies, resistance, capacitance, or expected values.
- Use Native for supported analyses. Use COM for a required COM feature, explicit request, or independent cross-check.
- Keep the completed timing/settings from a previous verified circuit only when component parameters and pin-to-net assignments are unchanged.

## Live F5 logic

Use this section only on a `full_native` or `native_f5_only` route, or when runtime explicitly reports the required interactive/logic tools. On `native_base`, F5 compatibility is absent or unproven; do not call these tools. On `com_only`, use a configured COM/transient check such as `com_verify_logic_cases` if advertised, or state that live F5 verification is unavailable. For multi-output COM logic cases, synchronized sampling and `com_run_transient_outputs` must be advertised; a single-output case may use the `com_run_transient` fallback when advertised.

`native_verify_f5_cases` automates live switches/indicators and compares observed states with an expected truth table.

Supported stock components:

- `INTERACTIVE_DIGITAL_CONSTANT` for logic input toggles.
- `PROBE_DIG_RED` for red digital indicators.

Input shape:

```json
{
  "settle_time_s": 0.001,
  "cases": [
    {
      "name": "000",
      "inputs": {"A": 0, "B": 0, "Cin": 0},
      "expected": {"S": 0, "Cout": 0}
    }
  ]
}
```

Rules and pitfalls:

- Use exact component reference/label names for every case.
- `settle_time_s` is the sampling delay after each toggle; it does not prove the output has reached steady state for an arbitrary timing path.
- Any case may return indeterminate; retry or inspect the actual reason rather than converting uncertainty to pass/fail.
- A timeout stops later cases. Review which cases actually ran.
- The tool restores switches at the end and stops only a simulation it started. If a simulation was already paused, restore or stop it deliberately before/after the run.
- Use `native_control_interactive`, `native_set_logic_input`, and `native_read_logic_indicators` for focused debugging.
- Check simulation time progression and actual state change; do not treat red pixels or `running` as behavioral proof.

## Numerical analyses

### Native analyses

These tools are available only when advertised by the Native route. On `com_only`, use `com_run_dc_operating_point`, `com_run_transient`, `com_run_transient_outputs`, `com_run_ac_sweep`, `com_report_netlist`, and instrument tools that the COM backend actually exposes.

Common entry points:

- `native_run_analysis`: operating point or transient as supported.
- `native_run_ac_sweep`: AC frequency sweep.
- `native_run_dc_sweep`: sweep an independent voltage/current source by component reference.
- `native_run_parameter_sweep`: sweep a supported device parameter.
- `native_start_analysis` plus status/control tools: pause, resume, stop, or monitor longer runs.

DC-sweep constraints:

- Choose an actual independent source reference such as `V1` or `I1`.
- Start, stop, and nonzero step must traverse the range in 1 to 9999 increments.
- Stop interactive simulation first.
- Resolve netlist errors and missing supplies before sweeping.

Waveform/result tools:

- `native_read_waveform`: samples from the returned `raw_path`.
- `native_measure_waveform`: peak-to-peak, frequency, RMS, value, gain, or phase at specified points.
- `native_verify_waveform`: compare measured response against requirements.
- `native_measure_lab_response`: AC cutoff/bandwidth relative to passband peak, or transient 10-90% rise/fall timing.
- `native_read_lab_meter`: voltage/current/RMS over a stable window.
- `native_read_waveform_cursors`: cursor positions and interpolated values from RAW data.

Use the measurement that matches the analysis domain. Bode/cutoff gain/phase needs AC data; 10-90% edges need transient data; operating-point voltage/current uses the one-point result.

### Native Grapher

Grapher capture requires the specific Native profile and is not part of the base Native or COM-only promise. If the tool is absent or rejects the build profile, use RAW waveform measurements or an advertised COM/instrument path; do not claim a native Grapher capture.

Workflow:

1. Open a working copy with `native_open_copy`.
2. Read saved analysis settings with `native_simulation_settings` using scope `"analysis"` and the appropriate analysis selector (`AC`, `TRAN`, or `PSWEEP`). Those analysis names are selectors, not top-level scope values.
3. Update frequency range, points per decade, transient stop time, axes, or other exposed settings.
4. Use `native_configure_grapher_outputs` to select exact traces.
5. For a saved parameter sweep, use `native_configure_grapher_sweep_values` with SI values.
6. Run `native_run_grapher`. Omit `output_path` for inline PNG or provide an unused absolute `.png`.
7. Use `native_export_grapher` to recapture the current result, optionally with `region`.
8. For cursor evidence, run/show native cursors, set two positions with `native_set_grapher_cursors`, then export the graph and cursor table with `native_export_grapher_cursor_table`.

Limits:

- Current Grapher tools operate on saved AC, transient, or parameter-sweep setups.
- Adding virtual instruments to a blank sheet, selecting a sweep device in a blank preset, switching old result pages, and changing some axes/cursor UI details may still require the Multisim editor.
- `native_run_grapher` timeout is bounded; close active Grapher dialogs before moving cursors or changing pages.
- Native PNG capture is evidence of what Multisim displayed, but pair it with numeric results when the task asks for measured values.

## Instruments and live meters

### Saved instrument configuration

1. Save the project.
2. Use `com_list_lab_instruments` to inspect available fields for an existing XSC/XFG/XMM instrument.
3. Use `com_configure_lab_instrument` to write settings to a new copy; do not overwrite the original. If you will capture or read the panel, include `"show_panel": true` in the configured settings so Multisim opens the visible panel on load, or plan to open it manually in the editor.
4. Reopen the new copy in Native.
5. Confirm the target panel is open and visible, then start interactive simulation.
6. Capture the live panel with `native_capture_lab_panel` using the exact instrument reference (`XSC...`, `XFG...`, or `XMM...`).
7. Stop simulation when finished.

Working XMM example settings: `{"measurement_mode_code": 2, "signal_mode_code": 1, "show_panel": true}`.

For a saved XMM, `native_read_multimeter_panel` requires the XMM panel to be open. It reads numeric values and units. `ready: false` means the native display has not updated yet; advance/settle simulation and retry. Multiple numeric readouts or no open matching front panel are errors, so specify the exact XMM reference.

### Schematic VOLTMETER / AMMETER

- Place the requested stock meter model and, when needed, `DIPSW1`.
- For AC meters, configure AC mode with `com_configure_ac_indicators` on a saved copy, then reopen it.
- Start interactive simulation, set the DIP switch with `native_set_lab_dip_switch`, wait for settling and a native meter refresh, then use `native_read_schematic_meter`.
- Readings include V or A and AC/DC mode. `ready: false` means the meter did not report a fresh update during the wait.
- For independent waveform checks, use `native_read_lab_meter` and compare values at the same load state.

### Codec and offline conversion

- `com_decode_ms14_file`: absolute `.ms14` to XML.
- `com_encode_ms14_file`: XML to absolute `.ms14`.
- Output and input must differ. Existing outputs require explicit `overwrite: true`.
- Codec functions require `MULTISIM_MCP_EWD` and `MULTISIM_MCP_EWE` configured to the pinned `electronics-workbench-decoder` files.
- After editing/encoding, open a copy in Multisim and inspect both connectivity and drawing.
- Schematic generation from a netlist also needs the locally generated component template pack.

## Background experiments and jobs

### Native background work

- `native_start_experiment` submits a long parameter experiment and immediately returns an ID.
- `native_experiment_status` and `native_list_experiments` monitor it.
- `native_cancel_experiment` requests cancellation; wait until parameters are restored before editing.
- `native_retry_experiment` retries from the saved working copy.
- Status, cancellation, and independent backend work can proceed while a job runs.

Limits:

- One Native editor session runs only one experiment at a time.
- Native and COM can work independently, but each backend serializes its own project operations.
- After a gateway/service restart, an active Native 0.5.4 sweep is marked interrupted. Inspect the record and retry manually.
- `native_run_workflow` supports multi-stage work with status/control/resume; it does not automatically requeue across service crashes.

### Durable gateway queue

The queue's `tool` field is a fixed allowlist. It is independent of version claims: submit only a tool the current gateway advertises and the preflight route supports. Codec/ngspice queue tools also require the independent disposable offline smoke operation; a live Native or COM smoke does not validate those engines.

`submit_job` takes a saved absolute `.ms14`, a tool name from its fixed enum, and tool arguments. The ten allowed tools are:

- Native: `native_run_analysis`, `native_run_ac_sweep`, `native_run_parameter_sweep`, `native_run_grapher`.
- Offline COM: `com_simulate_ms14`, `com_beautify_schematic`, `com_set_component_positions`, `com_update_component_params`, `com_decode_ms14_file`, `com_export_ms14_spice`.

The queue snapshots input and allocates output paths, so callers must not override reserved fields such as source/output/save controls.

- Manage with `get_job`, `list_jobs`, `cancel_job`, and `retry_job`.
- Completed/retried attempts use separate artifact directories.
- Queue capacity supports one Native job and three offline jobs; a Native job needs the local Multisim editor available.
- Set `MULTISIM_UNIFIED_JOB_DIR` to change persistence location.
- After a gateway restart, durable jobs that were `running` are automatically reset to `queued` and continued from their input snapshot. Do not call `retry_job` while a job is queued or running. `retry_job` is valid only for terminal `failed`, `timed_out`, or `cancelled` jobs.
- Native background-experiment records are separate: after a service restart, inspect their interrupted state and retry manually after confirming the working copy.

### COM experiment queue

For parameter, tolerance, temperature, Monte Carlo, design optimization, or formal report work exposed by COM:

- Plan first when supported.
- Submit with `com_submit_circuit_experiment` or `com_submit_experiment_sweep`.
- Track with `com_get_experiment_job` / `com_list_experiment_jobs`.
- Stop with `com_cancel_experiment_job`; retry with `com_retry_experiment_job`.
- Export only the requested reports/artifacts, and inspect their paths and contents.
- The upstream COM scheduler is a single-worker queue.

## Stop and cleanup rules

- Stop interactive simulation before numerical tools, saving from a stopped-only path, or discarding a Native working copy.
- Cancel and await background tasks before editing the circuit they use.
- Close COM before resuming Native edits, and disconnect after COM-only use.
- Keep background job IDs and output directories in the final evidence summary.
- Do not claim a run passed until the final saved/reopened circuit and the actual reported/measured output agree.
