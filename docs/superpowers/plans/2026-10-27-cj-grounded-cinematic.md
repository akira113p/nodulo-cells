# CJ Grounded Cinematic Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild the CJ cameo with visible arms under the white vest, reliable foot-to-floor contact, zero gameplay collision, and a more cinematic camera presentation.

**Architecture:** The Blender converter will export both the base torso and vest on one GTA rig while stripping only forward root translation. `GtaFireActor3D` will expose the lowest animated foot height; `GtaFireCameo` will use it to ground the actor and drive contact/cinematic presentation. `game.gd` will treat the cameo as visual-only and consume deterministic cinematic values without affecting player movement.

**Tech Stack:** Godot 4.7.2/GDScript, Blender 5.2/Python, pinned INU Tools GTA importer, GLB 2.0.

**Spec:** `docs/superpowers/specs/2026-10-27-cj-grounded-cinematic-design.md`

## Global Constraints

- Preserve the supplied 10.37-second audio, right-to-left direction, and `ped.ifp:sprint_panic` at `1.45×`.
- Keep the internal 3D camera at size `6.6`; cinematic zoom belongs to the main 2D camera.
- CJ must never push, freeze, stop roll, or otherwise alter the player/NPC simulation.
- Proprietary GTA inputs remain local and are not redistributed.
- This workspace has no Git metadata; replace per-task commits with explicit test/evidence checkpoints.

## Review Focus

- Missing/transparent upper-body layers: actor test must require both `CJ_Torso` and `CJ_Vest`.
- Grounding before animation readiness or after reset: actor/cameo tests must assert finite baseline and restored idle state.
- Foot-switch jitter: sampled grounding tests must bound sole error at several animation times, not one frame.
- Player overlap while rolling: integration test must assert position, velocity, and roll remain unchanged.
- Cinematic state leaking after completion/reset: integration test must assert zoom, rotation, bars, and impact return to neutral.

---

### Task 1: Correct GTA layered body and root-motion export

**Files:**
- Modify: `tools/convert_gta_cj_blender.py`
- Modify: `tests/test_gta_fire_actor_3d.gd`
- Rebuild: `assets/models/gta_cameo/cj_fire_cameo.glb`

**Interfaces:**
- Consumes: local `head`, `torso`, `vest`, `legs`, `feet` DFF/TXD pairs and `ped.ifp`.
- Produces: GLB nodes `CJ_Torso`, `CJ_Vest`, `CJ_Rig`; animation `sprint_panic` with only forward root translation removed.

- [ ] **Step 1: Write the failing actor contract test**

Add assertions that both `CJ_Torso` and `CJ_Vest` are `MeshInstance3D`, and that the animation is still present.

- [ ] **Step 2: Run the actor test and verify RED**

Run: `Godot_v4.7.2-stable_linux.x86_64 --headless --path . --script tests/test_gta_fire_actor_3d.gd`

Expected: FAIL because the current GLB has `CJ_Vest` but no `CJ_Torso`.

- [ ] **Step 3: Change the converter inputs and root stripping**

Set `BODY_PARTS` to `("head", "torso", "vest", "legs", "feet")`, map both textures, use `torso` as the common rig, and change `strip_root_motion(action, root_bone)` to zero only Blender location axis `1` (the measured `0.0..3.541992` forward travel), preserving axes `0` and `2`.

- [ ] **Step 4: Rebuild/import and verify GREEN**

Run Blender conversion, Godot editor headless import, `tools/inspect_gta_cameo_asset.gd`, and the focused actor test.

Expected: five meshes, one skeleton, `sprint_panic`, actor test PASS.

### Task 2: Ground the animated feet and contact shadow

**Files:**
- Modify: `scripts/gta_fire_actor_3d.gd`
- Modify: `scripts/gta_fire_cameo.gd`
- Modify: `tests/test_gta_fire_actor_3d.gd`
- Modify: `tests/test_gta_fire_cameo_behavior.gd`

**Interfaces:**
- Produces: `GtaFireActor3D.get_lowest_foot_local_y() -> float`, `GtaFireActor3D.is_ground_probe_ready() -> bool`, and `GtaFireCameo.grounding_error -> float`.
- Consumes: bones matching `L Foot` and `R Foot`, `FLOOR_PLANE_Y := 0.0`, actor scale `0.84`.

- [ ] **Step 1: Write failing grounding tests**

Actor test: require the two methods, seek `sprint_panic` at three representative positions, and assert finite ordered foot data. Cameo behavior test: advance through the same three scene times and assert `abs(cameo.grounding_error) <= 0.025` after applying the state.

- [ ] **Step 2: Run focused tests and verify RED**

Expected: FAIL because the probe APIs and `grounding_error` do not exist.

- [ ] **Step 3: Implement bone-based sole anchoring**

Resolve both foot bones once in `_ready()`. Compute their actor-local animated origins, subtract a single calibrated `FOOT_SOLE_OFFSET`, and in `_apply_state()` set actor Y so the lower sole meets `FLOOR_PLANE_Y`. Smooth only the correction delta, cap it to prevent a one-frame jump, and place/scale/alpha-modulate `CJContactShadow` from the same error/contact state.

- [ ] **Step 4: Verify grounding GREEN and capture diagnostic frames**

Run focused actor/behavior tests and capture frames at `1.10`, `3.20`, and `5.30` seconds.

Expected: tests PASS; feet visually intersect the floor line by no more than the test tolerance and the contact shadow remains under the planted foot region.

### Task 3: Make the cameo non-colliding and non-blocking

**Files:**
- Modify: `scripts/game.gd`
- Modify: `tests/test_game_gta_cameo_integration.gd`

**Interfaces:**
- Produces: `_apply_gta_cameo_collision_block() -> bool` always returns `false` without mutation; `is_player_control_frozen()` excludes cameo overlap.

- [ ] **Step 1: Reverse the integration expectations and verify RED**

At exact overlap while rolling, snapshot player position/velocity/roll, call `_apply_gta_cameo_collision_block()`, and assert `false` plus unchanged values and unfrozen control.

Expected: FAIL because current code pushes the player 90 pixels, clears velocity, cancels roll, and freezes overlap.

- [ ] **Step 2: Remove gameplay coupling**

Remove cameo overlap from `is_player_control_frozen()`. Make `_apply_gta_cameo_collision_block()` a no-op returning `false`, and remove the redundant collision-blocked term from `player.update_player(...)`.

- [ ] **Step 3: Run integration test and verify GREEN**

Expected: player and CJ can overlap; no state mutation; scene timing/camera assertions remain PASS.

### Task 4: Add deterministic cinematic presentation and cleanup

**Files:**
- Modify: `scripts/gta_fire_cameo_timeline.gd`
- Modify: `scripts/gta_fire_cameo.gd`
- Modify: `scripts/game.gd`
- Modify: `tests/test_gta_fire_cameo_timeline.gd`
- Modify: `tests/test_game_gta_cameo_integration.gd`
- Modify: `tools/capture_gta_fire_cameo.gd`

**Interfaces:**
- Produces: timeline state values `letterbox_amount: float` and `step_impact: float` in `[0,1]`; cameo mirrors them as public read-only state; game applies at most `4 px` vertical impulse and `0.004 rad` camera roll.

- [ ] **Step 1: Write failing cinematic state tests**

Timeline test: assert letterbox is zero before entry/after completion and at least `0.95` at `3.20`; assert `step_impact` is bounded and nonzero at a pinned crossing sample. Integration: assert bars are visible in the close shot and all cinematic state is neutral after reset/completion.

- [ ] **Step 2: Run timeline/integration tests and verify RED**

Expected: FAIL because the state fields and bars do not exist.

- [ ] **Step 3: Implement presentation**

Use smoothstep envelopes derived from existing entry/closeup/exit times. Add two non-interactive black `ColorRect` bars in a dedicated `CanvasLayer`, max height `42 px`, animated by `letterbox_amount`. Apply deterministic footstep impact only to main Camera2D Y/rotation while tracking; never modify the internal Camera3D.

- [ ] **Step 4: Reset every cinematic property**

On `reset_event()`, `_finish_event()`, and the non-cameo branch of `game._process()`, restore letterbox, impact, camera rotation, zoom, and position to neutral.

- [ ] **Step 5: Run focused tests, full suite, and visual capture**

Run all seven GDScript tests, three Python IMG extractor tests, GLB inspection, Godot import, and the graphical capture script.

Expected: all tests PASS with no Godot errors; preview shows arms, regata, floor contact, contact shadow, and cinematic bars; post-scene camera is neutral.
