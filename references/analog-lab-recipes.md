# Analog lab simulation recipes

These recipes assume a `full_native` route unless a step explicitly names COM. On `native_f5_only`, use only advertised Native/F5 steps. On `native_base`, use only the advertised Native analysis steps and no automatic F5. On `com_only` or `offline_only`, use the corresponding COM/offline analyses that are actually advertised and mark missing Native/Grapher/instrument steps as unavailable rather than simulating a result.

These recipes preserve the lab workflows documented in `vendor/multisim-mcp/QUICKSTART.md`. Use the user's actual experiment sheet for component values, model definitions, and acceptance criteria.

## Common-source amplifier

1. Inspect `MOS_N` with `native_get_model`. Preserve the installed model name and set `VTO`/`KP` only as required by the lab. Verify the model's W/L convention against the lab's definition of `Kn`.
2. Build and verify the schematic, including supply, input, load, coupling/bypass capacitors, and ground.
3. Run the operating point with `native_run_analysis`. Calculate drain current from the `Rd` voltage drop divided by `Rd`, and report the actual measured node values.
4. Configure transient for at least 5 periods and measure `Vout` peak-to-peak with `native_measure_waveform` or the requested waveform tool.
5. Configure AC as needed (documented lab case: 1 Hz to 100 MHz, decade sweep, 10 points/decade, linear magnitude axis). Run `native_run_grapher` for the native plot and `native_export_grapher` with regions for magnitude/phase if requested.
6. Use `native_measure_lab_response` to estimate the lower cutoff frequency relative to passband peak.

Definition check:

- The upstream quick start notes two conflicting labels in this experiment: the Vin figure labels `1 mVpk`, while the text says 1 mV peak-to-peak. The AC small-signal amplitude is separately 1 mV. Confirm which time-domain amplitude the user wants and report the chosen interpretation.

## Common-source input and output resistance

1. Place the requested stock `VOLTMETER`, `AMMETER`, and `DIPSW1` models and wire the measurement network exactly as specified.
2. Save the project, then use `com_configure_ac_indicators` to write AC meter mode to a new copy.
3. Reopen that copy and start interactive simulation.
4. Use `native_set_lab_dip_switch` to test the required loaded/unloaded states.
5. After settling and native refresh, read each schematic meter with `native_read_schematic_meter`; use `native_read_lab_meter` on a stable window for waveform cross-checks.
6. Calculate resistance from the lab formula using measured quantities and units. Do not infer it from component values when the experiment asks for measured input/output resistance.

## Second-order Butterworth low-pass filter

1. Configure stock `AC_VOLTAGE` source peak, frequency, and independent AC small-signal magnitude exactly as requested.
2. For transient checkpoints, run the lab frequencies separately from the final saved circuit (documented table: 1, 10, 20, 30, and 40 kHz; verify the user's table if it differs). Use `native_measure_waveform` for steady-state peak-to-peak voltage at each output.
3. Configure AC (documented case: 1 Hz to 100 kHz, decade sweep, 10 points/decade, linear magnitude axis) and capture native Grapher output.
4. Read values at the specified frequencies with `native_measure_waveform` using `value_at`, `magnitude`, or `phase_deg` as appropriate.
5. Estimate the corner/cutoff with `native_measure_lab_response`.
6. Change the capacitor combination to the requested alternate condition (documented case: 10 kHz setting) and repeat the same measurements and plots.

## RC sine-wave oscillator

1. Verify C1 is the stock `CAPACITOR_VIRTUAL` model before using `native_configure_capacitor_initial_voltage`; the tool explicitly rejects other capacitor models. If the lab requires another model, stop or obtain explicit authorization before substituting. Then set the capacitor initial voltage when specified (documented case: C1 = 4 V).
2. Configure transient with `IC=uic`, the requested stop time, and maximum time step (documented case: TSTOP = 0.01 s, TMAX = 10 us).
3. Keep the requested op-amp model; do not substitute a different model without authorization.
4. Run the native analysis/Grapher, inspect whether oscillation actually builds, and measure peak-to-peak and frequency. Do not assume startup occurs merely because a transient completed.
5. Modify the frequency-selective network to the requested second condition (documented case: 2 kHz target) and repeat with the same evidence.

## Waveform cursor evidence

When a cursor-marked native graph is requested:

1. Run `native_run_grapher`.
2. Use `native_set_grapher_cursors` with exact positions in seconds or Hz.
3. Export the marked image with `native_export_grapher`.
4. Export the native cursor table with `native_export_grapher_cursor_table`.
5. For numeric values, cross-check with `native_read_waveform_cursors` and report the raw interpolation plus coordinate difference.

## What to report for each lab

- Final `.ms14` path and any requested image/report paths.
- Exact model and parameter values actually used.
- Operating point, amplitude, RMS, gain, phase, cutoff, bandwidth, rise/fall time, or meter values with units, as applicable.
- Which analyses were real Multisim runs.
- Any discrepancy between figure labels and text, or any unverified item.
