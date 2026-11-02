shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Compatibility only, the same correction as terralux_shards but gentler: the sun term
// is cut less and the fill is lower, because a tumbling chunk shows its lit side more than a
// standing slab (with the shard values the chunks came out bright orange, PASS.md G2/G8).
#define TX_COMPAT_SHARD_KEY 0.62
#define TX_COMPAT_SHARD_FILL 0.5

// TERRALUX: the small solid stuff. Grit, clods, pebbles and splinters thrown by a slam or
// a footstep, on a ballistic path with one flattened bounce off the effect's own floor
// plane (tx_ballistic in the shared include: no physics server and no collision shape, so
// it works in a scene with nothing to collide with).
//
// Lit and opaque like the shards, and for the same reason: a stopped frame has to show
// corners catching the sun. A finished piece is scaled away rather than faded, so the
// layer never needs transparency.

#include "res://addons/terralux_fx/shaders/terralux_noise.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_place.gdshaderinc"
#include "res://addons/terralux_fx/shaders/terralux_surfaces.gdshaderinc"

uniform int per_hit = 10;
// Longest edge of a piece in metres.
uniform float grit_size = 0.12;
// Metres per second a piece leaves at, and how much of that is upward.
uniform float speed = 4.2;
uniform float up_bias = 0.75;
// Where the pieces start, as a fraction of the crack radius.
uniform float start_radius = 0.3;
uniform float radius = 4.0;
uniform float grit_life = 1.6;
uniform float spin = 7.0;
// Multiplies 9.8 m/s2.
uniform float gravity_mul = 1.0;
// ---- the switches the other nodes use. All off by default: the hero throws the same
// eleven clods it threw when the step 2 look gate passed.
// 0 throws the pieces all round, 1 is a narrow fan along the hit's yaw. TerraluxRubble3D
// turns it up so burst(pos, dir) means something.
uniform float cone = 0.0;
// Pieces start along a line instead of in a circle (a fissure throws them off the rip).
uniform float line_len = 0.0;
uniform float line_speed = 0.0;
// Multiplies the ground row's own bounce.
uniform float bounce_mul = 1.0;
// Draw only the hits whose `kind` matches, -1 for all of them.
uniform float kind_filter = -1.0;
// Metres above the hit the pieces start at, scattered over that height: a face of floor
// or wall coming away (TerraluxCrumble3D). The floor they land and bounce on is still the
// effect's own plane, so a chunk that starts two metres up falls two metres. 0 is every
// other effect in the pack, where the rock comes **out** of the floor, and at 0 the piece
// starts at the same 0.02 m it did when the step 2 look gate passed.
uniform float start_height = 0.0;

varying float v_on;
varying float v_sid;
varying float v_shade;
varying vec3 v_local;

void vertex() {
	int idx = int(UV2.x + 0.5);
	int slot = idx / max(per_hit, 1);
	int sub = idx - slot * max(per_hit, 1);
	float start = tx_hit_start(slot);
	int sid = tx_hit_surface(slot);
	float fs = float(sub) + float(tx_seed) * 0.0113;
	float h1 = tx_hash11(fs * 1.47);
	float h2 = tx_hash11(fs * 2.93 + 5.3);
	float h3 = tx_hash11(fs * 3.71 + 17.9);
	float h4 = tx_hash11(fs * 5.11 + 29.3);
	// How far along a line this piece sits, and when the rip gets there.
	float u = fract(h2 + float(sub) * 0.618);
	float delay = h4 * 0.06;
	if (line_len > 0.0 && line_speed > 0.0) {
		delay += u * line_len / line_speed;
	}
	float t = tx_since(start) - delay;
	float dur = grit_life * (0.6 + 0.7 * h2);
	float keep = step(h1 * 0.98, tx_surf_chips(sid));
	v_on = (start > -900.0 && t >= 0.0 && t <= dur && keep > 0.5
		&& tx_hit_strength(slot) > 0.02) ? 1.0 : 0.0;
	if (kind_filter >= 0.0 && abs(tx_hit_kind(slot) - kind_filter) > 0.25) {
		v_on = 0.0;
	}
	v_sid = float(sid);
	vec3 hit = tx_hit_pos(slot);
	vec3 nrm = tx_hit_normal(slot);
	vec3 wp = hit;
	vec3 wn = nrm;
	if (v_on > 0.5) {
		mat3 bas = tx_basis(nrm);
		float str = tx_hit_strength(slot);
		// A fan around the yaw, or the full circle the hero throws. Written as two
		// branches and not as one lerp so that cone = 0 is bit for bit the circle the
		// look gate measured.
		float ang = cone > 0.0
			? tx_hit_yaw(slot) + (h1 - 0.5) * TX_TAU * clamp(1.0 - cone, 0.02, 1.0)
			: h1 * TX_TAU + tx_hit_yaw(slot);
		float rr = start_radius * radius * h2 * tx_hit_size(slot);
		float y0 = 0.02 + start_height * (0.25 + 0.75 * h4) * tx_hit_size(slot);
		vec3 p0 = hit + bas * vec3(cos(ang) * rr, y0, sin(ang) * rr);
		if (line_len > 0.0) {
			// Off the rip: along the hit's yaw, a little to one side of the crack.
			vec2 fwd = vec2(cos(tx_hit_yaw(slot)), sin(tx_hit_yaw(slot)));
			vec2 side = vec2(-fwd.y, fwd.x);
			vec2 fl = fwd * (u * line_len * tx_hit_size(slot))
				+ side * ((h3 - 0.5) * 2.0 * start_radius * radius);
			p0 = hit + bas * vec3(fl.x, y0, fl.y);
			ang = atan(side.y, side.x) + (h3 - 0.5) * 1.2;
		}
		vec3 dir = bas * normalize(vec3(cos(ang) * (0.5 + h3), up_bias * (0.6 + 0.8 * h2),
			sin(ang) * (0.5 + h3)));
		vec3 v0 = dir * speed * (0.5 + 0.9 * h3) * (0.6 + 0.6 * str);
		vec3 pos = tx_ballistic(p0, v0 + tx_wind * 0.2, bas * vec3(0.0, 1.0, 0.0),
			9.8 * gravity_mul * tx_surf_gravity(sid), t,
			tx_surf_bounce(sid) * bounce_mul);
		float sc = grit_size * tx_hit_size(slot) * (0.5 + 1.0 * h2)
			* (0.3 + 0.7 * tx_surf_grain(sid))
			* (1.0 - tx_progress(t, dur * 0.8, dur * 0.2));
		// tumbling
		float a1 = t * spin * (h3 - 0.5) * 2.0;
		float a2 = t * spin * (h4 - 0.5) * 1.6;
		float c1 = cos(a1);
		float s1 = sin(a1);
		float c2 = cos(a2);
		float s2 = sin(a2);
		mat3 rot = mat3(vec3(c1, s1, 0.0), vec3(-s1, c1, 0.0), vec3(0.0, 0.0, 1.0))
			* mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c2, s2), vec3(0.0, -s2, c2));
		vec3 lv = rot * VERTEX * sc;
		wp = pos + lv;
		wn = rot * NORMAL;
		v_local = rot * VERTEX;
		v_shade = 0.8 + 0.4 * h2;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	// World to model space for a normal is the transpose of the model matrix (Godot then
	// applies MODEL_NORMAL_MATRIX, its inverse transpose).
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * wn);
}

void fragment() {
	if (v_on < 0.5) {
		discard;
	}
	int sid = int(v_sid + 0.5);
	float n = tx_fbm3(v_local * 9.0 + vec3(float(tx_seed) * 0.03), 2);
	vec3 col = mix(tx_col_debris.rgb, tx_surf_ground(sid), 0.5) * (0.8 + 0.4 * n);
	ALBEDO = col * v_shade;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	EMISSION = tx_col_light.rgb * tx_emission * 0.25;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// The same correction as terralux_shards (QA of 2026-10-14): on Compatibility a
	// chunk's shaded side came out black and its sun side too bright. The sun term is
	// scaled down and the shaded side gets the missing fill back as emission.
	float facet = smoothstep(0.10, 0.60,
		dot(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), normalize(tx_sun)));
	ALBEDO *= TX_COMPAT_SHARD_KEY;
	EMISSION += col * v_shade * TX_COMPAT_SHARD_FILL * (1.0 - 0.9 * facet);
#endif
}
