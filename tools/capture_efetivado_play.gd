extends SceneTree
## Quadros da cena final tocando em tempo real a partir de um ponto (física das cordas,
## pano e partículas só andam com o relógio correndo).
## Uso: godot --path . --script res://tools/capture_efetivado_play.gd -- <pasta> <inicio> <t1> <t2> ...

const CutsceneScript := preload("res://scripts/efetivado_cutscene.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var start := float(args[1])
	var times: Array[float] = []
	for i in range(2, args.size()):
		times.append(float(args[i]))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var cs = CutsceneScript.new()
	root.add_child(cs)
	await process_frame
	cs.start_cutscene()
	cs.audio.volume_db = -80.0
	cs.seek(start)
	for t in times:
		while cs.vt < t:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/play_%05.1f.png" % [out, t])
		print("saved ", t)
	quit(0)
