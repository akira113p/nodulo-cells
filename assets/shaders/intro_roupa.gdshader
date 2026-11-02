shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Roupa do estagiário chegando em casa: a camisa branca do escritório vira uma blusa escura de
// manga comprida (quase preta, puxada para o azul); a calça escura continua a mesma. As dobras
// da textura original sobrevivem na luminância da cor nova.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec3 top_color : source_color = vec3(0.075, 0.085, 0.115);
uniform float roughness = 0.88;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * albedo_color.rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	float shirt = smoothstep(0.38, 0.6, lum) * (1.0 - smoothstep(0.12, 0.28, sat));
	vec3 top = top_color * (0.55 + 0.65 * lum);
	ALBEDO = mix(c, top, shirt);
	ROUGHNESS = roughness;
	SPECULAR = 0.28;
}
