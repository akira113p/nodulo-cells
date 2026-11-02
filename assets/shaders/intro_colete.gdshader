shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Colete acolchoado cinza do estagiário (gerado a partir da camisa: só o tronco, sem mangas,
// afastado do corpo). Os gomos horizontais costurados seguem a posição de repouso da malha
// (UV2 = x, y em repouso; COLOR.r = profundidade), então ficam presos ao corpo quando ele anda.
// slide 0..1: ele tira o colete e o tecido escorrega pelos ombros e braços para trás.

uniform vec3 color : source_color = vec3(0.44, 0.45, 0.47);
uniform float channel = 0.058;
uniform float slide = 0.0;
uniform float puff = 0.0025;

varying vec2 rest;
varying float front;

void vertex() {
	rest = UV2;
	front = COLOR.r;
	// sai pelas costas: os ombros escorregam para trás e o tecido desce pelos braços
	float top = smoothstep(1.05, 1.42, UV2.y);
	float s = slide * slide;
	VERTEX += vec3(0.0, -0.16 * slide * (0.3 + top), -0.42 * s * (0.4 + top));
}

void fragment() {
	float p = fract(rest.y / channel);
	float bump = sin(p * PI);
	float seam = smoothstep(0.0, 0.09, p) * smoothstep(1.0, 0.91, p);
	// zíper na frente, no meio do peito
	float zip = (1.0 - smoothstep(0.004, 0.009, abs(rest.x))) * step(0.5, front);
	vec3 col = color * (0.9 + 0.1 * bump) * mix(0.86, 1.0, seam);
	col = mix(col, vec3(0.06, 0.06, 0.07), zip);
	ALBEDO = col;
	ROUGHNESS = mix(0.5, 0.36, bump);
	SPECULAR = 0.55;
	// relevo do gomo por derivadas (Mikkelsen), em qualquer orientação da malha
	float h = (bump * 0.85 + seam * 0.15) * puff;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhdx = dFdx(h);
	float dhdy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhdx * r1 + dhdy * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
}
