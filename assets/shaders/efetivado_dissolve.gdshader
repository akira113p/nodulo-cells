shader_type spatial;
render_mode cull_disabled;

// Roupa da cena final. As duas roupas (estagiário e efetivado) usam a mesma
// máscara de ruído presa ao corpo: onde a camisa branca some com borda
// incandescente, o terno escuro aparece com borda verde.

uniform vec3 albedo : source_color = vec3(1.0);
uniform float roughness = 0.6;
uniform float metallic = 0.0;
uniform vec3 emission : source_color = vec3(0.0);
uniform float emission_energy = 0.0;

uniform bool is_new = false;
uniform float threshold = -1.0;
uniform vec3 edge_color : source_color = vec3(1.0, 0.7, 0.28);
uniform float edge_boost = 0.0;
uniform vec3 root_origin = vec3(0.0);
uniform float root_yaw = 0.0;

// Pano (sobretudo): balança com o vento e a caminhada.
uniform float flutter = 0.0;
uniform float cloth_top = 0.43;
uniform float cloth_len = 0.86;
uniform vec3 wind_local = vec3(0.0);
uniform float anim_time = 0.0;
uniform float walk_phase = 0.0;
uniform float walk_amt = 0.0;

varying vec3 rp;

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

// Valores baixos trocam primeiro: de baixo para cima e de trás para a frente.
float outfit_mask(vec3 p) {
	float n = 0.65 * vnoise3(p * 7.0) + 0.35 * vnoise3(p * 15.0 + vec3(3.1, 0.0, 0.0));
	float h = clamp(p.y / 1.9, 0.0, 1.0);
	float back = clamp(0.5 - p.z * 1.5, 0.0, 1.0);
	return 0.5 * n + 0.35 * (1.0 - h) + 0.15 * back;
}

void vertex() {
	if (flutter > 0.0) {
		float d = clamp((cloth_top - VERTEX.y) / cloth_len, 0.0, 1.0);
		float k = pow(d, 1.5);
		float ang = atan(VERTEX.x, VERTEX.z);
		float flut = sin(anim_time * 7.0 + ang * 3.0 + d * 5.0) * 0.5 + sin(anim_time * 13.7 + ang * 5.0) * 0.3;
		float wm = length(wind_local.xz);
		VERTEX.xz *= 1.0 + (0.08 + walk_amt * 0.12) * k;
		float push = 0.55 * k * flutter;
		VERTEX.x += wind_local.x * push + flut * 0.056 * wm * k + sin(walk_phase) * 0.06 * walk_amt * sign(VERTEX.x + 1e-6) * k;
		VERTEX.z += wind_local.z * push + flut * 0.03 * wm * k - walk_amt * 0.05 * k * max(0.0, cos(ang));
		VERTEX.y += (abs(wind_local.x) + abs(wind_local.z)) * push * 0.35 + flut * 0.015 * wm * k;
	}
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - root_origin;
	float c = cos(-root_yaw);
	float s = sin(-root_yaw);
	rp = vec3(c * w.x + s * w.z, w.y, -s * w.x + c * w.z);
}

void fragment() {
	float d = outfit_mask(rp) - threshold;
	if (is_new) {
		if (d >= 0.0) discard;
	} else {
		if (d < 0.0) discard;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float edge = 1.0 - smoothstep(0.0, 0.05, abs(d));
	ALBEDO = albedo;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	EMISSION = emission * emission_energy + edge_color * edge * edge_boost;
}
