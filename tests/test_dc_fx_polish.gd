extends SceneTree

const Fx := preload("res://scripts/world/dc_fx.gd")
const Polish := preload("res://scripts/subsolo/subsolo_polish.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var fx := Fx.new()
	for room_id in ["saguao", "salao", "laboratorio", "seguranca", "crise", "gabinete", "datacenter"]:
		var normal: Dictionary = fx.effect_budget(room_id, false)
		var reduced: Dictionary = fx.effect_budget(room_id, true)
		for key in ["particles", "lights", "decals"]:
			expect(int(normal.get(key, 0)) > int(reduced.get(key, 0)), "%s reduz %s sem zerar o orçamento" % [room_id, key])
			expect(int(reduced.get(key, 0)) > 0, "%s preserva %s essencial no modo reduzido" % [room_id, key])
		for event in [&"run", &"jump", &"land", &"roll", &"dive"]:
			var slow: Dictionary = fx.floor_response(event, room_id, 120.0, false)
			var fast: Dictionary = fx.floor_response(event, room_id, 900.0, false)
			var lean: Dictionary = fx.floor_response(event, room_id, 900.0, true)
			expect(not String(slow.get("effect", "")).is_empty(), "%s/%s mantém efeito principal" % [room_id, event])
			expect(float(fast.get("intensity", 0.0)) >= float(slow.get("intensity", 0.0)), "%s/%s cresce com velocidade" % [room_id, event])
			for key in ["particles", "lights", "decals"]:
				expect(int(fast.get(key, 0)) <= int(normal[key]), "%s/%s respeita teto de %s" % [room_id, event, key])
				expect(int(lean.get(key, 0)) <= int(reduced[key]), "%s/%s reduzido respeita teto de %s" % [room_id, event, key])
			expect(String(lean.get("effect", "")) == String(fast.get("effect", "")), "%s/%s reduz quantidade sem apagar resposta" % [room_id, event])
		expect(String(fx.floor_response(&"run", room_id, 300.0).get("material", "")) != "", "%s identifica o material do piso" % room_id)

	for area in ["corredor_racks", "sala_controle", "poco_a", "fuga"]:
		expect(is_zero_approx(Polish.deslocamento_arco(area).x), "%s continua sem raios laterais" % area)

	fx.free()

	# O orçamento também governa as emissões reais, não só o dicionário público.
	root.size = Vector2i(1280, 720)
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for _i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var runtime_fx: Node = game.dc_fx
	runtime_fx._motes_reduced = false
	runtime_fx._init_motes()
	var normal_counts: Dictionary = runtime_fx.ambient_effect_counts()
	var normal_budget: Dictionary = runtime_fx.effect_budget("saguao", false)
	expect(int(normal_counts["particles"]) <= int(normal_budget["particles"]), "poeira ambiente respeita orçamento normal")
	expect(int(normal_counts["lights"]) <= int(normal_budget["lights"]), "feixes ambiente respeitam orçamento normal")
	runtime_fx._motes_reduced = true
	runtime_fx._init_motes()
	var reduced_counts: Dictionary = runtime_fx.ambient_effect_counts()
	var reduced_budget: Dictionary = runtime_fx.effect_budget("saguao", true)
	expect(int(reduced_counts["total"]) < int(normal_counts["total"]), "modo reduzido diminui emissões reais")
	expect(int(reduced_counts["particles"]) <= int(reduced_budget["particles"]), "poeira reduzida respeita teto")
	expect(int(reduced_counts["lights"]) <= int(reduced_budget["lights"]), "feixes reduzidos respeitam teto")
	for i in 8:
		runtime_fx.burst(Vector2(300.0 + i * 8.0, 500.0), Color.WHITE)
	runtime_fx._trim_effect_budget()
	expect(runtime_fx.active_effect_count() <= int(runtime_fx.effect_budget("saguao", false)["particles"]), "efeitos transitórios ativos respeitam teto")
	game.queue_free()
	await process_frame
	if falhas > 0:
		push_error("DC_FX_POLISH falhou: %d" % falhas)
		quit(1)
		return
	print("DC_FX_POLISH ok")
	quit(0)


func expect(condition: bool, message: String) -> void:
	if not condition:
		falhas += 1
		push_error("FALHOU: " + message)
