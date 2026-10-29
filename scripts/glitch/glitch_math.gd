extends RefCounted
## Matemática pura do glitch (sem estado): envelopes, easings, câmera, rasgos, cacos e a escada
## de intensidade. Tudo testado em tests/test_glitch_core.gd.

const BACK_S := 1.70158


static func smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0) if b != a else (1.0 if x >= b else 0.0)
	return t * t * (3.0 - 2.0 * t)


## Ataque/sustentação/release de um efeito de duração d.
static func envelope(t: float, d: float, attack: float, release: float) -> float:
	if t <= 0.0 or t >= d:
		return 0.0
	return smooth(0.0, attack, t) * (1.0 - smooth(maxf(0.0, d - release), d, t))


static func ease_out_cubic(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


static func ease_in_out_sine(x: float) -> float:
	return -(cos(PI * clampf(x, 0.0, 1.0)) - 1.0) * 0.5


static func ease_out_back(x: float) -> float:
	var u := clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + (BACK_S + 1.0) * u * u * u + BACK_S * u * u


static func ease_in_expo(x: float) -> float:
	return 0.0 if x <= 0.0 else pow(2.0, 10.0 * minf(x, 1.0) - 10.0)


## Trauma (Eiserloh): o tremor é o quadrado do trauma.
static func shake_amount(trauma: float) -> float:
	var t := clampf(trauma, 0.0, 1.0)
	return t * t


## Ruído suave em [-1, 1] (valor interpolado), determinístico pela semente.
static func noise1(seed: int, x: float) -> float:
	var i := floori(x)
	var f := x - float(i)
	var a := _hash01(seed, i) * 2.0 - 1.0
	var b := _hash01(seed, i + 1) * 2.0 - 1.0
	return lerpf(a, b, f * f * (3.0 - 2.0 * f))


static func _hash01(seed: int, i: int) -> float:
	var h := (seed * 374761393 + i * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


## Zoom de soco amortecido: 1 + A·e^(−k t)·cos(ω t).
static func zoom_punch(t: float, a: float, k: float, w: float) -> float:
	return 1.0 + a * exp(-k * t) * cos(w * t)


## Curva de time scale do soco (ms desde o fim do hitstop): 1 → 0,15 em 60 ms, segura, volta.
static func punch_time_scale(t_ms: float, hold_ms: float, back_ms: float) -> float:
	if t_ms <= 0.0:
		return 1.0
	if t_ms < 60.0:
		return lerpf(1.0, 0.15, ease_out_cubic(t_ms / 60.0))
	if t_ms < 60.0 + hold_ms:
		return 0.15
	var u := (t_ms - 60.0 - hold_ms) / back_ms
	return 1.0 if u >= 1.0 else 0.15 + 0.85 * ease_out_cubic(u)


## Largura do rasgo ao longo do corte (s de 0 a 1), com abertura 0..1 e ruído já amostrado.
static func rift_width(s: float, open_k: float, w: float, noise: float) -> float:
	var base := pow(maxf(sin(PI * clampf(s, 0.0, 1.0)), 0.0), 0.7)
	return w * open_k * base * (0.85 + 0.15 * noise)


## Caminho do rasgo por deslocamento do ponto médio (2^depth + 1 pontos).
static func rift_path(p0: Vector2, p1: Vector2, rough: float, depth: int, rng: RandomNumberGenerator) -> PackedVector2Array:
	var pts := PackedVector2Array([p0, p1])
	var r := rough
	for _d in depth:
		var nxt := PackedVector2Array()
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var seg := b - a
			var normal := Vector2(-seg.y, seg.x).normalized()
			nxt.append(a)
			nxt.append((a + b) * 0.5 + normal * (rng.randf() - 0.5) * seg.length() * r)
		nxt.append(pts[pts.size() - 1])
		pts = nxt
		r *= 0.55
	return pts


## Sementes dos cacos: mais densas perto do ponto de impacto (r = R·u^1,7).
static func shard_seeds(center: Vector2, radius: float, n: int, rng: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var r := radius * pow(rng.randf(), 1.7)
		var ang := rng.randf() * TAU
		out.append(center + Vector2(cos(ang), sin(ang)) * r)
	return out


static func pow2_nearest(x: float) -> float:
	return pow(2.0, round(log(maxf(x, 1.0)) / log(2.0)))


## Parâmetros mestres em função da intensidade (Apêndice A.2).
static func ladder(i: float) -> Dictionary:
	var v := clampf(i, 0.0, 1.0)
	return {
		"rgb_split": lerpf(0.0, 10.0, pow(v, 1.6)),
		"h_tear_prob": 0.6 * v * v,
		"h_tear_amp": lerpf(0.004, 0.10, v * v),
		"block_prob": 0.5 * pow(maxf(0.0, v - 0.25), 1.5),
		"static_alpha": 0.35 * pow(v, 1.5),
		"pixel_block": pow2_nearest(lerpf(2.0, 48.0, v * v)),
		"wave_amp": lerpf(0.0, 0.02, v * v),
		"bloom": lerpf(0.0, 1.2, v),
		"event_rate": lerpf(0.1, 3.0, pow(v, 1.3)),
	}
