extends SceneTree
## Confere a captura de movimento contra o vídeo: o estagiário com o movimento retargetado, visto
## pela câmera calibrada do plano aberto, em 576x1024 e fundo transparente (para sobrepor ao quadro
## do vídeo com tools/intro/mocap/compose.py).
## Uso: godot --path . --script res://tools/intro/capture_mocap.gd -- <corpo.json> <pasta> <quadro> [quadro ...]

const HumanScript := preload("res://scripts/efetivado/efetivado_human.gd")
const MocapScript := preload("res://scripts/intro/intro_mocap.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var with_room: bool = args.has("--quarto")
	args.erase("--quarto")
	var scale := 2 if args.has("--x2") else 1
	args.erase("--x2")
	var mocap := MocapScript.new()
	if not mocap.load_file(String(args[0])):
		quit(1)
		return
	var out_dir: String = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var vp := SubViewport.new()
	vp.size = Vector2i(576 * scale, 1024 * scale)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -25, 0)
	sun.light_energy = 1.2
	world.add_child(sun)
	if with_room:
		world.add_child((load("res://assets/models/intro/quarto.glb") as PackedScene).instantiate())
		vp.transparent_bg = false
	var human := HumanScript.new()
	world.add_child(human)
	var cam := Camera3D.new()
	world.add_child(cam)
	MocapScript.setup_reference_camera(cam)
	cam.current = true
	var sk: Skeleton3D = human.skeletons["A"]
	for i in range(2, args.size()):
		var fr := int(args[i])
		mocap.apply(sk, mocap.sample(float(fr - 1) / 30.0))
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/r_%04d.png" % [out_dir, fr])
	print("CAPTURA_MOCAP ok ", args.size() - 2)
	quit(0)
