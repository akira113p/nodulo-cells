shader_type canvas_item;

// Post-processing cinematográfico estilo película 35mm (Spider-Man 2 / Sam Raimi)
// Otimizado para GPU integrada Intel UHD 620 sem cópia de buffer de tela.

uniform float vignette_intensity : hint_range(0.0, 1.0) = 0.55;
uniform float film_grain : hint_range(0.0, 0.2) = 0.04;
uniform vec3 tint_shadow : source_color = vec3(0.04, 0.03, 0.06);

void fragment() {
	vec2 center_uv = (UV - 0.5) * vec2(1.15, 1.0);
	float dist = length(center_uv);
	float vig = smoothstep(0.25, 0.85, dist) * vignette_intensity;

	// Grão procedural de filme dinâmico com o tempo
	float noise = fract(sin(dot(UV * 892.3 + fract(TIME * 9.77), vec2(12.9898, 78.233))) * 43758.5453);
	
	vec3 col = mix(tint_shadow, vec3(noise), film_grain * 0.4);
	COLOR = vec4(col, clamp(vig + (noise - 0.5) * film_grain, 0.0, 0.85));
}
