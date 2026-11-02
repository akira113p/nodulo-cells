extends SceneTree
## Salva quadros da cena final em tempos exatos do roteiro, para conferir o visual.
## Uso (com janela, o 3D não renderiza em --headless):
##   godot --path . --script res://tools/capture_efetivado.gd -- <pasta> 13.5 17 21 ...

const CutsceneScript := preload("res://scripts/efetivado_cutscene.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://efetivado_frames"
	var times: Array[float] = []
	for i in range(1, args.size()):
		if args[i].is_valid_float():
			times.append(float(args[i]))
	if times.is_empty():
		times = [13.5, 16.5, 20.0, 23.0, 26.5, 30.6, 33.8, 35.5, 39.5, 42.4]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var cutscene = CutsceneScript.new()
	root.add_child(cutscene)
	await process_frame
	# --from2d=<png>: começa como na chegada vinda do subsolo 2D (quadro 2D + plano 0)
	var from_png := ""
	for a in args:
		if a.begins_with("--from2d="):
			from_png = a.trim_prefix("--from2d=")
	if from_png != "":
		cutscene.start_cutscene(Image.load_from_file(from_png))
	else:
		cutscene.start_cutscene()
	# congela o relógio da cena sem mostrar o aviso de pausa
	cutscene.set_process(false)
	cutscene.audio.stop()
	for a in args:
		if a.begins_with("--fps"):
			# --fps=T1,T2,...: FPS médio em 4 s de reprodução a partir de cada tempo
			cutscene.set_process(true)
			var starts := a.trim_prefix("--fps=").split(",") if a.contains("=") else PackedStringArray(["18.9"])
			for st in starts:
				cutscene.seek(float(st))
				var frames := 0
				var t0 := Time.get_ticks_msec()
				while Time.get_ticks_msec() - t0 < 4000:
					await process_frame
					frames += 1
				print("FPS medio a partir de %s s: %.1f" % [st, frames / 4.0])
			quit(0)
			return
	for t in times:
		# alguns quadros antes para as partículas e a névoa se assentarem
		for k in range(24):
			var tt: float = t - (23 - k) / 30.0
			if from_png != "" and tt < cutscene.START:
				cutscene.vt = maxf(tt, cutscene.START - cutscene.INTRO)
				cutscene._update_scene(0.0)
			else:
				cutscene.seek(tt)
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png("%s/efetivado_%05.1f.png" % [out_dir, t])
		print("saved ", t)
	quit(0)
