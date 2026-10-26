# GTA San Andreas Fire Cameo Implementation Plan

> **For Codex:** Execute task-by-task with strict red/green verification. Do not import or distribute proprietary GTA voice banks. Keep GTA-derived assets local to this project.

**Goal:** Add a five-second GTA-SA-style 3D CJ fire cameo composited over the existing 2D reception immediately after the Office intro.

**Architecture:** A small deterministic timeline owns timing and observable state. A `GtaFireCameo` Node2D owns a transparent `SubViewport`, the 3D actor, camera, particles, lighting and spatial audio. `game.gd` remains the composition root: it triggers the cameo after the intro, forwards NPC/door reactions, and leaves missions and the Loki ending independent.

**Tech stack:** Godot 4.7.2/GDScript, Blender 5.2, DragonFF for RenderWare DFF/TXD/IFP conversion, Python `unittest` for the GTA IMG extractor.

---

## Task 1: Extract selected RenderWare files safely

**Files:**

- Create: `tools/extract_gta_img.py`
- Create: `tests/test_extract_gta_img.py`
- Output: `assets/models/gta_cameo/source_local/`

1. Write a failing Python test using a synthetic `VER2` IMG fixture. Assert exact names, sector offsets, sector sizes, and selective extraction bytes.
2. Run `python3 -m unittest tests/test_extract_gta_img.py -v` and confirm the missing module/behavior fails for the intended reason.
3. Implement the smallest bounded parser: stable file snapshot, `VER2` validation, entry-table bounds, case-insensitive exact-name selection, path containment, and no overwrite unless requested.
4. Run the focused test to green, then run the full Python test discovery.
5. Use the tool to inventory `models/gta3.img` and `models/player.img`; extract only the CJ base DFF/TXD and required clothing components.

## Task 2: Convert CJ and `sprint_panic` into a Godot source asset

**Files:**

- Create: `tools/convert_gta_cj_blender.py`
- Create: `tools/inspect_gta_cameo_asset.gd`
- Create: `assets/models/gta_cameo/cj_fire_cameo.glb`
- Local dependency: workspace-only pinned checkout of `Parik27/DragonFF`

1. Pin a DragonFF commit and record it in the conversion script header/output metadata.
2. Import the selected DFF/TXD and `anim/ped.ifp` through DragonFF in Blender batch mode.
3. Keep low-poly topology, diffuse textures, vertex colors, original skeleton proportions and GTA-style material response; disable modern PBR shine.
4. Select/rename `sprint_panic` to a stable animation name and export GLB.
5. Run Blender batch conversion and then Godot import.
6. Run `tools/inspect_gta_cameo_asset.gd` headlessly to require at least one mesh, one skeleton, and the panic animation. If DragonFF cannot preserve the animation, reconstruct it on the imported rig and rerun the same verifier.

## Task 3: Build the deterministic cameo timeline with TDD

**Files:**

- Create: `scripts/gta_fire_cameo_timeline.gd`
- Create: `tests/test_gta_fire_cameo_timeline.gd`

1. Write a failing SceneTree test that samples the timeline at 0.0, 0.5, 1.0, 4.0 and 5.0 seconds.
2. Assert off-screen audio, entry, crossing, exit, completion, normalized actor position, door opening and NPC reaction windows.
3. Run the test with Godot 4.7.2 and confirm RED because the production class does not exist.
4. Implement the minimal typed RefCounted timeline and run GREEN.
5. Add boundary tests for replay/reset and large delta crossing completion.

## Task 4: Build the GTA-style 3D actor and fire rig

**Files:**

- Create: `scripts/gta_fire_actor_3d.gd`
- Create: `scenes/gta_fire_actor_3d.tscn`
- Create: `assets/shaders/gta_heat_haze.gdshader`
- Create: `tests/test_gta_fire_actor_3d.gd`

1. Write a failing Godot instantiation test requiring the actor wrapper, stable animation API, and named fire sockets for torso, back, shoulders, arms and legs.
2. Implement the wrapper around the imported GLB. Imported content remains untouched; overrides live in the wrapper.
3. Add three VFX layers: short additive flames, dark smoke and bounded heat haze. Attach emitters to skeleton sockets/bone attachments.
4. Add brief ember/trail particles and short-range orange OmniLight3D; keep bloom/PBR disabled.
5. Run the instantiation test to green and import/parse checks.

## Task 5: Compose the 3D event over the 2D reception

**Files:**

- Create: `scripts/gta_fire_cameo.gd`
- Create: `scenes/gta_fire_cameo.tscn`
- Create: `tests/test_gta_fire_cameo_behavior.gd`
- Create: `assets/audio/gta_cameo/README.md`

1. Write a failing bounded behavior test: start the event, advance deterministic time, verify one completion signal, left-to-right progression, door/NPC signals, and clean reset.
2. Implement a transparent SubViewport with orthographic Camera3D, GTA-style simple WorldEnvironment and actor ownership.
3. Add original/licensed positional scream, fire and footsteps when available; otherwise use procedural/non-proprietary placeholder synthesis and document replacement. Never read GTA SFX banks at runtime.
4. Map the 3D actor to the 2D floor using one explicit conversion function and add contact shadow presentation.
5. Run the behavior test to green twice to catch duplicate signals.

## Task 6: Integrate with the game flow and Office reactions

**Files:**

- Modify: `scripts/game.gd`
- Modify: `scenes/main.tscn` only if serialized ownership is clearer than runtime creation
- Create: `tests/test_game_gta_cameo_integration.gd`

1. Write a failing integration test that stops/skips the intro, observes exactly one cameo start, and verifies normal player control returns after completion.
2. Add the cameo as a child owned by `game.gd`, triggered once after `stop_intro_sequence()`.
3. Add `--preview-gta-cameo` to start directly in the reception and make capture/testing reproducible.
4. During reaction windows, animate Pam/Erin look/recoil values and reuse the existing door-open presentation without changing room transitions.
5. Keep Pokémon battle and Loki ending conditions independent.
6. Run focused integration test, all Godot tests, project import and main-scene smoke.

## Task 7: Visual calibration and final verification

**Files:**

- Create: `tools/capture_gta_fire_cameo.gd`
- Output: `artifacts/gta_fire_cameo_preview.png`

1. Capture a deterministic mid-run frame using `--preview-gta-cameo`.
2. Inspect the frame for GTA-SA silhouette/materials, foot contact, scale, door alignment, fire coverage and readability against the office.
3. Adjust only measured visual issues; rerun all affected tests after each change.
4. Run final verification with the pinned Godot executable:

```bash
python3 -m unittest discover -s tests -p 'test_*.py' -v
godot --headless --path . --import
godot --headless --path . --script res://tests/test_gta_fire_cameo_timeline.gd
godot --headless --path . --script res://tests/test_gta_fire_actor_3d.gd
godot --headless --path . --script res://tests/test_gta_fire_cameo_behavior.gd
godot --headless --path . --script res://tests/test_game_gta_cameo_integration.gd
godot --headless --path . --quit-after 360
```

5. Report exact passes, failures, unavailable audio/art conversion pieces, and visual/manual risk without claiming more than the evidence proves.
