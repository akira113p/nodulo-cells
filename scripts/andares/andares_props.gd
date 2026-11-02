extends Node2D
## O mundo vivo dos andares 0–2: adereços que respondem ao [E] (bebedouro, impressora, fliperama do Laboratório e três segredos com
## páginas de lore), balõezinhos dos colegas quando o estagiário rola perto deles e o recorde de tempo da Célula Dourada do Laboratório
## (salvo em user://progresso.cfg). Os dados estão em data/andares_props.json.

const Assets := preload("res://scripts/world/dc_assets.gd")
const Props := preload("res://scripts/andares/props_logica.gd")

const GOLD := Color(1.0, 0.82, 0.38)

var game: Node2D
var controlador: Node
var dados := {}
var sala := ""
var caminho_progresso := Props.PROGRESSO
var progresso := {}
var t := 0.0

var _dica_i := 0
var _papeis: Array = []
var _bolhas: Array = []
var _bolha_espera := 0.0
var _lab_ativo := false
var _lab_t := 0.0
var _celula_feita_antes := false
var prompt_managed_externally := true


func setup(g: Node2D, ctrl: Node) -> void:
	game = g
	controlador = ctrl
	z_index = 4
	dados = Props.carregar()
	progresso = Props.ler_progresso(caminho_progresso)


func on_room_loaded(room_id: String) -> void:
	sala = room_id
	_papeis.clear()
	_bolhas.clear()
	_lab_ativo = false
	_lab_t = 0.0
	_celula_feita_antes = bool(game.completed_missions.get("celula_dourada", false))
	queue_redraw()


func atual() -> Dictionary:
	if game == null or game.dialogue_active or game.quiz_active:
		return {}
	return Props.proximo(sala, game.player.position.x, dados.get("interativos", []))


func prompt_candidate() -> Dictionary:
	var it := atual()
	if it.is_empty():
		return {}
	return {"x": float(it["x"]), "kind": "interaction", "handler_rank": 2,
		"center": Vector2(float(it["x"]), float(game.ground_y) - 215.0), "key": "E",
		"action": String(it.get("rotulo", "Usar"))}


## [E] perto de um adereço. true = tratou a tecla.
func try_interact() -> bool:
	var it := atual()
	if it.is_empty():
		return false
	match String(it["tipo"]):
		"bebedouro":
			game._show_toast("Bebedouro: água gelada. Hidratação também é parte do onboarding.", 3.2)
			if game.dc_sfx != null:
				game.dc_sfx.play("drink", 0.0)
		"impressora":
			var dicas: Array = dados.get("dicas_impressora", [])
			if not dicas.is_empty():
				game._show_toast(String(dicas[_dica_i % dicas.size()]), 4.2)
				_dica_i += 1
			if game.dc_sfx != null:
				game.dc_sfx.play("pick_scroll", 0.0)
			for k in 7:
				_papeis.append({"x": float(it["x"]) - 20.0 + float(k) * 6.0, "y": float(game.ground_y) - 110.0, "vx": -60.0 - 40.0 * float(k % 3), "vy": -120.0 - 30.0 * float(k % 4), "r": float(k), "t": 0.0})
		"fliperama":
			if controlador != null and controlador.has_method("iniciar_arcade"):
				controlador.iniciar_arcade()
		"fora_de_servico":
			game._show_toast("Fliperama em teste: só o do meio está ligado. Experimente!", 3.2)
		"segredo":
			_ler_pagina(int(it["pagina"]))
	return true


func _ler_pagina(i: int) -> void:
	var paginas: Array = dados.get("paginas", [])
	if i < 0 or i >= paginas.size():
		return
	var r := Props.registrar_pagina(progresso.get("paginas", []), i)
	progresso["paginas"] = r["salvas"]
	if bool(r["nova"]):
		Props.gravar_progresso(progresso, caminho_progresso)
		if game.dc_sfx != null:
			game.dc_sfx.play("new_item", 0.0)
	game._show_toast(String(paginas[i]) + ("" if not bool(r["nova"]) else "  (nova! %d/%d)" % [int(r["total"]), paginas.size()]), 6.0)


func _process(delta: float) -> void:
	t += delta
	if game == null or sala == "":
		return
	_bolha_espera = maxf(0.0, _bolha_espera - delta)
	# o estagiário rola perto de um colega: ele reclama
	if game.player.is_rolling and _bolha_espera <= 0.0:
		for npc in game.active_npcs:
			if String(npc.get("missao_id", "")) != "" and String(npc.get("sprite", "")).begins_with("npc_ssf2"):
				continue
			var nx := float(npc.get("x", 0.0))
			if absf(game.player.position.x - nx) < 110.0:
				var falas: Array = dados.get("bolhas_rolamento", [])
				if not falas.is_empty():
					_bolhas.append({"x": nx, "y": float(game.dc_world.npc_rect(npc).position.y) - 10.0, "texto": String(falas[randi() % falas.size()]), "t": 0.0})
					_bolha_espera = 1.6
				break
	for b in _bolhas.duplicate():
		b["t"] = float(b["t"]) + delta
		if float(b["t"]) > 1.5:
			_bolhas.erase(b)
	for p in _papeis.duplicate():
		p["t"] = float(p["t"]) + delta
		p["vy"] = float(p["vy"]) + 700.0 * delta
		p["x"] = float(p["x"]) + float(p["vx"]) * delta
		p["y"] = float(p["y"]) + float(p["vy"]) * delta
		if float(p["t"]) > 1.4:
			_papeis.erase(p)
	_cronometrar_celula(delta)
	queue_redraw()


## O tempo até a Célula Dourada do Laboratório, contado de quando o estagiário sai do elevador; o recorde fica salvo.
func _cronometrar_celula(delta: float) -> void:
	if sala != "laboratorio":
		return
	var feita := bool(game.completed_missions.get("celula_dourada", false))
	if not _lab_ativo and not _celula_feita_antes and not feita and game.player.position.x > 420.0:
		_lab_ativo = true
		_lab_t = 0.0
	if _lab_ativo:
		_lab_t += delta
		if feita:
			_lab_ativo = false
			_celula_feita_antes = true
			var novo := Props.novo_recorde(float(progresso.get("recorde_celula", 0.0)), _lab_t)
			var msg := "Célula Dourada em %s" % Props.formatar_tempo(_lab_t)
			if novo:
				progresso["recorde_celula"] = _lab_t
				Props.gravar_progresso(progresso, caminho_progresso)
				msg += "  —  novo recorde!"
			else:
				msg += "  (recorde: %s)" % Props.formatar_tempo(float(progresso.get("recorde_celula", 0.0)))
			game._show_toast(msg, 4.5)


func _draw() -> void:
	if game == null or sala == "":
		return
	var fonte := Assets.font("adys_12")
	var tam := Assets.font_size("adys_12")
	var px: float = game.player.position.x
	# faíscas discretas nos segredos ainda não lidos, só quando o estagiário está por perto
	for it in dados.get("interativos", []):
		if String(it.get("sala", "")) != sala or String(it["tipo"]) != "segredo":
			continue
		if int(it["pagina"]) in progresso.get("paginas", []) or absf(px - float(it["x"])) > 320.0:
			continue
		var p := Vector2(float(it["x"]) + sin(t * 1.7) * 6.0, float(game.ground_y) - 70.0 + cos(t * 2.3) * 8.0)
		var a := 0.45 + 0.35 * sin(t * 4.0)
		draw_circle(p, 5.0, Color(1.0, 0.9, 0.5, a))
		draw_circle(p, 12.0, Color(1.0, 0.8, 0.3, a * 0.25))
	# o aviso de [E] do adereço mais perto
	var it := atual()
	if not prompt_managed_externally and not it.is_empty():
		var rot := String(it.get("rotulo", ""))
		var w := fonte.get_string_size(rot, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + 58.0
		var c := Vector2(float(it["x"]), float(game.ground_y) - 215.0 + sin(t * 5.0) * 2.0)
		draw_rect(Rect2(c.x - w * 0.5, c.y - 14.0, w, 28.0), Color(0.04, 0.05, 0.08, 0.82))
		draw_rect(Rect2(c.x - w * 0.5, c.y - 14.0, w, 28.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.6), false, 1.5)
		draw_rect(Rect2(c.x - w * 0.5 + 6.0, c.y - 9.0, 20.0, 18.0), Color(0.9, 0.92, 0.95))
		draw_string(fonte, Vector2(c.x - w * 0.5 + 6.0, c.y + 5.0), "E", HORIZONTAL_ALIGNMENT_CENTER, 20.0, tam, Color(0.08, 0.09, 0.11))
		draw_string(fonte, Vector2(c.x - w * 0.5 + 34.0, c.y + 5.0), rot, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color.WHITE)
	for p in _papeis:
		draw_set_transform(Vector2(float(p["x"]), float(p["y"])), float(p["r"]) + float(p["t"]) * 5.0, Vector2.ONE)
		draw_rect(Rect2(-8, -11, 16, 22), Color(0.96, 0.96, 0.9, clampf(1.4 - float(p["t"]), 0.0, 1.0)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for b in _bolhas:
		var k := clampf(minf(float(b["t"]) / 0.15, (1.5 - float(b["t"])) / 0.3), 0.0, 1.0)
		var texto := String(b["texto"])
		var w := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + 22.0
		var c := Vector2(float(b["x"]), float(b["y"]) - 16.0 - float(b["t"]) * 10.0)
		draw_rect(Rect2(c.x - w * 0.5, c.y - 14.0, w, 26.0), Color(1, 1, 1, 0.95 * k))
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - 6.0, c.y + 12.0), Vector2(c.x + 6.0, c.y + 12.0), Vector2(c.x, c.y + 20.0)]), Color(1, 1, 1, 0.95 * k))
		draw_string(fonte, Vector2(c.x - w * 0.5 + 11.0, c.y + 4.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0.1, 0.1, 0.12, k))
