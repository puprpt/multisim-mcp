# Reference-image routing

Use this mode only on a verified Native route (`full_native`, `native_f5_only`, or `native_base`). `com_candidate` / `com_only`, `offline_candidate` / `offline_only`, and blocked routes lack Native placement, wiring previews, and reliable Native image inspection; state that limitation instead of imitating these calls.

Use this mode when recreating or auditing a Multisim schematic from a reference image. Treat the reference image, any imported project, and the target project as separate evidence.

For discrete analog circuits, also read `concise-layout-style.md`. When the user asks for a cleaner or more concise version rather than pixel copying, use its compact ladder grammar: rails top/bottom, stage columns left-to-right, local vertical branches, and instruments in a margin.

## Three independent proofs

1. **Connectivity:** derive the expected pin-level nets from the image and user's specification, then compare them with the target `native_verify_schematic_nets` result.
2. **Visual fidelity:** compare whole-sheet scale, part placement/orientation, labels, orthogonal corridors, elbows, junctions, crossings, and readable pin text.
3. **Behavior:** run the requested interactive or numerical test on the final saved project.

Passing one proof does not establish the other two.

## Trace the image before editing

- Record component references, exact library part/variant, orientation, pin identifiers, power, visible switch states, legends, and output polarity.
- Crop and enlarge critical areas. Trace each net to every endpoint.
- Mark real junctions, crossings without junctions, interrupted runs, and unreadable connections.
- Distinguish unused live pins from explicit no-connects.
- Keep power and reset paths separate even when segments look visually aligned. Keep VCC and GND distinct.
- If a project is supplied, read its pin-level netlist first and compare it against the image-derived netlist, not another export of the same project.
- Resolve disagreements using the actual symbol pinout or user evidence. Never guess a consequential connection from a crossing or coincident line.

Maintain a short ambiguity list. An unresolved ambiguity that could change connectivity blocks silent editing; either ask, use stronger symbol evidence, or leave it explicitly unresolved.

## Match Multisim-native behavior

When the reference uses stock interactive components:

- For a single-terminal logic supply, prefer `Sources > POWER_SOURCES > VCC`.
- For one-output logic toggles, prefer `Sources > DIGITAL_SOURCES > INTERACTIVE_DIGITAL_CONSTANT`.
- Match initial values, labels, orientation, key legends, and output indicators.
- Use `PROBE_DIG_RED` where the live F5 workflow expects the standard red logic probe.
- Hide unwanted pin text through display settings rather than deleting electrical terminals.
- If a two-terminal source is replaced by a single-terminal VCC symbol, preserve the ground return and verify global digital supply plus explicit power pins.
- Assign individual shortcuts when shared shortcuts would toggle multiple controls at once.

## Build on a working copy

1. Check available MCP tools and installed capabilities.
2. Create/open one named working copy; never overwrite the reference project or image.
3. Place and orient stock parts first.
4. Wire controls and supplies, then signal trunks, then local pin stubs.
5. Prefer the reference's orthogonal lanes, elbow direction, and tee positions.
6. Do not route through bodies or obscure labels.
7. Create a junction only where endpoints truly share one net.
8. Review crowded crossings before adding unrelated wires.
9. Save a checkpoint before bulk routing and keep checkpoints in the task temp directory.

## Exact wire paths

When existing wires need exact waypoints, use `native_preview_reference_routing` if exposed:

- Pass `routes` as `{wire_id: [[x, y], ...]}` in source-to-target order.
- Convert image pixels to native sheet units by calibrating against installed part terminals; never pass raw screenshot pixels.
- Every `x` and `y` coordinate must be a strict integer JSON number; floats are rejected.
- Include the exact current start/end connector coordinates.
- Paths must be orthogonal, in bounds, non-backtracking, and non-self-intersecting.
- The preview preserves current endpoints and junctions and does not create missing branches.
- Review the preview and any blocking findings before applying its `plan_id` on the same working copy with `native_apply_layout_plan`.
- Apply does not save. Pre-save checks on the working copy are useful, but authoritative final verification runs after saving and reopening the deliverable; if it fails, return to the build/routing workflow and repeat save/reopen/verification.

If a branch is missing, first add or plan the native branch and junction; exact path preview cannot turn a crossing into a connection.

## Geometry-only native edits

If an authorized workflow must touch a serialized native model:

- Preserve the original file and encoding/line endings.
- Confine changes to the intended geometry.
- Do not change model semantics, connectivity, annotations, or unknown structures.
- Loading successfully is not proof of semantic equivalence.
- Prefer supported MCP operations over direct format edits.

## Verify the saved copy

Electrical:

- Compare actual endpoint groups in the reopened saved design with the image-derived groups.
- Check unintended joins/splits, missing or ambiguous terminals, extra terminals on critical nets, and supply/reset separation.
- Confirm bends did not turn a nonjoining crossing into a bridge.

Visual:

- Inspect the complete drawing, then zoom critical regions.
- If `fit_content` or another export shows a missing wire, phantom gap, or clipping, inspect the live GUI there and compare another scale before rewiring.
- Distinguish an export defect from a disconnected net.

Behavioral:

- Open the saved copy in Multisim.
- Start interactive simulation and verify simulation time actually advances.
- Toggle one input while observing a counter, lamp, or probe; confirm state changes match the truth table.
- Test reset and appropriate edge cases.
- A `running` flag or LED color alone is not evidence.
- Restore requested defaults before the final save/reopen verification.

## Delivery

Deliver the native project and requested preview. State what was checked electrically, visually, and in live simulation, and list any unresolved ambiguity or visual difference. Do not promise pixel identity or unmeasured behavior.

NI background links used by the upstream skill:

- [Native digital power](https://knowledge.ni.com/KnowledgeArticleDetails?id=kA00Z000000P8j5SAC&l=en-US)
- [Interactive Digital Constant](https://knowledge.ni.com/KnowledgeArticleDetails?id=kA00Z000000P7e9SAC)
