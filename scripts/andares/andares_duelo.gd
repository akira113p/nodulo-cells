extends "res://scripts/andares/andares_tela.gd"
## Duelo do Colecionador no andar 5: no lugar do quiz de uma pergunta, cinco perguntas sobre o onboarding. Acertar tira 1
## ponto da paciência dele (são 5); errar risca a opção e ele lança células pelo chão e na altura da cabeça, que o estagiário
## desvia de verdade no cenário (pulo e rolamento). Três acertos das células zeram as vidas: a rodada recomeça sem perder o
## progresso. Vencer conclui a missão pelo mesmo caminho do quiz antigo (game._answer_quiz). Esc desiste.
## A lógica está em duelo_logica.gd; os textos e as perguntas, em data/andares_desafios.json (seção "duelo").

const Duelo := preload("res://scripts/andares/duelo_logica.gd")

const COLECIONADOR_X := 980.0
const ARENA_X := 640.0
const VEL_PROJETIL := 300.0
const PAINEL := Rect2(150, 430, 980, 268)

var game: Node2D
var dados := {}
var npc := {}
var e := {}
var fase := "intro"  # intro, pergunta, explicacao, ataque, derrota, vitoria
var projeteis: Array = []
var agenda: Array = []

var _mundo: Node2D
var _fx_mundo: Node2D
var _fala := ""
var _ultimo := {}
var _t_fase := 0.0
var _t_ataque := 0.0
var _semente := 11
var _inv := 0.0
var _hit_t := 0.0
var _parts: Array = []  ## partículas dos efeitos: {t, pos, vel, vida, max, cor, r, g}
var _carga := 0.0  ## segundos que faltam para o próximo disparo, enquanto o Colecionador carrega
var _avisou := false
var _hitstop := 0.0
const VEL_SAIDA := 1050.0  ## a célula sai disparada e freia até VEL_PROJETIL
const TEMPO_CARGA := 0.4


func iniciar(g: Node2D, o_npc: Dictionary, d: Dictionary) -> void:
	game = g
	npc = o_npc
	dados = d
	escurecer = false
	e = Duelo.novo(d.get("perguntas", []), int(d.get("vidas", Duelo.VIDAS)))
	_fala = String((d.get("falas", {}) as Dictionary).get("inicio", ""))
	_mundo = Node2D.new()
	_mundo.z_index = 30
	_mundo.draw.connect(_desenhar_mundo)
	game.add_child(_mundo)
	_fx_mundo = Fx.new()
	_mundo.add_child(_fx_mundo)
	# o estagiário vai para o meio da sala, longe do Colecionador, para ter espaço de desviar
	if absf(game.player.position.x - ARENA_X) > 40.0:
		var tw := create_tween()
		tw.tween_property(game.player, "position:x", ARENA_X, 0.6)


func _exit_tree() -> void:
	if _mundo != null and is_instance_valid(_mundo):
		_mundo.queue_free()


## Durante os ataques o estagiário se mexe; o resto do duelo ele fica parado.
func libera_o_jogador() -> bool:
	return fase == "ataque"


func resultado(venceu: bool, desistiu := false) -> Dictionary:
	return {"venceu": venceu, "desistiu": desistiu, "vidas": int(e.get("vidas", 0)), "paciencia": int(e.get("paciencia", 0))}


func concluir(venceu: bool, desistiu := false) -> void:
	terminou.emit(resultado(venceu, desistiu))


# --- lógica da tela -----------------------------------------------------------------------------------

func _ir(nova: String) -> void:
	fase = nova
	_t_fase = 0.0


func _falas(chave: String) -> Array:
	return (dados.get("falas", {}) as Dictionary).get(chave, [])


func _frase(chave: String, indice: int) -> String:
	var l := _falas(chave)
	return String(l[posmod(indice, l.size())]) if not l.is_empty() else ""


func comecar() -> void:
	if fase == "intro":
		_fala = ""
		_ir("pergunta")


## Escolhe a opção `escolha` (0..2) da pergunta atual.
func responder(escolha: int) -> void:
	if fase != "pergunta":
		return
	var r: Dictionary = Duelo.responder(e, escolha)
	if bool(r.get("ignorada", false)):
		return
	_ultimo = r
	var alvo := Vector2(COLECIONADOR_X, game.ground_y - 100.0)
	if bool(r["certo"]):
		_fala = _frase("certo", int(e["i"]) - 1)
		_fx_mundo.tocar("acerto_magico", alvo, 1.3)
		clarear(Color(0.4, 1.0, 0.6, 0.1))
		_ir("explicacao")
	else:
		_fala = _frase("errado", (e["riscadas"] as Array).size() + int(e["i"]))
		_semente += 7
		agenda = Duelo.novo_ataque(_semente)
		projeteis.clear()
		_t_ataque = 0.0
		_inv = 0.0
		clarear(Color(1.0, 0.25, 0.2, 0.2))
		_ir("ataque")


func _depois_da_explicacao() -> void:
	if bool(e["venceu"]):
		_fala = String((dados.get("falas", {}) as Dictionary).get("vitoria", ""))
		_ir("vitoria")
	else:
		_fala = ""
		_ir("pergunta")


func _atualizar(delta: float) -> void:
	_t_fase += delta
	_inv = maxf(0.0, _inv - delta)
	_hit_t = maxf(0.0, _hit_t - delta)
	_particulas(delta)
	match fase:
		"ataque":
			_passo_do_ataque(delta)
		"explicacao":
			if _t_fase >= 2.8:
				_depois_da_explicacao()
		"derrota":
			if _t_fase >= 2.6:
				Duelo.reiniciar_rodada(e)
				_fala = ""
				_ir("pergunta")
		"vitoria":
			if _t_fase >= 3.4:
				concluir(true)
	_mundo.queue_redraw()


func _corpo_do_jogador() -> Rect2:
	var p: Vector2 = game.player.position
	return Rect2(p.x - 16.0, p.y - 92.0, 32.0, 92.0)


func _passo_do_ataque(delta: float) -> void:
	if _hitstop > 0.0:  # quadro congelado no impacto: nada anda por um instante
		_hitstop -= delta
		return
	_t_ataque += delta
	if not agenda.is_empty() and not _avisou and float(agenda[0]["t"]) - _t_ataque <= TEMPO_CARGA:
		_avisou = true
		_carga = TEMPO_CARGA
		_som("electric", 0.7, -2.0)
	_carga = maxf(0.0, _carga - delta)
	while not agenda.is_empty() and float(agenda[0]["t"]) <= _t_ataque:
		var a: Dictionary = agenda.pop_front()
		_avisou = false
		var y: float = game.ground_y - (158.0 if bool(a["alto"]) else 24.0)
		var saida := Vector2(COLECIONADOR_X - 50.0, y)
		projeteis.append({"pos": saida, "alto": bool(a["alto"]), "v": VEL_SAIDA, "trilha": [], "fagulha": 0.0})
		_fx_mundo.tocar("lancamento", Vector2(COLECIONADOR_X - 50.0, game.ground_y - 90.0), 1.0, Color(1.0, 0.85, 0.4))
		_lancar(saida)
	var corpo := _corpo_do_jogador()
	for p in projeteis.duplicate():
		var pos: Vector2 = p["pos"]
		p["v"] = lerpf(float(p["v"]), VEL_PROJETIL, 1.0 - exp(-7.0 * delta))
		pos.x -= float(p["v"]) * delta
		p["pos"] = pos
		var tr: Array = p["trilha"]
		tr.push_front(pos)
		if tr.size() > 7:
			tr.pop_back()
		p["fagulha"] = float(p["fagulha"]) - delta
		if float(p["fagulha"]) <= 0.0:
			p["fagulha"] = 0.05
			_faiscas(pos, 1, 0.0, 0.7, 60.0, 160.0, Color(1.0, 0.8, 0.35), 0.3, 260.0)
		if _inv <= 0.0 and Duelo.acertou_projetil(corpo, Rect2(pos - Vector2(14, 14), Vector2(28, 28))):
			_levou_dano(p)
		elif pos.x < 60.0:
			_impacto(Vector2(64.0, pos.y), false)
			projeteis.erase(p)
	if fase != "ataque":
		return
	if agenda.is_empty() and projeteis.is_empty():
		Duelo.fim_do_ataque(e)
		_fala = ""
		_ir("pergunta")


func _levou_dano(p: Dictionary) -> void:
	var ponto: Vector2 = p["pos"]
	Duelo.tomar_dano(e)
	projeteis.erase(p)
	_inv = 0.6
	_hit_t = 0.4
	chacoalhar(0.8)
	clarear(Color(1.0, 0.2, 0.15, 0.3))
	if game.dc_fx != null:
		game.dc_fx.shake(5.0, 0.25)
	var onde: Vector2 = game.player.position + Vector2(0.0, -50.0)
	_fx_mundo.tocar("impacto", onde, 1.3)
	_impacto(ponto, true)
	if "velocity" in game.player:  # o golpe empurra o estagiário para longe de quem lançou
		game.player.velocity.x = -330.0
		game.player.velocity.y = minf(float(game.player.velocity.y), -170.0)
	if game.player is CanvasItem:
		var tw := create_tween()
		(game.player as CanvasItem).modulate = Color(1.0, 0.45, 0.4)
		tw.tween_property(game.player, "modulate", Color.WHITE, 0.3)
	if String(e["estado"]) == "derrota":
		projeteis.clear()
		agenda.clear()
		_fala = String((dados.get("falas", {}) as Dictionary).get("derrota", ""))
		_ir("derrota")


# --- entrada ------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_clique(event.position)
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if k == KEY_ESCAPE:
		concluir(false, true)
		return
	match fase:
		"intro":
			if k in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				comecar()
		"pergunta":
			if k in [KEY_1, KEY_KP_1]:
				responder(0)
			elif k in [KEY_2, KEY_KP_2]:
				responder(1)
			elif k in [KEY_3, KEY_KP_3]:
				responder(2)
		"explicacao":
			if k in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				_depois_da_explicacao()
		"vitoria":
			if k in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				concluir(true)


func _linhas_de_opcao() -> Array[Rect2]:
	var saida: Array[Rect2] = []
	for k in 3:
		saida.append(Rect2(PAINEL.position.x + 40.0, PAINEL.position.y + 136.0 + k * 42.0, PAINEL.size.x - 80.0, 36.0))
	return saida


func _clique(p: Vector2) -> void:
	match fase:
		"intro":
			comecar()
		"pergunta":
			var linhas := _linhas_de_opcao()
			for k in 3:
				if linhas[k].has_point(p):
					responder(k)
		"explicacao":
			_depois_da_explicacao()
		"vitoria":
			concluir(true)


# --- desenho ------------------------------------------------------------------------------------------

func _desenhar_mundo() -> void:
	if game == null:
		return
	# uma aura dourada no Colecionador enquanto ele lança; as células deixam um rastro
	var centro := Vector2(COLECIONADOR_X, game.ground_y - 100.0)
	var glow := Assets.tex("fx", "glow_yellow")
	if fase == "ataque" and glow != null:
		var k := 0.6 + 0.4 * sin(t * 12.0)
		_mundo.draw_texture_rect(glow, Rect2(centro - Vector2(150, 150), Vector2(300, 300)), false, Color(1, 0.85, 0.4, 0.45 * k))
	_desenhar_efeitos()
	var cel := Assets.prop("cell", false)
	for p in projeteis:
		var pos: Vector2 = p["pos"]
		if glow != null:
			_mundo.draw_texture_rect(glow, Rect2(pos - Vector2(64, 64), Vector2(128, 128)), false, Color(1, 0.8, 0.3, 0.8))
		for k in 4:
			_mundo.draw_circle(pos + Vector2(float(k + 1) * 14.0, sin(t * 20.0 + k) * 2.0), 6.0 - k, Color(1.0, 0.85, 0.4, 0.5 - float(k) * 0.1))
		if cel != null:
			var tam := Vector2(cel.get_width(), cel.get_height()) * 1.8
			_mundo.draw_set_transform(pos, t * 6.0, Vector2.ONE)
			_mundo.draw_texture_rect(cel, Rect2(-tam * 0.5, tam), false, Color(1.6, 1.3, 0.6))
			_mundo.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			_mundo.draw_circle(pos, 14.0, Color(1.0, 0.85, 0.4))
		if bool(p["alto"]):
			# aviso: este passa por cima de quem está no chão
			_mundo.draw_line(Vector2(pos.x, pos.y + 18.0), Vector2(pos.x, game.ground_y), Color(1.0, 0.6, 0.3, 0.25), 2.0)


# --- lançamento e impacto -----------------------------------------------------------------------------

func _som(nome: String, tom: float, db: float) -> void:
	var sfx = game.get("dc_sfx") if game != null else null
	if sfx != null:
		sfx.play(nome, 0.08, db, tom)


## Faíscas que saem de `pos` para o lado `ang` (rad) abrindo `abertura` (rad), com velocidade entre `vmin` e `vmax` e gravidade `g`.
func _faiscas(pos: Vector2, n: int, ang: float, abertura: float, vmin: float, vmax: float, cor: Color, vida: float, g: float) -> void:
	for k in n:
		var a := ang + randf_range(-abertura, abertura)
		var v := randf_range(vmin, vmax)
		_parts.append({"t": "fagulha", "pos": pos, "vel": Vector2.from_angle(a) * v, "vida": vida * randf_range(0.7, 1.2), "max": vida, "cor": cor, "r": randf_range(1.5, 3.0), "g": g})


## O disparo: clarão na mão do Colecionador, anel de choque, leque de faíscas para onde a célula vai, poeira e um tranco na câmera.
func _lancar(pos: Vector2) -> void:
	_parts.append({"t": "clarao", "pos": pos, "vel": Vector2.ZERO, "vida": 0.14, "max": 0.14, "cor": Color(1.0, 0.95, 0.75), "r": 54.0, "g": 0.0})
	_parts.append({"t": "anel", "pos": pos, "vel": Vector2.ZERO, "vida": 0.32, "max": 0.32, "cor": Color(1.0, 0.8, 0.35), "r": 110.0, "g": 0.0})
	_faiscas(pos, 14, PI, 0.55, 260.0, 620.0, Color(1.0, 0.85, 0.4), 0.4, 320.0)
	_faiscas(pos, 5, -PI * 0.5, 0.9, 40.0, 120.0, Color(0.9, 0.85, 0.75, 0.6), 0.5, -60.0)
	if game.dc_fx != null:
		game.dc_fx.shake(3.0, 0.14)
	_som("electric", 1.35, -1.0)


## O impacto: clarão grande, dois anéis, faíscas para todo lado e cacos da célula que caem; no estagiário também congela um instante.
func _impacto(pos: Vector2, no_jogador: bool) -> void:
	var f := 1.0 if no_jogador else 0.55
	_parts.append({"t": "clarao", "pos": pos, "vel": Vector2.ZERO, "vida": 0.12, "max": 0.12, "cor": Color(1.0, 0.97, 0.85), "r": 70.0 * f, "g": 0.0})
	_parts.append({"t": "anel", "pos": pos, "vel": Vector2.ZERO, "vida": 0.36, "max": 0.36, "cor": Color(1.0, 0.85, 0.45), "r": 150.0 * f, "g": 0.0})
	_parts.append({"t": "anel", "pos": pos, "vel": Vector2.ZERO, "vida": 0.24, "max": 0.24, "cor": Color(1.0, 0.4, 0.3), "r": 80.0 * f, "g": 0.0})
	var lado := 0.0 if no_jogador else PI
	_faiscas(pos, int(22.0 * f), lado - PI * 0.5 if not no_jogador else 0.0, PI if no_jogador else 0.9, 140.0, 520.0 * f + 120.0, Color(1.0, 0.82, 0.35), 0.55, 520.0)
	for k in int(10.0 * f):
		_parts.append({"t": "caco", "pos": pos, "vel": Vector2.from_angle(randf_range(-PI, 0.0)) * randf_range(120.0, 380.0), "vida": 0.7, "max": 0.7, "cor": Color(1.0, 0.8, 0.3), "r": randf_range(2.0, 4.5), "g": 900.0})
	if no_jogador:
		_hitstop = 0.07
		_som("stomp", 0.85, -0.5)
	else:
		_som("stomp", 1.2, -5.0)
		if game.dc_fx != null:
			game.dc_fx.shake(2.0, 0.1)


func _particulas(delta: float) -> void:
	var k := 0.12 if _hitstop > 0.0 else 1.0  # durante o quadro congelado as partículas quase não andam
	for q in _parts.duplicate():
		q["vida"] = float(q["vida"]) - delta * k
		q["pos"] = (q["pos"] as Vector2) + (q["vel"] as Vector2) * delta * k
		q["vel"] = (q["vel"] as Vector2) + Vector2(0.0, float(q["g"])) * delta * k
		if float(q["vida"]) <= 0.0:
			_parts.erase(q)


func _desenhar_efeitos() -> void:
	if _carga > 0.0 and not agenda.is_empty():  # carregando: um anel fecha na mão do Colecionador e o brilho cresce
		var a := 1.0 - _carga / TEMPO_CARGA
		var mao := Vector2(COLECIONADOR_X - 50.0, game.ground_y - (158.0 if bool(agenda[0]["alto"]) else 24.0))
		_mundo.draw_arc(mao, lerpf(90.0, 12.0, a), 0.0, TAU, 32, Color(1.0, 0.85, 0.4, 0.35 + 0.5 * a), 2.0 + 2.0 * a)
		_mundo.draw_circle(mao, 6.0 + 16.0 * a, Color(1.0, 0.95, 0.7, 0.4 + 0.5 * a))
	for p in projeteis:  # rastro: cópias que ficam para trás, esticadas pela velocidade da célula
		var tr: Array = p["trilha"]
		for i in tr.size():
			var f := 1.0 - float(i) / float(tr.size())
			_mundo.draw_circle(tr[i], 12.0 * f, Color(1.0, 0.8, 0.3, 0.32 * f))
		var esticar := clampf(float(p["v"]) / 120.0, 1.0, 8.0)
		_mundo.draw_line(p["pos"], (p["pos"] as Vector2) + Vector2(esticar * 9.0, 0.0), Color(1.0, 0.95, 0.7, 0.8), 7.0)
	for q in _parts:
		var a := 1.0 - float(q["vida"]) / float(q["max"])
		var cor: Color = q["cor"]
		var pos: Vector2 = q["pos"]
		match String(q["t"]):
			"clarao":
				_mundo.draw_circle(pos, float(q["r"]) * (0.5 + 0.5 * a), Color(cor, 1.0 - a))
				for r in 6:
					var d := Vector2.from_angle(float(r) * TAU / 6.0 + 0.3)
					_mundo.draw_line(pos, pos + d * float(q["r"]) * (1.0 + a), Color(cor, 0.9 * (1.0 - a)), 3.0)
			"anel":
				_mundo.draw_arc(pos, float(q["r"]) * sqrt(a), 0.0, TAU, 40, Color(cor, 1.0 - a), 1.0 + 5.0 * (1.0 - a))
			"fagulha":
				_mundo.draw_line(pos, pos - (q["vel"] as Vector2) * 0.035, Color(cor, 1.0 - a), float(q["r"]))
			"caco":
				_mundo.draw_rect(Rect2(pos - Vector2.ONE * float(q["r"]), Vector2.ONE * float(q["r"]) * 2.0), Color(cor, 1.0 - a))


func _desenhar_tela(c: CanvasItem) -> void:
	_desenhar_status(c)
	if fase == "ataque":
		# embaixo, para não cobrir o que acontece no cenário
		txt(c, "berylium_27", Vector2(0, 636.0), "DESVIE!", VERMELHO, HORIZONTAL_ALIGNMENT_CENTER, VP.x)
		txt(c, "adys_12", Vector2(0, 660.0), "Espaço pula  •  Shift rola  •  os que passam alto não pedem pulo", Color(0.9, 0.9, 0.9), HORIZONTAL_ALIGNMENT_CENTER, VP.x)
		if _fala != "":
			txt(c, "dosis_18", Vector2(0, 690.0), "Colecionador: " + _fala, GOLD, HORIZONTAL_ALIGNMENT_CENTER, VP.x)
		return
	caixa(c, "box_collector", PAINEL, 10, Color(1, 1, 1, 0.98))
	match fase:
		"intro":
			_painel_texto(c, "Desafio do Colecionador", "Colecionador: " + _fala, "começar")
		"pergunta":
			_painel_pergunta(c)
		"explicacao":
			_painel_texto(c, "CERTO!", String(_ultimo.get("explicacao", "")), "próxima", VERDE, _fala)
		"derrota":
			_painel_texto(c, "SUAS CÉLULAS ACABARAM", _fala, "", VERMELHO)
		"vitoria":
			_painel_texto(c, "DESAFIO CONCLUÍDO", _fala, "continuar", GOLD)


func _desenhar_status(c: CanvasItem) -> void:
	# paciência do Colecionador (5 células) e as vidas do estagiário (3), no alto da tela
	var total := (e.get("perguntas", []) as Array).size()
	var x0 := VP.x * 0.5 - float(total) * 17.0
	txt(c, "adys_12", Vector2(0, 84.0), "PACIÊNCIA DO COLECIONADOR", GOLD, HORIZONTAL_ALIGNMENT_CENTER, VP.x)
	for k in total:
		var viva := k < int(e.get("paciencia", 0))
		var cor := GOLD if viva else Color(0.25, 0.25, 0.3)
		var r := Rect2(x0 + float(k) * 34.0, 92.0, 26.0, 14.0)
		c.draw_rect(r.grow(2.0), Color(0, 0, 0, 0.7))
		c.draw_rect(r, cor)
	var vmax := int(e.get("vidas_max", 3))
	txt(c, "adys_12", Vector2(0, 128.0), "SUAS CÉLULAS", TEAL, HORIZONTAL_ALIGNMENT_CENTER, VP.x)
	var xv := VP.x * 0.5 - float(vmax) * 14.0
	for k in vmax:
		var viva := k < int(e.get("vidas", 0))
		var cor2 := VERDE if viva else Color(0.25, 0.25, 0.3)
		if _hit_t > 0.0 and k == int(e.get("vidas", 0)):
			cor2 = VERMELHO
		var rr := Rect2(xv + float(k) * 28.0, 134.0, 22.0, 10.0)
		c.draw_rect(rr.grow(2.0), Color(0, 0, 0, 0.7))
		c.draw_rect(rr, cor2)


func _painel_texto(c: CanvasItem, titulo: String, corpo: String, dica: String, cor_titulo := GOLD, extra := "") -> void:
	txt(c, "berylium_27", Vector2(PAINEL.position.x, PAINEL.position.y + 50.0), titulo, cor_titulo, HORIZONTAL_ALIGNMENT_CENTER, PAINEL.size.x)
	var n := paragrafo(c, "dosis_18", Vector2(PAINEL.position.x + 60.0, PAINEL.position.y + 96.0), corpo, PAINEL.size.x - 120.0, Color.WHITE, 4)
	if extra != "":
		paragrafo(c, "dosis_18", Vector2(PAINEL.position.x + 60.0, PAINEL.position.y + 96.0 + float(n) * 26.0 + 14.0), "Colecionador: " + extra, PAINEL.size.x - 120.0, GOLD, 2)
	if dica != "":
		var w := tecla(c, Vector2(PAINEL.end.x - 190.0, PAINEL.end.y - 44.0), "E")
		txt(c, "adys_12", Vector2(PAINEL.end.x - 190.0 + w + 8.0, PAINEL.end.y - 26.0), dica, Color(0.8, 0.9, 0.9))


func _painel_pergunta(c: CanvasItem) -> void:
	var p: Dictionary = Duelo.pergunta_atual(e)
	if p.is_empty():
		return
	txt(c, "berylium_27", Vector2(PAINEL.position.x, PAINEL.position.y + 40.0), "Desafio do Colecionador  •  %s" % String(p.get("tema", "")), GOLD, HORIZONTAL_ALIGNMENT_CENTER, PAINEL.size.x)
	if _fala != "":
		txt(c, "dosis_18", Vector2(PAINEL.position.x, PAINEL.position.y + 66.0), "Colecionador: " + _fala, TEAL, HORIZONTAL_ALIGNMENT_CENTER, PAINEL.size.x)
	paragrafo(c, "dosis_18", Vector2(PAINEL.position.x + 50.0, PAINEL.position.y + 98.0), String(p["pergunta"]), PAINEL.size.x - 100.0, Color.WHITE, 2)
	var linhas := _linhas_de_opcao()
	var riscadas: Array = e.get("riscadas", [])
	for k in 3:
		var r := linhas[k]
		var cortada := k in riscadas
		caixa(c, "box_validation", r, 6, Color(1, 1, 1, 0.45 if cortada else 1.0))
		var kw := tecla(c, r.position + Vector2(10.0, 6.0), str(k + 1), 0.5 if cortada else 1.0)
		var cor := Color(0.55, 0.5, 0.45) if cortada else Color(1.0, 0.94, 0.75)
		txt(c, "dosis_18", r.position + Vector2(kw + 22.0, 25.0), String((p["opcoes"] as Array)[k]), cor, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - kw - 40.0)
		if cortada:
			c.draw_line(r.position + Vector2(kw + 22.0, 19.0), r.position + Vector2(r.size.x - 20.0, 19.0), VERMELHO, 2.0)
