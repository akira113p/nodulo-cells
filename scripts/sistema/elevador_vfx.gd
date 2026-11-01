extends "res://scripts/andares/andares_tela.gd"
## O elevador por cima do jogo (criado pelo sistema.gd; nenhum gancho no resto):
##  - viagem: linhas de velocidade na cor do universo de destino, faíscas nos trilhos, clarão a cada andar que passa (no máximo 2 por
##    segundo), vinheta que aperta com a velocidade, visor neon com o andar e uma onda de luz na chegada;
##  - planta: com o painel aberto, em vez da lista, um corte do prédio com os andares empilhados, a cabine que desliza até o andar
##    escolhido, a célula de cada universo e o que falta para liberar. As teclas continuam sendo as do dc_elevator (W/S/E/Esc).
## As contas (`linhas`, `pode_piscar`, `y_do_andar`) são puras e testadas. "Reduzir efeitos" corta os clarões e metade da força.

const Celulas := preload("res://scripts/andares/celulas_logica.gd")
const INTERVALO_CLARAO := 0.5

var game: Node = null
var _cab_y := -1.0
var _elevador_clarao := 0.0
var _ultimo_clarao := -9.0
var _andar_antes := 99
var _tempo := 0.0
var _faiscas: Array = []


func _ready() -> void:
	super._ready()
	layer = 26
	escurecer = false


## Linhas de velocidade: `n` riscos que correm na vertical (`direcao` +1 desce na tela, -1 sobe). Os do meio da tela ficam mais fracos.
static func linhas(tempo: float, velocidade: float, direcao: float, n: int, vp: Vector2) -> Array:
	var saida: Array = []
	velocidade = clampf(velocidade, 0.0, 1.0)
	for i in n:
		var h := fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)
		var h2 := fposmod(sin(float(i) * 78.233) * 24634.6345, 1.0)
		var x := h * vp.x
		var comprimento := (30.0 + 240.0 * h2) * velocidade
		var y := fposmod(h2 * vp.y + direcao * tempo * (700.0 + 1900.0 * velocidade) * (0.6 + 0.8 * h), vp.y + comprimento) - comprimento
		var borda := clampf(absf(x - vp.x * 0.5) / (vp.x * 0.5), 0.0, 1.0)
		saida.append({"x": x, "y": y, "comprimento": comprimento, "alfa": (0.08 + 0.3 * velocidade) * (0.35 + 0.65 * borda)})
	return saida


## Um clarão novo só quando o andar do visor mudou e passou ao menos INTERVALO_CLARAO desde o último (limite de flashes).
static func pode_piscar(andar_antes: int, andar_agora: int, desde_o_ultimo: float) -> bool:
	return andar_antes != andar_agora and desde_o_ultimo >= INTERVALO_CLARAO


## Y do centro da linha `i` (0 = topo) de `n` linhas empilhadas na área `area`.
static func y_do_andar(i: int, n: int, area: Rect2) -> float:
	return area.position.y + (float(i) + 0.5) * area.size.y / float(maxi(n, 1))


func _reduzido() -> bool:
	var s = game.get("sistema") if game != null else null
	return s != null and bool(s.opcoes.get("reduzir_efeitos", false))


func _cor_do_destino() -> Color:
	var el = game.dc_elevator
	var lista := Celulas.lista()
	var idx := int(el.get("_target")) if el.get("_target") != null else -1
	if idx >= 0 and idx < lista.size():
		return Color.html(String(lista[idx]["cor"]))
	return GOLD


func _atualizar(delta: float) -> void:
	_tempo += delta
	_elevador_clarao = maxf(0.0, _elevador_clarao - delta * 4.0)
	var el = game.dc_elevator if game != null else null
	if el == null:
		return
	if el.is_traveling():
		var f: int = el.display_floor()
		if pode_piscar(_andar_antes, f, _tempo - _ultimo_clarao) and not _reduzido():
			_elevador_clarao = 1.0
			_ultimo_clarao = _tempo
		_andar_antes = f
		var v := sin(PI * float(el.travel_progress()))
		for k in range(int(8.0 * v * delta * 60.0 / 6.0)):
			if _faiscas.size() < 60:
				var lado := -1.0 if randf() < 0.5 else 1.0
				_faiscas.append({"p": Vector2(640.0 + lado * 150.0, randf() * 720.0), "v": Vector2(lado * randf_range(40.0, 260.0), randf_range(-200.0, 120.0)), "t": randf_range(0.25, 0.6)})
	else:
		_andar_antes = 99
	for s in _faiscas:
		s["v"] += Vector2(0.0, 900.0) * delta
		s["p"] += s["v"] * delta
		s["t"] -= delta
	_faiscas = _faiscas.filter(func(s): return float(s["t"]) > 0.0)
	if el.menu_open:
		var lista: Array = el.floors()
		var alvo := y_do_andar(int(el.selected), lista.size(), PLANTA)
		_cab_y = alvo if _cab_y < 0.0 else lerpf(_cab_y, alvo, clampf(delta * 12.0, 0.0, 1.0))
	else:
		_cab_y = -1.0


const PLANTA := Rect2(190, 96, 520, 476)


func _desenhar_tela(c: CanvasItem) -> void:
	var el = game.dc_elevator if game != null else null
	if el == null:
		return
	if el.menu_open:
		_planta(c, el)
	elif el.is_traveling():
		_viagem(c, el)
	elif float(el.ding) > 0.0:
		_chegada(c, float(el.ding))


# --- viagem -------------------------------------------------------------------------------------------

func _viagem(c: CanvasItem, el: Node) -> void:
	var p: float = el.travel_progress()
	var v := pow(sin(PI * p), 0.8)
	var forca := 0.5 if _reduzido() else 1.0
	var cor := _cor_do_destino()
	var desce := 1.0 if el.to_floor > el.from_floor else -1.0  # subir faz o poço descer na tela
	for l in linhas(_tempo, v, desce, 46, VP):
		var a := float(l["alfa"]) * forca
		c.draw_line(Vector2(l["x"], l["y"]), Vector2(l["x"], float(l["y"]) + float(l["comprimento"])), Color(cor.lerp(Color.WHITE, 0.5), a), 3.0)
	# vinheta que aperta com a velocidade
	var barra := 70.0 * v * forca
	c.draw_rect(Rect2(0, 0, VP.x, barra), Color(0, 0, 0, 0.35))
	c.draw_rect(Rect2(0, VP.y - barra, VP.x, barra), Color(0, 0, 0, 0.35))
	c.draw_rect(Rect2(0, 0, VP.x, VP.y), Color(cor, 0.05 * v * forca))
	if not _reduzido():
		for s in _faiscas:
			var q := clampf(float(s["t"]) / 0.4, 0.0, 1.0)
			c.draw_line(s["p"], s["p"] - (s["v"] as Vector2) * 0.03, Color(1.0, 0.8, 0.4, q), 2.0)
		if _elevador_clarao > 0.0:
			var y := VP.y * 0.5 + desce * (1.0 - _elevador_clarao) * 160.0
			c.draw_rect(Rect2(0, y - 40.0, VP.x, 80.0), Color(1.0, 0.95, 0.8, 0.16 * _elevador_clarao))
	# visor neon: seta e andar, em brilho
	var f: int = el.display_floor()
	var rotulo := "T" if f == 0 else ("S" if f < 0 else "%d" % f)
	var seta := "▲" if el.to_floor > el.from_floor else "▼"
	var pos := Vector2(VP.x - 300.0, 104.0)
	for k in 3:
		txt(c, "berylium_48", pos, "%s %s" % [seta, rotulo], Color(cor, 0.08 * float(3 - k)), HORIZONTAL_ALIGNMENT_RIGHT, 220.0 + float(k) * 4.0)
	txt(c, "berylium_48", pos, "%s %s" % [seta, rotulo], cor.lerp(Color.WHITE, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, 220.0)


func _chegada(c: CanvasItem, ding: float) -> void:
	var cor := _cor_do_destino()
	var f := 1.0 - ding
	for k in 3:
		c.draw_arc(VP * 0.5, 80.0 + 520.0 * f + float(k) * 24.0, 0.0, TAU, 64, Color(cor, 0.3 * ding), 4.0)
	if not _reduzido():
		c.draw_rect(Rect2(VP.x * 0.5 - 150.0, 0, 300.0, VP.y), Color(1.0, 0.95, 0.8, 0.07 * ding))


# --- planta -------------------------------------------------------------------------------------------

func _planta(c: CanvasItem, el: Node) -> void:
	var lista: Array = el.floors()
	var salas: Array = game.config.get("salas", [])
	var celulas := Celulas.lista()
	c.draw_rect(Rect2(Vector2.ZERO, VP), Color(0.02, 0.05, 0.09, 1.0))
	for gx in range(0, 1280, 40):
		c.draw_line(Vector2(gx, 0), Vector2(gx, 720), Color(TEAL, 0.05), 1.0)
	for gy in range(0, 720, 40):
		c.draw_line(Vector2(0, gy), Vector2(1280, gy), Color(TEAL, 0.05), 1.0)
	txt(c, "berylium_27", Vector2(0, 62.0), "PLANTA DO PRÉDIO", GOLD, HORIZONTAL_ALIGNMENT_CENTER, VP.x)
	var n := lista.size()
	var rh := PLANTA.size.y / float(n)
	# poço e cabine
	var poco := Rect2(PLANTA.position.x - 64.0, PLANTA.position.y, 44.0, PLANTA.size.y)
	c.draw_rect(poco, Color(0.04, 0.07, 0.11))
	c.draw_rect(poco, Color(TEAL, 0.5), false, 2.0)
	for dx in [14.0, 30.0]:
		c.draw_line(Vector2(poco.position.x + dx, poco.position.y), Vector2(poco.position.x + dx, poco.end.y), Color(0.4, 0.45, 0.55), 1.0)
	for i in n:
		var idx: int = lista[i]
		var room: Dictionary = salas[idx]
		var r := Rect2(PLANTA.position.x, PLANTA.position.y + float(i) * rh + 3.0, PLANTA.size.x, rh - 6.0)
		var aqui: bool = idx == game.current_room_idx
		var falta: String = el.blocking_mission(idx)
		var cor := Color.html(String(celulas[mini(idx, celulas.size() - 1)]["cor"])) if not celulas.is_empty() else GOLD
		var fundo := Color(0.05, 0.1, 0.16, 0.95) if falta == "" else Color(0.07, 0.07, 0.09, 0.95)
		c.draw_rect(r, fundo)
		if falta != "":  # andar bloqueado: listras finas
			var yy := r.position.y + 4.0
			while yy < r.end.y:
				c.draw_line(Vector2(r.position.x, yy), Vector2(r.end.x, yy), Color(1, 1, 1, 0.04), 1.0)
				yy += 6.0
		c.draw_rect(Rect2(r.position, Vector2(6.0, r.size.y)), cor if falta == "" else Color(cor, 0.25))
		var f := int(room.get("andar", idx))
		var etiqueta := "T" if f == 0 else ("S" if f < 0 else "%d" % f)
		txt(c, "berylium_27", Vector2(r.position.x + 20.0, r.position.y + r.size.y * 0.5 + 10.0), etiqueta, GOLD if falta == "" else Color(0.5, 0.5, 0.55))
		txt(c, "adys_18", Vector2(r.position.x + 70.0, r.position.y + r.size.y * 0.5 - 2.0), String(room.get("nome", "")), Color.WHITE if falta == "" else Color(0.55, 0.55, 0.6))
		txt(c, "adys_12", Vector2(r.position.x + 70.0, r.position.y + r.size.y * 0.5 + 16.0), String(room.get("andar_nome", "")).to_upper(), Color(TEAL, 0.8) if falta == "" else Color(0.45, 0.45, 0.5))
		var concluida: bool = el.mission_done(String(celulas[mini(idx, celulas.size() - 1)]["missao"])) if not celulas.is_empty() else false
		var cc := Vector2(r.end.x - 34.0, r.position.y + r.size.y * 0.5)
		if concluida:
			c.draw_circle(cc, 11.0, cor)
		c.draw_arc(cc, 11.0, 0.0, TAU, 24, Color(cor, 0.9 if falta == "" else 0.3), 2.0)
		if aqui:
			txt(c, "adys_12", Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5.0), "VOCÊ ESTÁ AQUI", TEAL, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 66.0)
		elif falta != "":
			txt(c, "adys_12", Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5.0), "BLOQUEADO", Color(1.0, 0.45, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 66.0)
		if i == int(el.selected):
			var pulso := 0.6 + 0.4 * sin(_tempo * 6.0)
			c.draw_rect(r.grow(3.0), Color(GOLD, 0.25 * pulso), false, 6.0)
			c.draw_rect(r.grow(1.0), GOLD, false, 2.0)
	# a cabine desliza até o andar escolhido
	if _cab_y >= 0.0:
		var cab := Rect2(poco.position.x + 5.0, _cab_y - (rh - 14.0) * 0.5, poco.size.x - 10.0, rh - 14.0)
		c.draw_rect(cab, Color(0.85, 0.75, 0.45))
		c.draw_rect(cab, Color(1.0, 0.95, 0.75), false, 2.0)
		c.draw_rect(Rect2(cab.position.x + 4.0, cab.position.y + 6.0, cab.size.x - 8.0, cab.size.y - 12.0), Color(0.1, 0.12, 0.16))
	# detalhe do andar escolhido
	var sel: int = lista[clampi(int(el.selected), 0, n - 1)]
	var sr: Dictionary = salas[sel]
	var falta2: String = el.blocking_mission(sel)
	var d := Rect2(760, 120, 360, 380)
	caixa(c, "box_collector", d, 10, Color(1, 1, 1, 0.97))
	txt(c, "berylium_27", Vector2(d.position.x, d.position.y + 56.0), String(sr.get("nome", "")), GOLD, HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
	if not celulas.is_empty():
		var u: Dictionary = celulas[mini(sel, celulas.size() - 1)]
		txt(c, "adys_18", Vector2(d.position.x, d.position.y + 100.0), "Universo: %s" % String(u["nome"]), Color.html(String(u["cor"])), HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
	txt(c, "adys_12", Vector2(d.position.x, d.position.y + 128.0), "FASE %d  •  %s" % [int(sr.get("fase", 1)), String(sr.get("andar_nome", "")).to_upper()], TEAL, HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
	if sel == game.current_room_idx:
		txt(c, "dosis_18", Vector2(d.position.x, d.position.y + 220.0), "Você está neste andar.", Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
	elif falta2 != "":
		txt(c, "dosis_18", Vector2(d.position.x, d.position.y + 200.0), "Bloqueado. Falta concluir:", Color(1.0, 0.55, 0.5), HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
		paragrafo(c, "adys_18", Vector2(d.position.x + 30.0, d.position.y + 232.0), el.mission_title(falta2), d.size.x - 60.0, Color(1.0, 0.8, 0.7))
	else:
		txt(c, "dosis_18", Vector2(d.position.x, d.position.y + 220.0), "Liberado. Aperte E para ir.", VERDE, HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
	var fy := PLANTA.end.y + 50.0
	var x2 := PLANTA.position.x + 120.0
	for par in [["W", "subir"], ["S", "descer"], ["E", "ir"], ["Esc", "sair"]]:
		x2 += tecla(c, Vector2(x2, fy), par[0]) + 6.0
		txt(c, "adys_12", Vector2(x2, fy + 17.0), par[1], Color(0.85, 0.9, 0.9))
		x2 += largura("adys_12", par[1]) + 26.0
