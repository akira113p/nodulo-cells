shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, blend_mix, fog_disabled;

// Caco do mundo 2D se partindo (efetivado_shards.gd): cada triângulo leva o pedaço do último
// quadro 2D que cobria (UV = posição na tela). As trincas acendem com a luz dourada do Núcleo
// vazando pelas bordas e o caco faísca quando o giro o põe de frente para a luz.
// UV2 = coordenadas baricêntricas do canto (para achar a borda do triângulo).

uniform sampler2D frame : source_color, filter_nearest;
uniform vec3 crack_color : source_color = vec3(1.0, 0.82, 0.45);
instance uniform float lit = 0.0;
instance uniform float fade = 1.0;
instance uniform float sheen = 0.0;

varying vec3 bary;

void vertex() {
	bary = vec3(UV2.x, UV2.y, 1.0 - UV2.x - UV2.y);
}

void fragment() {
	vec3 col = texture(frame, UV).rgb;
	float e = min(min(bary.x, bary.y), bary.z);
	float w = max(fwidth(e), 1e-4);
	float edge = 1.0 - smoothstep(w * 0.35, w * 1.25, e);
	float halo = 1.0 - smoothstep(w * 1.5, w * 6.0, e);
	col = mix(col, crack_color * 1.6, edge * lit);
	col += crack_color * halo * lit * 0.12;
	col += vec3(0.9, 0.95, 1.0) * sheen * (0.15 + 0.85 * edge);
	ALBEDO = col;
	ALPHA = fade;
}
