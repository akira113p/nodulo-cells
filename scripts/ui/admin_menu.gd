extends CanvasLayer
## Menu de admin da fase de testes (F1). Pausa o jogo e deixa pular andares,
## marcar missões e disparar cenas.
## Setas: ←/→ trocam a aba, ↑/↓ escolhem, Enter aplica, Esc ou F1 fecha.

const TABS := ["Etapas", "Missões", "Cenas", "Jogador"]

var game: Node2D
var _open := false
var _tab := 0
var _row := 0
var _painter: Control
var _flash := ""
var _flash_time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	_painter = Control.new()
	_painter.set_anchors_preset(Control.PRESET_FULL_RECT)
	_painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painter.draw.connect(_draw_menu)
	add_child(_painter)
	visible = false


func setup(game_node: Node2D) -> void:
	game = game_node


func is_open() -> bool:
	return _open


func tab_names() -> Array:
	return TABS.duplicate()


func open() -> void:
	_open = true
	visible = true
	get_tree().paused = true
	_row = clampi(_row, 0, maxi(0, _items().size() - 1))
	_painter.queue_redraw()


func close() -> void:
	_open = false
	visible = false
	get_tree().paused = false


func toggle() -> void:
	if _open:
		close()
	else:
		open()


func set_game_speed(scale: float) -> void:
	Engine.time_scale = scale


func _process(delta: float) -> void:
	if _flash_time > 0.0:
		_flash_time -= delta
		if _open:
			_painter.queue_redraw()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if key == KEY_F1:
		toggle()
		_accept()
		return
	if not _open:
		return
	match key:
		KEY_ESCAPE:
			close()
		KEY_LEFT:
			_tab = posmod(_tab - 1, TABS.size()); _row = 0
		KEY_RIGHT:
			_tab = posmod(_tab + 1, TABS.size()); _row = 0
		KEY_UP:
			_row = posmod(_row - 1, maxi(1, _items().size()))
		KEY_DOWN:
			_row = posmod(_row + 1, maxi(1, _items().size()))
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_apply(_row)
	_accept()
	_painter.queue_redraw()


func _accept() -> void:
	if is_inside_tree():
		get_viewport().set_input_as_handled()


## Cada item: [rótulo, Callable, fecha_o_menu].
func _items() -> Array:
	if game == null:
		return []
	var out: Array = []
	match TABS[_tab]:
		"Etapas":
			var salas: Array = game.config.get("salas", [])
			for i in range(salas.size()):
				var room: Dictionary = salas[i]
				var here := " ◄" if i == game.current_room_idx else ""
				out.append(["%s — %s%s" % [_floor_label(room), String(room.get("nome", room.id)), here], game.admin_goto_floor.bind(i), true])
		"Missões":
			for m: Dictionary in game.config.get("missoes_onboarding", []):
				var id := String(m.id)
				var done := bool(game.completed_missions.get(id, false))
				out.append(["[%s] %s" % ["x" if done else " ", String(m.get("titulo", id))], game.admin_set_mission.bind(id, not done), false])
		"Cenas":
			out.append(["Abertura do quarto", Callable(game, "_open_title"), true])
			out.append(["Cameo do CJ", Callable(game, "_start_gta_cameo_once"), true])
			out.append(["Batalha (B)", Callable(game, "start_pokemon_battle"), true])
			out.append(["Final completo (L)", _start_final, true])
			out.append(["Prévia do sacrifício", Callable(game, "_preview_sacrificio"), true])
			out.append(["Cutscene 3D do Núcleo", Callable(game, "start_loki_cutscene"), true])
		"Jogador":
			for speed in [0.25, 0.5, 1.0]:
				out.append(["Velocidade do jogo %s×" % str(speed), set_game_speed.bind(speed), false])
	return out


func _floor_label(room: Dictionary) -> String:
	var andar := int(room.get("andar", 0))
	if andar == 0:
		return "Térreo"
	if andar < 0:
		return "Subsolo"
	return "%dº andar" % andar


func _apply(index: int) -> void:
	var items := _items()
	if index < 0 or index >= items.size():
		return
	var item: Array = items[index]
	_flash = String(item[0])
	_flash_time = 1.2
	if bool(item[2]):
		close()
		(item[1] as Callable).call_deferred()
	else:
		(item[1] as Callable).call()


func _start_final() -> void:
	game._cancel_gta_cameo()
	game.sacrificio.start_alarm()


func _draw_menu() -> void:
	if not _open:
		return
	var size := _painter.size
	var font := ThemeDB.fallback_font
	var panel := Rect2(size.x * 0.5 - 330.0, 60.0, 660.0, size.y - 120.0)
	_painter.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45), true)
	_painter.draw_rect(panel, Color(0.035, 0.045, 0.08, 0.96), true)
	_painter.draw_rect(panel, Color(1.0, 0.66, 0.2), false, 2.0)
	_painter.draw_string(font, panel.position + Vector2(18, 30), "ADMIN — FASE DE TESTES", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.9, 0.69))
	_painter.draw_string(font, panel.position + Vector2(panel.size.x - 18, 30), "F1/Esc fecha", HORIZONTAL_ALIGNMENT_RIGHT, -1, 13, Color(0.7, 0.72, 0.8))
	var x := panel.position.x + 18.0
	for i in range(TABS.size()):
		var w := font.get_string_size(TABS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20.0
		var r := Rect2(x, panel.position.y + 44.0, w, 26.0)
		_painter.draw_rect(r, Color(0.82, 0.14, 0.12) if i == _tab else Color(0.12, 0.13, 0.2), true)
		_painter.draw_string(font, r.position + Vector2(10, 18), TABS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		x += w + 6.0
	var items := _items()
	var y := panel.position.y + 96.0
	var first := clampi(_row - 14, 0, maxi(0, items.size() - 15))
	for i in range(first, mini(items.size(), first + 15)):
		var selected := i == _row
		if selected:
			_painter.draw_rect(Rect2(panel.position.x + 12, y - 17, panel.size.x - 24, 24), Color(1.0, 0.66, 0.2, 0.22), true)
		_painter.draw_string(font, Vector2(panel.position.x + 24, y), String(items[i][0]), HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 48, 15,
			Color(1.0, 0.9, 0.69) if selected else Color(0.86, 0.87, 0.92))
		y += 26.0
	if _flash_time > 0.0:
		_painter.draw_string(font, Vector2(panel.position.x + 18, panel.end.y - 16), "✓ " + _flash, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 36, 13, Color(0.5, 0.9, 0.55))
