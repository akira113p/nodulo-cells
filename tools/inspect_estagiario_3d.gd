extends SceneTree
## Lista nós, malhas, blend shapes e posições de repouso dos ossos dos dois estagiários 3D.

func _initialize() -> void:
	for path in ["res://assets/models/estagiario_3d/estagiario.glb", "res://assets/models/estagiario_3d/estagiario_efetivado.glb"]:
		var scene: PackedScene = load(path)
		var inst := scene.instantiate()
		root.add_child(inst)
		print("== ", path)
		_walk(inst, "")
		var sk := inst.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		print("skeleton xform: ", sk.global_transform)
		for b in ["Root", "pelvis", "spine_03", "head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "middle_01_l", "thigh_l", "foot_l", "ball_l"]:
			var i := sk.find_bone(b)
			print("  ", b, " ", sk.get_bone_global_rest(i).origin)
		inst.queue_free()
	quit(0)

func _walk(n: Node, ind: String) -> void:
	var extra := ""
	if n is MeshInstance3D:
		var m := (n as MeshInstance3D).mesh
		extra = " surf=%d shapes=%d" % [m.get_surface_count(), m.get_blend_shape_count()]
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s)
			extra += " mat[%d]=%s" % [s, mat.resource_name if mat else "null"]
	print(ind, n.name, " <", n.get_class(), ">", extra)
	for c in n.get_children():
		_walk(c, ind + "  ")
