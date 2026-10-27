extends SceneTree

const HERO_PATH := "res://assets/models/cutscene/scranton_intern_cinematic.glb"

func _initialize() -> void:
	var resource := load(HERO_PATH)
	if resource == null or not resource is PackedScene:
		push_error("CUTSCENE_HERO: GLB did not import as PackedScene")
		quit(1)
		return
	var instance := (resource as PackedScene).instantiate()
	root.add_child(instance)
	_print_tree(instance, "")
	var skeleton := instance.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton != null:
		var bone_names := PackedStringArray()
		for bone_index in range(skeleton.get_bone_count()):
			bone_names.append(skeleton.get_bone_name(bone_index))
		print("CUTSCENE_HERO_BONES=", ",".join(bone_names))
	var mesh_names: Array[String] = []
	var animations: Array[StringName] = []
	_collect(instance, mesh_names, animations)
	mesh_names.sort()
	animations.sort()
	print("CUTSCENE_HERO_MESHES=", ",".join(mesh_names))
	print("CUTSCENE_HERO_ANIMATIONS=", ",".join(PackedStringArray(animations)))
	print("CUTSCENE_HERO_ROOT=", instance.name)
	quit(0)

func _print_tree(node: Node, indent: String) -> void:
	print("CUTSCENE_HERO_NODE=", indent, node.name, ":", node.get_class())
	for child in node.get_children():
		_print_tree(child, indent + "  ")

func _collect(node: Node, meshes: Array[String], animations: Array[StringName]) -> void:
	if node is MeshInstance3D:
		meshes.append(node.name)
		var mesh_instance := node as MeshInstance3D
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.get_active_material(surface)
			print("CUTSCENE_HERO_MATERIAL=", node.name, ":", surface, ":", material.get_class() if material != null else "null")
	elif node is AnimationPlayer:
		for animation_name in (node as AnimationPlayer).get_animation_list():
			if animation_name != "RESET" and animation_name not in animations:
				animations.append(animation_name)
	for child in node.get_children():
		_collect(child, meshes, animations)
