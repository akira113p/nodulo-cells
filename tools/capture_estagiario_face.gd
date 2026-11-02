extends SceneTree
## Close do rosto do estagiário 3D com luz neutra (diagnóstico de materiais e expressões).
## Uso: godot --path . --script res://tools/capture_estagiario_face.gd -- <saida.png> [expr] [hide1,hide2]

const HumanScript := preload("res://scripts/efetivado/efetivado_human.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/face.png"
	var expr := args[1] if args.size() > 1 else "neutro"
	var hide := args[2].split(",") if args.size() > 2 else PackedStringArray()
	root.size = Vector2i(900, 900)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.08, 0.09, 0.12)
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.5, 0.5, 0)
	sun.light_energy = 1.4
	world.add_child(sun)
	var h = HumanScript.new()
	world.add_child(h)
	h.set_outfit(1.0 if expr.begins_with("b_") else 0.0)
	h.apply_pose({})
	var faces := {
		"neutro": {}, "b_neutro": {},
		"sorriso": {"smile": 0.8, "browUp": 0.3},
		"triste": {"sad": 0.9, "eyeClose": 0.3, "lookY": -0.3},
		"grito": {"open": 1.0, "browIn": 1.0},
		"b_grito": {"open": 1.0, "browIn": 1.0},
	}
	h.set_face(faces.get(expr, {}), 0.5)
	for m in h.find_children("*", "MeshInstance3D", true, false):
		for hd in hide:
			if hd != "" and String(m.name).contains(hd):
				m.visible = false
	var cam := Camera3D.new()
	cam.fov = 22.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0.25, 1.62, 1.05), Vector3(0, 1.58, 0.05))
	await process_frame
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out)
	for m in h.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if mat:
				print(mi.name, " transp=", mat.transparency, " cull=", mat.cull_mode, " alpha_tex=", mat.albedo_texture != null)
	quit(0)
