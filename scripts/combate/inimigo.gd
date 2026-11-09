extends RefCounted
## Um monstro do Subsolo (sprites e animações do Dead Cells lidos do res.pak pelo REA; o comportamento é deste arquivo, escrito por nós).
## Tudo é dirigido por data/combate.json: tipo ("corpo", "arco", "granada", "giro"), vida, dano, alcance, tempos e o nome da
## animação de cada papel (parado, andar, carga, ataque, dano, queda). `atualizar` devolve eventos (golpe, flecha, granada) e
## quem decide o que acontece com eles é o Combate; assim a lógica roda sem janela, nos testes.

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const PASTA := "res://assets/rea/combate/"
const FPS := 60.0  ## as animações do Dead Cells rodam a 60 quadros por segundo (a 30 ficava em câmera lenta, parecendo stop motion)
const ALTURA := 100.0  ## altura da caixa de dano, em px do mundo
const LARGURA := 56.0
const GRAVIDADE := 1800.0

static var _metas := {}
static var _texturas := {}

var id := ""
var def := {}
var pos := Vector2.ZERO  ## os pés
var chao_y := 570.0
var x_min := 0.0
var x_max := 1.0e9
var plat := {}  ## a plataforma onde ele está (vazio = chão); some junto com ela
var spawn_x := 0.0
var idx := -1  ## qual item da lista de nascimento da área
var vida := 90.0
var vida_max := 90.0
var vivo := true
var estado := "parado"
var t := 0.0
var dir := -1
var anim := "idle"
var quadro := 0.0
var recarga := 0.0
var flash := 0.0
var alfa := 1.0
var vy := 0.0
var recuo := 0.0
var caindo := false
var _acertou := false
var _tempo_vivo := 0.0


static func meta(pasta: String) -> Dictionary:
	if not _metas.has(pasta):
		var p := PASTA + pasta + "/anim.json"
		var j = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
		_metas[pasta] = j if j is Dictionary else {}
	return _metas[pasta]


static func textura(pasta: String, anim_nome: String) -> Texture2D:
	var chave := pasta + "/" + anim_nome
	if not _texturas.has(chave):
		_texturas[chave] = Arquivos.textura(PASTA + pasta + "/" + anim_nome + "_strip.png")
	return _texturas[chave]


func _init(id_: String, def_: Dictionary, x: float, y: float, plat_ := {}) -> void:
	id = id_
	def = def_
	pos = Vector2(x, y)
	chao_y = y
	spawn_x = x
	plat = plat_
	vida_max = float(def.get("vida", 90.0))
	vida = vida_max
	recarga = randf_range(0.2, 0.9)
	if not plat.is_empty():
		x_min = float(plat["x"]) - float(plat["half_w"]) + 24.0
		x_max = float(plat["x"]) + float(plat["half_w"]) - 24.0
	_tocar(_papel("parado"))


func _papel(p: String) -> String:
	var m: Dictionary = def.get("anim", {})
	return String(m.get(p, m.get("parado", "idle")))


func _tocar(a: String, reiniciar := true) -> void:
	if a == anim and not reiniciar:
		return
	anim = a
	quadro = 0.0


func _total(a: String) -> int:
	var m: Dictionary = meta(String(def["pasta"]))
	return int(m.get(a, {}).get("frames", 1))


## O retângulo onde ele leva golpe.
func caixa() -> Rect2:
	return Rect2(pos.x - LARGURA * 0.5, pos.y - ALTURA, LARGURA, ALTURA)


func atacando() -> bool:
	return estado in ["carga", "ataque"]


## Em volta do golpe em curso (para o aviso piscar): 0 a 1 durante a carga.
func aviso() -> float:
	if estado == "carga":
		return clampf(t / maxf(float(def.get("carga", 0.5)), 0.01), 0.0, 1.0)
	return 0.0


## Avança um passo. `alvo` é a posição dos pés do estagiário; `ativo` é falso quando ele não pode ser atacado (fazendo tarefa,
## em cena) e o monstro só fica parado. Devolve os eventos do passo.
func atualizar(dt: float, alvo: Vector2, ativo: bool) -> Array:
	var ev := []
	if not vivo:
		alfa = maxf(0.0, alfa - dt * 1.4)
		quadro += FPS * dt
		return ev
	_tempo_vivo += dt
	t += dt
	flash = maxf(0.0, flash - dt)
	recarga = maxf(0.0, recarga - dt)
	quadro += FPS * dt
	if caindo:
		vy += GRAVIDADE * dt
		pos.y += vy * dt
		if pos.y > chao_y + 700.0:
			vivo = false
			alfa = 0.0
		return ev
	if absf(recuo) > 1.0:
		pos.x = clampf(pos.x + recuo * dt, x_min, x_max)
		recuo = move_toward(recuo, 0.0, 900.0 * dt)
	var dx := alvo.x - pos.x
	var dist := absf(dx)
	var perto_y := absf(alvo.y - pos.y) < 130.0
	match estado:
		"parado":
			_tocar(_papel("parado"), false)
			if ativo and dist < float(def.get("agro", 500.0)) and perto_y:
				estado = "mover"
				t = 0.0
		"mover":
			if not ativo or not perto_y or dist > float(def.get("agro", 500.0)) * 1.6:
				estado = "parado"
				t = 0.0
				return ev
			dir = 1 if dx > 0.0 else -1
			_tocar(_papel("andar"), false)
			_mover(dx, dist, dt)
			if recarga <= 0.0 and _no_alcance(dist):
				estado = "carga"
				t = 0.0
				_tocar(_papel("carga") if def["anim"].has("carga") else _papel("ataque"))
		"carga":
			dir = 1 if dx > 0.0 else -1
			if not ativo:
				estado = "parado"
				t = 0.0
				return ev
			if t >= float(def.get("carga", 0.5)):
				estado = "ataque"
				t = 0.0
				_acertou = false
				_tocar(_papel("ataque"))
		"ataque":
			var total := _total(anim)
			if def.has("avanco") and t < 0.25:
				pos.x = clampf(pos.x + float(dir) * float(def["avanco"]) * dt, x_min, x_max)
			if not _acertou and quadro >= float(def.get("golpe_quadro", 3)):
				_acertou = true
				ev.append_array(_golpe(alvo))
			if quadro >= float(total) and t >= float(def.get("ataque_dur", 0.0)):
				if not _acertou:
					_acertou = true
					ev.append_array(_golpe(alvo))
				estado = "mover"
				t = 0.0
				recarga = float(def.get("recarga", 1.5))
		"dano":
			if t >= 0.38:
				estado = "mover"
				t = 0.0
	return ev


func _no_alcance(dist: float) -> bool:
	match String(def.get("tipo", "corpo")):
		"arco", "granada":
			var d: Array = def.get("distancia", [250, 450])
			return dist >= float(d[0]) * 0.8 and dist <= float(d[1]) * 1.15
		_:
			return dist <= float(def.get("alcance", 70.0))


func _mover(dx: float, dist: float, dt: float) -> void:
	var v := float(def.get("vel", 70.0))
	var passo := 0.0
	match String(def.get("tipo", "corpo")):
		"arco", "granada":
			var d: Array = def.get("distancia", [250, 450])
			if dist < float(d[0]):
				passo = -signf(dx) * v  # recua
			elif dist > float(d[1]):
				passo = signf(dx) * v
		_:
			if dist > float(def.get("alcance", 70.0)) * 0.7:
				passo = signf(dx) * v
	pos.x = clampf(pos.x + passo * dt, x_min, x_max)


func _golpe(alvo: Vector2) -> Array:
	var dano := float(def.get("dano", 12.0))
	match String(def.get("tipo", "corpo")):
		"arco":
			var o := pos + Vector2(dir * 34.0, -72.0)
			return [{"tipo": "flecha", "pos": o, "vel": Vector2(dir * float(def.get("velocidade_proj", 560.0)), 0.0), "dano": dano, "proj": String(def.get("proj", "flecha"))}]
		"granada":
			var o := pos + Vector2(dir * 28.0, -86.0)
			var tt := 0.85
			var vx := (alvo.x - o.x) / tt
			var vyy := (alvo.y - 40.0 - o.y) / tt - 0.5 * 1200.0 * tt
			return [{"tipo": "granada", "pos": o, "vel": Vector2(vx, vyy), "dano": dano, "raio": float(def.get("raio", 78.0)), "pavio": float(def.get("pavio", 1.25))}]
		"giro":
			var r := float(def.get("alcance", 105.0))
			return [{"tipo": "golpe", "ret": Rect2(pos.x - r, pos.y - 110.0, r * 2.0, 120.0), "dano": dano, "de": pos}]
		_:
			var r := float(def.get("alcance", 72.0))
			var x0 := pos.x if dir > 0 else pos.x - r
			return [{"tipo": "golpe", "ret": Rect2(x0, pos.y - 110.0, r, 120.0), "dano": dano, "de": pos}]


## Leva um golpe do estagiário. Devolve true se morreu.
func receber_golpe(dano: float, de_x: float, forca: float) -> bool:
	if not vivo:
		return false
	vida -= dano
	flash = 0.16
	if vida <= 0.0:
		vivo = false
		estado = "morto"
		_tocar(_papel("queda"))
		recuo = signf(pos.x - de_x) * forca
		return true
	# o golpe interrompe a carga, o jeito de tirar a vez do monstro
	if estado in ["carga", "mover", "parado", "ataque"]:
		estado = "dano"
		t = 0.0
		_tocar(_papel("dano"))
		recuo = signf(pos.x - de_x) * forca
		dir = 1 if de_x > pos.x else -1
	return false


## A plataforma dele caiu.
func cair() -> void:
	if not caindo and vivo:
		caindo = true
		vy = 0.0


func desenhar(ci: CanvasItem, escala_base: float) -> void:
	var pasta := String(def["pasta"])
	var m: Dictionary = meta(pasta).get(anim, {})
	var tex: Texture2D = textura(pasta, anim)
	if m.is_empty() or tex == null:
		return
	var frames := int(m["frames"])
	var q := int(floor(quadro))
	if vivo and (anim == _papel("parado") or anim == _papel("andar") or (estado == "dano" and frames > 12)):
		q = q % frames
	else:
		q = clampi(q, 0, frames - 1)
	var w := float(m["w"])
	var h := float(m["h"])
	var s := escala_base * float(def.get("escala", 1.8))
	var pe: Array = m.get("pe", [w * 0.5, h * 0.5])
	var cor := Color(1, 1, 1, alfa)
	if flash > 0.0:
		cor = Color(2.4, 2.4, 2.4, alfa)
	elif estado == "carga":
		var k := 0.5 + 0.5 * sin(t * 28.0)
		cor = Color(1.0 + 0.9 * k, 1.0 - 0.45 * k, 1.0 - 0.45 * k, alfa)
	# os sprites do Dead Cells olham para a direita; para a esquerda espelha-se o eixo X em torno dos pés
	ci.draw_set_transform(pos, 0.0, Vector2(float(dir_x()), 1.0))
	ci.draw_texture_rect_region(tex, Rect2(Vector2(-float(pe[0]) * s, -float(pe[1]) * s), Vector2(w * s, h * s)), Rect2(q * w, 0.0, w, h), cor)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func dir_x() -> int:
	return 1 if dir > 0 else -1
