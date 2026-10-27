shader_type spatial;
render_mode unshaded, cull_front, fog_disabled;

// Fundo da cena final: cúpula em volta da câmera com degradê (topo, horizonte,
// chão), nuvens de nebulosa em duas cores e um brilho numa direção. O
// horizonte usa a cor da névoa, para os objetos sumirem nele sem emenda.
uniform vec3 top_color : source_color = vec3(0.02, 0.05, 0.06);
uniform vec3 horizon_color : source_color = vec3(0.1, 0.22, 0.23);
uniform vec3 bottom_color : source_color = vec3(0.01, 0.02, 0.02);
uniform vec3 cloud_a : source_color = vec3(0.15, 0.3, 0.32);
uniform vec3 cloud_b : source_color = vec3(0.2, 0.15, 0.35);
uniform float cloud_amount = 0.0;
uniform vec3 glow_dir = vec3(0.0, 0.2, 1.0);
uniform vec3 glow_color : source_color = vec3(0.0);
uniform float glow_amount = 0.0;
uniform float time = 0.0;

varying vec3 dir;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float x00 = mix(hash13(i + vec3(0, 0, 0)), hash13(i + vec3(1, 0, 0)), u.x);
	float x10 = mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), u.x);
	float x01 = mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), u.x);
	float x11 = mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), u.x);
	return mix(mix(x00, x10, u.y), mix(x01, x11, u.y), u.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise3(p);
		p = p * 2.07 + vec3(1.7, 9.2, 4.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(dir);
	float h = d.y;
	vec3 c = h > 0.0 ? mix(horizon_color, top_color, smoothstep(0.0, 0.75, h)) : mix(horizon_color, bottom_color, smoothstep(0.0, -0.5, h));
	if (cloud_amount > 0.0) {
		float n = fbm(d * 2.6 + vec3(time * 0.012, 0.0, time * 0.008));
		float n2 = fbm(d * 5.5 - vec3(time * 0.015, 3.0, 0.0));
		c = mix(c, cloud_a, smoothstep(0.42, 0.8, n) * cloud_amount);
		c = mix(c, cloud_b, smoothstep(0.55, 0.88, n2) * cloud_amount * 0.8);
	}
	float g = pow(max(dot(d, normalize(glow_dir)), 0.0), 5.0);
	c += glow_color * g * glow_amount;
	ALBEDO = c;
}
