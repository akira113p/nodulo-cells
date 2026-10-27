shader_type spatial;

// Cordas (as linhas do Arquivo Central): fibras torcidas escuras, como raízes,
// que acendem em verde a partir de um ponto, esfriam depois de alguns segundos,
// balançam devagar e podem levar tracinhos de energia correndo por dentro.
//
// UV.x = 0..1 ao longo da corda, UV.y = volta em torno dela.
// UV2.x = segundo do roteiro em que a corda acende, UV2.y = comprimento (m).
// COLOR = (balanço em m, modo de fixação, semente, chance de pulso).
// Modo: 0 = pendurada pela ponta de cima, 1 = presa nas duas pontas, 2 = presa no começo.

uniform float time = 0.0;
uniform vec3 dead : source_color = vec3(0.075, 0.065, 0.055);
uniform vec3 lit_color : source_color = vec3(0.36, 1.0, 0.48);
// fração da corda que a luz percorre por segundo
uniform float speed = 0.35;
uniform float glow = 1.0;
uniform float stripe = 0.55;
// >= 0 troca o tempo do UV2 (cordas dinâmicas que seguem a mão)
uniform float lit_override = -1.0;
// ponto (0..1) de onde a luz se espalha para os dois lados
uniform float lit_origin = 0.0;
// segundos em brilho total, segundos para esfriar e o brilho que sobra
uniform float hold = 100000.0;
uniform float decay = 3.0;
uniform float cool = 0.18;
uniform float pulse_amount = 0.0;
uniform float sway = 1.0;
uniform vec3 sheen_color : source_color = vec3(0.22, 0.42, 0.42);

varying float lit_at;
varying float len_m;
varying vec4 rope;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	lit_at = lit_override >= 0.0 ? lit_override : UV2.x;
	len_m = max(UV2.y, 0.01);
	rope = COLOR;
	float amp = COLOR.r * sway;
	if (amp > 0.0) {
		float shape = COLOR.g < 0.5 ? 1.0 - UV.x : (COLOR.g < 1.5 ? sin(UV.x * PI) : UV.x);
		float ph = COLOR.b * 40.0;
		VERTEX.x += sin(time * 0.55 + ph + VERTEX.y * 0.15) * amp * shape;
		VERTEX.z += cos(time * 0.47 + ph * 1.3 + VERTEX.y * 0.12) * amp * shape * 0.8;
		VERTEX.y += sin(time * 0.4 + ph * 0.7) * amp * shape * 0.3;
	}
}

void fragment() {
	float x_m = UV.x * len_m;
	float around = UV.y * 6.2831853;
	// fibras torcidas em hélice e grão de casca
	float fiber = 0.5 + 0.5 * sin(x_m * 9.0 + around * 3.0);
	float grain = hash21(vec2(floor(x_m * 30.0), floor(UV.y * 16.0)));
	vec3 base = dead * (0.85 + 0.25 * fiber) * (0.85 + 0.3 * grain);

	// a luz se espalha a partir de lit_origin e cada trecho esfria depois de hold s
	float since = time - lit_at;
	float d_m = abs(UV.x - lit_origin) * len_m;
	float rate = max(speed * len_m, 0.001);
	float front = since * rate;
	float lit = since > 0.0 ? 1.0 - smoothstep(front - 0.35, front, d_m) : 0.0;
	float head = since > 0.0 ? lit * (1.0 - smoothstep(0.0, 0.45, front - d_m)) : 0.0;
	float age = since - d_m / rate;
	float heat = mix(1.0, cool, smoothstep(hold, hold + decay, age));
	// energia por dentro: o miolo brilha mais que as bordas, com veios que correm
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float core = 0.3 + 0.7 * pow(facing, 1.3);
	float n1 = 0.5 + 0.5 * sin(x_m * 3.1 - time * 7.0 + sin(x_m * 1.3 + around) * 2.0);
	float n2 = 0.5 + 0.5 * sin(x_m * 7.3 - time * 11.0 + around * 1.5);
	float veins = pow(n1 * n2, 1.6);
	float sparkle = pow(0.5 + 0.5 * sin(x_m * 23.0 - time * 14.0 + around * 2.0), 8.0);
	float energy = lit * heat * core * ((1.0 - stripe) * 0.6 + stripe * (0.35 + 1.2 * veins) + sparkle * 0.6) + head * 1.5 * heat * core;

	// tracinhos de luz correndo pelas cordas apagadas (quando as linhas despertam)
	float pul = 0.0;
	if (pulse_amount > 0.0 && rope.a > 0.0) {
		float s1 = fract(x_m * 0.09 - time * 0.45 + rope.b * 37.0);
		float s2 = fract(x_m * 0.05 - time * 0.3 + rope.b * 91.0);
		pul = (smoothstep(0.0, 0.015, s1) * (1.0 - smoothstep(0.015, 0.06, s1)) + 0.7 * smoothstep(0.0, 0.01, s2) * (1.0 - smoothstep(0.01, 0.04, s2)));
		pul *= pulse_amount * rope.a;
	}

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float hot = clamp(lit * heat, 0.0, 1.0);
	ALBEDO = mix(base, vec3(0.0), hot);
	ROUGHNESS = 0.78 - fiber * 0.12;
	METALLIC = 0.08;
	SPECULAR = 0.45;
	EMISSION = lit_color * glow * (energy + pul * 2.5) * 1.8 + sheen_color * fres * 0.12 * (1.0 - hot);
}
