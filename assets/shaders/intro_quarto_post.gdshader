shader_type canvas_item;

// Acabamento de cinema da abertura: médios âmbar e sombras levemente azuladas (o quarto à
// noite com a lâmpada incandescente), curva em S suave, vinheta, grão de filme animado, as
// barras de cinema (2,35:1) entrando quando a cena começa e o escurecimento das passagens.

uniform float fade = 0.0;
uniform float letterbox = 0.0;
uniform float grain = 0.045;
uniform float vignette = 0.5;
uniform float warm = 1.0;
uniform float time_s = 0.0;
uniform vec2 view_size = vec2(1280.0, 720.0);

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 graded = c * mix(vec3(0.9, 0.95, 1.1), vec3(1.07, 0.99, 0.86), smoothstep(0.03, 0.45, l));
	c = mix(c, graded, warm);
	vec3 s = clamp(c, 0.0, 1.0);
	c = mix(c, s * s * (3.0 - 2.0 * s), 0.22);
	vec2 d = UV - 0.5;
	d.x *= view_size.x / view_size.y * 0.72;
	c *= 1.0 - vignette * smoothstep(0.28, 0.9, length(d));
	float g = hash(floor(UV * view_size * 0.5) + floor(time_s * 24.0) * 13.0) - 0.5;
	c += g * grain * (0.3 + 0.7 * (1.0 - clamp(l * 1.5, 0.0, 1.0)));
	float bar = (1.0 - (view_size.x / 2.35) / view_size.y) * 0.5 * letterbox;
	float inside = step(bar, UV.y) * step(UV.y, 1.0 - bar);
	c *= inside;
	c = mix(c, vec3(0.0), clamp(fade, 0.0, 1.0));
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
