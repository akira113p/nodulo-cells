extends SceneTree
## Fotos (frente e costas) dos modelos do Dark Souls extraídos, para conferir quem é quem (precisa de janela). Uso:
##   godot --path . --script res://tools/subsolo/fotos_ds.gd -- <pasta>

const LARGURA := 320
const ALTURA := 420


func _initialize() -> void:
	call_deferred("_run")


func _caixa(n: Node, acc: Array) -> void:
	if n is MeshInstance3D:
		var a: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
		acc[0] = a if acc[0] == null else (acc[0] as AABB).merge(a)
	for c in n.get_children():
		_caixa(c, acc)


func _run() -> void:
	var out := "/tmp/ds_fotos"
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else out
	DirAccess.make_dir_recursive_absolute(out)
	var base := "res://assets/rea/subsolo_darksouls/"
	var ids := []
	for d in DirAccess.get_directories_at(base):
		ids.append(d)
	ids.sort()
	for id in ids:
		var cena := load(base + "%s/%s.glb" % [id, id]) as PackedScene
		if cena == null:
			continue
		for lado in [0, 1]:
			var vp := SubViewport.new()
			vp.size = Vector2i(LARGURA, ALTURA)
			vp.transparent_bg = true
			vp.own_world_3d = true
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(vp)
			var no: Node3D = cena.instantiate()
			vp.add_child(no)
			var luz := DirectionalLight3D.new()
			luz.rotation_degrees = Vector3(-30.0, 30.0, 0.0)
			vp.add_child(luz)
			var env := WorldEnvironment.new()
			env.environment = Environment.new()
			env.environment.background_mode = Environment.BG_COLOR
			env.environment.background_color = Color(0.2, 0.24, 0.3)
			env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
			vp.add_child(env)
			await process_frame
			var acc := [null]
			_caixa(no, acc)
			var b: AABB = acc[0]
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = maxf(b.size.y, b.size.x) * 1.15
			vp.add_child(cam)
			var c := b.position + b.size * 0.5
			var z := 40.0 * (1.0 if lado == 0 else -1.0)
			cam.position = c + Vector3(0.0, 0.0, z)
			cam.look_at(c)
			await process_frame
			await process_frame
			vp.get_texture().get_image().save_png("%s/%s_%d.png" % [out, id, lado])
			print(id, " ", b.size)
			vp.queue_free()
	quit(0)
