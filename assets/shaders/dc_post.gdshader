shader_type canvas_item;
// Acabamento da tela: vinheta azulada nas bordas e um grão leve, desenhados por
// cima do jogo sem ler a tela. Ler a tela (hint_screen_texture) obriga a copiar o
// quadro inteiro e custava ~10 FPS na GPU integrada do notebook; o brilho e a
// cor do cenário já vêm das camadas aditivas e das luzes 2D.

uniform float vignette = 0.62;
uniform float grain = 0.05;
uniform vec3 edge_color = vec3(0.02, 0.03, 0.07);

void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.2, 1.0);
	float v = vignette * smoothstep(0.2, 0.8, length(d));
	float n = fract(sin(dot(UV * 731.7 + fract(TIME * 7.13), vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(mix(edge_color, vec3(n), grain), clamp(v + grain * 0.35, 0.0, 1.0));
}
