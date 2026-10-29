shader_type canvas_item;
// Interior dos rasgos de realidade: a textura do outro universo, com a "cara" dele.
// O id da realidade vem na cor do vértice (r = id / 10), a opacidade no alfa.
// 1 soturno (Dead Cells) · 2 flash2d · 3 alien · 4 void · 5 dev · 6 minecraft · 7 gta · 8 ssf2

uniform float g_time = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	int r = int(COLOR.r * 10.0 + 0.5);
	float a = COLOR.a;
	vec4 tex = texture(TEXTURE, UV);
	vec3 c = tex.rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec2 sp = SCREEN_UV;
	if (r == 1) {
		c = floor(c * 7.0) / 7.0;
		c = mix(vec3(l), c, 0.8) * vec3(0.9, 0.97, 1.08);
		c += vec3(1.0, 0.45, 0.12) * smoothstep(0.7, 1.0, l) * 0.35;
		// brasas subindo
		vec2 g = floor(sp * vec2(160.0, 90.0) + vec2(0.0, g_time * 9.0));
		c += vec3(1.0, 0.5, 0.15) * step(0.992, hash12(g)) * 0.9;
	} else if (r == 2) {
		c = floor(c * 3.0 + 0.5) / 3.0;
		c = mix(vec3(dot(c, vec3(0.333))), c, 1.5);
	} else if (r == 3) {
		vec3 k = vec3(0.57735);
		float ca = cos(2.443 + sin(g_time) * 0.3);
		float sa = sin(2.443 + sin(g_time) * 0.3);
		c = c * ca + cross(k, c) * sa + k * dot(k, c) * (1.0 - ca);
		c = mix(c, 1.0 - c, 0.35) + vec3(0.1, 0.9, 0.8) * pow(1.0 - l, 4.0) * 0.3;
	} else if (r == 4) {
		vec2 g = fract(sp * vec2(48.0, 27.0) + vec2(g_time * 0.05, 0.0));
		float line = max(step(g.x, 0.05), step(g.y, 0.05));
		vec2 cell = floor(sp * vec2(48.0, 27.0));
		float chk = mod(cell.x + cell.y, 2.0);
		c = mix(vec3(0.02, 0.0, 0.03), vec3(1.0, 0.0, 1.0), line * 0.7);
		c = mix(c, vec3(0.6, 0.0, 0.6), chk * step(0.93, hash12(cell + floor(g_time * 2.0))) * 0.6);
	} else if (r == 5) {
		vec2 g = fract(sp * vec2(64.0, 36.0));
		float line = max(step(g.x, 0.04), step(g.y, 0.04));
		float scanl = smoothstep(0.02, 0.0, abs(fract(sp.y - g_time * 0.25) - 0.5));
		c = mix(vec3(l * 0.25), vec3(0.0, 1.0, 0.45), line * 0.5 + scanl * 0.6);
	} else if (r == 7) {
		c += (hash12(FRAGCOORD.xy + floor(g_time * 24.0)) - 0.5) * 0.08;
	}
	COLOR = vec4(c, a * tex.a);
}
