# CJ Fire Cameo Comedy Polish Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the robotic CJ cameo motion with grounded authored pacing, a mockumentary camera catch-up, one GTA-style stumble and deadpan NPC reaction timing.

**Architecture:** Extend `GtaFireCameoTimeline.State` into the single deterministic source for actor travel, performance overlays, camera choreography, VFX accents and reaction envelopes. `GtaFireCameo` applies 3D actor/grounding/VFX state, while `game.gd` consumes camera and NPC envelopes without embedding new timing logic.

**Tech Stack:** Godot 4.7.2, GDScript, existing GTA GLB/AnimationPlayer, SubViewport 3D composition.

**Spec:** `docs/superpowers/specs/2026-10-27-cj-comedy-polish-design.md`

## Global Constraints

- Preserve the supplied GTA character, `sprint_panic` animation and full scream duration.
- Keep CJ non-colliding and able to pass through gameplay actors.
- Use one restrained stumble/recovery overlay; do not replace the base animation.
- Keep the cameo deterministic for exact-time tests and captures.
- Do not modify the Loki/efetivado cutscene in this pass.

## Review Focus

- Large frame deltas must not reverse CJ or skip completion signals.
- Camera output must stay bounded at room edges during catch-up and overshoot.
- Grounding must allow a short flight phase without visible sinking or sustained hovering.
- Starting, resetting and replaying the event must clear every reaction/performance envelope.
- NPC reaction timing must remain sensible when the cameo is cancelled mid-beat.

---

### Task 1: Authored timeline and performance envelopes

**Files:**
- Modify: `tests/test_gta_fire_cameo_timeline.gd`
- Modify: `scripts/gta_fire_cameo_timeline.gd`

**Interfaces:**
- Produces: `State.actor_x`, `State.actor_tilt`, `State.actor_lift`, `State.fire_accent`, `State.camera_focus_x`, `State.camera_zoom`, `State.camera_impulse`, `State.pam_reaction`, `State.erin_reaction`, `State.reaction_hold`.
- Consumes: existing `sample(time_seconds: float) -> State` and 10.37-second event duration.

- [ ] **Step 1: Write failing literal-sample tests**

Add assertions at entry, catch-up, stumble, recovery, exit and reaction hold proving: actor X is monotonic right-to-left; stumble slows but never reverses; tilt/lift and fire accent peak only near the stumble; camera initially lags then briefly overshoots; Erin reacts later than Pam; and all envelopes return to zero at completion. Add a large-delta completion assertion.

- [ ] **Step 2: Run the timeline test and verify RED**

Run: `/home/samuel/Área\ de\ trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --script res://tests/test_gta_fire_cameo_timeline.gd`

Expected: FAIL because the new state fields and authored samples do not exist.

- [ ] **Step 3: Implement deterministic envelope helpers**

Add small private helpers to `scripts/gta_fire_cameo_timeline.gd` for monotonic travel, stumble overlay, camera catch-up/overshoot, fire accent and one-shot Pam/Erin reactions. Clamp all output values and retain the existing public `advance`, `sample` and `is_complete` APIs.

- [ ] **Step 4: Run the timeline test and verify GREEN**

Run the command from Step 2. Expected: PASS with no script errors.

### Task 2: Actor performance and physically readable grounding

**Files:**
- Modify: `tests/test_gta_fire_actor_3d.gd`
- Modify: `tests/test_gta_fire_cameo_behavior.gd`
- Modify: `scripts/gta_fire_actor_3d.gd`
- Modify: `scripts/gta_fire_cameo.gd`

**Interfaces:**
- Consumes: timeline actor tilt/lift/fire accent and existing animated foot probes.
- Produces: bounded actor root overlay, filtered ground correction and observable `grounding_error`/flight behavior.

- [ ] **Step 1: Write failing actor and cameo behavior tests**

Assert that a public `apply_performance(tilt: float, lift: float)` changes only the actor root overlay within bounded rotation/height and resets cleanly. Sample the cameo through a gait cycle and assert contact samples remain near the floor, the brief authored flight sample is above it, actor X never reverses, and reset clears performance/VFX state.

- [ ] **Step 2: Run actor and behavior tests and verify RED**

Run each modified test with the Godot command pattern from Task 1. Expected: FAIL on missing performance API and flight-aware grounding behavior.

- [ ] **Step 3: Implement root overlay and contact-aware grounding**

Add `apply_performance(tilt: float, lift: float) -> void` and reset support to `GtaFireActor3D`. In `GtaFireCameo`, apply timeline overlays after positioning, filter vertical correction during stance, and allow only the timeline's bounded flight lift instead of pinning the lowest foot every frame. Drive fire strength from the timeline accent.

- [ ] **Step 4: Run actor and behavior tests and verify GREEN**

Run both commands from Step 2. Expected: PASS with no missing-bone, grounding or resource warnings.

### Task 3: Mockumentary camera and one-shot NPC reactions

**Files:**
- Modify: `tests/test_game_gta_cameo_integration.gd`
- Modify: `scripts/game.gd`

**Interfaces:**
- Consumes: deterministic camera and reaction values exposed by `GtaFireCameo` from Task 1.
- Produces: bounded 2D camera framing and authored Pam/Erin draw transforms.

- [ ] **Step 1: Write failing integration tests**

Sample exact timestamps and assert the camera lags entry, catches up, overshoots by a bounded amount, punches in on the stumble, holds on NPCs after CJ exits and restores normal framing on completion. Assert Pam reacts before Erin and neither uses unbounded/repeating displacement.

- [ ] **Step 2: Run integration test and verify RED**

Run: `/home/samuel/Área\ de\ trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --script res://tests/test_game_gta_cameo_integration.gd`

Expected: FAIL because camera and NPC drawing still derive from direct follow and periodic sine jitter.

- [ ] **Step 3: Consume timeline camera/reaction envelopes in `game.gd`**

Replace direct actor following and periodic sine roll with timeline focus, zoom and impulse values. Store separate Pam and Erin reaction strengths, render each as a bounded one-shot lean/bob, preserve player pass-through, and keep the existing Pam punchline after the reaction hold.

- [ ] **Step 4: Run integration test and verify GREEN**

Run the command from Step 2. Expected: PASS with bounded camera state and no leaked nodes.

### Task 4: Sequence capture and regression verification

**Files:**
- Modify: `tools/capture_gta_fire_cameo.gd`
- Create: `artifacts/gta_fire_cameo_comedy/` capture outputs (generated evidence only)

**Interfaces:**
- Consumes: completed cameo implementation.
- Produces: timestamped visual evidence for entry, catch-up, stumble, recovery, exit and reaction hold.

- [ ] **Step 1: Extend the capture tool to save the six named checkpoints**

Keep capture-only code out of production classes and print the exact sampled time and output path for each frame.

- [ ] **Step 2: Run the full scoped automated suite**

Run the four GTA tests from Tasks 1–3 plus the existing Python conversion tests. Expected: all PASS; report any unrelated broad-suite failure separately by name.

- [ ] **Step 3: Run graphical capture and inspect the sequence**

Run Godot with the existing graphical capture tool. Verify no missing arms, sustained hover, foot sinking, reverse motion, camera discontinuity, repeated NPC vibration or collision response.

- [ ] **Step 4: Refine only failed visual criteria and re-run verification**

For each failed criterion, add or tighten the owning automated assertion before changing production code, then regenerate all six checkpoints.
