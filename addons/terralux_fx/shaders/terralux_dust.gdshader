shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// TERRALUX: everything airborne. One shader for the crawling ring, the middle column and
// a footstep's single puff - they are the same cloud with different numbers (how far out,
// how high, how flat), which is why the ring and the column of a slam cost one shader and
// two materials instead of two shaders.
//
// The elements are quads turned to face the camera. The first build crossed three quads
// around the puff's own axis instead, to make a volume rather than a card - and at the
// 24 degree overhead angle PASS.md fixes, a flattened cross of quads reads as exactly
// that: a star of flat blades (see _dev/review/, round 4 of the step 2 look pass). A
// screen-aligned quad with a soft, torn edge is what a cloud of soil looks like, and it
// costs a quarter of the triangles, so there is room for more puffs.
//
// Where a quad cuts into the floor it is faded out: with the depth texture where there is
// one, and with the quad's own height on Compatibility, which has none (NOTES.md C3).
// These meshes put UV.y = 0 at the bottom (TerraluxMeshes._quad), the opposite end from a
// QuadMesh.

#include "res://addons/terralux_fx/shaders/terralux_noise.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_place.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_surfaces.gdshaderinc"

// Puffs per hit slot.
uniform int per_hit = 12;
// Where the cloud starts and how far out it crawls, in metres.
uniform float start_radius = 0.35;
uniform float spread = 1.8;
// How high it climbs, in metres, before the ground row's own dust_rise is applied.
uniform float rise = 0.5;
// Squashes a puff across the screen's up direction: 0.35 is a cloud that hugs the floor.
uniform float flatten = 1.0;
// Size of one puff in metres, at the start and at the end of its life.
uniform float puff_size = 0.8;
uniform float grow = 2.1;
// Seconds a puff lasts, before the ground row's dust_life is applied.
uniform float life = 1.5;
// Fraction of its life a puff spends coming up (the rest is the fade).
uniform float peak_at = 0.26;
// Multiplies the ground row's dust_amount.
uniform float density = 1.0;
// Spin, radians per second.
uniform float roll = 0.7;
// Metres over which a quad fades out where it cuts the floor.
uniform float soft_metres = 0.4;
// Extra turn, so a second cloud on the same hit is not the first one again.
uniform float angle_offset = 0.0;
// How solid one puff is. Round 2 of the step 2 look pass: at 1.0 the overlapping quads
// of a column saturate into a white cauliflower, which is the single most "cheap"-looking
// thing a dust effect can do.
uniform float opacity = 0.45;
// How far apart the lit side and the shadow side of a puff are pulled. 0 is the flat
// cloud this shader drew before the second look round, where every puff was the same
// value all over and a ring of them read as a ring of discs.
uniform float shade_depth = 1.0;
// How hard the noise bites into the silhouette. 0 is a round blob with a soft edge.
uniform float billow = 1.0;
// How much a puff rolls outward and over itself as it climbs, in puff radii.
uniform float curl = 0.55;
// ---- the three switches the other nodes use (all off by default, so the hero's own
// ring and column are the same cloud they were when the step 2 look gate passed)
// A cloud laid along a line instead of out of a point: a fissure's rip and a skid both
// want it. Metres of line, metres the puffs scatter sideways, and how fast the tip runs
// along it (0 = the whole line at once). The hit's yaw is the direction.
uniform float line_len = 0.0;
uniform float line_width = 0.0;
uniform float line_speed = 0.0;
// Draw only the hits whose `kind` matches, -1 for all of them. TerraluxFootfall3D keeps
// a step, a landing and a skid in one hit ring and gives each layer its own kind.
uniform float kind_filter = -1.0;
// 0 = a puff lives once and is gone (every one-shot). 1 = the puffs cycle for ever, each
// on its own phase: a drifting haze that never has a start or an end.
uniform float loop_phase = 0.0;
// Metres above the floor a puff starts at, if it comes **down** instead of up: the sand
// an earthquake shakes out of a ceiling (TerraluxQuake3D). 0 is every other effect in the
// pack, where dust is thrown up off the floor, and at 0 the branch below is not taken at
// all, so the hero's cloud is the one the look gate passed.
uniform float fall_from = 0.0;
// Seconds over which the puffs of one hit start, spread evenly: 0 is all of them at
// once (every layer but one). The slam's column uses 0.5, so it keeps feeding from the
// floor while its first puffs are already high - the root of a column of thrown soil
// stays on the ground until the last of it has gone up.
uniform float stagger = 0.0;

#define TX_COMPAT_DUST_LAYERS 3.6
#define TX_COMPAT_DUST_GAIN 1.2

#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D tx_depth : hint_depth_texture, repeat_disable, filter_nearest;
#endif

// fbm with every octave turned 37 degrees against the one before it. See the same
// function in terralux_crack: without the turn the octaves pile up on one square
// lattice and a hard-edged shape cut out of them shows that lattice as blocks.
float tx_dust_fbm(vec2 p, int octaves) {
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += amp * tx_vnoise2(p);
		p = turn * p * 2.07 + vec2(11.3, 7.9);
		amp *= 0.52;
	}
	return sum / 0.96;
}

varying float v_a;
varying float v_sid;
varying float v_seedf;
// The key light in the puff's own quad space: x and y across the quad, z towards the
// camera. Worked out in vertex() because the quad is spun on its own axis and the
// fragment only knows the unspun UV.
varying vec3 v_light;
// How big this puff is against the others of its layer, 0..1, and how far through its
// life it is. The first keeps the small ones crisp and the big ones soft, the second
// turns a tight clod into a loose one.
varying float v_big;
varying float v_age;

void vertex() {
	int idx = int(UV2.x + 0.5);
	int slot = idx / max(per_hit, 1);
	int sub = idx - slot * max(per_hit, 1);
	float start = tx_hit_start(slot);
	int sid = tx_hit_surface(slot);
	float fs = float(sub) + float(tx_seed) * 0.0091 + angle_offset;
	float h1 = tx_hash11(fs * 1.17);
	float h2 = tx_hash11(fs * 2.37 + 7.7);
	float h3 = tx_hash11(fs * 3.53 + 19.1);
	float h4 = tx_hash11(fs * 4.91 + 31.3);
	// Where this puff sits along its layer: the angle around the ring, or how far along
	// the line. Both modes read the same number, so the hero's ring is unchanged.
	float u = (float(sub) + 0.35 + 0.3 * h1) / float(max(per_hit, 1));
	float h5 = tx_hash11(fs * 6.13 + 43.7);
	float delay = h4 * 0.18 + stagger * h5;
	// On a line the tip has to reach a puff before it goes off, so the puff's own clock
	// starts when the rip passes it.
	if (line_len > 0.0 && line_speed > 0.0) {
		delay += u * line_len / line_speed;
	}
	float dur = max(life * mix(0.7, 1.3, tx_surf_dust_life(sid) * 0.35), 0.05);
	float t = tx_since(start) - delay;
	float p = t / dur;
	if (loop_phase > 0.5) {
		// A haze has no beginning: every puff is at its own point of its own cycle.
		p = fract(max(tx_since(start), 0.0) / dur + h1);
		t = p * dur;
	}
	float amount = tx_surf_dust_amount(sid) * density;
	float on = (start > -900.0 && p >= 0.0 && p <= 1.0 && amount > 0.01
		&& tx_hit_strength(slot) > 0.02) ? 1.0 : 0.0;
	if (kind_filter >= 0.0 && abs(tx_hit_kind(slot) - kind_filter) > 0.25) {
		on = 0.0;
	}
	v_sid = float(sid);
	v_seedf = fs;
	vec3 hit = tx_hit_pos(slot);
	vec3 nrm = tx_hit_normal(slot);
	vec3 wp = hit;
	if (on > 0.5) {
		mat3 bas = tx_basis(nrm);
		float str = tx_hit_strength(slot);
		// Stratified, not random: ten puffs at ten random angles leave holes in the ring
		// and PASS.md S6 counts how much of the circle is covered.
		float ang = u * TX_TAU + angle_offset + tx_hit_yaw(slot);
		// outward: fast at first, then it stops - dust does not drift on for ever
		float out_t = tx_ease_out(clamp(p, 0.0, 1.0), 2.2);
		// The spread between one puff and the next is kept narrow: at +-30 % only a
		// third of the puffs are at any one radius and the ring stops being a ring
		// (PASS.md S6 counts how much of the circle it covers).
		float rr = (start_radius + spread * out_t * (0.82 + 0.36 * h2)
			* (0.6 + 0.8 * tx_surf_dust_drift(sid) * 0.5)) * tx_hit_size(slot);
		float climb = rise * (0.35 + 1.3 * tx_surf_dust_rise(sid))
			* pow(clamp(p, 0.0, 1.0), 0.7) * (0.6 + 0.8 * h3) * tx_hit_size(slot);
		if (stagger > 0.0) {
			// The late starters have less of the blow behind them: they climb to a
			// third of the height, so the column tapers and its foot stays on the floor
			// until the last of it has gone, instead of a second cloud floating up on
			// its own at 1.5 s.
			climb *= mix(1.0, 0.35, h5);
		}
		if (fall_from > 0.0) {
			// Falling, not rising: the puff starts up near the ceiling and sinks,
			// slowly at first (it is the air that carries it, not gravity), and the
			// `climb` above is kept as the small puff it makes where it lands.
			climb = fall_from * tx_hit_size(slot) * (0.7 + 0.6 * h3)
				* (1.0 - pow(clamp(p, 0.0, 1.0), 1.5)) + climb * 0.15;
		}
		// Size: squared, not flat, so the layer is mostly small puffs with a few big
		// ones among them. A ring of same-sized puffs is a ring of discs however good
		// the shape of one of them is (PASS.md N2 counts how round they are).
		float big = h4 * h4;
		float sz = puff_size * tx_hit_size(slot) * (0.52 + 1.25 * big)
			* mix(0.55, grow, clamp(p * 1.3, 0.0, 1.0)) * (0.7 + 0.5 * str);
		// where the middle of the puff is, on the floor's own frame
		vec3 air = (tx_wind + tx_velocity * 0.25) * t;
		vec2 along = vec2(cos(ang), sin(ang)) * rr;
		if (line_len > 0.0) {
			// A line, not a ring: forward along the hit's yaw, scattered sideways. The
			// sideways spread grows with the puff's age, so a rip's dust rolls off the
			// crack instead of staying in a pipe.
			vec2 fwd = vec2(cos(tx_hit_yaw(slot)), sin(tx_hit_yaw(slot)));
			vec2 side = vec2(-fwd.y, fwd.x);
			along = fwd * (u * line_len * tx_hit_size(slot))
				+ side * ((h2 - 0.5) * 2.0 * (line_width + spread * out_t * 0.6)
					* tx_hit_size(slot));
		}
		// Rolling, not flying: a cloud of soil turns over as it climbs, so the puff is
		// pushed further out the higher it gets and lifted where it is furthest out.
		// This is the difference between dust that billows and dust that slides.
		float roll_t = sin(clamp(p, 0.0, 1.0) * TX_TAU * 0.5) * curl;
		vec2 outward = length(along) > 0.0001 ? normalize(along) : vec2(1.0, 0.0);
		along += outward * roll_t * sz * 0.9;
		float lift = climb + roll_t * sz * 0.45 * flatten;
		vec3 mid = hit + bas * vec3(along.x, lift + sz * 0.3 * flatten, along.y) + air;
		// ... and the quad turned to face the camera, spinning on its own axis
		float turn = roll * t * (h3 - 0.5) * 2.0 + h1 * TX_TAU;
		float cs = cos(turn);
		float ss = sin(turn);
		vec2 q = vec2(VERTEX.x * cs - VERTEX.y * ss, VERTEX.x * ss + VERTEX.y * cs);
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = INV_VIEW_MATRIX[1].xyz;
		wp = mid + (right * q.x + up * q.y * flatten) * sz;
		// The light, turned into the quad's own unspun frame.
		vec2 lb = vec2(dot(tx_sun, right), dot(tx_sun, up));
		v_light = vec3(lb.x * cs + lb.y * ss, -lb.x * ss + lb.y * cs,
			dot(tx_sun, INV_VIEW_MATRIX[2].xyz));
		v_big = big;
		v_age = clamp(p, 0.0, 1.0);
		v_a = tx_bump(clamp(p, 0.0, 1.0), clamp(peak_at, 0.05, 0.9))
			* clamp(amount, 0.0, 1.5) * str * tx_level;
	} else {
		v_a = 0.0;
		v_light = vec3(0.0, 0.0, 1.0);
		v_big = 0.0;
		v_age = 0.0;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
}

void fragment() {
	if (v_a <= 0.002) {
		discard;
	}
	int sid = int(v_sid + 0.5);
	vec2 c = UV * 2.0 - 1.0;
	float d = length(c);
	// Two scales of noise, and the silhouette is cut out of **their sum against the
	// radius**, not out of the radius with a little noise on top. That is what makes a
	// puff a handful of lobes with torn gaps between them instead of a round blob with a
	// fuzzy edge: PASS.md N2 measures how far the outline of one puff wanders from a
	// circle, and the old form answered 0.07 (a disc) where a cloud is 0.25 and up.
	// The second octave set drifts with the puff's age, so a clod opens up as it rises.
	vec2 sp = vec2(v_seedf * 3.1, v_seedf * 1.7);
	float lobes = tx_dust_fbm(UV * 3.1 + sp, 3);
	float tears = tx_dust_fbm(UV * (7.5 + 5.0 * v_big) + sp * 1.7
		+ vec2(v_age * 0.6), 2);
	float shape = (1.0 - d * 1.2)
		+ billow * ((lobes - 0.5) * 1.05 + (tears - 0.5) * 0.42);
	// Soft on the big ones, crisp on the small ones: a big soft puff behind a small hard
	// one is most of what reads as depth in a cloud.
	float edge = 0.10 + 0.22 * v_big;
	float body = smoothstep(0.02, 0.02 + edge, shape);
	// ... and zero by d = 0.95 whatever the noise says, or the quad shows its corners.
	body *= 1.0 - smoothstep(0.70, 0.94, d);
	float lump = lobes;
	float soft = 1.0;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float raw = texture(tx_depth, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vec4 view = INV_PROJECTION_MATRIX * ndc;
	view.xyz /= view.w;
	soft = clamp((-view.z - (-VERTEX.z)) / max(soft_metres, 0.001), 0.0, 1.0);
#else
	// Only the very bottom of the quad, or Compatibility loses about a third of the
	// cloud that the depth branch keeps and the renderers stop agreeing (PASS.md G8:
	// measured 2.17 at UV.y * 2.2, where the limit is 1.6).
	soft = clamp(0.35 + UV.y * 3.0, 0.0, 1.0);
#endif
	vec3 col = mix(tx_col_dust.rgb, tx_surf_dust(sid), 0.5);
	col *= 0.82 + 0.45 * lump;
	// The puff is lit as if it were a ball: a normal is made up out of the quad (flat at
	// the edge, facing the camera in the middle), bent by the same noise that cut the
	// silhouette, and turned against tx_sun. Unshaded, so this costs one dot product and
	// works the same on all three renderers - and it is the whole difference between a
	// cloud and a sticker.
	vec3 n = normalize(vec3(c * 0.95 + vec2(tears - 0.5, lobes - 0.5) * 1.1,
		sqrt(max(1.0 - min(d * d, 1.0), 0.04))));
	float ndl = dot(n, v_light);
	float key = smoothstep(-0.45, 0.70, ndl);
	// The shadow side is not just darker, it is cooler: it is lit by the sky and the lit
	// side by the sun. Pulling only the value apart leaves a grey cloud with a grey
	// shadow, which at 640 px is a flat disc again.
	vec3 shadow_side = col * mix(vec3(1.0), vec3(0.34, 0.40, 0.56), clamp(shade_depth, 0.0, 1.0));
	vec3 lit_side = col * mix(vec3(1.0), vec3(1.20, 1.13, 1.02), clamp(shade_depth, 0.0, 1.0));
	col = mix(shadow_side, lit_side, key);
	// A thin bright edge where the sun grazes the rim of the puff - the one thing that
	// says "this is thick" about something you can see through.
	col += lit_side * 0.20 * clamp(shade_depth, 0.0, 1.0)
		* smoothstep(0.55, 0.95, d) * smoothstep(0.1, 0.6, ndl);
	// Compatibility blends transparency in sRGB space, where the same alpha over the same
	// floor lands about half as far from it as the linear blend of the other two
	// renderers does (measured: peak 0.158 against 0.314). PASS.md G8 gives the three
	// renderers a factor of 1.6 of each other, and this is what closes it - which is also
	// why the Web demo and the store GIF show the same cloud.
	//
	// Mostly in the colour and hardly at all in the alpha, on purpose: pushing the alpha
	// instead lifted the faint outer edge of the cloud over the 0.06 that counts as a
	// changed pixel and the measured size of the effect jumped from 330 px to 498.
	float a = clamp(v_a * body * soft * tx_col_dust.a * opacity * 2.0, 0.0, 1.0);
	// Compatibility blends in sRGB space, where the same alpha over the same floor does
	// not land where a linear blend puts it. Rounds 2 and 3 corrected it with constants
	// - a colour multiply of 1.45, then an alpha curve a + 1.3*a*(1-a) - and each of
	// them closed PASS.md G8 on one floor and opened it on the other: measured 1.31 on
	// DIRT_FIELD (the cloud too weak here) and 1.81 on SAND_FLATS (too strong), where
	// the limit is 1.6. A constant cannot be right on two floors at once, because the
	// error is a curve in the floor's own brightness.
	// `tx_blend_alpha` solves it instead (terralux_place.gdshaderinc). It needs the
	// colour that is actually going to be drawn, so the gain goes on first.
	col = tx_compat_col(col);
	float near_floor = 1.0;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Every Compatibility correction below assumes the floor is what is behind the puff
	// (README, Known limitations). High in a column the sky is behind it instead, and
	// there the corrections pushed the faint corners of each quad into view as squares
	// (QA of 2026-10-14). So they fade out between 1.2 m and 2.4 m above the floor.
	float h = dot((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - tx_origin, normalize(tx_gy));
	near_floor = 1.0 - smoothstep(1.2, 2.4, h);
	// QA of 2026-10-14: after the blend-space solve the Compatibility cloud still covered
	// a third of the floor the Forward+ one did (changed pixels 0.013 against 0.039 on the
	// hero's dust layer) - the sRGB blend loses the thin outer puffs that make most of
	// the cloud's area. Each fragment is drawn as if it were TX_COMPAT_DUST_LAYERS of
	// itself stacked, 1 - (1 - a)^k, which thickens the thin edge and leaves a solid
	// core alone. Compatibility only; measured on the look shots of four floors.
	// Only where the dust is lighter than the floor behind it: over pale sand the sRGB
	// blend already carries the cloud as far as Forward+ does, and thickening or
	// lightening it there made it bigger and brighter (PASS.md G8 size 0.13 -> 0.21).
	// So it is also faded out over pale floors (0.62 to 0.76 of this measure, which the
	// probe put at about 0.50 for STONE_YARD and 0.80 for SAND_FLATS).
	float over = clamp((tx_screen_l(col) - tx_screen_l(tx_col_ground.rgb)) * 6.0, 0.0, 1.0)
		* (1.0 - smoothstep(0.62, 0.76, tx_lin_to_srgb(tx_screen_l(tx_col_ground.rgb))))
		* near_floor;
	a = 1.0 - pow(1.0 - a, mix(1.0, TX_COMPAT_DUST_LAYERS, over));
	// And a little lighter: the shadow side of a puff came out darker than the floor
	// there (it never does on Forward+), and the cloud lifted the floor about half as much.
	col *= mix(1.0, TX_COMPAT_DUST_GAIN, over);
#endif
	a = mix(a, tx_blend_alpha_stack(a, col), near_floor);
	ALBEDO = col;
	ALPHA = a;
}
