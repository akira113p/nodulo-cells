class_name EfetivadoAnim
extends RefCounted
## Poses e caminhada procedural do estagiário da cena final, portadas da
## cutscene em HTML (efetivado-cutscene/src/anim.js).
##
## Pose = { junta: Vector3(rx, ry, rz), "hipsPos": Vector3, curlL/curlR/spreadL/spreadR: float }
## O personagem olha para +Z e a esquerda dele é +X. arm/fore/thigh .x > 0 joga
## para trás, < 0 para a frente; armL.z > 0 / armR.z < 0 levanta o braço para o
## lado; spine/chest/head .x > 0 inclina para a frente.

const SCALARS := ["curlL", "curlR", "spreadL", "spreadR"]
const ARM_L := ["shoulderL", "armL", "foreL", "handL", "curlL", "spreadL"]
const ARM_R := ["shoulderR", "armR", "foreR", "handR", "curlR", "spreadR"]
const ARMS := ["shoulderL", "armL", "foreL", "handL", "curlL", "spreadL", "shoulderR", "armR", "foreR", "handR", "curlR", "spreadR"]

## Exausto, curvado para a frente.
const BOWED := {
	"spine": Vector3(0.32, 0, 0), "chest": Vector3(0.22, 0, 0), "neck": Vector3(0.3, 0, 0), "head": Vector3(0.35, 0, 0),
	"shoulderL": Vector3(0.15, 0, -0.1), "shoulderR": Vector3(0.15, 0, 0.1),
	"armL": Vector3(-0.25, 0, 0.12), "armR": Vector3(-0.25, 0, -0.12), "foreL": Vector3(-0.35, 0, 0), "foreR": Vector3(-0.35, 0, 0),
	"curlL": 0.5, "curlR": 0.5,
	"thighL": Vector3(-0.35, 0, 0.04), "thighR": Vector3(-0.25, 0, -0.04), "shinL": Vector3(0.55, 0, 0), "shinR": Vector3(0.45, 0, 0),
	"footL": Vector3(-0.2, 0, 0), "footR": Vector3(-0.2, 0, 0), "hipsPos": Vector3(0, -0.08, -0.04),
}
## Braço direito esticado até o painel ao lado, palma aberta.
const REACH_RIGHT := {
	"armR": Vector3(-0.35, 0.35, -1.25), "foreR": Vector3(-0.15, 0, 0), "handR": Vector3(0, -1.4, -0.35), "curlR": 0.05, "spreadR": 0.6,
	"chest": Vector3(0, -0.15, -0.05),
}
## Alcançando uma linha à frente.
const REACH_FORWARD_R := {
	"armR": Vector3(-1.15, 0, -0.15), "foreR": Vector3(-0.25, 0, 0), "handR": Vector3(0, -0.4, 0), "curlR": 0.1, "spreadR": 0.5,
	"chest": Vector3(0.04, -0.12, 0), "head": Vector3(0.1, 0.05, 0),
}
const HOLD_CABLE_R := {"armR": Vector3(-0.75, 0, -0.2), "foreR": Vector3(-1.0, 0, 0), "handR": Vector3(0, -0.3, 0), "curlR": 1.0, "spreadR": 0.0}
const HOLD_CABLE_HIGH_R := {"armR": Vector3(-1.4, 0, -0.35), "foreR": Vector3(-0.7, 0, 0), "handR": Vector3(0, -0.3, 0), "curlR": 1.0}
const HOLD_CABLE_L := {"armL": Vector3(-0.75, 0, 0.2), "foreL": Vector3(-1.0, 0, 0), "handL": Vector3(0, 0.3, 0), "curlL": 1.0, "spreadL": 0.0}
## Puxando as linhas para os dois lados, baixo.
const PULL_WIDE := {"armL": Vector3(-0.25, -0.2, 0.75), "armR": Vector3(-0.25, 0.2, -0.75), "foreL": Vector3(-0.45, 0, 0), "foreR": Vector3(-0.45, 0, 0), "curlL": 1.0, "curlR": 1.0}
const FISTS_LOW := {"armL": Vector3(-0.35, 0, 0.3), "armR": Vector3(-0.35, 0, -0.3), "foreL": Vector3(-0.9, 0, 0), "foreR": Vector3(-0.9, 0, 0), "curlL": 1.0, "curlR": 1.0}
const SIT := {
	"spine": Vector3(-0.05, 0, 0), "chest": Vector3(-0.05, 0, 0), "head": Vector3(0.05, 0, 0),
	"thighL": Vector3(-1.5, 0, 0.12), "thighR": Vector3(-1.5, 0, -0.12), "shinL": Vector3(1.45, 0, 0), "shinR": Vector3(1.45, 0, 0),
	"footL": Vector3(0.05, 0, 0), "footR": Vector3(0.05, 0, 0),
	"armL": Vector3(-0.45, 0, 0.32), "armR": Vector3(-0.45, 0, -0.32), "foreL": Vector3(-0.9, 0, 0), "foreR": Vector3(-0.9, 0, 0),
	"handL": Vector3(0, 0, 0.3), "handR": Vector3(0, 0, -0.3), "curlL": 0.75, "curlR": 0.75,
	"hipsPos": Vector3(0, -0.42, -0.12),
}
## Comprimento da passada, para converter distância percorrida em fase da caminhada.
const STRIDE := 1.35

const IDLE := {
	"armL": Vector3(0.04, 0, 0.035), "armR": Vector3(0.04, 0, -0.035),
	"foreL": Vector3(-0.18, 0, 0), "foreR": Vector3(-0.18, 0, 0),
	"handL": Vector3(0, 0, 0.05), "handR": Vector3(0, 0, -0.05), "curlL": 0.35, "curlR": 0.35,
	"thighL": Vector3(0, 0, 0.03), "thighR": Vector3(0, 0, -0.03),
	"footL": Vector3(0, 0, -0.03), "footR": Vector3(0, 0, 0.03),
}
## Braços abertos para os lados e para cima, palmas para a frente.
const ARMS_OUT_UP := {
	"spine": Vector3(-0.04, 0, 0), "chest": Vector3(-0.06, 0, 0), "head": Vector3(0.04, 0, 0),
	"shoulderL": Vector3(0, 0, 0.18), "shoulderR": Vector3(0, 0, -0.18),
	"armL": Vector3(0, -0.8, 1.95), "armR": Vector3(0, 0.8, -1.95),
	"foreL": Vector3(0, 0, 0.22), "foreR": Vector3(0, 0, -0.22),
	"handL": Vector3(0, 1.2, 0.35), "handR": Vector3(0, -1.2, -0.35),
	"curlL": 0.05, "curlR": 0.05, "spreadL": 1.0, "spreadR": 1.0,
	"thighL": Vector3(0, 0, 0.06), "thighR": Vector3(0, 0, -0.06),
	"footL": Vector3(0, 0, -0.06), "footR": Vector3(0, 0, 0.06),
}
## Visto por trás: braços erguidos à frente, empurrando a luz.
const ARMS_UP_HOLD := {
	"spine": Vector3(-0.08, 0, 0), "chest": Vector3(-0.06, 0, 0), "head": Vector3(-0.15, 0, 0),
	"shoulderL": Vector3(0, 0, 0.2), "shoulderR": Vector3(0, 0, -0.2),
	"armL": Vector3(-0.4, -0.8, 2.3), "armR": Vector3(-0.4, 0.8, -2.3),
	"foreL": Vector3(0, 0, 0.75), "foreR": Vector3(0, 0, -0.75),
	"handL": Vector3(0, 1.0, 0.4), "handR": Vector3(0, -1.0, -0.4),
	"curlL": 0.15, "curlR": 0.15, "spreadL": 1.0, "spreadR": 1.0,
	"thighL": Vector3(0.05, 0, 0.08), "thighR": Vector3(-0.1, 0, -0.08), "shinL": Vector3(0.08, 0, 0),
	"footL": Vector3(-0.1, 0, -0.08), "footR": Vector3(0.1, 0, 0.08),
}
## O grito: braços escancarados, fazendo força.
const ARMS_WIDE := {
	"spine": Vector3(-0.06, 0, 0), "chest": Vector3(-0.1, 0, 0), "neck": Vector3(0.05, 0, 0), "head": Vector3(0.1, 0, 0),
	"shoulderL": Vector3(0, 0, 0.22), "shoulderR": Vector3(0, 0, -0.22),
	"armL": Vector3(0, -0.15, 1.85), "armR": Vector3(0, 0.15, -1.85),
	"foreL": Vector3(0, 0, 0.3), "foreR": Vector3(0, 0, -0.3),
	"handL": Vector3(0, 1.2, 0.2), "handR": Vector3(0, -1.2, -0.2),
	"curlL": 0.25, "curlR": 0.25, "spreadL": 0.8, "spreadR": 0.8,
	"thighL": Vector3(0, 0, 0.08), "thighR": Vector3(0, 0, -0.08),
}


static func smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func sr(t: float, a: float, b: float) -> float:
	return smooth((t - a) / (b - a))


static func pulse(t: float, a: float, b: float, c: float, d: float) -> float:
	return sr(t, a, b) * (1.0 - sr(t, c, d))


## keys = [[tempo, valor], ...], interpolação suave entre as chaves.
static func track(keys: Array, t: float) -> float:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(keys.size() - 1):
		var k0: Array = keys[i]
		var k1: Array = keys[i + 1]
		if t <= k1[0]:
			return lerpf(k0[1], k1[1], smooth((t - k0[0]) / (k1[0] - k0[0])))
	return keys[-1][1]


static func blend(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	if w <= 0.0:
		return a
	if w >= 1.0:
		return b
	var out := {}
	for k in a.keys() + b.keys():
		if k in SCALARS:
			out[k] = lerpf(a.get(k, 0.3), b.get(k, 0.3), w)
		else:
			var va: Vector3 = a.get(k, Vector3.ZERO)
			out[k] = va.lerp(b.get(k, Vector3.ZERO), w)
	return out


static func add(a: Dictionary, b: Dictionary, w := 1.0) -> Dictionary:
	var out := a.duplicate()
	for k in b:
		if k in SCALARS:
			out[k] = float(a.get(k, 0.3)) + (float(b[k]) - 0.3) * w
		else:
			var va: Vector3 = a.get(k, Vector3.ZERO)
			out[k] = va + (b[k] as Vector3) * w
	return out


## Sobrescreve as juntas escolhidas de base com over, com peso w.
static func layer(base: Dictionary, over: Dictionary, w := 1.0, joints: Array = []) -> Dictionary:
	var out := base.duplicate()
	var keys: Array = joints if not joints.is_empty() else over.keys()
	for k in keys:
		if not over.has(k):
			continue
		if k in SCALARS:
			out[k] = lerpf(base.get(k, 0.3), over[k], w)
		else:
			var va: Vector3 = base.get(k, Vector3.ZERO)
			out[k] = va.lerp(over[k], w)
	return out


## Cópia de p com alguns valores trocados (como {...pose, curlR: 1} no HTML).
static func merged(p: Dictionary, extra: Dictionary) -> Dictionary:
	var out := p.duplicate()
	out.merge(extra, true)
	return out


static func range01(t: float, a: float, b: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)


## Caminhada procedural. phase em radianos, amt 0..1 é a intensidade da passada.
static func walk(phase: float, amt := 1.0, lean := 0.0, arm_swing := 1.0) -> Dictionary:
	var sf := sin(phase)
	var cf := cos(phase)
	var a := amt
	var knee_l := a * (0.12 + 0.8 * pow(maxf(0.0, cf), 1.4)) + 0.08 * a * maxf(0.0, sin(phase - 1.7))
	var knee_r := a * (0.12 + 0.8 * pow(maxf(0.0, -cf), 1.4)) + 0.08 * a * maxf(0.0, sin(phase + PI - 1.7))
	var th_l := -0.42 * a * sf
	var th_r := 0.42 * a * sf
	return {
		"hipsPos": Vector3(0, -0.02 * a + 0.022 * a * cos(2.0 * phase), 0),
		"hips": Vector3(0, -0.1 * a * sf, 0.035 * a * cf),
		"spine": Vector3(0.03 * a + lean * 0.6, 0.05 * a * sf, -0.02 * a * cf),
		"chest": Vector3(lean * 0.4, 0.08 * a * sf, 0),
		"neck": Vector3(-lean * 0.3, 0, 0),
		"head": Vector3(-lean * 0.35 + 0.02 * a * cos(2.0 * phase), -0.03 * a * sf, 0),
		"armL": Vector3(0.05 + 0.38 * a * sf * arm_swing, 0, 0.075),
		"armR": Vector3(0.05 - 0.38 * a * sf * arm_swing, 0, -0.075),
		"foreL": Vector3(-0.2 - 0.3 * a * maxf(0.0, -sf) * arm_swing, 0, 0),
		"foreR": Vector3(-0.2 - 0.3 * a * maxf(0.0, sf) * arm_swing, 0, 0),
		"handL": Vector3(0, 0, 0.05), "handR": Vector3(0, 0, -0.05), "curlL": 0.4, "curlR": 0.4,
		"thighL": Vector3(th_l, 0, 0.02), "thighR": Vector3(th_r, 0, -0.02),
		"shinL": Vector3(knee_l, 0, 0), "shinR": Vector3(knee_r, 0, 0),
		"footL": Vector3(-(th_l + knee_l) * 0.85 + 0.1 * a * maxf(0.0, -sf), 0, 0),
		"footR": Vector3(-(th_r + knee_r) * 0.85 + 0.1 * a * maxf(0.0, sf), 0, 0),
	}


static func breathe(t: float, amt := 1.0) -> Dictionary:
	var b := sin(t * 1.6) * 0.015 * amt
	return {"chest": Vector3(-b, 0, 0), "neck": Vector3(b * 0.5, 0, 0), "shoulderL": Vector3(0, 0, b * 0.6), "shoulderR": Vector3(0, 0, -b * 0.6)}


static func tremble(t: float, a: float) -> Dictionary:
	return {"chest": Vector3(sin(t * 31.0) * a, 0, sin(t * 27.0) * a), "head": Vector3(sin(t * 23.0) * a, 0, sin(t * 19.0) * a)}


## Deslocamento trapezoidal com aceleração e frenagem. Retorna (distância, velocidade).
static func travel(t: float, t0: float, t1: float, dist: float, accel := 0.5, decel := 0.5) -> Vector2:
	var total := t1 - t0
	var a := minf(accel, total / 2.0)
	var b := minf(decel, total / 2.0)
	var vmax := dist / (total - a / 2.0 - b / 2.0)
	var tau := clampf(t - t0, 0.0, total)
	var d: float
	var v: float
	if tau < a:
		d = 0.5 * vmax * tau * tau / a
		v = vmax * tau / a
	elif tau < total - b:
		d = 0.5 * vmax * a + vmax * (tau - a)
		v = vmax
	else:
		var r := total - tau
		d = dist - 0.5 * vmax * r * r / b
		v = vmax * r / b
	if t > t1:
		return Vector2(dist, 0.0)
	if t < t0:
		return Vector2.ZERO
	return Vector2(d, v)


static func phase_of(d: float) -> float:
	return d / STRIDE * TAU
