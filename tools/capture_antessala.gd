extends SceneTree
## Salva o fundo vivo da antessala (o cenário 3D que o subsolo 2D mostra atrás dos sprites)
## em alguns enquadramentos e climas, ampliado 2x sem suavizar, como aparece no jogo.
## Uso (com janela): godot --path . --script res://tools/capture_antessala.gd -- <pasta>

const CutsceneScript := preload("res://scripts/efetivado_cutscene.gd")
## [nome, centro (x, y) na antessala, altura visível (m), alarme, carga, calma, estagiário 3D]
const VIEWS := [
	["sala_inteira", Vector2(0.6, 2.9), 9.5, 1.0, 0.0, 0.0, false],
	["despedida", Vector2(-0.8, 2.0), 5.9, 1.0, 0.0, 0.0, false],
	["chamado", Vector2(-0.3, 1.8), 4.6, 1.0, 0.9, 0.0, true],
	["esquerda", Vector2(-6.4, 2.9), 9.5, 1.0, 0.0, 0.0, false],
	["direita", Vector2(6.6, 2.9), 9.5, 1.0, 0.0, 0.0, false],
	["epilogo", Vector2(-1.2, 2.4), 7.3, 0.0, 0.0, 1.0, false],
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://antessala"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var cs = CutsceneScript.new()
	root.add_child(cs)
	await process_frame
	cs.set_backdrop(true)
	var t := 6.0
	for v in VIEWS:
		for k in range(20):
			t += 1.0 / 30.0
			cs.backdrop_mood(v[3], v[4], v[5], t)
			cs.backdrop_view(Vector3(v[1].x, v[1].y, 0.0), 25.0, v[2])
			cs.backdrop_character(v[6], 0.0, -1, t)
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = cs.backdrop_texture().get_image()
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
		img.save_png("%s/%s.png" % [out_dir, v[0]])
		print("ANTESSALA ", v[0])
	quit(0)
