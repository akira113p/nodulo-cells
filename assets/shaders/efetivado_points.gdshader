shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// Pontos de luz redondos (luzinhas da passarela, brilhos dourados no chão,
// cintilações da copa da árvore). A queda é calculada aqui, então pontos
// grandes nunca ficam quadrados.
uniform vec3 color : source_color = vec3(1.0);
uniform float size = 0.3;
uniform float opacity = 1.0;

void vertex() {
	vec4 mv = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POINT_SIZE = min(64.0, size * 700.0 / max(0.05, -mv.z));
}

void fragment() {
	float d = length(POINT_COORD - vec2(0.5)) * 2.0;
	float a = pow(max(0.0, 1.0 - d), 2.2) * opacity;
	ALBEDO = color * COLOR.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
