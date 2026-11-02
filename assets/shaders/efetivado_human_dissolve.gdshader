shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Troca de roupa do estagiário 3D: a roupa antiga some e a nova aparece pela mesma frente,
// que sobe das pernas à cabeça presa ao corpo (posição já deformada pelo esqueleto),
// com uma borda verde-dourada no lugar do corte.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_tex = true;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool has_normal_tex = false;
uniform float roughness = 0.82;
uniform float specular = 0.4;
// 0 = frente abaixo dos pés, 1 = acima da cabeça
uniform float threshold = -0.2;
// false: roupa antiga (some abaixo da frente); true: roupa nova (só existe abaixo da frente)
uniform bool reveal = false;
uniform float body_height = 1.8;
uniform float edge_boost = 0.0;
uniform vec3 edge_color : source_color = vec3(0.55, 1.0, 0.62);
uniform vec3 edge_hot : source_color = vec3(1.0, 0.86, 0.45);

varying vec3 local_pos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float n = noise(local_pos * 13.0) * 0.65 + noise(local_pos * 41.0) * 0.35;
	// frente de baixo para cima, um pouco adiantada na frente do corpo (o vento vem de frente)
	float h = clamp(local_pos.y / body_height, 0.0, 1.0) - local_pos.z * 0.12;
	float d = h + (n - 0.5) * 0.16 - threshold;
	if (reveal) {
		if (d > 0.0) {
			discard;
		}
	} else if (d < 0.0) {
		discard;
	}
	vec4 c = has_albedo_tex ? texture(albedo_tex, UV) : vec4(1.0);
	ALBEDO = c.rgb * albedo_color.rgb;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	if (has_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
	float e = 1.0 - smoothstep(0.0, 0.04, abs(d));
	float hot = 1.0 - smoothstep(0.0, 0.012, abs(d));
	EMISSION = (edge_color * e + edge_hot * hot * 1.5) * edge_boost;
}
