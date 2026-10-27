shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float distortion_strength : hint_range(0.0, 0.01) = 0.0022;

void fragment() {
	vec4 foreground = texture(TEXTURE, UV);
	float translucent = smoothstep(0.015, 0.16, foreground.a) * (1.0 - smoothstep(0.28, 0.72, foreground.a));
	float wave = sin(UV.y * 67.0 + TIME * 13.0) * cos(UV.x * 43.0 - TIME * 8.0);
	vec2 offset = vec2(wave, abs(wave) * 0.38) * distortion_strength * translucent;
	vec3 warped_office = textureLod(screen_texture, SCREEN_UV + offset, 0.0).rgb;
	float haze_alpha = translucent * (1.0 - foreground.a) * 0.22;
	float out_alpha = foreground.a + haze_alpha;
	vec3 out_color = foreground.rgb;
	if (out_alpha > 0.0001) {
		out_color = (foreground.rgb * foreground.a + warped_office * haze_alpha) / out_alpha;
	}
	COLOR = vec4(out_color, out_alpha);
}
