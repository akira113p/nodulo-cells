shader_type canvas_item;
// Junta a cena 3D do CJ (SubViewport transparente) ao escritório 2D.
// A textura do viewport sai pré-multiplicada: superfícies opacas têm alfa 1, a fumaça do
// GTA (mistura comum) vem com cor * alfa e as chamas do GTA (mistura aditiva, como no
// effects.fxp) somam cor sem alfa. Por isso a composição é pré-multiplicada: a luz das
// chamas se soma ao escritório em vez de sumir. O ar quente distorce o fundo nas bordas
// semitransparentes do fogo.
render_mode unshaded, blend_premul_alpha;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float distortion_strength : hint_range(0.0, 0.01) = 0.0022;
// salto pela janela: fora do vão (x0, y0, x1, y1 em UV de tela) o CJ não aparece
uniform float clip_on = 0.0;
uniform vec4 clip_rect = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	vec4 foreground = texture(TEXTURE, UV);
	if (clip_on > 0.5) {
		vec2 s = SCREEN_UV;
		if (s.x < clip_rect.x || s.x > clip_rect.z || s.y < clip_rect.y || s.y > clip_rect.w) {
			foreground = vec4(0.0);
		} else {
			// do lado de fora, atrás do vidro: um pouco mais escuro e azulado
			foreground.rgb *= vec3(0.78, 0.84, 1.0);
		}
	}
	float translucent = smoothstep(0.015, 0.16, foreground.a) * (1.0 - smoothstep(0.28, 0.72, foreground.a));
	float wave = sin(UV.y * 67.0 + TIME * 13.0) * cos(UV.x * 43.0 - TIME * 8.0);
	vec2 offset = vec2(wave, abs(wave) * 0.38) * distortion_strength * translucent;
	vec3 warped_office = textureLod(screen_texture, SCREEN_UV + offset, 0.0).rgb;
	float haze_alpha = translucent * (1.0 - foreground.a) * 0.22;
	COLOR = vec4(foreground.rgb + warped_office * haze_alpha, clamp(foreground.a + haze_alpha, 0.0, 1.0));
}
