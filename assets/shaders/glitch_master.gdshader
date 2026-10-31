shader_type canvas_item;
render_mode unshaded;
// Pós-processamento mestre dos glitches (um passe só, com early-out por uniform). Lê a tela
// (BackBufferCopy) e aplica, em ordem: warps de UV (CRT, onda, VHS, espelho, tearing, pixelate,
// shockwave), RGB split, quadro congelado/datamosh, blocos de compressão, mistura de realidades
// por região, grade de cor da realidade, inversão local, brilho, flash local, scanlines, ruído,
// vinheta e letterbox. Ligado só quando há efeito de tela ativo (GPU integrada).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D hist_tex : filter_nearest, repeat_disable;
uniform float g_time = 0.0;
uniform float g_seed = 0.0;
uniform float aspect = 1.7778;

uniform float rgb_px = 0.0;
uniform vec2 rgb_dir = vec2(1.0, 0.0);
uniform float rgb_radial = 0.0;
uniform vec2 rgb_center = vec2(0.5, 0.5);
uniform float rgb_jitter = 0.0;

uniform float tear_amp = 0.0;
uniform float tear_bands = 24.0;
uniform float tear_prob = 0.0;
uniform float tear_rate = 12.0;

uniform float block_prob = 0.0;
uniform float block_px = 32.0;
uniform float block_swap = 0.0;

uniform float pixel_px = 1.0;
uniform vec4 pixel_rect = vec4(0.0, 0.0, 1.0, 1.0);

uniform float wave_amp = 0.0;
uniform float wave_freq = 40.0;
uniform float crt = 0.0;
uniform float vhs = 0.0;
uniform float vhs_y = 0.5;
uniform float vhs_h = 0.06;
uniform float mirror_amt = 0.0;
uniform vec2 mirror_band = vec2(0.5, 0.1);
uniform float radial_blur = 0.0;
uniform vec2 radial_center = vec2(0.5, 0.5);

uniform vec4 shock = vec4(0.5, 0.5, 0.0, 0.0);
uniform vec2 shock_w = vec2(0.06, 0.0);

uniform float sort_amt = 0.0;
uniform float sort_steps = 24.0;
uniform vec2 sort_band = vec2(0.25, 0.9);
uniform float hist_mix = 0.0;
uniform float mosh_prob = 0.0;
uniform vec2 mosh_mv = vec2(0.0, 0.0);

uniform int mix_shape = 0;
uniform float mix_amt = 0.0;
uniform vec4 mix_a = vec4(0.5, 0.0, 0.1, 0.0);
uniform vec4 mix_pts0 = vec4(0.2, 0.3, 0.7, 0.6);
uniform vec4 mix_pts1 = vec4(0.5, 0.8, 0.85, 0.2);
uniform ivec4 mix_real = ivec4(1, 2, 3, 0);

uniform int lut_reality = 0;
uniform float lut_mix = 0.0;

uniform float invert_amt = 0.0;
uniform vec3 invert_circle = vec3(0.5, 0.5, 0.15);
uniform float bloom = 0.0;
uniform float flash_a = 0.0;
uniform vec3 flash_circle = vec3(0.5, 0.5, 0.18);
uniform float cinza = 0.0;
uniform float scan = 0.0;
uniform float noise_a = 0.0;
uniform float vig = 0.0;
uniform float letterbox = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 stylize(int r, vec3 c, vec2 uv, vec2 px) {
	if (r == 1) {
		// soturno (bioma do Dead Cells): sombras petróleo, luzes em brasa, posterizado, vinheta funda
		float l = lum(c);
		c = floor(c * 5.0) / 5.0;
		c = mix(vec3(l), c, 0.5);
		c = mix(vec3(0.02, 0.16, 0.2) * (0.4 + l), vec3(1.0, 0.55, 0.2) * (0.3 + l), smoothstep(0.25, 0.75, l)) * 0.6 + c * 0.55;
		float v = length(uv - 0.5);
		return c * (1.0 - 1.4 * v * v);
	} else if (r == 2) {
		// flash2d (Smash Flash): 3 bandas, saturado, contorno preto
		float e = 0.0;
		float l0 = lum(texture(screen_tex, uv).rgb);
		e += abs(lum(texture(screen_tex, uv + vec2(px.x, 0.0)).rgb) - l0);
		e += abs(lum(texture(screen_tex, uv + vec2(0.0, px.y)).rgb) - l0);
		vec3 q = floor(c * 4.0 + 0.5) / 4.0;
		q = mix(vec3(dot(q, vec3(0.333))), q, 1.25) * 0.92;
		return mix(q, vec3(0.02), smoothstep(0.1, 0.25, e));
	} else if (r == 3) {
		// alien: matiz +140°, luminância meio invertida, borda neon nas sombras
		vec3 k = vec3(0.57735);
		float ca = cos(2.443);
		float sa = sin(2.443);
		c = c * ca + cross(k, c) * sa + k * dot(k, c) * (1.0 - ca);
		float l = lum(c);
		c = mix(c, 1.0 - c, 0.35);
		return c + vec3(0.1, 0.9, 0.8) * pow(1.0 - clamp(l, 0.0, 1.0), 4.0) * 0.3;
	} else if (r == 4) {
		// void: preto, grade magenta
		vec2 g = fract(uv * vec2(aspect, 1.0) * 18.0);
		float line = step(g.x, 0.04) + step(g.y, 0.04);
		return mix(vec3(0.01), vec3(1.0, 0.0, 1.0), clamp(line, 0.0, 1.0) * 0.6) + c * 0.08;
	} else if (r == 6) {
		// minecraft: blocos de 6 px, saturado, um verde de grama
		vec2 cell = floor(uv / (px * 6.0)) * (px * 6.0) + px * 3.0;
		vec3 b = texture(screen_tex, cell).rgb;
		b = floor(b * 6.0 + 0.5) / 6.0;
		return mix(vec3(lum(b)), b, 1.3) * vec3(0.95, 1.08, 0.9);
	} else if (r == 7) {
		// gta: tarde quente de filme, grão e vinheta
		float l = lum(c);
		vec3 warm = vec3(l * 1.12, l * 0.95, l * 0.72) + vec3(0.06, 0.03, 0.0);
		float v = length(uv - 0.5);
		return mix(c, warm, 0.75) * (1.0 - 1.1 * v * v) + (hash12(uv * 731.0 + g_time) - 0.5) * 0.06;
	} else if (r == 5) {
		// dev: cinza com bordas verdes
		float l0 = lum(texture(screen_tex, uv).rgb);
		float e = abs(lum(texture(screen_tex, uv + vec2(px.x, 0.0)).rgb) - l0) + abs(lum(texture(screen_tex, uv + vec2(0.0, px.y)).rgb) - l0);
		return mix(vec3(lum(c) * 0.35), vec3(0.0, 1.0, 0.4), smoothstep(0.05, 0.2, e));
	}
	return c;
}

// pesos das realidades B, C e D da mistura (A = o resto)
vec3 mix_weights(vec2 uv, float fy) {
	if (mix_shape == 0 || mix_amt <= 0.0) {
		return vec3(0.0);
	}
	vec2 a = uv * vec2(aspect, 1.0);
	float teeth = (hash12(floor(uv * vec2(80.0, 45.0)) + floor(g_time * 12.0)) - 0.5) * 0.012;
	vec3 w = vec3(0.0);
	if (mix_shape == 1) {
		// faixa vertical: centro x, largura
		w.x = step(abs(uv.x - mix_a.x + teeth), mix_a.z * 0.5);
	} else if (mix_shape == 2) {
		w.x = step(abs(uv.y - mix_a.x + teeth), mix_a.z * 0.5);
	} else if (mix_shape == 3) {
		w.x = step(uv.x + (1.0 - uv.y) * 0.6 + teeth, mix_a.x + 0.3);
	} else if (mix_shape == 4) {
		// faixas que andam
		float s = fract(uv.x * mix_a.y + g_time * 0.15 + teeth * 4.0);
		w.x = step(s, 0.33);
		w.y = step(0.5, s) * step(s, 0.7);
	} else if (mix_shape == 5) {
		// voronoi de 4 sementes: 0 = A, 1 = B, 2 = C, 3 = D
		vec2 p[4] = vec2[4](mix_pts0.xy, mix_pts0.zw, mix_pts1.xy, mix_pts1.zw);
		float best = 9.0;
		int id = 0;
		for (int i = 0; i < 4; i++) {
			vec2 d = (uv - p[i]) * vec2(aspect, 1.0);
			float dd = length(d) + teeth * 2.0;
			if (dd < best) { best = dd; id = i; }
		}
		w = vec3(float(id == 1), float(id == 2), float(id == 3));
	} else if (mix_shape == 6) {
		// círculo que expande de um ponto
		w.x = step(length((uv - mix_a.xy) * vec2(aspect, 1.0)) + teeth, mix_a.z);
	} else if (mix_shape == 7) {
		w.x = mod(floor(fy), 2.0);
	} else if (mix_shape == 8) {
		vec2 cell = floor(a * 4.0);
		w.x = mod(cell.x + cell.y, 2.0);
	} else if (mix_shape == 9) {
		float n = sin(a.x * 3.1 + g_time * 0.7) + sin(a.y * 4.3 - g_time * 0.5) + sin((a.x + a.y) * 2.2);
		w.x = step(0.6, n + teeth * 10.0);
	}
	return w * mix_amt;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	float stp = floor(g_time * 24.0);

	if (crt > 0.0) {
		vec2 c = uv * 2.0 - 1.0;
		c *= 1.0 + crt * dot(c, c);
		uv = c * 0.5 + 0.5;
	}
	if (wave_amp > 0.0) {
		uv.x += sin(uv.y * wave_freq + g_time * 6.0) * wave_amp;
	}
	if (vhs > 0.0) {
		float band = smoothstep(vhs_h, 0.0, abs(uv.y - vhs_y));
		uv.x += (hash12(vec2(floor(uv.y / px.y), stp)) - 0.5) * 0.004 * vhs + band * 0.02 * vhs;
	}
	if (mirror_amt > 0.0 && abs(uv.x - mirror_band.x) < mirror_band.y) {
		uv.x = mirror_band.x - (uv.x - mirror_band.x);
	}
	if (tear_amp > 0.0) {
		float band = floor(uv.y * tear_bands);
		float on = step(1.0 - tear_prob, hash12(vec2(band, floor(g_time * tear_rate) + g_seed)));
		uv.x += (hash12(vec2(band, stp + g_seed)) - 0.5) * 2.0 * tear_amp * on;
	}
	if (pixel_px > 1.0 && uv.x >= pixel_rect.x && uv.y >= pixel_rect.y && uv.x <= pixel_rect.z && uv.y <= pixel_rect.w) {
		vec2 grid = 1.0 / (px * pixel_px);
		uv = (floor(uv * grid) + 0.5) / grid;
	}
	vec2 chroma = vec2(0.0);
	if (shock.w != 0.0) {
		vec2 d = (uv - shock.xy) * vec2(aspect, 1.0);
		float dist = length(d);
		float ring = smoothstep(shock_w.x, 0.0, abs(dist - shock.z));
		vec2 dir = d / max(dist, 0.0001) / vec2(aspect, 1.0);
		uv -= dir * ring * shock.w;
		chroma = dir * ring * shock_w.y;
	}
	uv = clamp(uv, vec2(0.0005), vec2(0.9995));

	vec3 col;
	vec2 off = rgb_dir * rgb_px * px;
	if (rgb_radial > 0.0) {
		off = mix(off, (uv - rgb_center) * rgb_px * px * 9.0, rgb_radial);
	}
	if (rgb_jitter > 0.0) {
		off += (vec2(hash12(vec2(stp, 1.0)), hash12(vec2(stp, 2.0))) - 0.5) * rgb_px * px * rgb_jitter;
	}
	off += chroma;
	if (dot(off, off) > 0.0) {
		col = vec3(texture(screen_tex, uv + off).r, texture(screen_tex, uv).g, texture(screen_tex, uv - off).b);
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	if (radial_blur > 0.0) {
		vec3 acc = col;
		for (int i = 1; i < 8; i++) {
			acc += texture(screen_tex, mix(uv, radial_center, radial_blur * float(i) / 8.0)).rgb;
		}
		col = acc / 8.0;
	}
	if (sort_amt > 0.0) {
		// pixel sort aproximado: o pixel mais claro "escorre" para baixo dentro da faixa de luminância
		vec3 best = col;
		float bl = lum(col);
		for (int i = 1; i <= 48; i++) {
			if (float(i) > sort_steps) {
				break;
			}
			vec3 s = texture(screen_tex, uv - vec2(0.0, px.y * float(i))).rgb;
			float l = lum(s);
			if (l < sort_band.x || l > sort_band.y) {
				break;
			}
			if (l > bl) {
				bl = l;
				best = s;
			}
		}
		col = mix(col, best, sort_amt);
	}
	if (hist_mix > 0.0) {
		col = mix(col, texture(hist_tex, uv).rgb, hist_mix);
	}
	if (mosh_prob > 0.0) {
		vec2 id = floor(uv / (px * 24.0));
		if (hash12(id + floor(g_time * 3.0)) < mosh_prob) {
			col = texture(hist_tex, uv - mosh_mv * px * hash12(id + 5.0)).rgb;
		}
	}
	if (block_prob > 0.0) {
		vec2 id = floor(uv / (px * block_px));
		float h = hash12(id + stp + g_seed);
		if (h < block_prob) {
			float k = hash12(id + 7.0 + stp);
			vec3 shifted = texture(screen_tex, clamp(uv + vec2(hash12(id + 3.0) - 0.5, 0.0) * 0.12, vec2(0.001), vec2(0.999))).rgb;
			col = k < 0.33 * block_swap ? col.gbr : (k < 0.66 ? floor(col * 4.0) / 4.0 : shifted);
		}
	}
	vec3 w = mix_weights(uv, FRAGCOORD.y);
	float wa = max(0.0, 1.0 - w.x - w.y - w.z);
	if (wa < 1.0) {
		col = col * wa + stylize(mix_real.x, col, uv, px) * w.x + stylize(mix_real.y, col, uv, px) * w.y + stylize(mix_real.z, col, uv, px) * w.z;
	}
	if (lut_mix > 0.0) {
		col = mix(col, stylize(lut_reality, col, uv, px), lut_mix);
	}
	if (invert_amt > 0.0) {
		float r = length((uv - invert_circle.xy) * vec2(aspect, 1.0));
		col = mix(col, 1.0 - col, invert_amt * smoothstep(invert_circle.z, invert_circle.z * 0.8, r));
	}
	if (bloom > 0.0) {
		vec3 g = vec3(0.0);
		for (int i = 0; i < 6; i++) {
			float ang = float(i) * 1.0472;
			vec3 s = texture(screen_tex, uv + vec2(cos(ang), sin(ang)) * px * 6.0).rgb;
			g += max(s - 0.6, vec3(0.0));
		}
		col += g / 6.0 * bloom * 1.6;
	}
	if (flash_a > 0.0) {
		float r = length((uv - flash_circle.xy) * vec2(aspect, 1.0));
		col = mix(col, vec3(1.0, 0.97, 0.9), flash_a * smoothstep(flash_circle.z, flash_circle.z * 0.4, r));
	}
	if (scan > 0.0) {
		col *= 1.0 - scan * 0.25 * (0.5 - 0.5 * sin(SCREEN_UV.y / px.y * 3.14159));
	}
	if (noise_a > 0.0) {
		col += (hash12(FRAGCOORD.xy + stp) - 0.5) * noise_a * 0.5;
	}
	if (vig > 0.0) {
		vec2 v = SCREEN_UV * 2.0 - 1.0;
		col *= 1.0 - vig * dot(v, v) * 0.35;
	}
	if (letterbox > 0.0 && (SCREEN_UV.y < letterbox || SCREEN_UV.y > 1.0 - letterbox)) {
		col = vec3(0.0);
	}
	if (cinza > 0.0) {
		col = mix(col, vec3(dot(col, vec3(0.299, 0.587, 0.114))), cinza);
	}
	COLOR = vec4(col, 1.0);
}
