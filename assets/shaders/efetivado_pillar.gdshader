shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// O pilar verde do núcleo: coluna de luz que ondula como chama, com núcleo
// claro, bordas turbulentas e riscos verticais que sobem.
uniform float time = 0.0;
uniform vec3 core_color : source_color = vec3(0.85, 1.0, 0.85);
uniform vec3 edge_color : source_color = vec3(0.3, 1.0, 0.5);
uniform float opacity = 0.0;
uniform float wobble = 1.0;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float x00 = mix(hash13(i + vec3(0, 0, 0)), hash13(i + vec3(1, 0, 0)), u.x);
	float x10 = mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), u.x);
	float x01 = mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), u.x);
	float x11 = mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), u.x);
	return mix(mix(x00, x10, u.y), mix(x01, x11, u.y), u.z);
}

void vertex() {
	float y = VERTEX.y;
	VERTEX.x += ((vnoise3(vec3(y * 0.12, time * 0.5, 0.0)) - 0.5) * 1.8 + (vnoise3(vec3(y * 0.5 + 3.0, time * 1.4, 1.0)) - 0.5) * 0.7) * wobble;
	VERTEX.z += (vnoise3(vec3(y * 0.1 + 7.0, time * 0.45, 2.0)) - 0.5) * 1.3 * wobble;
}

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float core = pow(facing, 2.5);
	float flick = vnoise3(vec3(UV.x * 18.0, UV.y * 26.0 - time * 3.0, time * 0.7));
	float rise = pow(vnoise3(vec3(UV.x * 55.0, UV.y * 3.0 - time * 1.8, 5.0)), 4.0);
	float a = (0.12 + core * 0.88) * (0.55 + 0.45 * flick) + rise * 0.8;
	float ends = smoothstep(0.0, 0.06, UV.y) * smoothstep(1.0, 0.9, UV.y);
	ALBEDO = mix(edge_color, core_color, core * core) * 1.6;
	ALPHA = clamp(a * opacity * ends, 0.0, 1.0);
}
