extends Node
## O notebook do Open Space: [E] na mesa senta o estagiário, o desktop do Windows 11 aparece com zoom e fade, Esc
## levanta. As 5 tarefas do desktop + os 3 pergaminhos concluem a missão `notebook_configurado`, que libera o
## elevador para o 3º andar. Os ganchos do game.gd estão em docs/win11/ganchos_game.patch.

const Desktop := preload("res://scripts/win11/win11_desktop.gd")
const Sons := preload("res://scripts/win11/win11_sons.gd")
const SALA := "salao"
const MESA_X := 560.0
const ALCANCE := 80.0
const MISSAO := "notebook_configurado"

var game: Node2D
var player: Node2D
var estado := "fora"  # fora, entrando, ligado, saindo
var desktop: Control = null
var camada: CanvasLayer

var _sala := ""
var _estado_salvo := {}
var _tween: Tween
var _sons: Node
var _dica_camada: CanvasLayer
var _dica: Label
var _avisou_pergaminhos := false
var prompt_managed_externally := true


func setup(g: Node2D, p: Node2D) -> void:
	game = g
	player = p
	camada = CanvasLayer.new()
	camada.layer = 28
	camada.visible = false
	add_child(camada)
	_dica_camada = CanvasLayer.new()
	_dica_camada.layer = 27
	add_child(_dica_camada)
	_dica = Label.new()
	_dica.text = "[E] Usar o notebook"
	_dica.add_theme_font_size_override("font_size", 20)
	_dica.add_theme_color_override("font_outline_color", Color.BLACK)
	_dica.add_theme_constant_override("outline_size", 6)
	_dica.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_dica.offset_top = -90.0
	_dica.offset_left = -150.0
	_dica.offset_right = 150.0
	_dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dica.visible = false
	_dica_camada.add_child(_dica)
	_sons = Sons.new()
	add_child(_sons)


## "Reiniciar andar" no Open Space: o notebook volta a desligado, sem nenhuma tarefa feita.
func reiniciar() -> void:
	_estado_salvo = {}
	_avisou_pergaminhos = false


func on_room_loaded(room_id: String) -> void:
	_sala = room_id
	if estado != "fora":
		_encerrar()


func _perto_da_mesa() -> bool:
	return _sala == SALA and absf(player.position.x - MESA_X) <= ALCANCE


func try_interact() -> bool:
	if estado != "fora":
		return true
	if not _perto_da_mesa() or game.is_player_control_frozen():
		return false
	_entrar()
	return true


func prompt_candidate() -> Dictionary:
	if estado != "fora" or not _perto_da_mesa() or game.is_player_control_frozen():
		return {}
	return {"x": MESA_X, "kind": "interaction", "handler_rank": 1,
		"center": Vector2(MESA_X, float(game.ground_y) - 215.0), "key": "E", "action": "Usar o notebook"}


func handle_input(_event: InputEvent) -> bool:
	return estado != "fora"


func locks_player() -> bool:
	return estado != "fora"


func _input(event: InputEvent) -> void:
	if estado == "fora" or not event is InputEventKey or not event.pressed:
		return
	if event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if estado == "ligado":
			sair()
		elif estado == "entrando":
			_encerrar()
		return
	var foco := get_viewport().gui_get_focus_owner()
	var digitando := foco is LineEdit or foco is TextEdit
	var tecla_f: bool = event.keycode >= KEY_F1 and event.keycode <= KEY_F12
	if not digitando or tecla_f:
		get_viewport().set_input_as_handled()


func _novo_tween() -> Tween:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	return _tween


func _entrar() -> void:
	estado = "entrando"
	player.velocity = Vector2.ZERO
	var dist := absf(player.position.x - MESA_X)
	var t := _novo_tween()
	if dist > 4.0:
		player.facing = 1 if MESA_X > player.position.x else -1
		t.tween_property(player, "position:x", MESA_X, clampf(dist / 260.0, 0.1, 0.5))
	t.tween_callback(func():
		player.facing = 1
		player.play_context("sit", "", true))
	t.tween_interval(0.3)
	t.tween_callback(_mostrar_desktop)


func _mostrar_desktop() -> void:
	desktop = Desktop.new()
	desktop.size = get_viewport().get_visible_rect().size
	if not _estado_salvo.is_empty():
		desktop.carregar(_estado_salvo)
	desktop.montar()
	desktop.fechar_pedido.connect(sair)
	desktop.tarefa_feita.connect(_ao_tarefa)
	camada.add_child(desktop)
	camada.visible = true
	desktop.pivot_offset = desktop.size / 2.0
	desktop.scale = Vector2(0.55, 0.55)
	desktop.modulate.a = 0.0
	var t := _novo_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(desktop, "scale", Vector2.ONE, 0.5)
	t.tween_property(desktop, "modulate:a", 1.0, 0.5)
	t.chain().tween_callback(func(): estado = "ligado")


func sair() -> void:
	if estado != "ligado":
		return
	estado = "saindo"
	_estado_salvo = desktop.estado()
	_sons.tocar("shutdown")
	var t := _novo_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(desktop, "scale", Vector2(0.7, 0.7), 0.4)
	t.tween_property(desktop, "modulate:a", 0.0, 0.4)
	t.chain().tween_callback(_encerrar)


func _encerrar() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if desktop != null and is_instance_valid(desktop):
		if estado != "saindo":
			_estado_salvo = desktop.estado()
		camada.remove_child(desktop)
		desktop.queue_free()
	desktop = null
	camada.visible = false
	player.clear_context()
	estado = "fora"


func _ao_tarefa(_id: String) -> void:
	if desktop != null and desktop.tudo_feito() and not _pergaminhos() and not _avisou_pergaminhos:
		_avisou_pergaminhos = true
		desktop.popups.disparar("pergaminhos")
	concluir_se_possivel()


func _pergaminhos() -> bool:
	return bool(game.completed_missions.get("dossies_cultura", false)) or game.dossies_coletados >= game.total_dossies


func _tudo_feito() -> bool:
	if desktop != null and is_instance_valid(desktop):
		return desktop.tudo_feito()
	return (_estado_salvo.get("feitas", {}) as Dictionary).size() >= Desktop.TAREFAS.size()


func concluir_se_possivel() -> void:
	if game.completed_missions.get(MISSAO, false):
		return
	if not _tudo_feito() or not _pergaminhos():
		return
	game.completed_missions[MISSAO] = true
	_sons.tocar("tada")
	game._show_toast("Notebook configurado. O 2º andar está liberado.", 4.0)


func _process(_delta: float) -> void:
	concluir_se_possivel()
	_dica.visible = not prompt_managed_externally and estado == "fora" and _perto_da_mesa() and not game.is_player_control_frozen()
