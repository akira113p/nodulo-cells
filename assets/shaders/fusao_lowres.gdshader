shader_type canvas_item;
// O estagiário "carregando" em baixa resolução: cada bloco de `bloco` texels do sprite mostra
// a cor do texel do centro dele (4 -> 2 -> 1 e a imagem fica nítida).

uniform float bloco : hint_range(1.0, 16.0) = 4.0;

void fragment() {
	vec2 sz = vec2(textureSize(TEXTURE, 0));
	vec2 px = floor(UV * sz);
	vec2 c = (floor(px / bloco) + 0.5) * bloco;
	vec2 uv = clamp(c, vec2(0.5), sz - vec2(0.5)) / sz;
	COLOR = texture(TEXTURE, uv) * COLOR;
	COLOR.a = texture(TEXTURE, UV).a * COLOR.a;
}
