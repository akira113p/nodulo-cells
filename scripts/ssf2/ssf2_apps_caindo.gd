extends RefCounted
## Perigo do palco "janelas": apps (ícones do Win11) que caem do alto durante a luta. Lógica pura e determinística
## (semente fixa), sem tela: nasce no alto, avisa parado e tremendo (a cena desenha a sombra no chão), cai com
## gravidade, para na primeira superfície e some. Só acerta o estagiário (lutador 0) e só caindo; o escudo bloqueia.
## Unidades: passos de 1/30 s e px do SSF2 (y para baixo). Dados em data/ssf2_lutas.json, chave "perigos".

const SSF2Motor := preload("res://scripts/ssf2/ssf2_motor.gd")
const ICONES := ["email", "explorador", "navegador", "bloco", "terminal", "pasta", "arquivo", "lixeira"]
const LADO := 28.0  # a caixa do app que acerta
const GOLPE := "app_caindo"

var params: Dictionary
var palco: RefCounted
var apps: Array = []  # {"id", "icone", "pos": Vector2 (pé do app), "vel": float, "estado", "t"}
var _rng := RandomNumberGenerator.new()
var _t := 0  # passos desde o início da luta
var _desde := 0  # passos desde o último app que nasceu
var _uid := 0
var _x_min := 0.0
var _x_max := 0.0


func _init(p: Dictionary, palco_: RefCounted, semente: int) -> void:
	params = p
	palco = palco_
	_rng.seed = semente
	_x_min = INF
	_x_max = -INF
	for s in palco.superficies:
		_x_min = minf(_x_min, minf((s["a"] as Vector2).x, (s["b"] as Vector2).x))
		_x_max = maxf(_x_max, maxf((s["a"] as Vector2).x, (s["b"] as Vector2).x))


## Passos entre um app e o próximo agora: começa em intervalo_inicial e cai 10 a cada acelera_a_cada passos.
func intervalo() -> int:
	var acelera := maxi(1, int(params.get("acelera_a_cada", 300)))
	return maxi(int(params.get("intervalo_minimo", 55)), int(params.get("intervalo_inicial", 150)) - 10 * (_t / acelera))


## Um passo (a partida chama só na fase "luta"). Devolve os eventos para a cena.
func passo(partida) -> Array:
	var eventos: Array = []
	_t += 1
	_desde += 1
	for app in apps.duplicate():
		match String(app["estado"]):
			"aviso":
				app["t"] = int(app["t"]) + 1
				if int(app["t"]) >= int(params.get("aviso", 30)):
					app["estado"] = "caindo"
					app["t"] = 0
			"caindo":
				_cair(app, partida, eventos)
			"no_chao":
				app["t"] = int(app["t"]) + 1
				if int(app["t"]) >= int(params.get("no_chao", 25)):
					eventos.append({"t": "app_quebra", "id": app["id"], "pos": app["pos"]})
					apps.erase(app)
	if _desde >= intervalo() and apps.size() < int(params.get("max_simultaneos", 3)):
		_nascer(eventos)
	return eventos


func _nascer(eventos: Array) -> void:
	_desde = 0
	_uid += 1
	var app := {"id": _uid, "icone": ICONES[_rng.randi() % ICONES.size()],
		"pos": Vector2(_rng.randf_range(_x_min, _x_max), palco.limite_camera.position.y - 40.0),
		"vel": 0.0, "estado": "aviso", "t": 0}
	apps.append(app)
	eventos.append({"t": "app_aviso", "id": _uid})


func _cair(app: Dictionary, partida, eventos: Array) -> void:
	var pos: Vector2 = app["pos"]
	var vel := minf(float(app["vel"]) + float(params.get("gravidade", 0.55)), float(params.get("vel_max", 14.0)))
	app["vel"] = vel
	var depois := pos.y + vel
	if _acerta(app, partida, eventos):
		return
	var c: Dictionary = palco.chao_sob(pos.x, pos.y, depois, false)
	if not c.is_empty():
		app["pos"] = Vector2(pos.x, float(c["y"]))
		app["estado"] = "no_chao"
		app["t"] = 0
		return
	app["pos"] = Vector2(pos.x, depois)
	if palco.fora_do_ko(app["pos"]) == "baixo":
		apps.erase(app)


## O app caindo bate no estagiário? Quebra (some com efeito) e conta o acerto, ou o escudo bloqueia.
func _acerta(app: Dictionary, partida, eventos: Array) -> bool:
	var pos: Vector2 = app["pos"]
	var caixa := Rect2(pos.x - LADO * 0.5, pos.y - LADO + float(app["vel"]), LADO, LADO)
	var v = partida.lutadores[0]
	if not v.pode_ser_atingido():
		return false
	for c in v.caixas_dano():
		if not caixa.intersects(c):
			continue
		var g := _golpe(app, v)
		if v.no_escudo():
			v.receber_no_escudo(g, null)
		else:
			var area := caixa.intersection(c)
			var r: Dictionary = v.receber_golpe(g, null, area)
			if r.is_empty():
				return false
			var conta: Dictionary = partida.acertos[0]
			conta[GOLPE] = int(conta.get(GOLPE, 0)) + 1
			eventos.append({"t": "acerto", "atacante": -1, "vitima": 0, "golpe": GOLPE, "caixa": "app",
				"dano": r["dano"], "kb": r["kb"], "angulo": r["angulo"], "velocidade": r["velocidade"],
				"hitstun": r["hitstun"], "hitlag": r["hitlag"], "pos": area.get_center()})
		eventos.append({"t": "app_quebra", "id": app["id"], "pos": pos})
		apps.erase(app)
		return true
	return false


# golpe fraco (como o "a" do Meta Knight) com o dano do app: para cima e para longe do centro do app
func _golpe(app: Dictionary, vitima) -> Dictionary:
	var g := SSF2Motor.ataque_completo({"damage": float(params.get("dano", 7.0)), "power": 0, "kbConstant": 60,
		"direction": 75, "hitStun": 1, "selfHitStun": 0, "effect_id": "effect_hit2", "effectSound": "brawl_punch_s"})
	g["staleMultiplier"] = 1.0
	g["isForward"] = vitima.pos.x >= (app["pos"] as Vector2).x
	g["xloc"] = (app["pos"] as Vector2).x
	g["yloc"] = (app["pos"] as Vector2).y
	return g
