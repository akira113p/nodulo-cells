extends SceneTree
## Fotos da rodada 4: rasgos animados, aviso e explosão dos itens, cura, escudo da estrela, faixa de mundo e fenda (janela). Uso:
##   godot --path . --script res://tools/subsolo/fotos_colisao3.gd -- <pasta>

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var out := "/tmp/colisao3"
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


func _ir(area: String, x: float, plat := -1) -> void:
	s.subsolo.entrar(area, x)
	s.subsolo.pular_cena()
	s.subsolo.chuva._prox_mundo = 999.0
	_pos(area, x, plat)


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
	var ch = s.subsolo.chuva
	_ir("antecamara", 600.0)
	ch.invasao()
	await create_timer(1.3).timeout
	_foto("invasao_rasgos")
	await create_timer(1.3).timeout
	_foto("invasao_queda")
	await create_timer(5.0).timeout
	_ir("corredor_racks", 1000.0)
	ch._dados["areas"]["corredor_racks"]["taxa"] = 0.0
	ch.criar("mc_tnt", Vector2(1180.0, 150.0))
	ch.criar("gta_taxi", Vector2(850.0, 100.0))
	await create_timer(0.55).timeout
	_foto("aviso_sombras")
	await create_timer(1.0).timeout
	_foto("impacto")
	await create_timer(1.1).timeout
	_foto("explosao_tnt")
	s.subsolo.curar(5.0)
	ch.criar("ssf2_tomate", Vector2(1000.0, 540.0))
	await create_timer(0.3).timeout
	_foto("cura")
	ch.criar("ssf2_estrela", Vector2(1000.0, 540.0))
	await create_timer(1.0).timeout
	_foto("estrela_escudo")
	_ir("hub", 700.0)
	ch._mundo = {"nome": "minecraft", "t": 4.6, "lado": 1.0, "x_ref": 700.0, "faisca": 0.0}
	await create_timer(0.5).timeout
	_foto("faixa_mundo_minecraft")
	ch._mundo = {"nome": "end", "t": 4.6, "lado": -1.0, "x_ref": 700.0, "faisca": 0.0}
	await create_timer(0.5).timeout
	_foto("faixa_mundo_end")
	_ir("fuga", 400.0)
	_pos("fuga", 1100.0, 3)
	await create_timer(0.2).timeout
	game.player.position.x = 1300.0
	await create_timer(1.0).timeout
	_foto("fenda_vortice")
	quit(0)
