extends RefCounted
## A fuga em chamas como função do tempo (sem nós): a frente de fogo, as explosões à frente dela e a hora em que cada
## plataforma cai. Determinística pela semente. O fogo anda no máximo a 70% da corrida do estagiário e as plataformas
## caem quando o fogo chega a AVISO px delas: quem corre sempre vence; quem para, perde para o fogo.

const FOGO_MAX_FRACAO := 0.7
const FRACAO_DO_MAXIMO := 0.75
const ATRAS := 400.0  # o fogo começa tantos px atrás do spawn
const AVISO := 150.0  # a plataforma cai quando o fogo chega a tantos px dela
const RAIO_EXPLOSAO := 100.0
const ALTURA_EXPLOSAO := 170.0
const DURACAO_EXPLOSAO := 0.6
const AVISO_EXPLOSAO := 1.0  # a marca vermelha aparece tantos s antes
const N_EXPLOSOES := 7

var area: Dictionary
var velocidade: float
var x0: float
var v: float

var _explosoes: Array = []
var _colapsos: Array = []


func _init(a: Dictionary, velocidade_corrida: float, semente := 7) -> void:
	area = a
	velocidade = velocidade_corrida
	x0 = float(a["spawn"][0]) - ATRAS
	v = FOGO_MAX_FRACAO * velocidade_corrida * FRACAO_DO_MAXIMO
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var pl: Array = a["plataformas"]
	for k in N_EXPLOSOES:
		var te := 3.0 * (k + 1) + rng.randf_range(-0.5, 0.5)
		var x := fogo_x(te) + rng.randf_range(120.0, 260.0)
		_explosoes.append({"t": te, "x": x, "y": _topo_perto(pl, x), "raio": RAIO_EXPLOSAO})
	for i in pl.size():
		_colapsos.append({"t": (float(pl[i]["x"]) - AVISO - x0) / v, "plataforma": i})
	_colapsos.sort_custom(func(p, q): return float(p["t"]) < float(q["t"]))


func fogo_x(t: float) -> float:
	return x0 + v * t


func explosoes() -> Array:
	return _explosoes


func colapsos() -> Array:
	return _colapsos


func atingido(pos: Vector2, t: float) -> bool:
	if pos.x < fogo_x(t):
		return true
	for e in _explosoes:
		if t >= float(e["t"]) and t <= float(e["t"]) + DURACAO_EXPLOSAO and absf(pos.x - float(e["x"])) < float(e["raio"]) \
				and pos.y > float(e["y"]) - ALTURA_EXPLOSAO:
			return true
	return false


static func _topo_perto(pl: Array, x: float) -> float:
	var melhor := 570.0
	var dist := INF
	for p in pl:
		var d := absf(float(p["x"]) - x)
		if d < dist:
			dist = d
			melhor = float(p["top_y"])
	return melhor
