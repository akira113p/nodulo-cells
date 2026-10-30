shader_type canvas_item;
// Peça do GTA entrando no mundo como o jogo carrega as coisas: primeiro a silhueta sem textura
// (cinza chapado com luz de cima), depois a textura; a transparência é pontilhada (matriz de
// Bayer 4x4 no texel do sprite), como o fade de distância do San Andreas.

uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float sem_textura : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 texels = vec2(64.0, 64.0);

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 tp = floor(UV * texels);
	if (c.a < 0.5 || bayer4(tp) > fade) {
		discard;
	}
	float shade = 0.62 + 0.38 * (1.0 - UV.y);
	vec3 grey = vec3(0.56, 0.58, 0.62) * shade;
	vec3 col = mix(c.rgb, grey, sem_textura);
	COLOR = vec4(col, 1.0) * tint;
}
