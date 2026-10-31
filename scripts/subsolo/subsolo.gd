extends Node
## O Subsolo (Data Center) em 7 áreas: as áreas 1–6 têm geometria própria (plataformas em `game.active_platforms`, chão
## do jogador por área, desenho em camada própria, `dc_world` escondido); a área 7 ("final") é o corredor até o Núcleo
## do dc_sacrificio. É filho do dc_sacrificio, que dá a câmera de cinema (`camera_para`) e a fase "subsolo".

const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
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
	for p in a["plataformas"]:
		game.active_platforms.append({"tipo": "subsolo", "x": float(p["x"]), "top_y": float(p["top_y"]), "half_w": float(p["half_w"])})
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
	_checar_saida()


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


func _desenhar() -> void:
	if _area.is_empty():
		return
	var w := float(_area["largura"])
	var h := float(_area["altura"])
	var gy := float(_area["ground_y"])
	_cena.draw_rect(Rect2(0, 0, w, h), Color("0b1417"))
	_cena.draw_rect(Rect2(0, gy, w, maxf(80.0, h - gy + 80.0)), Color("111d21"))
	_cena.draw_rect(Rect2(0, gy - 2.0, w, 3.0), Color(0.16, 0.62, 0.66, 0.8))
	for p in _area["plataformas"]:
		var r := Rect2(float(p["x"]) - float(p["half_w"]), float(p["top_y"]), float(p["half_w"]) * 2.0, 14.0)
		_cena.draw_rect(r, Color("2a3f45"))
		_cena.draw_rect(Rect2(r.position, Vector2(r.size.x, 3.0)), Color(0.16, 0.62, 0.66, 0.9))
	var s: Dictionary = _area.get("saida", {})
	if String(s.get("tipo", "")) == "porta":
		_cena.draw_rect(Rect2(float(s["x"]) - 30.0, gy - 130.0, 60.0, 130.0), Color(0.95, 0.28, 0.12, 0.35))
