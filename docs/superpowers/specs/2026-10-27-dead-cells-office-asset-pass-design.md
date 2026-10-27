# Dead Cells Office Mod — Asset and Layout Pass

## Intent

Reorganize the current office-themed Dead Cells mod so every prop has a
readable gameplay anchor, correct depth layer and consistent scale. Add only
the missing office assets that improve the four existing floors; do not return
to a The Office crossover style.

## Visual rule

Dead Cells is the governing language: strong silhouettes, readable collision
space, dark outlines, limited ramps, deliberate foreground occlusion and
high-contrast interactables. Office elements are diegetic props: desks,
filing cabinets, printers, coffee, signs, server racks and onboarding paper.
No sitcom logos, intro branding or photoreal office rendering.

## Scope

- Audit `assets/sprites/dc_office/manifest.json` against all references in
  `scripts/world/dc_layouts.gd`, `scripts/world/dc_world.gd` and the current
  room data.
- Normalize room decorations to explicit `floor`, `wall` or `ceil` anchors;
  floor props sit on `game.ground_y`, wall props use their visual center and
  ceiling props use their top edge.
- Correct obvious overlaps: doors/elevator panels, NPC standing areas,
  collectible platforms, rugs, desks and front props.
- Preserve gameplay positions and mission semantics unless an asset is visibly
  unreachable, floating or rendered in the wrong depth layer.
- Generate a small set of missing assets in the current Dead Cells-inspired
  pixel language: office door signage, compact printer/terminal, paper stack,
  coffee station, cable/desk clutter and one office-themed ambient VFX set.

## Non-goals

- No wholesale room rebuild.
- No The Office character art or branding.
- No replacement of the player/NPC gameplay sprites in this pass.
- No external copyrighted asset scraping.

## Asset organization

- Keep source-of-truth art under `assets/sprites/dc_office/`.
- Group generated art by `props/`, `office/`, `ui/` and `fx/` according to the
  existing manifest; update the manifest and import metadata together.
- Use lowercase snake_case names and preserve normal-map pairing where the
  renderer expects it.
- Store regenerable pixel-art build scripts under `pixel-art/` rather than
  hand-editing exported PNGs.

## Delivery order

1. Build a read-only audit of references, dimensions, naming, missing files and
   orphan candidates.
2. Fix anchor/layer/position data and add regression checks for room bounds,
   platform reachability and NPC/item overlap.
3. Generate the approved missing prop/VFX set using a fixed palette and
   integer-scale exports; inspect at 1× and display scale.
4. Capture each room at gameplay zoom and verify silhouette, depth ordering,
   collision readability and item visibility.

## Acceptance criteria

- Every referenced manifest asset exists or has an explicit fallback.
- No floor prop floats above or sinks below the ground plane.
- Doors, elevator controls and collectibles are visible and interactable.
- Front props occlude actors only when intended; wall props never cover actors.
- Generated assets match the existing palette/outline/scale instead of looking
  like a separate art pack.
- Existing gameplay and the CJ cameo tests remain green.
