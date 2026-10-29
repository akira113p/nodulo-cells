shader_type canvas_item;
// Personagem do Smash Flash atravessando para cá: cores chapadas, contorno grosso preto e luz de
// borda na cor da realidade dele (flash2d). Barato: 4 amostras de alfa por pixel.

uniform vec4 rim_color : source_color = vec4(0.35, 0.85, 1.0, 1.0);
uniform float rim = 0.6;
uniform float outline_px = 1.5;
uniform float silhouette = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * outline_px;
	float a_l = texture(TEXTURE, UV - vec2(px.x, 0.0)).a;
	float a_r = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
	float a_u = texture(TEXTURE, UV - vec2(0.0, px.y)).a;
	float a_d = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
	float around = max(max(a_l, a_r), max(a_u, a_d));
	vec3 flat_col = floor(c.rgb * 5.0 + 0.5) / 5.0;
	// luz de borda: pixels opacos com vizinho transparente à esquerda/em cima
	float edge = c.a * (1.0 - min(a_l, a_u));
	vec3 col = mix(flat_col, rim_color.rgb, edge * rim);
	col = mix(col, vec3(0.05, 0.0, 0.08), silhouette);
	float alpha = max(c.a, around);
	col = mix(vec3(0.0), col, c.a);
	COLOR = vec4(col, alpha) * COLOR;
}
