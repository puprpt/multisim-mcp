# Concise analog schematic layout

Use this as the default visual style for discrete analog and mixed analog/digital schematics unless the user supplies or requests a different layout. It captures the user's preferred correction: fewer long detours, clearer functional grouping, and a compact ladder-like sheet.

Reference images:

- Preferred target: [compact-ladder-reference.png](../assets/layout-examples/compact-ladder-reference.png)
- Rejected anti-pattern: [overwired-anti-pattern.png](../assets/layout-examples/overwired-anti-pattern.png)

The preferred image is a two-stage amplifier with a top supply rail, bottom ground bus, left-to-right signal path, aligned transistor columns, local vertical bias/load branches, and an oscilloscope in the upper-right margin. The anti-pattern spreads components around the perimeter and uses long wires that wrap below and around whole stages to reconnect.

## Visual grammar

1. **Two primary rails.** Put the positive supply on a straight top rail and ground on a straight bottom rail. Tap loads, bias networks, emitters, decoupling, and grounds with short vertical drops. Do not create multiple duplicate rails or wrap a supply around the bottom of the sheet.
2. **One monotonic signal direction.** Arrange the main path left to right: source/input network, first active stage, interstage coupling or feedback network, second active stage, output network/load. Do not send the main signal backward around the sheet to reach a part that could have been placed next to its pins.
3. **Column alignment.** Align repeated stages and their loads in vertical columns. Put a transistor's collector/load branch above it and emitter/bias branch below it when the symbol orientation permits. Keep base-side input components immediately to its left.
4. **Correct passive orientation.** Series coupling/blocking capacitors and series resistors lie horizontally on the signal corridor. Load, bias, emitter, divider, and shunt elements lie vertically between a signal node and a rail. Rotate a part only when it makes its pins meet the local corridor with fewer bends.
5. **Local networks.** Keep a bias divider, feedback pair, RC network, or decoupling network beside the stage it serves. A feedback wire may cross the sheet only when the feedback really spans that distance. Do not scatter series elements into a perimeter chain.
6. **Instruments in a margin.** Put an oscilloscope, probes, or display in a free upper-right or lower-right margin, outside the dense component columns. Connect them with short vertical/horizontal leads. They must not sit beneath an unrelated signal trunk or force long wrappers.
7. **Compact annotations.** Keep each reference/value/model next to its component on its natural side. Keep net labels on the net. Remove stray text, long unexplained stubs, and floating labels.
8. **Clean junctions and crossings.** Use a junction dot only at a real T branch. Keep unrelated parallel tracks separated, avoid unnecessary crossings, and never use a crossing as an implied connection.

## Build placement before routing

Use this order:

1. Derive the functional blocks and pin-level nets first. Identify supply, ground, input, output, and the main forward signal chain.
2. Draw an imaginary grid: top rail row, main signal row around the middle, bottom ground row. Assign each stage a column from left to right.
3. Place active devices first, aligned in stage columns. Keep consistent orientation where practical.
4. Place each series coupling element on the main signal row. Place load/bias/shunt parts on vertical drops directly above or below the node they serve.
5. Reserve an open instrument margin at the right. Do not use the middle of a stage as a display area.
6. Route the top and bottom rails first, then vertical taps, then short horizontal interconnects and local feedback/stubs.
7. Place or clean labels only after geometry is stable.

Simplified column model:

```text
V+ ------------------------------------------------------------
   | bias | load |      | load/bias |          [scope/probe]
IN-+------+-- Q1 -------+--- coupling network --- Q2 --- OUT
          |             |                          |
GND -----------------------------------------------------------
```

This is a routing pattern, not a replacement for the actual pin-level netlist.

## Routing budget

Treat these as candidate-comparison rules, not as permission to change connectivity:

- Prefer a single-segment vertical tap from a rail to a load/shunt branch.
- Prefer at most two bends for a short local connection and at most three for a longer stage-to-stage connection. If a route needs more, first question component placement.
- Do not route a net around the sheet perimeter when the same two points can connect through an interior corridor.
- Do not create a large empty rectangle enclosed by one signal net. That is a clear sign that a component belongs inside the loop or on the main corridor.
- Avoid more than one long parallel track carrying unrelated nets across multiple stage columns. Re-group the parts instead of adding another lane.
- When two candidates both preserve the netlist, prefer, in order: no perimeter loop, fewer long detours, simpler stage columns, fewer crossings/bends, shorter total wire length, cleaner label placement. Never accept a plan only because it reduces one numeric metric while creating a visually obvious wrap-around.

## Reject or rebuild a layout when

- a wire wraps below a whole stage or around the canvas to return to a component that could be adjacent to its pin;
- components are scattered around the edges while the center is mostly empty;
- an instrument is placed inside the route corridor or displaces core stages;
- passive parts are rotated into series chains around the perimeter rather than forming local branches;
- stage flow reverses repeatedly or unrelated signal paths occupy the same corridor;
- duplicate long rails exist for the same power/ground net;
- a routing candidate creates a large loop, long overlapping lanes, or floating stubs even if a planner recommends it.

Stop and revise placement first. Then use `native_simplify_wiring`, `native_simplify_branches`, `native_plan_parallel_trunk`, `native_plan_local_routing`, or `native_plan_sheet_layout` on the improved arrangement. Reject any candidate that makes the visual grammar worse.

## Before/after visual review

Inspect the whole sheet, not only a crop:

- Can a reader trace V+ across the top and GND across the bottom without searching?
- Does the signal move monotonically left to right through clearly aligned stages?
- Are series elements on the signal row and loads/biases on vertical branches?
- Are instruments and labels in margins rather than inside corridors?
- Is any long wire present only because a part was placed on the wrong side of the sheet?
- Are the number and length of wires visibly lower than the anti-pattern without losing any component, label, pin, or net?

Pair the visual judgment with a reopened pin/net check. A compact drawing that changes connectivity is a failed layout.
