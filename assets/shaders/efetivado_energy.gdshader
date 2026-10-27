shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// Energia aditiva que escorre: pilar verde, feixe do núcleo, faixas e túnel.
uniform float time = 0.0;
uniform vec3 color : source_color = vec3(0.49, 1.0, 0.6);
uniform float opacity = 1.0;
uniform float scroll = 0.4;
uniform vec2 scale = vec2(3.0, 1.0);
uniform float streak = 0.0;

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

void fragment() {
	vec2 p = UV * scale;
	float n = vnoise3(vec3(p.x * 4.0, p.y * 3.0 - time * scroll * 3.0, time * 0.2));
	n = 0.6 * n + 0.4 * vnoise3(vec3(p.x * 11.0, p.y * 9.0 - time * scroll * 6.0, 1.7));
	float st = pow(vnoise3(vec3(p.x * 40.0, p.y * 0.6 - time * scroll * 2.0, 3.0)), 3.0);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5);
	float a = (0.35 + 0.65 * n) * mix(1.0 - rim * 0.6, 1.0, streak) + st * streak * 2.0;
	float edge = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.85, UV.y);
	ALBEDO = color * a * 1.6;
	ALPHA = clamp(a * opacity * edge, 0.0, 1.0);
}
