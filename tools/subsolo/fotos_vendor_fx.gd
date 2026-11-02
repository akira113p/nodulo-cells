extends SceneTree
## Captura de validação dos VFX externos já normalizados no Data Center.
## Uso: godot --path . --script res://tools/subsolo/fotos_vendor_fx.gd -- <pasta>

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var out := "/tmp/subsolo_vendor_fx"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else out
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	game._cancel_gta_cameo()
	var sacrificio = game.sacrificio
	sacrificio.phase = "subsolo"
	game.load_room(game.config["salas"].size() - 1, 170.0)
	var subsolo = sacrificio.subsolo
	subsolo.pular_cena()

	# PLUME: fumaça leve integrada aos racks, sem encobrir o percurso.
	subsolo.entrar("corredor_racks", 1200.0)
	subsolo.invulneravel(999.0)
	game.player.position = Vector2(1200.0, float(Mapa.area("corredor_racks")["ground_y"]))
	game.player.velocity = Vector2.ZERO
	await create_timer(3.2).timeout
	await _foto("01_plume_racks.png")

	# PYRECAST: a parede acompanha exatamente o X autoritativo do perigo.
	subsolo.entrar("fuga", 1800.0)
	subsolo.invulneravel(999.0)
	var fuga_area := Mapa.area("fuga")
	var plataforma := _plataforma_perto(fuga_area["plataformas"], 1800.0)
	game.player.position = Vector2(float(plataforma["x"]), float(plataforma["top_y"]))
	game.player.velocity = Vector2.ZERO
	subsolo.checkpoint = game.player.position
	var fogo_alvo: float = float(game.player.position.x) - 330.0
	# Congela apenas a lógica letal da fuga para a câmera de QA não morrer no
	# instante de uma explosão agendada; os dois renderizadores continuam ativos.
	subsolo.vfx.definir_parede_fogo(true, fogo_alvo, float(fuga_area["altura"]))
	subsolo.vfx.parede_fogo(fogo_alvo, float(fuga_area["altura"]), 4.0)
	subsolo.polimento.definir_fogo(true, fogo_alvo)
	subsolo.fuga = null
	await create_timer(3.2).timeout
	await _foto("02_pyrecast_fire_wall.png")

	# Eventos curtos: faíscas/detritos e detonação importante no contexto real.
	var evento_pos: Vector2 = game.player.position + Vector2(185.0, -75.0)
	subsolo.polimento.falha_maquina(evento_pos)
	await create_timer(0.22).timeout
	await _foto("03_plume_machine_failure.png")
	subsolo.polimento.explosao(evento_pos, true)
	await create_timer(0.26).timeout
	await _foto("04_pyrecast_siege_detonation.png")
	quit(0)


func _plataforma_perto(plataformas: Array, x: float) -> Dictionary:
	var melhor: Dictionary = plataformas[0]
	var distancia := INF
	for plataforma in plataformas:
		var d := absf(float(plataforma["x"]) - x)
		if d < distancia:
			distancia = d
			melhor = plataforma
	return melhor


func _foto(nome: String) -> void:
	await process_frame
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	var erro := img.save_png(out.path_join(nome))
	if erro != OK:
		push_error("Falha ao salvar captura %s: %s" % [nome, error_string(erro)])
