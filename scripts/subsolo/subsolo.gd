extends Node
## O Subsolo (Data Center) em 7 áreas: as áreas 1–6 têm geometria própria (plataformas em `game.active_platforms`, chão
## do jogador por área, desenho em camada própria, `dc_world` escondido); a área 7 ("final") é o corredor até o Núcleo
## do dc_sacrificio. É filho do dc_sacrificio, que dá a câmera de cinema (`camera_para`) e a fase "subsolo".

const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const DcAssets := preload("res://scripts/world/dc_assets.gd")
const CHAO_PADRAO := 570.0

signal area_entrada(id)

var game: Node
var sacrificio: Node
var area_id := ""
var checkpoint := Vector2.ZERO
## condições que o resto do Subsolo liga (ex.: "hub_completo" quando as 3 alas estão religadas)
var requisitos := {}

var _area := {}
var _cena: Node2D
var _t_area := 0.0
var _chao_original := CHAO_PADRAO
var _plataformas := []  # as entradas de game.active_platforms desta área, na ordem do JSON
var _colapsadas := {}
var _forja_avisou := false


func setup(g: Node, s: Node) -> void:
	game = g
	sacrificio = s
	_cena = Node2D.new()
	_cena.name = "SubsoloArea"
	_cena.z_index = -14
	_cena.light_mask = 0
	_cena.visible = false
	_cena.draw.connect(_desenhar)
	add_child(_cena)


## Áreas 1–6 (a 7ª, "final", usa o corredor do dc_sacrificio).
func ativo() -> bool:
	return area_id != "" and not bool(_area.get("usa_dc_world", false))


func trava_jogador() -> bool:
	return false


func objetivo() -> String:
	return String(_area.get("objetivo", ""))


func entrar(id: String, spawn_x := -1.0) -> void:
	var a := Mapa.area(id)
	if a.is_empty() or game == null:
		return
	if area_id == "":
		_chao_original = game.ground_y
	_area = a
	area_id = id
	_t_area = 0.0
	game.room_width = float(a["largura"])
	game.ground_y = float(a["ground_y"])
	game.player.ground_y = game.ground_y
	game.active_platforms.clear()
	_plataformas.clear()
	_colapsadas.clear()
	_forja_avisou = false
	for p in a["plataformas"]:
		var ent := {"tipo": "subsolo", "x": float(p["x"]), "top_y": float(p["top_y"]), "half_w": float(p["half_w"])}
		game.active_platforms.append(ent)
		_plataformas.append(ent)
	sacrificio.world_h = float(a["altura"])
	var usa_dc := bool(a.get("usa_dc_world", false))
	game.dc_world.visible = usa_dc
	_cena.visible = not usa_dc
	var sp: Array = a["spawn"]
	game.player.position = Vector2(spawn_x if spawn_x >= 0.0 else float(sp[0]), float(sp[1]))
	game.player.velocity = Vector2.ZERO
	checkpoint = game.player.position
	_cena.queue_redraw()
	if id == "final":
		sacrificio.iniciar_corredor()
	area_entrada.emit(id)


## Saiu do Subsolo (trocou de andar): devolve o mundo normal.
func parar() -> void:
	if area_id == "":
		return
	area_id = ""
	_area = {}
	requisitos.clear()
	_cena.visible = false
	sacrificio.world_h = 720.0
	game.ground_y = _chao_original
	game.player.ground_y = _chao_original
	game.dc_world.visible = true


func reiniciar_no_checkpoint() -> void:
	game.player.position = checkpoint
	game.player.velocity = Vector2.ZERO
	sacrificio.flash = 0.25
	sacrificio.flash_color = Color(1.0, 0.45, 0.2)


func _process(delta: float) -> void:
	if not ativo():
		return
	_t_area += delta
	var pl = game.player
	sacrificio.camera_para(Vector2(pl.position.x, pl.position.y - 120.0), 1.0, 5.0, 1.0)
	for c in _area.get("checkpoints", []):
		if pl.position.x >= float(c) and float(c) > checkpoint.x and pl.on_ground and float(_area["altura"]) <= 720.0:
			checkpoint = Vector2(float(c), pl.position.y)
	if pl.position.y > float(_area["altura"]) + 200.0:
		reiniciar_no_checkpoint()
	_colapsos()
	_falas()
	_checar_saida()


func _colapsos() -> void:
	var lista: Array = _area["plataformas"]
	for i in lista.size():
		if lista[i].has("colapsa_em") and not _colapsadas.has(i) and _t_area >= float(lista[i]["colapsa_em"]):
			_colapsadas[i] = true
			game.active_platforms.erase(_plataformas[i])
			_cena.queue_redraw()


func _falas() -> void:
	if area_id == "corredor_racks" and not _forja_avisou and game.player.position.x > 700.0:
		_forja_avisou = true
		sacrificio._say("Mestre Forja", "Estagiário! Os racks estão em curto. Vai pelas passarelas e não toca nos cabos!", 4.0)


func _checar_saida() -> void:
	var s: Dictionary = _area.get("saida", {})
	if s.is_empty():
		return
	var req := String(s.get("requer", ""))
	if req != "" and not bool(requisitos.get(req, false)):
		return
	var p: Vector2 = game.player.position
	var passou := false
	match String(s.get("tipo", "")):
		"porta":
			passou = p.x >= float(s["x"])
		"queda":
			passou = p.y >= float(s["y"])
		"ponte":
			passou = p.y <= float(s["y"])
	if passou:
		entrar(String(s["para"]))


func _prop(nome: String, x: float, base_y: float, escala: float, cor: Color) -> void:
	var e := DcAssets.entry("office", nome)
	var t := DcAssets.tex("office", nome, false)
	if e.is_empty() or t == null:
		return
	var tam := Vector2(float(e["w"]), float(e["h"])) * DcAssets.S * escala
	_cena.draw_texture_rect(t, Rect2(Vector2(x - tam.x * 0.5, base_y - tam.y), tam), false, cor)


func _desenhar() -> void:
	if _area.is_empty():
		return
	_cena.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var w := float(_area["largura"])
	var h := float(_area["altura"])
	var gy := float(_area["ground_y"])
	var vertical := h > 720.0
	_cena.draw_rect(Rect2(0, 0, w, h + 100.0), Color("0b1417"))
	# parede de fundo em painéis e pilares de concreto
	var painel := Color("0f1b1f")
	var x := 0.0
	while x < w:
		_cena.draw_rect(Rect2(x + 3.0, 0, 154.0, h), painel)
		x += 160.0
	for px in _area.get("pilares", []):
		_cena.draw_rect(Rect2(float(px) - 26.0, 0, 52.0, h), Color("1a2a2f"))
		_cena.draw_rect(Rect2(float(px) - 26.0, 0, 6.0, h), Color(0.16, 0.62, 0.66, 0.25))
	if vertical:
		for c in _area.get("cabos", []):
			var cx := float(c[0])
			_cena.draw_line(Vector2(cx, float(c[1])), Vector2(cx, float(c[2])), Color("05090b"), 7.0)
			_cena.draw_line(Vector2(cx - 2.0, float(c[1])), Vector2(cx - 2.0, float(c[2])), Color(0.16, 0.62, 0.66, 0.3), 1.0)
		_cena.draw_rect(Rect2(0, 0, 40, h), Color("070d10"))
		_cena.draw_rect(Rect2(w - 40.0, 0, 40, h), Color("070d10"))
	else:
		_cena.draw_rect(Rect2(0, 0, w, 90), Color("070d10"))
		for l in _area.get("lamps", []):
			_prop("lamp_linear", float(l[0]), float(l[1]) + 9.0 * DcAssets.S, 1.0, Color(1.1, 1.1, 1.15))
	var ambiente := Color(0.62, 0.74, 0.78)
	for pr in _area.get("props", []):
		_prop(String(pr["o"]), float(pr["x"]), float(pr.get("y", gy)), float(pr.get("s", 1.0)), ambiente)
	_cena.draw_rect(Rect2(0, gy, w, maxf(80.0, h - gy + 100.0)), Color("111d21"))
	_cena.draw_rect(Rect2(0, gy - 2.0, w, 3.0), Color(0.16, 0.62, 0.66, 0.8))
	var lista: Array = _area["plataformas"]
	for i in lista.size():
		if _colapsadas.has(i):
			continue
		var p: Dictionary = lista[i]
		var r := Rect2(float(p["x"]) - float(p["half_w"]), float(p["top_y"]), float(p["half_w"]) * 2.0, 14.0)
		_cena.draw_rect(r, Color("2a3f45"))
		_cena.draw_rect(Rect2(r.position, Vector2(r.size.x, 3.0)), Color(0.16, 0.62, 0.66, 0.9))
		if p.has("colapsa_em"):
			_cena.draw_rect(Rect2(r.position + Vector2(0, 3), Vector2(r.size.x, 4.0)), Color(0.95, 0.28, 0.12, 0.8))
	var s: Dictionary = _area.get("saida", {})
	if String(s.get("tipo", "")) == "porta":
		_cena.draw_rect(Rect2(float(s["x"]) - 30.0, gy - 130.0, 60.0, 130.0), Color(0.95, 0.28, 0.12, 0.35))
