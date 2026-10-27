shader_type spatial;
render_mode depth_prepass_alpha, cull_back;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool has_texture = true;
uniform bool reveal_new = false;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec3 edge_color : source_color = vec3(0.18, 1.0, 0.55);
uniform float edge_width : hint_range(0.005, 0.2) = 0.055;

varying float model_height;

float hash21(vec2 value) {
	return fract(sin(dot(value, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	model_height = VERTEX.y;
}

void fragment() {
	vec4 sampled = has_texture ? texture(albedo_texture, UV) : vec4(1.0);
	vec4 base = sampled * albedo_color;
	float noise = hash21(floor(UV * 96.0)) * 0.16 - 0.08;
	float mask = clamp(model_height * 0.47 + 0.52 + noise, 0.0, 1.0);
	float signed_distance = reveal_new ? progress - mask : mask - progress;
	if (signed_distance < 0.0) {
		discard;
	}
	float edge = 1.0 - smoothstep(0.0, edge_width, signed_distance);
	ALBEDO = mix(base.rgb, edge_color, edge * 0.55);
	ROUGHNESS = 0.58;
	METALLIC = reveal_new ? 0.18 : 0.02;
	EMISSION = edge_color * edge * 3.5;
	ALPHA = base.a;
}
