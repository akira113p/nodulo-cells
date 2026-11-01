extends SceneTree
## Foto de um .glb (de frente, luz suave) para conferir o modelo extraído. Precisa de janela. Uso:
##   godot --path . --script res://tools/subsolo/foto_glb.gd -- <arquivo.glb> <saida.png> [animação]


func _initialize() -> void:
	call_deferred("_run")


func _aabb(n: Node, acc: Array) -> void:
	if n is MeshInstance3D:
		var a: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
		acc[0] = a if acc[0] == null else (acc[0] as AABB).merge(a)
	for c in n.get_children():
		_aabb(c, acc)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	get_root().get_window().size = Vector2i(512, 768)
	root.size = Vector2i(512, 768)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(args[0], st) != OK:
		push_error("não abriu " + args[0])
		quit(1)
		return
	var cena := doc.generate_scene(st)
	root.add_child(cena)
	if args.size() > 2:
		var ap := cena.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.has_animation(args[2]):
			ap.play(args[2])
			ap.seek(0.3, true)
			ap.pause()
		elif ap != null:
			print("animações: ", ap.get_animation_list())
	var acc := [null]
	_aabb(cena, acc)
	var box: AABB = acc[0]
	var centro := box.get_center()
	var cam := Camera3D.new()
	root.add_child(cam)
	var d := (maxf(box.size.y, box.size.x * 1.5) * 0.5) / tan(deg_to_rad(cam.fov * 0.5)) * 1.15
	cam.position = centro + Vector3(0.0, 0.0, d)
	cam.look_at(centro)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-30.0, 25.0, 0.0)
	root.add_child(luz)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.14, 0.18)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	root.add_child(env)
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(args[1])
	quit(0)
