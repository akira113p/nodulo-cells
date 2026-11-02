extends SceneTree

const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for _i in 3:
		await process_frame
	game._cancel_gta_cameo()

	var world: Node = game.dc_world
	var initial_profile: Dictionary = world.visual_profile()
	expect(not initial_profile.is_empty(), "a sala inicial recebe perfil visual")
	expect(initial_profile.get("background_tint") is Color, "o mundo expõe a cor do plano de fundo")

	var rooms: Array = game.config.get("salas", [])
	var security_index := -1
	for i in range(rooms.size()):
		if String(rooms[i].get("id", "")) == "seguranca":
			security_index = i
			break
	expect(security_index >= 0, "a sala de segurança existe")
	if security_index >= 0:
		game.load_room(security_index, 400.0)
		await process_frame
		expect(StringName(world.visual_profile().get("floor_material", &"")) == &"rubber_tile", "trocar de sala atualiza o perfil visual")

	var rect := Rect2(100.0, 200.0, 120.0, 80.0)
	var back: Dictionary = world.contact_shadow_for(rect, "back")
	var mid: Dictionary = world.contact_shadow_for(rect, "mid")
	var front: Dictionary = world.contact_shadow_for(rect, "front")
	for shadow in [back, mid, front]:
		expect(not shadow.is_empty(), "retângulo válido produz sombra de contato")
		expect(absf(float(shadow.get("center", Vector2.ZERO).y) - rect.end.y) <= 3.0, "a sombra toca a base do objeto")
	expect(float(back.get("rx", 0.0)) < float(front.get("rx", 0.0)), "o fundo recebe sombra menor que o primeiro plano")
	expect(float(back.get("alpha", 0.0)) < float(front.get("alpha", 0.0)), "o fundo recebe sombra mais leve que o primeiro plano")
	expect(float(mid.get("rx", 0.0)) > 0.0 and float(mid.get("ry", 0.0)) > 0.0, "a sombra intermediária tem área visível")
	expect(world.contact_shadow_for(Rect2(), "mid").is_empty(), "retângulo inválido não cria sombra")

	game.queue_free()
	await process_frame
	if falhas > 0:
		push_error("DC_WORLD_POLISH falhou: %d" % falhas)
		quit(1)
		return
	print("DC_WORLD_POLISH ok")
	quit(0)


func expect(condition: bool, message: String) -> void:
	if not condition:
		falhas += 1
		push_error("FALHOU: " + message)
