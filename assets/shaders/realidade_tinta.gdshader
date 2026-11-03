shader_type canvas_item;
// A lavagem de tinta da instabilidade da realidade (realidade.gd põe este material nas camadas do mundo enquanto há evento e o tira depois).
// Uma mancha de tinta nasce na origem do evento e some no fim: dentro dela a cena é repintada por um mapa de gradiente (a luminosidade vira a
// rampa de 3 cores do evento). As pingadas que desciam pelas paredes foram tiradas a pedido do usuário (poluíam a cena).
uniform vec4 ev_a[2];  // x: origem (x do mundo), y: segundos desde o começo (em quadros de 12 por s), z: velocidade da frente (px/s), w: duração (0 = sem evento)
uniform vec4 ev_b[2];  // x: força, y: semente, z: y da origem
uniform vec4 pal[6];   // rampa de 3 cores por evento: escuro, médio, claro
uniform float atraso = 0.0;  // quanto esta camada demora a ser alcançada depois da frente
uniform float topo = 0.0;
uniform float chao = 640.0;

varying vec2 mundo;

float h(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

vec3 rampa(vec3 a, vec3 b, vec3 c, float l) {
	return l < 0.5 ? mix(a, b, l * 2.0) : mix(b, c, l * 2.0 - 1.0);
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec3 cena = COLOR.rgb;
	for (int i = 0; i < 2; i++) {
		vec4 a = ev_a[i];
		vec4 b = ev_b[i];
		if (a.w <= 0.0) {
			continue;
		}
		float col = floor(mundo.x / 8.0);
		float desde = a.y - (abs((col + 0.5) * 8.0 - a.x) / a.z + atraso);
		if (desde <= 0.0) {
			continue;
		}
		float sorte = h(col * 0.731 + b.y);
		float resta = a.w - a.y;
		float dentro = smoothstep(190.0, 60.0, distance(mundo, vec2(a.x, b.z))) * smoothstep(0.0, 0.35, desde) * smoothstep(0.0, 0.8, resta);
		float lum = dot(cena, vec3(0.299, 0.587, 0.114));
		// o gradiente varia pela cena (violeta no escuro, magenta no meio, ciano no claro e nas bordas), com variação por coluna (pincelada)
		float grad = clamp(lum * 0.9 + 0.3 * sin(mundo.x * 0.0032 + b.y * 0.2) + 0.22 * (mundo.y - topo) / (chao - topo) + (sorte - 0.5) * 0.2 - 0.12, 0.0, 1.0);
		vec3 lavado = rampa(pal[i * 3].rgb, pal[i * 3 + 1].rgb, pal[i * 3 + 2].rgb, grad);
		cena = mix(cena, lavado, b.x * 0.75 * dentro);
	}
	COLOR.rgb = cena;
}
