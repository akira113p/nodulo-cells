shader_type canvas_item;

// Pós-processamento da cena final sobre o quadro 3D inteiro: correção de cor
// do plano (tinta, base, saturação, contraste), tempestade de poeira em camadas
// que o vento arrasta, faixas de areia, aberração cromática, desfoque, vinheta,
// granulação, clarão colorido e fade para o preto. Na chegada vinda do 2D: os pixels
// grandes do jogo 2D que vão sumindo (o mundo ganha resolução), o borrão radial da câmera
// voando para dentro da sala e a aberração cromática do choque.

uniform float time = 0.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 lift = vec3(0.0);
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform float vignette = 0.4;
uniform float grain = 0.045;
uniform float aberration = 0.0015;
uniform float blur = 0.0;
uniform float flash = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.97, 0.9);
uniform float fade = 0.0;
// tempestade de poeira (corredor dourado)
uniform float dust = 0.0;
uniform vec2 wind = vec2(-0.6, 0.0);
uniform vec3 dust_color : source_color = vec3(0.86, 0.72, 0.52);
uniform float streaks = 0.0;
// chegada vinda do 2D
uniform float pixelate = 0.0;
uniform float pixel_size = 2.0;
uniform float speed_blur = 0.0;
uniform vec2 blur_center = vec2(0.5, 0.5);
uniform float shock = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	if (pixelate > 0.001) {
		// o tamanho do pixel da arte 2D (o fundo vivo era 640x360) e ele encolhendo até 1
		vec2 res = 1.0 / TEXTURE_PIXEL_SIZE;
		float px = max(1.0, floor(mix(1.0, pixel_size, pixelate) + 0.5));
		uv = (floor(uv * res / px) + 0.5) * px / res;
	}
	vec2 to_c = blur_center - uv;
	vec2 ab = (UV - 0.5) * aberration + (UV - blur_center) * shock * 0.035;
	vec3 c = vec3(texture(TEXTURE, uv + ab).r, texture(TEXTURE, uv).g, texture(TEXTURE, uv - ab).b);
	if (speed_blur > 0.001) {
		// a câmera voando para dentro: rastro radial a partir do ponto de fuga
		vec3 acc = c;
		for (int i = 1; i < 9; i++) {
			acc += texture(TEXTURE, uv + to_c * speed_blur * 0.09 * float(i) / 8.0).rgb;
		}
		c = acc / 9.0;
	}
	if (blur > 0.0) {
		float b = blur * 0.006;
		c += texture(TEXTURE, UV + vec2(b, 0.0)).rgb + texture(TEXTURE, UV - vec2(b, 0.0)).rgb;
		c += texture(TEXTURE, UV + vec2(0.0, b)).rgb + texture(TEXTURE, UV - vec2(0.0, b)).rgb;
		c /= 5.0;
	}

	if (dust > 0.001) {
		vec2 p = UV * vec2(16.0 / 9.0, 1.0);
		float big = fbm(p * 2.2 - wind * time * 0.22 + vec2(0.0, sin(time * 0.31) * 0.08));
		float fine = fbm(p * 6.5 - wind * time * 0.75 + vec2(4.0, 1.0));
		float d = smoothstep(0.38, 0.86, big) * 0.75 + smoothstep(0.5, 0.92, fine) * 0.35;
		vec2 wdir = length(wind) > 0.001 ? normalize(wind) : vec2(1.0, 0.0);
		vec2 q = vec2(dot(p, wdir), dot(p, vec2(-wdir.y, wdir.x)));
		float st = fbm(vec2(q.x * 1.2 - time * length(wind) * 1.6, q.y * 16.0));
		d += smoothstep(0.55, 0.9, st) * streaks;
		c = mix(c, dust_color, clamp(d * dust, 0.0, 0.9));
	}

	c = c * tint + lift;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	float v = smoothstep(0.95, 0.25, length(UV - 0.5) * 1.15);
	c *= mix(1.0 - vignette, 1.0, v);
	c += (hash(UV * 800.0 + fract(time * 7.0) * 37.0) - 0.5) * grain;
	c = mix(c, flash_color, clamp(flash, 0.0, 1.0));
	c *= 1.0 - clamp(fade, 0.0, 1.0);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
