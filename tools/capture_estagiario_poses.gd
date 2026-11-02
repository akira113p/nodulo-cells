extends SceneTree
## Confere o humano 3D nas poses-chave da cena final (redirecionamento das poses do boneco
## antigo para o esqueleto do MPFB). Uso (com janela):
##   godot --path . --script res://tools/capture_estagiario_poses.gd -- <pasta>

const HumanScript := preload("res://scripts/efetivado/efetivado_human.gd")
const A := preload("res://scripts/efetivado/efetivado_anim.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/poses"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(640, 720)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.1, 0.11, 0.14)
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	env.environment.ambient_light_energy = 0.7
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.6, 0)
	sun.light_energy = 1.3
	world.add_child(sun)
	var h = HumanScript.new()
	world.add_child(h)
	h.set_outfit(1.0)
	var cam := Camera3D.new()
	cam.fov = 34.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(1.5, 1.35, 3.4), Vector3(0, 1.0, 0))
	var poses := {
		"idle": A.IDLE, "bowed": A.BOWED, "reach_right": A.REACH_RIGHT, "hold_cable_r": A.add(A.IDLE, A.HOLD_CABLE_R),
		"pull_wide": A.add(A.IDLE, A.PULL_WIDE), "fists_low": A.add(A.IDLE, A.FISTS_LOW), "sit": A.SIT,
		"arms_out_up": A.ARMS_OUT_UP, "arms_up_hold": A.ARMS_UP_HOLD, "arms_wide": A.ARMS_WIDE,
		"walk_a": A.walk(0.0), "walk_b": A.walk(PI * 0.5),
	}
	for k in poses:
		h.apply_pose(poses[k])
		h.set_face({}, 0.5)
		h.update_cloth(0.5, Vector3.ZERO, 0.0, 0.0)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/pose_%s.png" % [out, k])
	quit(0)
