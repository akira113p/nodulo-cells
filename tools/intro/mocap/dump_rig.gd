extends SceneTree
func _initialize() -> void:
	var scn := load("res://assets/models/estagiario_3d/estagiario.glb") as PackedScene
	var inst := scn.instantiate() as Node3D
	root.add_child(inst)
	var sk := inst.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var out := {"path": str(inst.get_path_to(sk)), "global_of_skeleton": [], "bones": []}
	var g := sk.global_transform
	out["global_of_skeleton"] = [g.basis.x.x, g.basis.x.y, g.basis.x.z, g.basis.y.x, g.basis.y.y, g.basis.y.z, g.basis.z.x, g.basis.z.y, g.basis.z.z, g.origin.x, g.origin.y, g.origin.z]
	for i in sk.get_bone_count():
		var r := sk.get_bone_rest(i)
		var gr := sk.get_bone_global_rest(i)
		var q := r.basis.get_rotation_quaternion()
		var gq := gr.basis.get_rotation_quaternion()
		out["bones"].append({"name": sk.get_bone_name(i), "parent": sk.get_bone_parent(i),
			"rest_q": [q.x, q.y, q.z, q.w], "rest_o": [r.origin.x, r.origin.y, r.origin.z],
			"grest_q": [gq.x, gq.y, gq.z, gq.w], "grest_o": [gr.origin.x, gr.origin.y, gr.origin.z],
			"rest_scale": [r.basis.get_scale().x, r.basis.get_scale().y, r.basis.get_scale().z]})
	var meshes := []
	for mi in sk.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var bs := []
		for b in m.mesh.get_blend_shape_count():
			bs.append(m.mesh.get_blend_shape_name(b))
		meshes.append({"name": m.name, "blend_shapes": bs.size(), "first": bs.slice(0, 80)})
	out["meshes"] = meshes
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	quit(0)
