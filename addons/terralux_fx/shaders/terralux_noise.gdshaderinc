// TERRALUX shared noise. Hashes, value noise, fbm, ridged noise and a 2D voronoi, all
// cheap enough for Compatibility and all deterministic from a seed, so the same effect
// looks the same on every renderer and in the browser.
//
// Nothing here reads a texture: the pack ships no image files, so every grain of soil and
// every edge of a crack comes out of these functions.

#ifndef TERRALUX_NOISE_INC
#define TERRALUX_NOISE_INC

const float TX_TAU = 6.2831853;

float tx_hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

float tx_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float tx_hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec2 tx_hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

vec3 tx_hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float tx_vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = tx_hash12(i);
	float b = tx_hash12(i + vec2(1.0, 0.0));
	float c = tx_hash12(i + vec2(0.0, 1.0));
	float d = tx_hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float tx_vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = tx_hash13(i);
	float n100 = tx_hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = tx_hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = tx_hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = tx_hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = tx_hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = tx_hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = tx_hash13(i + vec3(1.0, 1.0, 1.0));
	float x00 = mix(n000, n100, f.x);
	float x10 = mix(n010, n110, f.x);
	float x01 = mix(n001, n101, f.x);
	float x11 = mix(n011, n111, f.x);
	return mix(mix(x00, x10, f.y), mix(x01, x11, f.y), f.z);
}

float tx_fbm2(vec2 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += amp * tx_vnoise2(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return sum;
}

float tx_fbm3(vec3 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += amp * tx_vnoise3(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return sum;
}

// Ridged noise: the sharp creases are what a cracked, dried-out surface is made of, which
// smooth fbm never gives.
float tx_ridged(vec3 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < octaves; i++) {
		float n = 1.0 - abs(tx_vnoise3(p) * 2.0 - 1.0);
		sum += amp * n * n;
		p *= 2.07;
		amp *= 0.5;
	}
	return sum;
}

// x = distance to the nearest cell point, y = distance to the second nearest. y - x is
// close to 0 exactly on a cell border, which draws the joints of a stone floor and the
// outline of a clod of soil.
vec2 tx_voronoi2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = tx_hash22(i + g);
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2(d1, d2);
}

#endif
