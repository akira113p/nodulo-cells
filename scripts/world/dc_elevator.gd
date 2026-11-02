extends Node
## Elevador entre os andares do prédio. Cada andar é uma fase: um andar só é
## liberado quando a missão "libera" de cada andar abaixo dele foi concluída.
## Viagem sem tela preta: as portas fecham com o estagiário dentro, a câmera sobe
## (ou desce) pelo poço junto com a cabine, o andar novo entra por baixo (ou por
## cima) e as portas abrem com um leve tranco, tudo com aceleração suave.

const DOOR_TIME := 0.5
const WALK_TIME := 0.35
const RISE_OUT := 1.0
const RISE_IN := 1.1
const SHAFT := 980.0
const NEAR := 70.0
const Poco := preload("res://scripts/world/dc_elevador_poco.gd")

var game: Node2D
var menu_open := false
var selected := 0
var state := ""
var t := 0.0
var door_open := 0.0
var player_inside := false
var from_floor := 0
var to_floor := 0
var ding := 0.0
## A viagem é mais longa quanto mais andares ela cruza (Poco.escala_da_viagem).
var rise_out := RISE_OUT
var rise_in := RISE_IN
var _target := -1
var _cam_y := 0.0
var _visited := {}


func salas() -> Array:
	return game.config.get("salas", [])


func room_data(idx: int) -> Dictionary:
	var s := salas()
	return s[idx] if idx >= 0 and idx < s.size() else {}


func elevator_x() -> float:
	return float(room_data(game.current_room_idx).get("elevador_x", -1.0))


func floor_of(idx: int) -> int:
	return int(room_data(idx).get("andar", idx))


func floor_label(idx: int) -> String:
	return String(room_data(idx).get("andar_nome", "%dº andar" % floor_of(idx)))


func is_near() -> bool:
	var ex := elevator_x()
	return ex >= 0.0 and absf(game.player.position.x - ex) < NEAR


func is_busy() -> bool:
	return menu_open or state != ""


func is_traveling() -> bool:
	return state == "rise_out" or state == "rise_in"


func camera_offset_y() -> float:
	return _cam_y


## Andares do mais alto para o mais baixo, na ordem do painel.
func floors() -> Array:
	var list := []
	for i in range(salas().size()):
		list.append(i)
	list.sort_custom(func(a, b): return floor_of(a) > floor_of(b))
	return list


func mission_done(id: String) -> bool:
	if id == "dossies_cultura" and game.dossies_coletados >= game.total_dossies:
		return true
	# Missões podem ser pré-criadas como false por ferramentas de teste/save; só true libera.
	return bool(game.completed_missions.get(id, false))


func mission_title(id: String) -> String:
	for m in game.config.get("missoes_onboarding", []):
		if String(m.get("id", "")) == id:
			return String(m.get("titulo", id))
	return id


## Missão que ainda tranca o andar idx ("" se está liberado).
func blocking_mission(idx: int) -> String:
	# andar com pré-requisito próprio (o Subsolo só abre depois da aprovação do diretor)
	var req := String(room_data(idx).get("requer", ""))
	if req != "" and not mission_done(req):
		return req
	var f := floor_of(idx)
	var below := []
	for i in range(salas().size()):
		if floor_of(i) < f:
			below.append(i)
	below.sort_custom(func(a, b): return floor_of(a) < floor_of(b))
	for i in below:
		var need := String(room_data(i).get("libera", ""))
		if need != "" and not mission_done(need):
			return need
	return ""


func is_unlocked(idx: int) -> bool:
	return blocking_mission(idx) == ""


func try_open() -> bool:
	if state != "" or not is_near():
		return false
	menu_open = true
	selected = maxi(0, floors().find(game.current_room_idx))
	return true


## Consome as teclas enquanto o painel está aberto ou o elevador viaja.
func handle_input(event: InputEvent) -> bool:
	if state != "":
		return event is InputEventKey
	if not menu_open:
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		var list := floors()
		match event.keycode:
			KEY_W, KEY_UP:
				selected = posmod(selected - 1, list.size())
			KEY_S, KEY_DOWN:
				selected = posmod(selected + 1, list.size())
			KEY_E, KEY_ENTER, KEY_SPACE:
				_confirm(list[selected])
			KEY_ESCAPE:
				menu_open = false
	return true


func _confirm(idx: int) -> void:
	if idx == game.current_room_idx:
		menu_open = false
		return
	var need := blocking_mission(idx)
	if need != "":
		game._show_toast("Andar bloqueado: conclua \"%s\" primeiro." % mission_title(need), 3.5)
		if game.player.has_method("play_context"):
			game.player.play_context("no")
		return
	menu_open = false
	_target = idx
	from_floor = floor_of(game.current_room_idx)
	to_floor = floor_of(idx)
	var esc: float = Poco.escala_da_viagem(absi(to_floor - from_floor))
	rise_out = RISE_OUT * esc
	rise_in = RISE_IN * esc
	state = "walk_in"
	t = 0.0


## Sem escurecer a tela: a viagem acontece no poço.
func travel_fade() -> float:
	return 0.0


## 0..1 ao longo de toda a subida/descida.
func travel_progress() -> float:
	if state == "rise_out":
		return 0.5 * t / rise_out
	if state == "rise_in":
		return 0.5 + 0.5 * t / rise_in
	return 0.0


## Andar mostrado no visor durante a viagem (conta um a um).
func display_floor() -> int:
	if not is_traveling():
		return floor_of(game.current_room_idx)
	var k := smoothstep(0.1, 0.9, travel_progress())
	return int(round(lerpf(float(from_floor), float(to_floor), k)))


static func _ease_in(x: float) -> float:
	return x * x * x


static func _ease_out(x: float) -> float:
	var y := 1.0 - x
	return 1.0 - y * y * y


## Portas com um leve tranco no fim (passam um pouco e voltam).
static func _ease_out_back(x: float) -> float:
	var c1 := 1.4
	var y := x - 1.0
	return 1.0 + (c1 + 1.0) * y * y * y + c1 * y * y


func _process(delta: float) -> void:
	if game == null:
		return
	t += delta
	ding = maxf(0.0, ding - delta * 1.5)
	var dir := -1.0 if to_floor > from_floor else 1.0
	match state:
		"":
			var want := 1.0 if (is_near() or menu_open) else 0.0
			door_open = move_toward(door_open, want, delta / DOOR_TIME)
		"walk_in":
			door_open = move_toward(door_open, 1.0, delta / DOOR_TIME)
			game.player.position.x = lerpf(game.player.position.x, elevator_x(), clampf(delta * 10.0, 0.0, 1.0))
			game.player.velocity = Vector2.ZERO
			if t >= WALK_TIME:
				state = "closing"
				t = 0.0
				player_inside = true
				if game.player.has_method("play_context"):
					game.player.play_context("look", "", true)
		"closing":
			door_open = 1.0 - smoothstep(0.0, 1.0, t / DOOR_TIME)
			if t >= DOOR_TIME:
				state = "rise_out"
				t = 0.0
				door_open = 0.0
				game.player.modulate.a = 0.0
		"rise_out":
			_cam_y = dir * SHAFT * _ease_in(minf(1.0, t / rise_out))
			if t >= rise_out:
				game.load_room(_target, float(room_data(_target).get("elevador_x", 200.0)))
				game.player.modulate.a = 0.0
				state = "rise_in"
				t = 0.0
				_cam_y = -dir * SHAFT
		"rise_in":
			game.camera.reset_smoothing()
			_cam_y = -dir * SHAFT * (1.0 - _ease_out(minf(1.0, t / rise_in)))
			if t >= rise_in:
				_cam_y = 0.0
				state = "opening"
				t = 0.0
				ding = 1.0
				game.player.modulate.a = 1.0
		"opening":
			door_open = clampf(_ease_out_back(minf(1.0, t / DOOR_TIME)), 0.0, 1.08)
			if t >= DOOR_TIME + 0.2:
				state = ""
				t = 0.0
				door_open = 1.0
				player_inside = false
				# vira de frente; no primeiro desembarque em cada andar, um "uau!"
				var first := not _visited.has(game.current_room_idx)
				_visited[game.current_room_idx] = true
				if game.player.has_method("has_anim") and game.player.has_anim("look_back"):
					game.player.play_context("look_back", "wow" if first else "")
				elif game.player.has_method("clear_context"):
					game.player.clear_context()
