// TERRALUX shared placement. The uniform block every TerraluxEffect3D layer gets, the
// hit and mark rings, and the one function this whole pack stands on: tx_lift(), which
// puts a flat quad on the floor without a Decal and without a z-fight.
//
// Step 0's probe measured seven ways of doing that over a 1 m to 35 m camera sweep, flat
// and on a 15 degree slope, on both versions and all three renderers
// (_dev/probe/NOTES.md section A). The winner is an offset along the *surface normal*
// scaled by the distance to the camera: a constant number of depth-buffer steps at any
// distance, and it follows a slope, which a fixed lift in world Y does not.

#ifndef TERRALUX_PLACE_INC
#define TERRALUX_PLACE_INC

// Ring lengths. The shader fixes an array's size at compile time, so these are hard caps
// and `capacity` decides how far the ring walks before it wraps. The probe round-tripped
// uniform arrays of 48, 64 and 128 vec4 on every renderer, so 64 is well inside.
const int TX_HITS = 16;
const int TX_MARKS = 64;

// ---------------------------------------------------------------- the common block
// TerraluxEffect3D._push_common() writes all of these on every layer, every frame.

uniform float tx_time = 0.0;
uniform float tx_level = 1.0;
uniform float tx_age = -1.0;
uniform float tx_scale = 1.0;
uniform int tx_seed = 1;
// **Why this is not wrapped, and is in 2D.** `terralux_crack_2d` and the other two 2D
// shaders write `tx2_seed % 1024`, because a float32 steps by 2 around 2.8e7 and a seed
// in the tens of millions dropped the *per-pixel* coordinate of a noise lookup onto a
// lattice coarser than the noise - visible rectangular mosaics (step 08). Step 7 tried
// the same wrap here and measured what it costs: every expression in the 3D shaders
// feeds the seed into a **hash** (`tx_hash11(fs * 1.17)` in the dust and the grit) or
// into the *constant* axis of a 2D noise lookup (`tx_vnoise2(vec2(r * 2.2, fk * 4.73 +
// sd))` in the arms, where only `r` runs per pixel), so the coarse value is the same for
// the whole puff or the whole arm anyway and no mosaic is possible. What the wrap does
// do is re-roll every random layout in the pack: on the roll it produced, the frozen
// hero lost its slab tones (PASS.md N3's pooled span 0.283 -> 0.067) and the first
// frames of the GIF (N4 0.258 -> 0.221). Up here the precision costs seed *variety* -
// two seeds 70 apart can land on the same pattern - which is a line in the README, not a
// re-roll of the look the product is sold on.
uniform float tx_pixel_angle = 0.002;
// The effect's own frame: origin on the floor, gy = the ground normal (Vector3.UP on
// level ground), gx and gz the two directions along the floor.
uniform vec3 tx_origin = vec3(0.0);
uniform vec3 tx_gx = vec3(1.0, 0.0, 0.0);
uniform vec3 tx_gy = vec3(0.0, 1.0, 0.0);
uniform vec3 tx_gz = vec3(0.0, 0.0, 1.0);
uniform vec3 tx_wind = vec3(0.0);
// The direction the key light comes **from**, world space, normalised. Nothing in the
// pack is lit by the engine except the shards, so this is how the airborne layers get a
// lit side and a shadow side: the dust shader is unshaded (a transparent cloud lit by the
// renderer costs a light loop per quad per light and still comes out flat), and it fakes
// a sphere normal on each puff against this direction instead. TerraluxEffect3D pushes
// `Terralux.sun_direction` into it; the default is the demo stage's own key light
// (38 degrees up, 110 degrees round), so a project that never sets it still gets a cloud
// with a bright side.
uniform vec3 tx_sun = vec3(0.7404, 0.6157, -0.2695);
// How fast the node itself is moving, so dust thrown by a running character trails it.
uniform vec3 tx_velocity = vec3(0.0);
// The row this node's own ground gets in the surface table.
uniform int tx_surface = 0;

// The palette, written by TerraluxPalette.apply_to(). tx_col_shadow is already forced
// darker than tx_col_ground and tx_col_lip brighter, so a shader can use them as they
// come; see the note in terralux_palette.gd.
uniform vec4 tx_col_ground : source_color = vec4(0.34, 0.25, 0.17, 1.0);
uniform vec4 tx_col_shadow : source_color = vec4(0.08, 0.06, 0.04, 1.0);
uniform vec4 tx_col_lip : source_color = vec4(0.58, 0.48, 0.35, 1.0);
uniform vec4 tx_col_dust : source_color = vec4(0.58, 0.49, 0.36, 0.52);
uniform vec4 tx_col_debris : source_color = vec4(0.40, 0.32, 0.23, 1.0);
uniform vec4 tx_col_mark : source_color = vec4(0.14, 0.10, 0.07, 0.75);
uniform vec4 tx_col_light : source_color = vec4(0.86, 0.74, 0.55, 1.0);
uniform float tx_emission = 0.0;
// How far above the floor a mark is pushed, per metre of camera distance. 0.0004 is the
// probe's number; 0.0002 m is the floor so a mark at touching distance still clears.
uniform float tx_lift_k = 0.0004;
uniform float tx_lift_min = 0.0002;

uniform vec4 tx_hit_a[TX_HITS];
uniform vec4 tx_hit_b[TX_HITS];
uniform vec4 tx_hit_c[TX_HITS];
uniform int tx_hit_capacity = 8;

uniform vec4 tx_mark_a[TX_MARKS];
uniform vec4 tx_mark_b[TX_MARKS];
uniform vec4 tx_mark_c[TX_MARKS];
uniform int tx_mark_capacity = 48;

// ---------------------------------------------------------------- lying on the floor

// The offset that keeps a floor-hugging quad out of the depth buffer's way. `nrm` is the
// ground normal at that point and `cam` is INV_VIEW_MATRIX[3].xyz (the include cannot
// read a built-in itself, so the shader hands it over).
vec3 tx_lift_offset(vec3 world_pos, vec3 nrm, vec3 cam) {
	float d = length(world_pos - cam);
	return normalize(nrm) * max(tx_lift_k * d, tx_lift_min);
}

// The same, applied.
vec3 tx_lift(vec3 world_pos, vec3 nrm, vec3 cam) {
	return world_pos + tx_lift_offset(world_pos, nrm, cam);
}

// An orthonormal frame whose Y is `n`. Used to stand a shard up out of a slope.
mat3 tx_basis(vec3 n) {
	vec3 up = normalize(n);
	vec3 ref = abs(up.y) > 0.99 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(cross(ref, up));
	return mat3(right, up, cross(up, right));
}

// A point on the effect's floor from floor coordinates in metres.
vec3 tx_ground_point(vec2 along) {
	return tx_origin + tx_gx * along.x + tx_gz * along.y;
}

// ---------------------------------------------------------------- the two rings
// A slot is three vec4, matching TerraluxMarks:
//   a = vec4(position.xyz, start_time)
//   b = vec4(normal.xyz,   strength)
//   c = vec4(yaw, size, surface_id, kind)
// start_time -1000 is an empty slot; every effect treats a slot older than its own
// lifetime as finished, so nothing has to be cleared on the CPU.

vec3 tx_hit_pos(int i) { return tx_hit_a[i].xyz; }
float tx_hit_start(int i) { return tx_hit_a[i].w; }
vec3 tx_hit_normal(int i) { return tx_hit_b[i].xyz; }
float tx_hit_strength(int i) { return tx_hit_b[i].w; }
float tx_hit_yaw(int i) { return tx_hit_c[i].x; }
float tx_hit_size(int i) { return tx_hit_c[i].y; }
int tx_hit_surface(int i) { return int(tx_hit_c[i].z + 0.5); }
float tx_hit_kind(int i) { return tx_hit_c[i].w; }

vec3 tx_mark_pos(int i) { return tx_mark_a[i].xyz; }
float tx_mark_start(int i) { return tx_mark_a[i].w; }
vec3 tx_mark_normal(int i) { return tx_mark_b[i].xyz; }
float tx_mark_strength(int i) { return tx_mark_b[i].w; }
float tx_mark_yaw(int i) { return tx_mark_c[i].x; }
float tx_mark_size(int i) { return tx_mark_c[i].y; }
int tx_mark_surface(int i) { return int(tx_mark_c[i].z + 0.5); }
float tx_mark_kind(int i) { return tx_mark_c[i].w; }

// Seconds since a slot was written, or a large negative number for an empty slot (so a
// `t < 0.0` test throws it away without a second branch).
float tx_since(float start_time) {
	return tx_time - start_time;
}

// ---------------------------------------------------------------- small shapes

// 0 before `start`, then 0..1 over `length` seconds, then stays at 1.
float tx_progress(float t, float start, float length) {
	return clamp((t - start) / max(length, 0.0001), 0.0, 1.0);
}

// Fast out, slow in: a crack races outward and then stops, it does not drift.
float tx_ease_out(float t, float k) {
	return 1.0 - pow(1.0 - clamp(t, 0.0, 1.0), max(k, 0.001));
}

// Rises to 1 at `peak` of the way through and falls back to 0 at the end. The shape of a
// puff of dust.
float tx_bump(float t, float peak) {
	float p = clamp(peak, 0.001, 0.999);
	float up = clamp(t / p, 0.0, 1.0);
	float down = clamp((1.0 - t) / (1.0 - p), 0.0, 1.0);
	return min(up, down);
}

// Where a thrown piece of rock is after `t` seconds. No physics server, no collision: the
// floor is the plane the effect sits on, and `bounce` is how much of the speed survives
// hitting it.
vec3 tx_ballistic(vec3 p0, vec3 v0, vec3 up, float gravity, float t, float bounce) {
	vec3 p = p0 + v0 * t - up * (0.5 * gravity * t * t);
	float h = dot(p - tx_origin, up);
	if (h < 0.0) {
		// one analytic bounce, flattened: enough to read as "it landed and skipped"
		float vn = dot(v0, up);
		float t_land = vn <= 0.0 ? 0.0 : 2.0 * vn / max(gravity, 0.001);
		float rest = max(t - t_land, 0.0);
		vec3 land = p0 + v0 * t_land - up * (0.5 * gravity * t_land * t_land);
		vec3 v1 = v0 - up * dot(v0, up) * (1.0 + bounce);
		p = land + v1 * rest - up * (0.5 * gravity * rest * rest);
		h = dot(p - tx_origin, up);
		p -= up * min(h, 0.0);
	}
	return p;
}


// The one measured constant below. The probe grid `look_nodes.gd` draws - eight known
// alphas in three palette colours over the calibrated floor, three themes, three
// renderers - says the renderers put the **same** colour on screen at alpha 1
// (DIRT_FIELD dust 0.272 / 0.272, SAND_FLATS 1.000 / 1.000, STONE_HALL 0.189 / 0.185),
// and every step in between lands on the linear-blend prediction on Forward+ and on the
// sRGB-blend prediction on Compatibility, to within 0.002. So there is no transfer to
// correct and the gain is 1: the whole difference is the blend space, and the formula
// below is all of it. The constant stays because it is what the probe measures - if a
// future Godot changes the transfer, this is the one number to move, and
// `_dev/review/step7/probe_table.txt` is how to read it off.
#define TX_COMPAT_GAIN 1.0

// -------------------------------------------- the same picture on every renderer
// Forward+ and Mobile blend a transparent surface into a **linear** frame and convert
// the result to sRGB once, at the end of the frame. Compatibility blends into a frame
// that is already sRGB. The same colour at the same alpha therefore lands somewhere
// else on screen - and not by a constant, which is what the first three rounds of the
// look pass tried: over a dark floor the linear blend climbs much faster than the sRGB
// one (the slam's dust ring covered 0.903 of its circle on Forward+ and 0.097 on
// Compatibility) and over a pale one it is the other way round (the same cloud read
// twice as strong on Compatibility over SAND_FLATS - PASS.md G8 measured 2.02, where
// the limit is 1.6). A colour multiply of 1.45, then an alpha curve a + 1.3*a*(1-a),
// each closed one of those two and opened the other.
//
// So it is solved here instead of guessed at. Write F for the floor behind the surface
// and C for the colour it is drawing, both linear:
//
//     Forward+ / Mobile    screen = srgb(F + a*(C - F))
//     Compatibility        screen = srgb(F) + a'*(srgb(C) - srgb(F))
//
// Setting the two equal gives the alpha this renderer has to use to draw the picture
// the other two drew:
//
//     a' = (srgb(F + a*(C - F)) - srgb(F)) / (srgb(C) - srgb(F))
//
// F is known: `tx_col_ground` is the lit floor's own colour (a palette is built from the
// brightness of the ground it belongs to - TerraluxPalette, and TerraluxDemoStage
// .palette_for for the demo), and `source_color` hands it to the shader in linear. The
// whole correction is taken on luminance, so what changes is how much of the effect
// there is and never its hue.
//
// On Forward+ and Mobile this is not compiled in at all.
float tx_lin_to_srgb(float x) {
	x = max(x, 0.0);
	return x <= 0.0031308 ? x * 12.92 : 1.055 * pow(x, 1.0 / 2.4) - 0.055;
}

float tx_screen_l(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// The colour an unshaded surface has to be given here to land where the other two
// renderers put it. Call it before tx_blend_alpha, and hand the result to both ALBEDO
// and tx_blend_alpha, so the alpha is solved for the colour that will actually be shown.
vec3 tx_compat_col(vec3 col) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return col * TX_COMPAT_GAIN;
#else
	return col;
#endif
}

// How much of the correction a stack of quads needs on top of the one-layer answer.
// See tx_blend_alpha_stack() below for what it is and how it was measured.
#define TX_COMPAT_STACK 5.0

float tx_blend_alpha(float a, vec3 col) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float f = tx_screen_l(tx_col_ground.rgb);
	float c = tx_screen_l(col);
	float fs = tx_lin_to_srgb(f);
	float den = tx_lin_to_srgb(c) - fs;
	// An effect drawn in the floor's own colour is invisible at any alpha, and dividing
	// by how invisible it is would be nothing but noise. Hand the alpha back untouched.
	if (abs(den) < 0.01) {
		return a;
	}
	return clamp((tx_lin_to_srgb(f + a * (c - f)) - fs) / den, 0.0, 1.0);
#else
	return a;
#endif
}


// The same for a surface that is **a stack of its own quads** rather than one layer on
// the floor: the cloud shaders. The formula above is exact for one layer over a known
// backdrop - the probe grid proves it to 0.002 - and a cloud is twenty quads deep, where
// an sRGB mix of several colours lands below the same mix taken in linear and converted
// once, over and over down the stack. Measured on the hero's dust ring at 640 px:
// Forward+ holds 28 307 changed pixels and the one-layer correction left Compatibility
// at 5 228 of them.
//
// `g - a` is that one-layer correction - positive over a floor darker than what is being
// drawn, negative over a paler one, zero where there is nothing to correct - and the
// stack factor scales it **keeping its sign**, which is the thing the first three rounds
// could not do with a constant: 1.45, then a + 1.3*a*(1-a), each closed PASS.md G8 on
// one floor and opened it on the other. Faded out with `1 - a`, because a fragment that
// is already opaque has no stack above it to lose: without the fade the brightest single
// puff of a cloud was pushed to opaque and Compatibility came out with a *higher* peak
// than Forward+ (0.398 of L against 0.316) with the body of the cloud still thin.
//
// (The other candidate was ruled out by rendering it: forcing the Compatibility `soft`
// fallback in the dust shader to 1.0 moved the same count from 9 616 to 9 704, so the
// missing depth fade is not what the cloud is losing.)
float tx_blend_alpha_stack(float a, vec3 col) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float g = tx_blend_alpha(a, col);
	return clamp(g + (g - a) * TX_COMPAT_STACK * (1.0 - a), 0.0, 1.0);
#else
	return a;
#endif
}


// Lite version: the full pack's include ends by pulling in terralux_arms.gdshaderinc, the
// skeleton of a radial crack (where its arms run). Lite has no crack, so that file is not
// here, and this is the only line of the shader code that differs from the full pack.

#endif
