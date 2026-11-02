shader_type canvas_item;
// A lavagem de tinta da instabilidade da realidade (realidade.gd põe este material nas camadas do mundo enquanto há evento e o tira depois).
// Depois que a frente de um evento alcança uma coluna de 8 px, dela cai uma pingada de tinta do teto ao chão (cada coluna com a sua velocidade,
// ponta fina); tudo acima da ponta é repintado por um mapa de gradiente (a luminosidade da cena vira a rampa de 3 cores do evento), com uma
// veia clara na ponta, como o plano das silhuetas do Imageworks. No fim do evento as pingadas sobem e a cena volta ao que era.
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
		float ponta = abs(fract(mundo.x / 8.0) - 0.5) * 2.0 * 18.0;
		float resta = a.w - a.y;
		// só parte das colunas pinga, e cada pingada desce até um limite (não cobre a cena inteira); em volta da origem há uma mancha mais cheia
		float pinga = step(0.4, h(col * 1.913 + b.y));
		float alcance = mix(130.0, 480.0, h(col * 0.377 + b.y * 1.7));
		float frente = min(desde * mix(240.0, 820.0, sorte), alcance) + topo - ponta;
		frente = mix(topo - 12.0, frente, smoothstep(0.0, 1.0, resta));
		float mancha = smoothstep(190.0, 60.0, distance(mundo, vec2(a.x, b.z))) * smoothstep(0.0, 0.35, desde) * smoothstep(0.0, 0.8, resta);
		float dentro = max(step(mundo.y, frente) * pinga, mancha);
		float veia = smoothstep(26.0, 0.0, frente - mundo.y) * dentro * pinga;
		float lum = dot(cena, vec3(0.299, 0.587, 0.114));
		// o gradiente varia pela cena (violeta no escuro, magenta no meio, ciano no claro e nas bordas), com variação por coluna (pincelada)
		float grad = clamp(lum * 0.9 + 0.3 * sin(mundo.x * 0.0032 + b.y * 0.2) + 0.22 * (mundo.y - topo) / (chao - topo) + (sorte - 0.5) * 0.2 - 0.12, 0.0, 1.0);
		vec3 lavado = rampa(pal[i * 3].rgb, pal[i * 3 + 1].rgb, pal[i * 3 + 2].rgb, grad);
		lavado = mix(lavado, vec3(1.0), veia * 0.6);
		cena = mix(cena, lavado, b.x * 0.75 * dentro);
	}
	COLOR.rgb = cena;
}
