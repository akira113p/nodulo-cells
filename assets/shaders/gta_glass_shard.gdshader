shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Caco da vidraça da recepção: quase transparente de frente e espelhado de lado (Fresnel),
// refletindo a cidade à noite (céu azul escuro em cima, luzes quentes da rua embaixo), com a
// borda grossa e esverdeada do vidro (COLOR.r = 1 nas faces laterais), o brilho do fogo do CJ
// logo no estouro e uma faísca de vez em quando quando já está parado no chão.

instance uniform float fire = 0.0;
instance uniform float fade = 1.0;
instance uniform float glint = 0.0;
uniform vec3 tint : source_color = vec3(0.70, 0.86, 0.83);

void fragment() {
	float edge = COLOR.r;
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - facing, 2.5);
	vec3 world_ref = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	vec3 city = mix(vec3(0.16, 0.22, 0.38), vec3(0.95, 0.66, 0.34), smoothstep(0.25, -0.55, world_ref.y));
	ALBEDO = mix(tint * 0.10, vec3(0.34, 0.60, 0.52), edge);
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 1.0;
	// de frente para a câmera o caco vira um espelho e faísca (o clarão da janela atrás de nós)
	float mirror = pow(facing, 36.0);
	EMISSION = city * (0.4 + fres * 1.1)
		+ vec3(0.36, 0.66, 0.58) * edge * 0.7
		+ vec3(1.0, 0.52, 0.18) * fire * (0.55 + fres)
		+ vec3(1.0, 0.96, 0.88) * (mirror * 1.6 + glint * 1.8);
	ALPHA = clamp((0.3 + fres * 0.65 + edge * 0.7 + mirror * 0.5 + glint * 0.5) * fade, 0.0, 1.0);
}
