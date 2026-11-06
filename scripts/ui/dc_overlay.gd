extends Node
## Interface no estilo Dead Cells: HUD, objetivo atual, nome da sala, diálogo com
## retrato animado e texto digitado, desafio final, avisos, rótulos no mundo,
## transição escura entre salas e o pós-processamento (vinheta, brilho, cor).
## Fica em CanvasLayers próprios para não receber a luz 2D nem o primeiro plano.

const Assets := preload("res://scripts/world/dc_assets.gd")
const Regras := preload("res://scripts/ui/dc_ui_regras.gd")
const VisualProfile := preload("res://scripts/world/dc_visual_profile.gd")
const Celulas := preload("res://scripts/andares/celulas_logica.gd")
const Relogio := preload("res://scripts/sistema/relogio.gd")
const Limpo := preload("res://scripts/subsolo/subsolo_limpo.gd")
const Tarefas := preload("res://scripts/subsolo/tarefas/tarefas.gd")

const GOLD := Color(1.0, 0.82, 0.38)
const TEAL := Color(0.45, 0.92, 0.95)
const INK := Color(0.08, 0.09, 0.11)

var game: Node2D
var time := 0.0

var _vignette: Node2D
var _post_layer: CanvasLayer
var _labels: Node2D
var _labels_layer: CanvasLayer
var _hud: Node2D
var _hud_layer: CanvasLayer
var _boxes := {}
var _dlg_key := ""
var _dlg_t := 0.0
var _fade_in := 0.0
var _room := -1
var _toast_shown := ""
var _toast_age := 0.0
var _flash := 0.0
var _banner_espera: Array = []  ## [título, subtítulo] do flash_banner adiado enquanto o cartão do andar aparece
var _banner_t := 0.0
var _celulas: Array = []  # as sete células, uma por andar (data/andares_desafios.json)
var _celulas_vistas: Array = []  # quais células já estavam acesas (só as novas voam até o HUD)
var _voos: Array = []
var _banner_title := ""
var _banner_sub := ""


func _ready() -> void:
	_post_layer = CanvasLayer.new()
	_post_layer.layer = 2
	add_child(_post_layer)
	# vinheta só nas bordas (quatro faixas em degradê): uma passada de tela inteira
	# custava ~6 FPS no salão aberto na GPU integrada
	_vignette = Node2D.new()
	_vignette.draw.connect(_draw_vignette)
	_post_layer.add_child(_vignette)

	_labels_layer = CanvasLayer.new()
	_labels_layer.layer = 4
	_labels_layer.follow_viewport_enabled = true
	add_child(_labels_layer)
	_labels = Node2D.new()
	_labels.draw.connect(_draw_labels)
	_labels_layer.add_child(_labels)

	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 6
	add_child(_hud_layer)
	_hud = Node2D.new()
	_hud.draw.connect(_draw_hud)
	_hud_layer.add_child(_hud)


func _process(delta: float) -> void:
	time += delta
	for v in _voos.duplicate():
		v["t"] = float(v["t"]) + delta
		if float(v["t"]) > 1.1:
			_voos.erase(v)
	var world_hidden: bool = game.intro_active \
		or (game.battle_mgr != null and game.battle_mgr.is_active) \
		or (game.loki_cutscene != null and game.loki_cutscene.is_active)
	var cinematic: bool = game.gta_cameo != null and game.gta_cameo.is_running()
	_post_layer.visible = not world_hidden
	_vignette.modulate.a = Limpo.numero("vinheta", 1.0) if _no_subsolo() else 1.0  # faxina: uma vinheta só, mais fraca, no Subsolo
	_labels.visible = not world_hidden and not cinematic
	_hud.visible = not world_hidden and not cinematic
	var traveling: bool = game.dc_elevator != null and game.dc_elevator.is_traveling()
	_labels.visible = _labels.visible and not traveling
	if game.current_room_idx != _room:
		_room = game.current_room_idx
		# no elevador a troca de andar acontece no poço, sem escurecer
		_fade_in = 0.0 if (game.dc_elevator != null and game.dc_elevator.is_busy()) else 1.0
	_fade_in = maxf(0.0, _fade_in - delta * 2.0)
	var key := ""
	if game.dialogue_active:
		key = "%s/%d" % [game.dialogue_npc.get("id", ""), game.dialogue_idx]
	if key != _dlg_key:
		_dlg_key = key
		_dlg_t = 0.0
	_dlg_t += delta
	if game.toast_text != _toast_shown:
		_toast_shown = game.toast_text
		_toast_age = 0.0
	_toast_age += delta
	_flash = maxf(0.0, _flash - delta * 3.0)
	_banner_t = maxf(0.0, _banner_t - delta)
	if not _banner_espera.is_empty() and game.biome_banner_timer <= 0.0:
		var e: Array = _banner_espera
		_banner_espera = []
		flash_banner(String(e[0]), String(e[1]))
	_labels.queue_redraw()
	_hud.queue_redraw()


# ------------------------------------------------------------------ desenho básico

func _font(font_name: String) -> Font:
	return Assets.font(font_name)


## Piso de leitura: nenhuma fonte do HUD sai menor que MIN_FONTE px (a adys_12 original some em 720p e no vídeo comprimido do pitch).
const MIN_FONTE := 14


func _size(font_name: String) -> int:
	return maxi(Assets.font_size(font_name), MIN_FONTE)


func _text(c: CanvasItem, font_name: String, pos: Vector2, s: String, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	# o "º" das fontes do Dead Cells fica minúsculo na linha de base; "°" lê melhor
	s = s.replace("º", "°")
	var f := _font(font_name)
	var fs := _size(font_name)
	c.draw_string(f, pos + Vector2(1, 2), s, align, width, fs, Color(0, 0, 0, col.a * 0.85))
	c.draw_string(f, pos, s, align, width, fs, col)


func _text_w(font_name: String, s: String) -> float:
	return _font(font_name).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(font_name)).x


func _box(c: CanvasItem, ui_name: String, r: Rect2, margin: int, mod := Color.WHITE, scale := 2.0) -> void:
	if not _boxes.has(ui_name):
		var sb := StyleBoxTexture.new()
		sb.texture = Assets.tex("ui", ui_name)
		sb.texture_margin_left = margin
		sb.texture_margin_right = margin
		sb.texture_margin_top = margin
		sb.texture_margin_bottom = margin
		_boxes[ui_name] = sb
	var box: StyleBoxTexture = _boxes[ui_name]
	box.modulate_color = mod
	c.draw_set_transform(r.position, 0.0, Vector2(scale, scale))
	c.draw_style_box(box, Rect2(Vector2.ZERO, r.size / scale))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Faixa escura que some nas pontas (fundo dos avisos do Dead Cells).
func _strip(c: CanvasItem, r: Rect2, alpha := 0.9) -> void:
	var t := Assets.tex("ui", "box_event_big")
	if t != null:
		c.draw_texture_rect(t, r, false, Color(1, 1, 1, alpha))
	else:
		c.draw_rect(r, Color(0, 0, 0, 0.6 * alpha))


func _keycap(c: CanvasItem, pos: Vector2, key: String, alpha := 1.0) -> float:
	var l := Assets.tex("ui", "key_left")
	var m := Assets.tex("ui", "key_tile")
	var r := Assets.tex("ui", "key_right")
	var tw := maxf(10.0, _text_w("adys_12", key))
	var h := 24.0
	var cap_w := 9.0
	var mod := Color(1, 1, 1, alpha)
	if l != null and m != null and r != null:
		c.draw_texture_rect(l, Rect2(pos, Vector2(cap_w, h)), false, mod)
		c.draw_texture_rect(m, Rect2(pos + Vector2(cap_w, 0), Vector2(tw + 4.0, h)), false, mod)
		c.draw_texture_rect(r, Rect2(pos + Vector2(cap_w + tw + 4.0, 0), Vector2(cap_w, h)), false, mod)
	var total := cap_w * 2.0 + tw + 4.0
	c.draw_string(_font("adys_12"), pos + Vector2(0, 17), key, HORIZONTAL_ALIGNMENT_CENTER, total, _size("adys_12"), Color(INK.r, INK.g, INK.b, alpha))
	return total


func _icon(c: CanvasItem, prop_name: String, center: Vector2, height: float, mod := Color.WHITE) -> void:
	var t := Assets.prop(prop_name, false)
	if t == null:
		return
	var s := height / t.get_height()
	var size := Vector2(t.get_width(), t.get_height()) * s
	c.draw_texture_rect(t, Rect2(center - size * 0.5, size), false, mod)


# ------------------------------------------------------------------ rótulos no mundo

func _draw_labels() -> void:
	var c := _labels
	# nas cenas do final não há placas nem avisos de tecla no mundo
	if game.get("sacrificio") != null and game.sacrificio.is_cinematic():
		return
	var px: float = game.player.position.x
	var world = game.dc_world
	var prompt_candidates: Array = []
	if game.win11_andar != null and game.win11_andar.has_method("prompt_candidate"):
		var notebook: Dictionary = game.win11_andar.prompt_candidate()
		if not notebook.is_empty():
			prompt_candidates.append(notebook)
	if game.andares != null and game.andares.props != null and game.andares.props.has_method("prompt_candidate"):
		var office_prop: Dictionary = game.andares.props.prompt_candidate()
		if not office_prop.is_empty():
			prompt_candidates.append(office_prop)
	# os rótulos de NPCs próximos se empilham em vez de se cobrirem
	var rotulos: Array = []
	for npc in game.active_npcs:
		var nx: float = float(npc.get("x", 0.0))
		var d := absf(px - nx)
		if d > 280.0:
			continue
		var r: Rect2 = world.npc_rect(npc)
		var nome := String(npc.get("nome", ""))
		var cargo := String(npc.get("cargo", ""))
		rotulos.append({"nx": nx, "d": d, "nome": nome, "cargo": cargo, "y0": r.position.y - 22.0,
			"w": maxf(_text_w("adys_18", nome), _text_w("adys_12", cargo)) + 70.0})
	var caixas: Array = []
	for rt in rotulos:
		caixas.append(Rect2(float(rt["nx"]) - float(rt["w"]) * 0.5, float(rt["y0"]) - 26.0, float(rt["w"]), 52.0))
	var sobe: Array = Regras.empilhar_rotulos(caixas, 4.0)
	var occupied: Array[Rect2] = []
	for i in rotulos.size():
		var rt: Dictionary = rotulos[i]
		var nx: float = rt["nx"]
		var d: float = rt["d"]
		var w: float = rt["w"]
		var a := clampf((280.0 - d) / 80.0, 0.0, 1.0)
		var y := float(rt["y0"]) + float(sobe[i]) + sin(time * 2.0 + nx) * 2.0
		occupied.append(Rect2(nx - w * 0.5, y - 26.0, w, 52.0))
		_strip(c, Rect2(nx - w * 0.5, y - 26.0, w, 52.0), 0.85 * a)
		_text(c, "adys_18", Vector2(nx - w * 0.5, y - 4.0), String(rt["nome"]), Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, w)
		_text(c, "adys_12", Vector2(nx - w * 0.5, y + 16.0), String(rt["cargo"]), Color(TEAL.r, TEAL.g, TEAL.b, a), HORIZONTAL_ALIGNMENT_CENTER, w)
		if d < 96.0 and not game.dialogue_active and not game.quiz_active:
			prompt_candidates.append({"x": nx, "kind": "dialogue", "handler_rank": 4000 + i,
				"center": Vector2(nx, y - 44.0), "key": "E", "action": "Conversar"})
	for door_i in game.active_doors.size():
		var door: Dictionary = game.active_doors[door_i]
		var dx: float = float(door.get("x", 0.0))
		var rot := String(door.get("rotulo", "Porta"))
		var dest_right: bool = dx > game.room_width * 0.5
		var label := ("%s  ▶" if dest_right else "◀  %s") % rot
		var w := _text_w("adys_12", label) + 60.0
		var y: float = game.ground_y - 196.0
		_strip(c, Rect2(dx - w * 0.5, y - 18.0, w, 30.0), 0.8)
		_text(c, "adys_12", Vector2(dx - w * 0.5, y + 2.0), label, GOLD, HORIZONTAL_ALIGNMENT_CENTER, w)
		if absf(px - dx) < 84.0 and game.pending_door.is_empty():
			prompt_candidates.append({"x": dx, "kind": "door", "handler_rank": 5000 + door_i,
				"center": Vector2(dx, y - 34.0), "key": "E",
				"action": "Trancada" if bool(door.get("trancada", false)) else "Entrar"})
	var el = game.dc_elevator
	if el != null and not el.is_busy() and el.is_near():
		var elevator_x: float = el.elevator_x()
		prompt_candidates.append({"x": elevator_x, "kind": "interaction", "handler_rank": 0,
			"center": Vector2(elevator_x, game.ground_y - 214.0),
			"key": "E", "action": "Elevador"})
	elif el != null and not el.is_busy():
		# fase concluída: uma seta dourada pulando em cima do elevador
		var need := String(el.room_data(game.current_room_idx).get("libera", ""))
		var go_down: bool = game.get("sacrificio") != null and game.sacrificio.points_to_elevator()
		if go_down or (need != "" and el.mission_done(need)):
			var ax: float = el.elevator_x()
			var ay: float = game.ground_y - 250.0 + absf(sin(time * 4.0)) * -14.0
			var pts := PackedVector2Array([Vector2(ax - 16, ay - 12), Vector2(ax + 16, ay - 12), Vector2(ax, ay + 10)])
			c.draw_colored_polygon(pts, Color(0.05, 0.05, 0.1, 0.8))
			c.draw_colored_polygon(PackedVector2Array([pts[0] + Vector2(4, 3), pts[1] + Vector2(-4, 3), pts[2] + Vector2(0, -4)]), GOLD)
	if game.dc_fx != null and game.dc_fx.has_method("coffee_near") and not game.dialogue_active:
		var cx: float = game.dc_fx.coffee_near()
		if cx >= 0.0:
			prompt_candidates.append({"x": cx, "kind": "interaction", "handler_rank": 3000,
				"center": Vector2(cx, game.ground_y - 150.0),
				"key": "E", "action": "Tomar café"})
	for it in game.active_items:
		var ix: float = float(it.get("x", 0.0))
		var d := absf(px - ix)
		if d > 220.0:
			continue
		var a := clampf((220.0 - d) / 70.0, 0.0, 1.0)
		var titulo := String(it.get("titulo", "Item"))
		var w := _text_w("adys_12", titulo) + 50.0
		var y := float(it.get("y", 380.0)) - 62.0
		var item_label_rect := Rect2(ix - w * 0.5, y - 16.0, w, 26.0)
		occupied.append(item_label_rect)
		_strip(c, item_label_rect, 0.8 * a)
		_text(c, "adys_12", Vector2(ix - w * 0.5, y + 2.0), titulo, Color(1.0, 0.92, 0.6, a), HORIZONTAL_ALIGNMENT_CENTER, w)
	var chosen := Regras.escolher_prompt(prompt_candidates, px)
	if not chosen.is_empty():
		var prompt_center: Vector2 = chosen["center"]
		occupied.append(Rect2(prompt_center - Vector2(110.0, 34.0), Vector2(220.0, 56.0)))
	for dec in world.layout.get("decor", []):
		if dec.has("label") and absf(px - float(dec["x"])) < 220.0:
			var item_owns_space := false
			for item in game.active_items:
				if absf(float(item.get("x", -9999.0)) - float(dec["x"])) < 110.0:
					item_owns_space = true
					break
			# O objetivo coletável é informação acionável; o rótulo decorativo
			# reaparece quando ele sai dali ou é coletado.
			if item_owns_space:
				continue
			var t := String(dec["label"])
			var w := _text_w("adys_12", t) + 50.0
			var object_rect: Rect2 = world._decor_rect(dec)
			var y: float = maxf(70.0, object_rect.position.y - 12.0) if object_rect.size != Vector2.ZERO else game.ground_y - 172.0
			var label_rect := Rect2(float(dec["x"]) - w * 0.5, y - 16.0, w, 26.0)
			for _attempt in 8:
				var collision := false
				for other in occupied:
					if label_rect.intersects(other):
						label_rect.position.y = other.position.y - label_rect.size.y - 4.0
						collision = true
						break
				if not collision:
					break
			occupied.append(label_rect)
			_strip(c, label_rect, 0.8)
			_text(c, "adys_12", Vector2(label_rect.position.x, label_rect.position.y + 18.0), t, Color(1.0, 0.6, 0.6), HORIZONTAL_ALIGNMENT_CENTER, w)
	if not chosen.is_empty():
		_prompt(c, chosen["center"], String(chosen["key"]), String(chosen["action"]))


func _prompt(c: CanvasItem, center: Vector2, key: String, action: String) -> void:
	var w := _text_w("adys_12", action) + 40.0
	var x := center.x - w * 0.5
	var bob := sin(time * 5.0) * 2.0
	var kw := _keycap(c, Vector2(x, center.y - 12.0 + bob), key)
	_text(c, "adys_12", Vector2(x + kw + 6.0, center.y + 5.0 + bob), action, Color.WHITE)


# ------------------------------------------------------------------ HUD

func _draw_hud() -> void:
	var c := _hud
	var vp := _hud.get_viewport_rect().size
	if game.dc_elevator != null and game.dc_elevator.is_traveling():
		_draw_elevator_travel(c, vp)
		return
	# durante as cenas do final a tela é só da cena (barras, legendas)
	if game.get("sacrificio") != null and game.sacrificio.is_cinematic():
		return
	_draw_status(c)
	_draw_objective(c, vp)
	_draw_hotkeys(c, vp)
	_draw_banner(c, vp)
	_draw_toast(c, vp)
	if game.dialogue_active and game.dialogue_idx < game.dialogue_lines.size():
		_draw_dialogue(c, vp)
	if game.quiz_active:
		_draw_quiz(c, vp)
	if game.victory_banner_timer > 0.0:
		_draw_victory(c, vp)
	if game.dc_elevator != null:
		if game.dc_elevator.menu_open:
			_draw_elevator_menu(c, vp)
		_draw_elevator_travel(c, vp)
	if _banner_t > 0.0:
		_draw_flash_banner(c, vp)
	if _flash > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(1.0, 0.95, 0.8, _flash * 0.35))
	var fade := 0.0
	if not game.pending_door.is_empty():
		fade = pow(game.door_open_progress, 1.6)
	fade = maxf(fade, _fade_in)
	if fade > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.0, 0.0, 0.0, fade))


## Dentro das áreas do Subsolo (1–6): o HUD só mostra vida, objetivo, Banco de Dados e a lista de tarefas.
func _no_subsolo() -> bool:
	var sac = game.get("sacrificio")
	return sac != null and sac.get("subsolo") != null and sac.subsolo.ativo()


func _draw_status(c: CanvasItem) -> void:
	var enxuto := Limpo.ativo and _no_subsolo()
	_strip(c, Rect2(-40, 6, 470, 62 if enxuto else 92), 0.95)
	_text(c, "adys_18", Vector2(18, 30), "ESTAGIÁRIO", GOLD)
	var bar := Rect2(18, 40, 250, 16)
	c.draw_rect(bar.grow(3.0), Color(0.02, 0.03, 0.03, 0.9))
	c.draw_rect(bar, Color(0.12, 0.2, 0.14))
	# no Subsolo a barra é a vida de verdade (explosões machucam, itens de cura recuperam)
	var pct := 1.0
	var sac = game.get("sacrificio")
	if sac != null and sac.get("subsolo") != null and sac.subsolo.ativo():
		pct = clampf(float(sac.subsolo.vida) / 100.0, 0.0, 1.0)
	var fill := Rect2(bar.position, Vector2(bar.size.x * pct, bar.size.y))
	c.draw_rect(fill, Color(0.27, 0.72, 0.36))
	c.draw_rect(Rect2(fill.position, Vector2(fill.size.x, 4)), Color(0.55, 0.95, 0.55))
	c.draw_rect(Rect2(fill.position + Vector2(0, fill.size.y - 3), Vector2(fill.size.x, 3)), Color(0.12, 0.42, 0.2))
	_text(c, "adys_12", bar.position + Vector2(0, 13), "%d / 100" % int(round(pct * 100.0)), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x)
	if enxuto:
		_draw_tarefas(c)
		return
	# pergaminhos, célula e café
	var y := 76.0
	_icon(c, "scroll", Vector2(32, y), 26.0)
	_text(c, "adys_18", Vector2(50, y + 7), "%d/%d" % [game.dossies_coletados, game.total_dossies], Color.WHITE)
	var cell_done: bool = game.completed_missions.has("celula_dourada")
	_icon(c, "cell", Vector2(120, y), 26.0, Color(1.6, 1.3, 0.6) if cell_done else Color(0.45, 0.45, 0.5, 0.8))
	_text(c, "adys_18", Vector2(136, y + 7), "1/1" if cell_done else "0/1", Color.WHITE if cell_done else Color(0.7, 0.7, 0.75))
	var fl := Assets.anim("ui_flask", "ui")
	var boost: float = game.player.speed_combo_timer
	var frame := 4 if boost > 0.0 else 0
	Assets.draw_anim_frame(c, fl, frame, Vector2(196, y - 20), 1.6)
	if boost > 0.0:
		_text(c, "adys_12", Vector2(236, y + 6), "CAFÉ %.0fs" % boost, Color(1.0, 0.65, 0.4))
	# as sete células: cada andar concluído acende a sua, na cor do universo
	if _celulas.is_empty():
		_celulas = Celulas.lista()
	var acesas: Array = Celulas.acesas(_celulas, game.completed_missions)
	if _celulas_vistas.is_empty():
		_celulas_vistas = acesas.duplicate()  # o que já estava aceso ao abrir o jogo (um save) não voa
	for k in _celulas.size():
		if bool(acesas[k]) and not bool(_celulas_vistas[k]):
			_voos.append({"k": k, "t": 0.0})
		_celulas_vistas[k] = acesas[k]
	for k in _celulas.size():
		var cor := Color.html(String(_celulas[k]["cor"]))
		var mod := Color(cor.r * 1.5, cor.g * 1.5, cor.b * 1.5, 1.0) if bool(acesas[k]) else Color(0.32, 0.34, 0.4, 0.6)
		_icon(c, "cell", Vector2(30.0 + float(k) * 24.0, 112.0), 20.0, mod)
	for v in _voos:
		var p := clampf(float(v["t"]) / 1.1, 0.0, 1.0)
		var k := int(v["k"])
		var cor := Color.html(String(_celulas[k]["cor"]))
		var pos: Vector2 = Celulas.voo(Vector2(640.0, 300.0), Vector2(30.0 + float(k) * 24.0, 112.0), p)
		_icon(c, "cell", pos, 26.0 + 30.0 * (1.0 - p), Color(cor.r * 1.7, cor.g * 1.7, cor.b * 1.7, 1.0))


## A barra global e a lista das tarefas do labirinto (estilo Among Us), logo abaixo da faixa de vida; some com um painel de tarefa aberto.
func _draw_tarefas(c: CanvasItem) -> void:
	var sub = game.sacrificio.subsolo
	var t = sub.tarefas
	if t == null or t.total() <= 0 or String(sub.area_id) != "corredor_racks" or sub.tarefa_aberta():
		return
	var n: int = t.total()
	var altura := 54.0 + 22.0 * float(n)
	_strip(c, Rect2(-40, 72, 330, altura), 0.9)
	_text(c, "adys_12", Vector2(18, 90), "TAREFAS  %d/%d" % [t.feitas(), n], GOLD)
	var bar := Rect2(18, 96, 250, 10)
	c.draw_rect(bar.grow(2.0), Color(0.02, 0.03, 0.03, 0.9))
	c.draw_rect(bar, Color(0.12, 0.2, 0.14))
	c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(t.feitas()) / float(n), bar.size.y)), Color(0.35, 0.9, 0.5))
	for k in range(1, n):  # uma marca por tarefa
		c.draw_rect(Rect2(bar.position.x + bar.size.x * float(k) / float(n) - 1.0, bar.position.y, 2.0, bar.size.y), Color(0.02, 0.03, 0.03, 0.9))
	var y := 124.0
	for e in t.estacoes:
		var feita := bool(e["feita"])
		var cor := Color(0.5, 0.85, 0.6) if feita else Color.WHITE
		var nome: String = Tarefas.nome(String(e["tipo"]))
		var sala: String = Tarefas.rotulo_sala(e["sala"])
		_text(c, "dosis_18", Vector2(18, y), ("%s · %s" % [nome, sala]) if sala != "" else nome, cor)
		if feita:
			c.draw_line(Vector2(18, y - 5.0), Vector2(18.0 + _text_w("dosis_18", nome) + (_text_w("dosis_18", " · " + sala) if sala != "" else 0.0), y - 5.0), cor, 1.5)
		y += 22.0


func _sala() -> Dictionary:
	var salas: Array = game.config.get("salas", [])
	return salas[game.current_room_idx] if game.current_room_idx < salas.size() else {}


## Rótulo "FASE 2/4 • 1º ANDAR" da sala atual.
func _phase_label() -> String:
	var room := _sala()
	var total: int = game.config.get("salas", []).size()
	return "FASE %d/%d  •  %s  •  %s" % [int(room.get("fase", 1)), total, String(room.get("andar_nome", "")).to_upper(), Relogio.hora_da_fase(int(room.get("fase", 1)))]


## Objetivo da fase (andar) atual; quando acaba, aponta para o elevador.
func _current_objective() -> Dictionary:
	# o final ("alguém tem que ficar") diz o que fazer enquanto acontece
	if game.get("sacrificio") != null and game.sacrificio.objective() != "":
		return {"titulo": game.sacrificio.objective()}
	var el = game.dc_elevator
	for id in _sala().get("missoes", []):
		if el != null and not el.mission_done(String(id)):
			return {"titulo": el.mission_title(String(id))}
	var salas: Array = game.config.get("salas", [])
	var here := int(_sala().get("andar", 0))
	for i in range(salas.size()):
		if int(salas[i].get("andar", i)) == here + 1:
			return {"titulo": "Fase concluída! Pegue o elevador para o %s" % String(salas[i].get("andar_nome", "próximo andar"))}
	if el != null and el.mission_done("nucleo_salvo"):
		return {"titulo": "Fim! O Núcleo está salvo." + (" [L] revê o final completo" if atalhos_visiveis() else "")}
	return {"titulo": "Onboarding completo!" + (" [L] cena final: Efetivado" if atalhos_visiveis() else "")}


func _draw_objective(c: CanvasItem, vp: Vector2) -> void:
	var m := _current_objective()
	var t := String(m.get("titulo", ""))
	var w := maxf(_text_w("dosis_18", t), 200.0) + 140.0
	var x := (vp.x - w) * 0.5
	_strip(c, Rect2(x, 8, w, 54), 0.9)
	_text(c, "adys_12", Vector2(x, 26), _phase_label(), TEAL, HORIZONTAL_ALIGNMENT_CENTER, w)
	_text(c, "dosis_18", Vector2(x, 50), t, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)


## Os atalhos de desenvolvedor ([B] chefe, [L] final) só aparecem com `--debug`; as teclas continuam funcionando.
func atalhos_visiveis() -> bool:
	return Regras.atalhos_visiveis(OS.get_cmdline_user_args())


func _draw_hotkeys(c: CanvasItem, vp: Vector2) -> void:
	if not atalhos_visiveis():
		return
	var items := [["B", "Chefe"], ["L", "Final"]]
	var x := vp.x - 16.0
	for i in range(items.size() - 1, -1, -1):
		var label: String = items[i][1]
		var lw := _text_w("adys_12", label)
		x -= lw
		_text(c, "adys_12", Vector2(x, 31), label, Color(0.85, 0.9, 0.9))
		x -= 6.0 + 30.0
		_keycap(c, Vector2(x, 14), items[i][0], 0.95)
		x -= 14.0


func _draw_banner(c: CanvasItem, vp: Vector2) -> void:
	var t: float = game.biome_banner_timer
	if t <= 0.0:
		return
	var a := clampf(minf(t / 0.6, (3.2 - t) / 0.4), 0.0, 1.0)
	var grow := 1.0 - pow(1.0 - clampf((3.2 - t) / 0.8, 0.0, 1.0), 3.0)
	var cy := vp.y * 0.24
	var title := String(game.biome_banner_title)
	var metrics := Regras.banner_metrics(title, vp, _text_w("berylium_48", title))
	var w := float(metrics["card_width"]) * grow
	var title_scale := float(metrics["scale"])
	var room_id := String(_sala().get("id", "saguao"))
	var profile := VisualProfile.profile(room_id)
	var accent: Color = GOLD.lerp(profile.get("light_tint", GOLD), 0.22)
	# a fase já aparece na faixa do objetivo, em cima: o cartão só traz o nome e o subtítulo do andar
	_strip(c, Rect2((vp.x - w) * 0.5, cy - 44.0, w, 104.0), 0.85 * a)
	c.draw_rect(Rect2((vp.x - w * 0.8) * 0.5, cy + 22.0, w * 0.8, 2.0), Color(accent.r, accent.g, accent.b, 0.8 * a))
	c.draw_set_transform(Vector2(vp.x * 0.5, cy + 8.0), 0.0, Vector2.ONE * title_scale)
	_text(c, "berylium_48", Vector2(-vp.x * 0.5, 0.0), title, Color(accent.r, accent.g, accent.b, a), HORIZONTAL_ALIGNMENT_CENTER, vp.x)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_text(c, "adys_18", Vector2(0, cy + 50.0), String(game.biome_banner_sub), Color(0.85, 0.95, 0.95, a), HORIZONTAL_ALIGNMENT_CENTER, vp.x)


func _draw_toast(c: CanvasItem, vp: Vector2) -> void:
	var t: float = game.toast_timer
	if t <= 0.0 or game.dialogue_active or game.quiz_active:
		return
	var a := clampf(minf(t / 0.4, _toast_age / 0.2), 0.0, 1.0)
	var msg := String(game.toast_text)
	var w := minf(_text_w("dosis_18", msg) + 70.0, vp.x - 80.0)
	var r := Rect2((vp.x - w) * 0.5, vp.y - 92.0 + (1.0 - a) * 16.0, w, 46.0)
	_box(c, "box_validation", r, 6, Color(1, 1, 1, 0.95 * a))
	_text(c, "dosis_18", Vector2(r.position.x, r.position.y + 29.0), msg, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, w)


func _draw_dialogue(c: CanvasItem, vp: Vector2) -> void:
	var npc: Dictionary = game.dialogue_npc
	var line := String(game.dialogue_lines[game.dialogue_idx])
	var colon := line.find(": ")
	if colon > 0 and colon < 26:
		line = line.substr(colon + 2)
	var r := Rect2((vp.x - 940.0) * 0.5, vp.y - 196.0, 940.0, 172.0)
	_box(c, "box_collector", r, 10, Color(1, 1, 1, 0.97))
	# retrato animado
	var pr := Rect2(r.position + Vector2(18, 18), Vector2(136, 136))
	c.draw_rect(pr, Color(0.03, 0.05, 0.07, 0.9))
	var a := Assets.anim(String(game.dc_world.npc_anim_name(npc)))
	if not a.is_empty():
		var fit := minf(pr.size.x / float(a["w"]), pr.size.y / float(a["h"])) * 0.95
		var size := Vector2(float(a["w"]), float(a["h"])) * fit
		Assets.draw_anim_frame(c, a, int(time * float(a["fps"])), pr.position + Vector2((pr.size.x - size.x) * 0.5, pr.size.y - size.y), fit)
	_box(c, "box_select", pr.grow(4.0), 6)
	var tx := pr.end.x + 22.0
	var tw := r.end.x - tx - 24.0
	_text(c, "adys_27", Vector2(tx, r.position.y + 42.0), String(npc.get("nome", "")), GOLD)
	_text(c, "adys_12", Vector2(tx, r.position.y + 62.0), String(npc.get("cargo", "")).to_upper(), TEAL)
	var shown := mini(line.length(), int(_dlg_t * 60.0))
	c.draw_multiline_string(_font("dosis_18"), Vector2(tx, r.position.y + 94.0), line.substr(0, shown), HORIZONTAL_ALIGNMENT_LEFT, tw, _size("dosis_18"), 3, Color.WHITE)
	if shown >= line.length():
		var blink := 0.6 + 0.4 * sin(time * 6.0)
		var hint := "continuar" if game.dialogue_idx < game.dialogue_lines.size() - 1 else "fechar"
		var hw := _text_w("adys_12", hint)
		_text(c, "adys_12", Vector2(r.end.x - 24.0 - hw, r.end.y - 16.0), hint, Color(0.8, 0.9, 0.9, blink))
		_keycap(c, Vector2(r.end.x - 24.0 - hw - 36.0, r.end.y - 33.0), "E", blink)


func _draw_quiz(c: CanvasItem, vp: Vector2) -> void:
	var q: Dictionary = game.quiz_data
	var r := Rect2((vp.x - 980.0) * 0.5, vp.y - 290.0, 980.0, 268.0)
	_box(c, "box_collector", r, 10, Color(1, 1, 1, 0.98))
	_text(c, "berylium_27", Vector2(r.position.x, r.position.y + 44.0), "Desafio do Colecionador", GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var pergunta := String(q.get("pergunta", ""))
	var colon := pergunta.find(": ")
	if colon > 0 and colon < 26:
		pergunta = pergunta.substr(colon + 2)
	c.draw_multiline_string(_font("dosis_18"), Vector2(r.position.x + 40.0, r.position.y + 78.0), pergunta, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 80.0, _size("dosis_18"), 2, Color.WHITE)
	var opts: Array = q.get("opcoes", [])
	for i in range(opts.size()):
		var o := String(opts[i])
		if o.length() > 3 and o[1] == ")":
			o = o.substr(3)
		var orr := Rect2(r.position.x + 40.0, r.position.y + 118.0 + i * 46.0, r.size.x - 80.0, 38.0)
		_box(c, "box_validation", orr, 6)
		var kw := _keycap(c, orr.position + Vector2(10, 7), str(i + 1))
		_text(c, "dosis_18", orr.position + Vector2(kw + 22.0, 26.0), o, Color(1.0, 0.94, 0.75))


func _draw_victory(c: CanvasItem, vp: Vector2) -> void:
	var a := clampf(game.victory_banner_timer, 0.0, 1.0)
	c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.45 * a))
	var r := Rect2(vp.x * 0.12, vp.y * 0.28, vp.x * 0.76, 250.0)
	_box(c, "box_collector", r, 10, Color(1, 1, 1, a))
	var empresa := String(game.config.get("meta", {}).get("empresa", "Nódulo"))
	_text(c, "berylium_48", Vector2(r.position.x, r.position.y + 70.0), "Onboarding concluído!", Color(GOLD.r, GOLD.g, GOLD.b, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_text(c, "dosis_18", Vector2(r.position.x, r.position.y + 118.0), "Você sobreviveu ao primeiro dia na %s." % empresa, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_text(c, "dosis_18", Vector2(r.position.x, r.position.y + 152.0), "Prêmio especial: o NOTEBOOK do GAME ON está garantido!", Color(0.6, 1.0, 0.7, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var rodape := "[B] Chefe final   •   [L] Cena: Efetivado   •   [E] Continuar" if atalhos_visiveis() else "[E] Continuar"
	_text(c, "adys_18", Vector2(r.position.x, r.position.y + 204.0), rodape, Color(TEAL.r, TEAL.g, TEAL.b, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## Painel do elevador: andares de cima para baixo, com a fase e o que falta liberar.
func _draw_elevator_menu(c: CanvasItem, vp: Vector2) -> void:
	var el = game.dc_elevator
	var list: Array = el.floors()
	var row_h := 58.0
	var r := Rect2((vp.x - 560.0) * 0.5, (vp.y - (110.0 + row_h * list.size())) * 0.5, 560.0, 110.0 + row_h * list.size())
	c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.35))
	_box(c, "box_collector", r, 10, Color(1, 1, 1, 0.98))
	_text(c, "berylium_27", Vector2(r.position.x, r.position.y + 42.0), "Elevador", GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var salas: Array = game.config.get("salas", [])
	for i in range(list.size()):
		var idx: int = list[i]
		var room: Dictionary = salas[idx]
		var rr := Rect2(r.position.x + 24.0, r.position.y + 62.0 + i * row_h, r.size.x - 48.0, row_h - 8.0)
		var here: bool = idx == game.current_room_idx
		var need: String = el.blocking_mission(idx)
		if i == el.selected:
			_box(c, "box_select", rr.grow(2.0), 6)
		else:
			c.draw_rect(rr, Color(0.05, 0.08, 0.1, 0.6))
		var f := int(room.get("andar", idx))
		var tag := "T" if f == 0 else ("S" if f < 0 else "%d" % f)
		_text(c, "berylium_27", Vector2(rr.position.x + 10.0, rr.position.y + 34.0), tag, GOLD if need == "" else Color(0.5, 0.5, 0.55))
		_text(c, "adys_18", Vector2(rr.position.x + 56.0, rr.position.y + 22.0), String(room.get("nome", "")), Color.WHITE if need == "" else Color(0.6, 0.6, 0.65))
		_text(c, "adys_12", Vector2(rr.position.x + 56.0, rr.position.y + 40.0), "FASE %d  •  %s" % [int(room.get("fase", 1)), String(room.get("andar_nome", "")).to_upper()], TEAL if need == "" else Color(0.45, 0.5, 0.55))
		var status := "VOCÊ ESTÁ AQUI" if here else ("LIBERADO" if need == "" else "BLOQUEADO")
		var col := TEAL if here else (Color(0.5, 1.0, 0.6) if need == "" else Color(1.0, 0.45, 0.4))
		_text(c, "adys_12", Vector2(rr.position.x, rr.position.y + 22.0), status, col, HORIZONTAL_ALIGNMENT_RIGHT, rr.size.x - 12.0)
		if need != "":
			_text(c, "adys_12", Vector2(rr.position.x, rr.position.y + 40.0), "falta: " + el.mission_title(need), Color(1.0, 0.7, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, rr.size.x - 12.0)
	var fy := r.end.y - 34.0
	var x := r.position.x + 70.0
	for pair in [["W", "subir"], ["S", "descer"], ["E", "ir"], ["Esc", "sair"]]:
		x += _keycap(c, Vector2(x, fy), pair[0]) + 6.0
		_text(c, "adys_12", Vector2(x, fy + 17.0), pair[1], Color(0.85, 0.9, 0.9))
		x += _text_w("adys_12", pair[1]) + 26.0


## Viagem: tela escurece e o visor conta os andares.
## Viagem: placa do andar que está passando, no alto da tela.
func _draw_elevator_travel(c: CanvasItem, vp: Vector2) -> void:
	var el = game.dc_elevator
	if not el.is_traveling():
		return
	var p: float = el.travel_progress()
	var a := clampf(sin(PI * p) * 1.6, 0.0, 1.0)
	var f: int = el.display_floor()
	var label := "TÉRREO" if f == 0 else ("SUBSOLO" if f < 0 else "%dº ANDAR" % f)
	var arrow := "▲" if el.to_floor > el.from_floor else "▼"
	var w := 360.0
	_strip(c, Rect2((vp.x - w) * 0.5, 26.0, w, 64.0), 0.9 * a)
	_text(c, "berylium_27", Vector2(0, 68.0), "%s  %s" % [arrow, label], Color(GOLD.r, GOLD.g, GOLD.b, a), HORIZONTAL_ALIGNMENT_CENTER, vp.x)


## Placa grande no meio da tela com clarão (fase concluída, andar liberado).
func flash_banner(title: String, sub: String) -> void:
	if game != null and game.biome_banner_timer > 0.0:  # o cartão do andar ainda está na tela: espera ele sair para não empilhar
		_banner_espera = [title, sub]
		return
	_banner_title = title
	_banner_sub = sub
	_banner_t = 2.6
	_flash = 0.3 if _efeitos_reduzidos() else 1.0  # "Reduzir efeitos": o clarão da tela cheia a 30%


## A opção "Reduzir efeitos" está ligada (a mesma flag do glitch).
func _efeitos_reduzidos() -> bool:
	if game == null or game.get("sacrificio") == null:
		return false
	var g = game.sacrificio.get("glitch")
	return g != null and bool(g.get("reduced"))


func _draw_flash_banner(c: CanvasItem, vp: Vector2) -> void:
	var a := clampf(minf(_banner_t / 0.5, (2.6 - _banner_t) / 0.25), 0.0, 1.0)
	var grow := 1.0 - pow(1.0 - clampf((2.6 - _banner_t) / 0.35, 0.0, 1.0), 3.0)
	var cy := vp.y * 0.42
	var w := vp.x * 0.7 * grow
	_strip(c, Rect2((vp.x - w) * 0.5, cy - 62.0, w, 116.0), 0.92 * a)
	c.draw_rect(Rect2((vp.x - w * 0.6) * 0.5, cy + 22.0, w * 0.6, 2.0), Color(GOLD.r, GOLD.g, GOLD.b, a))
	_text(c, "berylium_48", Vector2(0, cy + 8.0), _banner_title, Color(GOLD.r, GOLD.g, GOLD.b, a), HORIZONTAL_ALIGNMENT_CENTER, vp.x)
	_text(c, "adys_18", Vector2(0, cy + 48.0), _banner_sub, Color(0.85, 1.0, 0.9, a), HORIZONTAL_ALIGNMENT_CENTER, vp.x)


func _draw_vignette() -> void:
	var vp := _vignette.get_viewport_rect().size
	var edge := Color(0.02, 0.03, 0.07, 0.62)
	var clear := Color(0.02, 0.03, 0.07, 0.0)
	var bx := vp.x * 0.2
	var by := vp.y * 0.24
	var c := _vignette
	c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(vp.x, 0), Vector2(vp.x - bx, by), Vector2(bx, by)]), PackedColorArray([edge, edge, clear, clear]))
	c.draw_polygon(PackedVector2Array([Vector2(bx, vp.y - by), Vector2(vp.x - bx, vp.y - by), Vector2(vp.x, vp.y), Vector2(0, vp.y)]), PackedColorArray([clear, clear, edge, edge]))
	c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(bx, by), Vector2(bx, vp.y - by), Vector2(0, vp.y)]), PackedColorArray([edge, clear, clear, edge]))
	c.draw_polygon(PackedVector2Array([Vector2(vp.x - bx, by), Vector2(vp.x, 0), Vector2(vp.x, vp.y), Vector2(vp.x - bx, vp.y - by)]), PackedColorArray([clear, edge, edge, clear]))
