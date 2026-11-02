shader_type canvas_item;
// Mapa de gradiente de três cores (escuro, médio, claro) por cima do que o nó desenha, com força de 0 a 1. O elevador usa na viagem para a cabine e o
// poço terem a mesma paleta (violeta, magenta e ciano) da instabilidade da realidade, sem repintar a arte original por completo.
uniform float forca = 0.0;
uniform vec3 escuro : source_color = vec3(0.08, 0.04, 0.2);
uniform vec3 medio : source_color = vec3(0.88, 0.15, 0.56);
uniform vec3 claro : source_color = vec3(0.48, 0.94, 1.0);

void fragment() {
	float l = clamp(dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)) * 1.3, 0.0, 1.0);
	vec3 g = l < 0.5 ? mix(escuro, medio, l * 2.0) : mix(medio, claro, l * 2.0 - 1.0);
	COLOR.rgb = mix(COLOR.rgb, g, forca);
}
