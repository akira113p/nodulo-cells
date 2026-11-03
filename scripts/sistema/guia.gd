extends CanvasLayer
## A seta que mostra para onde ir (criada pelo sistema.gd). No escritório ela aponta para quem dá a missão pendente da sala (o NPC com
## `missao_id`), senão para o item mais perto, e com a sala concluída para o elevador; no Subsolo, para a saída da área, e no labirinto dos
## racks para a próxima porta ou poço do caminho até a saída (busca em largura nas ligações das salas). Com o alvo na tela, a seta dourada
## pula em cima dele; fora da tela, ela fica na borda apontando a direção. Some perto do alvo, em falas, cenas, menus e quando a missão
## não tem um alvo conhecido (melhor sem seta do que apontando errado).

const Gerador := preload("res://scripts/subsolo/subsolo_gerador.gd")
const OURO := Color(1.0, 0.82, 0.3)
const MARGEM := 56.0

var game: Node = null
var alvo_atual = null  ## Vector2 no mundo, ou null (os testes olham)
var _c: Node2D
var _t := 0.0


func _ready() -> void:
	layer = 7
	_c = Node2D.new()
	_c.draw.connect(_desenhar)
	add_child(_c)


func _process(delta: float) -> void:
	_t += delta
	alvo_atual = alvo()
	_c.queue_redraw()


func alvo():
	if game == null or game.get("player") == null:
		return null
	if game.has_method("is_player_control_frozen") and game.is_player_control_frozen():
		return null
	var ts = game.get("title_screen")
	if ts != null and is_instance_valid(ts) and bool(ts.get("visible")):
		return null
	var sac = game.get("sacrificio")
	if sac != null and String(sac.phase) == "subsolo" and sac.subsolo != null and String(sac.subsolo.area_id) != "" and sac.subsolo._cena.visible:
		return alvo_subsolo(sac.subsolo._area, game.player.position, sac.subsolo.requisitos)
	var el = game.get("dc_elevator")
	if game.dc_world == null or not game.dc_world.visible or el == null or el.is_busy():
		return null
	var chao := float(game.ground_y) - 120.0
	if sac != null and sac.objective() != "":
		return Vector2(el.elevator_x(), chao) if sac.points_to_elevator() else null
	var sala: Dictionary = el.room_data(game.current_room_idx)
	for id in sala.get("missoes", []):
		if el.mission_done(String(id)):
			continue
		for n in game.active_npcs:
			if String(n.get("missao_id", "")) == String(id):
				return Vector2(float(n.get("x", 0.0)), chao)
		var perto = null
		for it in game.active_items:
			var p := Vector2(float(it.get("x", 0.0)), float(it.get("y", chao)))
			if perto == null or absf(p.x - game.player.position.x) < absf((perto as Vector2).x - game.player.position.x):
				perto = p
		return perto
	var libera := String(sala.get("libera", ""))
	return Vector2(el.elevator_x(), chao) if libera == "" or el.mission_done(libera) else null


## O alvo numa área do Subsolo (`area` no formato de data/subsolo_mapa.json) para quem está em `pos`, ou null se a saída ainda está fechada.
static func alvo_subsolo(area: Dictionary, pos: Vector2, requisitos := {}):
	var s: Dictionary = area.get("saida", {})
	if s.is_empty():
		return null
	var req := String(s.get("requer", ""))
	if req != "" and not bool(requisitos.get(req, false)):
		return null
	var saida := Vector2(float(s.get("x", pos.x)), float(area.get("ground_y", 570.0)) - 80.0)
	if String(s.get("tipo", "")) in ["queda", "ponte"]:
		saida = Vector2(pos.x, float(s.get("y", pos.y)))
	if not area.has("grade"):
		return saida
	var liga := {}
	for k in area["grade"]["ligacoes"]:
		liga[String(k)] = true
	var cel := celula(pos)
	var fim := Vector2i(Gerador.COLUNAS - 1, Gerador.FILEIRAS - 1)
	var prox := proximo_passo(liga, cel, fim)
	if cel == fim or prox == cel:
		return saida
	var cx := (float(cel.x) + 0.5) * Gerador.LARGURA_SALA
	if prox.y == cel.y:
		return Vector2(float(maxi(cel.x, prox.x)) * Gerador.LARGURA_SALA, Gerador.y_chao(cel.y) - 80.0)
	if prox.y < cel.y:
		return Vector2(cx, Gerador.y_chao(prox.y) - 40.0)
	return Vector2(cx, Gerador.y_chao(cel.y) + 40.0)


## A sala do labirinto em que está quem tem os pés em `pos`.
static func celula(pos: Vector2) -> Vector2i:
	var c := clampi(int(pos.x / Gerador.LARGURA_SALA), 0, Gerador.COLUNAS - 1)
	var r := clampi(Gerador.FILEIRAS - 1 - int(floor((Gerador.CHAO - pos.y + 90.0) / Gerador.ALTURA_SALA)), 0, Gerador.FILEIRAS - 1)
	return Vector2i(c, r)


## A sala vizinha de `de` no caminho mais curto até `para` (a própria `de` se não há caminho).
static func proximo_passo(liga: Dictionary, de: Vector2i, para: Vector2i) -> Vector2i:
	var pai := {para: para}
	var fila: Array = [para]
	while not fila.is_empty():
		var a: Vector2i = fila.pop_front()
		if a == de:
			return pai[a]
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var b: Vector2i = a + d
			if b.x >= 0 and b.x < Gerador.COLUNAS and b.y >= 0 and b.y < Gerador.FILEIRAS and not pai.has(b) and liga.has(Gerador._chave(a, b)):
				pai[b] = a
				fila.append(b)
	return de


func _desenhar() -> void:
	if alvo_atual == null or game == null:
		return
	var tela: Transform2D = game.get_viewport().get_canvas_transform()
	var vp: Vector2 = game.get_viewport().get_visible_rect().size
	var p: Vector2 = tela * (alvo_atual as Vector2)
	if (tela * (game.player.position + Vector2(0.0, -60.0))).distance_to(p) < 110.0:
		return
	var dentro := Rect2(Vector2.ONE * MARGEM, vp - Vector2.ONE * MARGEM * 2.0)
	var pulo := absf(sin(_t * 4.0))
	if dentro.has_point(p):
		_seta(Vector2(p.x, p.y - 60.0 - pulo * 14.0), Vector2.DOWN)
		return
	var centro := vp * 0.5
	var dir := (p - centro).normalized()
	var tx := ((dentro.end.x if dir.x > 0.0 else dentro.position.x) - centro.x) / dir.x if absf(dir.x) > 0.001 else 1.0e9
	var ty := ((dentro.end.y if dir.y > 0.0 else dentro.position.y) - centro.y) / dir.y if absf(dir.y) > 0.001 else 1.0e9
	_seta(centro + dir * (minf(tx, ty) - pulo * 8.0), dir)


func _seta(pos: Vector2, dir: Vector2) -> void:
	var lado := Vector2(-dir.y, dir.x)
	var ponta := pos + dir * 18.0
	var pts := PackedVector2Array([ponta, pos - dir * 12.0 + lado * 17.0, pos - dir * 4.0, pos - dir * 12.0 - lado * 17.0])
	var borda := PackedVector2Array()
	for q in pts:
		borda.append(pos + (q - pos) * 1.25)
	_c.draw_colored_polygon(borda, Color(0.04, 0.05, 0.09, 0.85))
	_c.draw_colored_polygon(pts, OURO)
