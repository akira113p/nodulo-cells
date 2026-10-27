extends SceneTree

const ASSET_PATH := "res://assets/models/gta_cameo/cj_fire_cameo.glb"
const REQUIRED_ANIMATION := "sprint_panic"


func _initialize() -> void:
	var failures: Array[String] = []
	if not ResourceLoader.exists(ASSET_PATH):
		failures.append("missing asset: %s" % ASSET_PATH)
		_finish(failures)
		return

	var packed := load(ASSET_PATH) as PackedScene
	if packed == null:
		failures.append("asset is not a PackedScene: %s" % ASSET_PATH)
		_finish(failures)
		return

	var instance := packed.instantiate()
	root.add_child(instance)

	var mesh_count := _count_type(instance, "MeshInstance3D")
	var skeleton_count := _count_type(instance, "Skeleton3D")
	var animations := _collect_animations(instance)
	_print_mesh_bounds(instance)

	if mesh_count < 1:
		failures.append("expected at least one MeshInstance3D")
	if skeleton_count < 1:
		failures.append("expected at least one Skeleton3D")
	if REQUIRED_ANIMATION not in animations:
		failures.append("missing animation '%s' (found: %s)" % [
			REQUIRED_ANIMATION,
			", ".join(animations),
		])

	print("GTA_CAMEO_INSPECT mesh=%d skeleton=%d animations=%s" % [
		mesh_count,
		skeleton_count,
		", ".join(animations),
	])
	_finish(failures)


func _count_type(node: Node, class_name_to_find: String) -> int:
	var total := 1 if node.is_class(class_name_to_find) else 0
	for child in node.get_children():
		total += _count_type(child, class_name_to_find)
	return total


func _collect_animations(node: Node) -> PackedStringArray:
	var names := PackedStringArray()
	if node is AnimationPlayer:
		var player := node as AnimationPlayer
		for library_name in player.get_animation_library_list():
			var library := player.get_animation_library(library_name)
			for animation_name in library.get_animation_list():
				if animation_name not in names:
					names.append(animation_name)
	for child in node.get_children():
		for animation_name in _collect_animations(child):
			if animation_name not in names:
				names.append(animation_name)
	return names


func _print_mesh_bounds(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		print("GTA_CAMEO_MESH %s transform=%s aabb=%s" % [
			mesh_instance.name,
			mesh_instance.transform,
			mesh_instance.get_aabb(),
		])
	for child in node.get_children():
		_print_mesh_bounds(child)


func _finish(failures: Array[String]) -> void:
	if failures.is_empty():
		print("GTA_CAMEO_INSPECT PASS")
		quit(0)
	else:
		for failure in failures:
			push_error("GTA_CAMEO_INSPECT: %s" % failure)
		quit(1)
