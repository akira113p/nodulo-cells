shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 0.02) = 0.006;
uniform vec4 tint : source_color = vec4(1.0, 0.34, 0.05, 1.0);

void vertex() {
	VERTEX.x += sin(TIME * 11.0 + VERTEX.y * 15.0) * 0.018;
}

void fragment() {
	float edge = 1.0 - smoothstep(0.22, 0.50, distance(UV, vec2(0.5)));
	float wave = sin(UV.y * 42.0 + TIME * 15.0) * cos(UV.x * 31.0 - TIME * 9.0);
	vec2 offset = vec2(wave, abs(wave) * 0.45) * strength * edge;
	vec3 scene_color = textureLod(screen_texture, SCREEN_UV + offset, 0.0).rgb;
	ALBEDO = mix(scene_color, tint.rgb, 0.035);
	ALPHA = edge * 0.075;
}
