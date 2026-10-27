# CJ Fire Cameo — Comedy and Motion Polish

## Goal

Make the CJ-on-fire cameo feel authored, grounded and funny without replacing the supplied GTA San Andreas character, animation or scream. The joke should read as a GTA emergency accidentally crossing a deadpan *The Office* workplace.

## Diagnosed causes

- The actor crosses the room with almost linear horizontal motion while the short `sprint_panic` animation loops independently, producing foot sliding.
- The ground correction pins the lowest foot to the floor every frame. That removes the small airborne phase of a run and makes the body feel mechanically clamped.
- Camera framing follows a smooth mathematical blend with periodic sine shake, so it anticipates the actor instead of behaving like a surprised documentary operator.
- Pam and Erin react through repeated sine-based jitter. It reads as procedural vibration instead of a one-shot performance.
- Fire intensity is mostly constant and does not help punctuate entry, stumble or recovery.

## Chosen direction

Use a mockumentary camera language with one controlled GTA slapstick beat:

1. Audio begins offscreen and the exit door starts opening.
2. CJ bursts in faster than the camera expects.
3. The camera catches up with a short whip-pan, overshoots slightly, then reframes into the close shot.
4. Near the middle, CJ has one readable stumble-and-recovery beat. The original GTA animation remains the base; only restrained root tilt, vertical arc and speed modulation are layered over it.
5. Fire and embers flare on the stumble/recovery, then trail off as CJ exits.
6. Pam recoils once; Erin reacts a fraction later with a double take. Their motion settles instead of vibrating.
7. After CJ leaves, the camera holds briefly on the two NPCs before the existing Pam line lands.

## Motion and grounding

- Replace the linear crossing with a monotonic authored motion curve: burst, settle, stumble slowdown, recovery acceleration, exit.
- Synchronize travel distance to the sprint cycle closely enough to reduce visible sliding.
- Use filtered support-foot grounding during contact portions of the gait.
- Allow a small bounded airborne interval instead of forcing a sole to the floor for the entire cycle.
- Keep CJ non-colliding so he passes through gameplay actors as requested.

## Camera

- Keep the 2D gameplay camera and 3D CJ render integration.
- Add explicit camera states: unaware, catch-up, overshoot, close tracking, stumble punch-in, exit lag, reaction hold, restore.
- Use critically damped/eased offsets rather than periodic sine motion.
- Reserve a small impulse for actual foot contacts and the stumble; no continuous wobble.
- Preserve letterboxing but time it to the camera noticing CJ, not merely to his spawn.

## Comedy reactions

- Pam: quick lean away, short hold, restrained recovery.
- Erin: delayed lean, tiny second look toward the exit.
- Door: fast opening on entry, delayed close after CJ clears it.
- Final line remains: `Pam: 'Isso... acontece muito em Los Santos?'`

## VFX and audio

- Preserve the supplied scream at its full duration.
- Add three authored intensity accents: entry burst, stumble flare, recovery ember trail.
- Keep fire attached to the existing bone sockets.
- Do not add unrelated props or turn the scene into a combat interaction.

## Verification

- Unit-test motion monotonicity, authored beats and camera state samples.
- Verify feet stay within a narrow ground envelope while still allowing a short flight phase.
- Verify NPC reactions are one-shot envelopes and Erin is delayed relative to Pam.
- Capture a multi-frame sequence at entry, catch-up, stumble, recovery, exit and reaction hold.
- Run the scoped CJ suite and inspect the sequence for sliding, clipping, missing limbs and camera discontinuities.
