extends SceneTree
## Fotos da colisão das realidades: chuva de itens, portal do End com o Steve, Herobrine, Sonic, o corredor de honra com os
## balões e a despedida (precisa de janela). Uso: godot --path . --script res://tools/subsolo/fotos_colisao.gd -- <pasta>

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var out := "/tmp/colisao_fotos"
var game: Node
var s: Node
var n := 0


func _initialize() -> void:
	call_deferred("_run")


func _foto(nome: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, n, nome])
	n += 1


func _pos(area: String, x: float, plat := -1) -> void:
	var a: Dictionary = Mapa.area(area)
	var y := float(a["plataformas"][plat]["top_y"]) if plat >= 0 else float(a["ground_y"])
	game.player.position = Vector2(x, y - 4.0)
	game.player.velocity = Vector2.ZERO
	game.camera.reset_smoothing()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else out
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	s = game.sacrificio
	s.phase = "subsolo"
	game.load_room(game.config["salas"].size() - 1, 170.0)
	s.subsolo.pular_cena()
	s.subsolo.entrar("antecamara", 300.0)
	s.subsolo.pular_cena()
	await create_timer(4.0).timeout
	_foto("chuva_antecamara")
	s.subsolo.entrar("corredor_racks", 900.0)
	await create_timer(4.0).timeout
	_foto("chuva_racks")
	s.subsolo.entrar("poco_a", 420.0)
	s.subsolo.pular_cena()
	_pos("poco_a", 420.0, 5)
	await create_timer(2.5).timeout
	_foto("herobrine_poco_a")
	s.subsolo.entrar("hub", 2300.0)
	_pos("hub", 2300.0)
	for t in [2.4, 3.0]:
		await create_timer(t).timeout
		_foto("portal_end")
	s.subsolo.entrar("fuga", 400.0)
	s.subsolo.pular_cena()
	_pos("fuga", 500.0, 1)
	await create_timer(0.55).timeout
	_foto("fuga_sonic")
	await create_timer(0.3).timeout
	_foto("fuga_sonic")
	s.subsolo.entrar("poco_b", 900.0)
	_pos("poco_b", 1000.0, 12)
	await create_timer(3.0).timeout
	_foto("poco_b")
	s.subsolo.entrar("final", 900.0)
	s.subsolo.pular_cena()
	for x in [1000.0, 1300.0]:
		_pos("final", x)
		await create_timer(2.6).timeout
		_foto("honra")
	_pos("final", 1500.0)
	game.player.position.x = 2160.0
	s._start_farewell()
	for t in [3.0, 4.0]:
		await create_timer(t).timeout
		_foto("despedida")
	quit(0)
