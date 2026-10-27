shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// Faixas de distorção iridescente que varrem a tempestade dourada.
uniform float time = 0.0;
uniform float opacity = 0.0;
uniform float hue_seed = 0.0;

vec3 hue(float h) {
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}

void vertex() {
	VERTEX.y += sin(UV.x * 6.0 + time * 3.0) * 0.25;
	VERTEX.z += sin(UV.x * 4.0 - time * 2.0) * 0.3;
}

void fragment() {
	float h = fract(hue_seed + UV.x * 0.6 + UV.y * 0.25 - time * 0.15);
	float a = smoothstep(0.0, 0.5, UV.y) * smoothstep(1.0, 0.5, UV.y) * smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.7, UV.x);
	float st = 0.6 + 0.4 * sin(UV.x * 60.0 - time * 10.0);
	ALBEDO = mix(hue(h), vec3(1.0), 0.35);
	ALPHA = clamp(a * opacity * st, 0.0, 1.0);
}
