shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

// Fios de energia do núcleo: linhas de luz que ondulam e correm na horizontal.
uniform vec4 color : source_color = vec4(1.0, 0.9, 0.65, 0.8);
uniform float amount = 1.0;
uniform float time = 0.0;
uniform float wave = 0.25;
uniform float seed = 0.0;

void vertex() {
	float x = VERTEX.x;
	VERTEX.y += sin(x * 0.7 + time * 1.7 + seed * 6.0) * wave + sin(x * 2.3 - time * 2.9 + seed) * wave * 0.35;
	VERTEX.z += cos(x * 0.5 + time * 1.1 + seed * 3.0) * wave * 0.6;
}

void fragment() {
	float across = 1.0 - abs(UV.y - 0.5) * 2.0;
	float along = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x);
	float pulse = 0.55 + 0.45 * sin(UV.x * 30.0 - time * 9.0 + seed * 11.0);
	float a = pow(max(across, 0.0), 2.0) * along * pulse * amount * color.a;
	ALBEDO = color.rgb;
	ALPHA = a;
}
