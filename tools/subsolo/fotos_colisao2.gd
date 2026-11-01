extends SceneTree
## Fotos da segunda rodada: invasão, mundo invadindo o piso, Enderman, Herobrine com frase, bloco que some, pirâmide, bumper,
## alavanca, fenda, Pokébola, casco, portal com o aceno e o Núcleo cuspindo (precisa de janela). Uso:
##   godot --path . --script res://tools/subsolo/fotos_colisao2.gd -- <pasta>

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var out := "/tmp/colisao2"
var game: Node
var s: Node
var n := 0


func _initialize() -> void:
	call_deferred("_run")


func _foto(nome: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, n, nome])
	n += 1


func _pos(area: String, x: float, plat := -1, dy := 0.0) -> void:
	var a: Dictionary = Mapa.area(area)
	var y := float(a["plataformas"][plat]["top_y"]) if plat >= 0 else float(a["ground_y"])
	game.player.position = Vector2(x, y - 4.0 + dy)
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
	_ir("poco_a", 640.0)
	_pos("poco_a", 860.0, 8)
	await create_timer(1.5).timeout
	_foto("piramide")
	_ir("fuga", 400.0)
	_pos("fuga", 1100.0, 3)
	await create_timer(0.2).timeout
	game.player.position.x = 1300.0
	await create_timer(0.35).timeout
	_foto("fenda")
	await create_timer(0.5).timeout
	_foto("fenda")
	quit(0)
