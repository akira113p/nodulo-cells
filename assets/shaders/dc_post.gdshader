shader_type canvas_item;
// Acabamento da tela: vinheta azulada nas bordas e um grão leve, desenhados por
// cima do jogo sem ler a tela. Uma amostragem do quadro obrigaria uma copia
// inteira e custava ~10 FPS na GPU integrada do notebook; o brilho e a
// cor do cenário já vêm das camadas aditivas e das luzes 2D.

uniform float vignette = 0.62;
uniform float grain = 0.05;
uniform vec3 edge_color = vec3(0.02, 0.03, 0.07);
// Pulso curto usado apenas na troca de fase do Gerente. Continua sendo um
// overlay matematico: nao cria copia da tela em GPUs integradas.
uniform float boss_burst : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.2, 1.0);
	float v = vignette * smoothstep(0.2, 0.8, length(d));
	float n = fract(sin(dot(UV * 731.7 + fract(TIME * 7.13), vec2(12.9898, 78.233))) * 43758.5453);
	float burst_ring = smoothstep(0.62, 0.28, abs(length(d) - (0.18 + (1.0 - boss_burst) * 0.55)));
	vec3 base = mix(edge_color, vec3(n), grain);
	base = mix(base, vec3(1.0, 0.34, 0.08), boss_burst * (0.12 + burst_ring * 0.48));
	float alpha = v + grain * 0.35 + boss_burst * (0.035 + burst_ring * 0.16);
	COLOR = vec4(base, clamp(alpha, 0.0, 1.0));
}
