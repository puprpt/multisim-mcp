# Layout, placement, and routing

This entire guide applies only after a Native base runtime is verified (`full_native`, `native_f5_only`, or `native_base`). Never call `native_plan_*`, `native_check_layout`, or other Native layout tools on a `com_candidate`, `com_only`, `offline_candidate`, `offline_only`, or blocked route.

Use this guide before moving parts, rearranging wires, or judging whether a schematic is clean.

## Default concise analog style

For discrete analog and mixed analog/digital sheets, first read `concise-layout-style.md` and inspect its two reference images. Unless the user specifies another style, the compact ladder layout is the default:

- positive supply on a straight top rail and ground on a straight bottom rail;
- one monotonic left-to-right signal path through aligned stage columns;
- series coupling/blocking elements on the signal row and loads/biases on short vertical branches;
- local feedback/bias parts next to the stage they serve;
- oscilloscopes/probes in an unused right-side margin, outside wiring corridors.

Treat a long perimeter wrap, a signal wire enclosing a large empty rectangle, or scattered edge components as a placement failure. Re-place or re-group the parts before trying to simplify the wire.

## Start from the complete drawing

1. Call `native_export_image` without `output_path` and inspect the whole active sheet at normal scale.
2. Identify the exact component references, wire IDs, junctions, labels, and regions that cause detours, crossings, crowding, or occlusion.
3. Use `region` only to inspect detail; always return to the whole sheet before applying a global change.
4. If the client does not show the inline image, export to the task-owned temp directory and open it with a viewer. If visual review is impossible, state that it is pending.
5. Read current pins and nets before editing. Do not infer connectivity from a crossing or coincident exported segment.

## Placement before routing

Place parts from their actual pin connections:

- Group components by signal path and function. Keep successive stages aligned.
- For analog stages, align repeated active devices and their load/bias columns. Prefer top/bottom rail taps over horizontal detours to remote parts.
- Put frequently connected pins near each other and keep supply/ground leads short.
- Reserve corridors for shared buses and branches before placing individual wires.
- Leave at least two grid steps between long parallel tracks when space allows.
- Align single-pin switches and indicators with the pins or junctions they serve.
- Move parts when a wire must make a long detour or crowd a label. Re-read the new pin positions before rerouting.
- Move a bias, coupling, load, or instrument block when it sits on the wrong side of its stage and forces a wrap-around route. Do not accept a long wire as a substitute for better placement.
- Lock reference designators the user wants fixed with `fixed_refs` when a planner supports it.

After part placement changes, reroute or repair affected wires. Do not leave old routes stretched to new terminal coordinates.

## Whole-sheet layout

Use `native_plan_sheet_layout` for a full-sheet or multi-block rearrangement.

- `blocks` may explicitly group components into input, logic, output, feedback, or other functional blocks. Components may belong to at most one block.
- Omit `blocks` only when automatic inference from native networks and row/column position is appropriate; review the inferred groups before accepting.
- Set `fixed_refs` for locked parts and `canvas` when the sheet needs more room; canvas dimensions cannot be smaller than the current sheet.
- For placed-but-unwired parts, pass `planned_nets` with free pin pairs. List the driver first, then loads. Each pin may belong to only one planned net and must currently be free.
- Set `wire_planned_nets: true` only when Native connections should be created with the placement plan. Without `planned_nets`, this option is invalid.
- `supply_load_pins` targets loads already on the same existing rail; do not use it as a substitute for `planned_nets` on free pins.
- Review `unrouted_connections`, conflict types, before/after metrics, and candidate tradeoffs. If no recommended plan exists, revise grouping/fixed refs/canvas instead of forcing a rejected candidate.
- Evaluate every recommended plan visually before applying it. A plan that lowers one metric but creates a large perimeter loop, reverses stage flow, or buries an instrument inside a corridor is worse than the compact column arrangement.
- Apply a reviewed `plan_id` with `native_apply_layout_plan` on the same working copy, then run layout checks and inspect the drawing.

## Choose the right repair planner

Use `native_check_layout` findings to route to the smallest suitable tool:

| Finding or situation | Preferred next action |
| --- | --- |
| A wire detours or has unnecessary bends | `native_simplify_wiring`; include `placement_refs` to estimate alignment benefit |
| Obstacles require an alternative single route | `native_plan_wire_route` or `native_simplify_wiring` with `include_obstacle_routes: true` and explicit `wire_ids` |
| Branches do not share a sensible trunk | `native_simplify_branches`; for one visible network, set `rebuild_network` with exactly one wire ID |
| Parallel supply taps need a common rail | `native_plan_parallel_trunk` with at least two same-net `load_pins`; `reuse_existing` can attach to an existing same-net trunk |
| Repeated two-wire crossing | `native_plan_local_routing` with the returned `wire_ids` and `include_neighbors: true` |
| Crowded crossing region | `native_plan_local_placement` in inferred mode with up to 16 region `wire_ids` and optional `fixed_refs`; use explicit movable mode only when you need to name 1 to 3 `movable_refs` |
| Matched facing pins share a corridor | `native_preview_ordered_wiring` with 2 to 8 pairs and optional `reserved_columns` |
| Repeated aligned parts/labels | `native_plan_component_group` using a positive spacing that is a multiple of 9 sheet units |
| Compare connected-module positions | `native_compare_placements` with named offsets or inferred module components; then apply the chosen move via supported edits and reroute |
| Mirrored component labels | `native_upright_labels` |
| Label blocks a wire | `native_check_layout` `label_move_hints` followed by `native_move_component_label` |

Planner boundaries:

- Local routing accepts 1 to 16 existing wires from one local area.
- `native_plan_local_placement` has two mutually exclusive input modes. Inferred mode passes region `wire_ids` and may pass `fixed_refs`; do not pass `movable_refs`, `movable_junction_ids`, or `candidates`. Explicit mode passes 1 to 3 `movable_refs`, may add `movable_junction_ids`, stationary-end `wire_ids`, and `candidates`, but must not pass `fixed_refs`.
- Ordered wiring requires horizontal pins facing left-to-right. Each pin must be free or joined by one direct wire; duplicate/ambiguous pins are rejected.
- Placement offsets for explicit compare/move candidates are multiples of 9 sheet units.
- Component-group spacing is a positive multiple of 9 sheet units.
- Parallel trunks require at least two unique load pins and a height that is a multiple of 9 sheet units.

## Apply, review, and rollback

For plan-based tools:

1. Preview without mutating.
2. Read metrics, conflicts, unrouted items, and expected terminal groups.
3. Apply with `native_apply_layout_plan` using the returned `plan_id` on the same working copy.
4. If apply reports a stale document, terminal mismatch, new layout issue, or rollback, do not retry the same plan. Re-read current state and create a new candidate.
5. Run `native_check_layout` and re-export the full image. Confirm affected pins remain on their original nets.

Applying a plan is undoable but is not saving. You may run pre-save checks on the working copy, but authoritative delivery verification runs after the candidate is saved and reopened; if it fails, return to this workflow and repeat save/reopen/verification.

## Direct wiring invariants

When using `native_edit_batch`, `native_connect_endpoints`, or route-repair operations:

- Start and end at current native connector/junction coordinates.
- Use right-angle orthogonal segments. Avoid short doglegs, backtracking, self-intersection, and routes outside sheet bounds.
- Prefer one straight vertical tap from a top/bottom rail to a branch. A signal that wraps around the outer perimeter to return to its own stage should trigger placement revision first.
- A branch needs a native junction at the actual visible split point. Never rely on a touching line or crossing as a junction.
- Do not route through component bodies, other terminals, or crowded labels.
- In `route_wire`, use current endpoints and `repair_wire_geometry` if endpoint alignment is wrong.
- After edits, inspect affected terminal groups and check for shared segments that split away from the junction dot.

`native_preview_reference_routing` accepts a map from existing native `wire_id` to source-to-target orthogonal points:

```json
{
  "w12": [[36, 45], [72, 45], [72, 63]],
  "w14": [[108, 54], [126, 54], [126, 81]]
}
```

Coordinates are strict integer JSON numbers in native sheet units, not screenshot pixels or floats. Each path must start and end at the existing endpoints, be orthogonal, stay in bounds, and avoid backtracking/self-intersection. The preview keeps endpoints and junctions fixed and does not add branches. Calibrate coordinates from actual native terminals.

## Shared trunks and junctions

For a supplied multi-pin branch network:

- Mark the driver and all load pins explicitly.
- Let the planner create a shared main trunk and native branch junctions where geometry allows.
- Remove redundant old segments only through a supported batch/planner operation that verifies terminal groups.
- Move a junction only with `move_junction` or a plan that explicitly includes it; never leave a junction visually offset from the wire split.
- Check that different nets do not overlap and that parallel tracks do not merge accidentally.

## Comparison evidence

When layout comparison is part of the deliverable:

- Use the same absolute image prefix directory, region, and scale for before/after exports.
- Avoid image prefixes that already exist; choose an unused prefix in the task temp directory.
- Inspect both images with the same crop and whole-sheet framing.
- Pair the visual comparison with `native_check_layout` metrics and terminal-group verification. A prettier screenshot alone does not prove the edit preserved connectivity.

## Final layout checklist

- Whole sheet is readable at normal scale.
- Every requested part and label is present and legible.
- Supply/ground rails read as top/bottom spines; the main signal flows left to right through aligned stages.
- No signal wire makes a long perimeter return or encloses a large empty loop.
- Instruments and labels sit outside dense corridors; series/shunt parts follow the signal-row/branch pattern.
- Power/ground leads and feedback paths are direct and separated.
- No wire passes through a symbol, pin label, or unrelated terminal.
- No suspicious overlap, tiny dogleg, floating stub, or off-grid junction remains.
- Junction dots are centered on real branches.
- Export anomalies were checked against the live schematic.
- The saved deliverable was reopened and visually inspected.

For recreating an image, continue with `reference-image-routing.md`.
