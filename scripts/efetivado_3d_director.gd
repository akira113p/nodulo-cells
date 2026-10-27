extends "res://scripts/scranton_3d_takes.gd"
class_name Efetivado3DDirector

## Port nativo dos 31 planos observados pela REA na cutscene Three.js.
## O artefato de referência nunca é exibido: câmera, personagem, roupa e VFX
## são reconstruídos em tempo real pelo Godot.

const Timeline := preload("res://scripts/efetivado_timeline.gd")
const WARDROBE_SHADER := preload("res://assets/shaders/efetivado_wardrobe_dissolve.gdshader")

var shot_count := 31
var reference_timeline := Timeline.new()
var vault_stage: Node3D
var control_stage: Node3D
var cable_stage: Node3D
var end_stage: Node3D
var tree_stage: Node3D
var cable_spire: MeshInstance3D
var headset: Node3D
var antenna_left: Node3D
var antenna_right: Node3D
var intern_dissolve_materials: Array[ShaderMaterial] = []
var suit_dissolve_materials: Array[ShaderMaterial] = []
var static_cables: Array[MeshInstance3D] = []
var tree_branches: Array[MeshInstance3D] = []
var end_steps: Array[MeshInstance3D] = []
var mat_reference_green: StandardMaterial3D
var mat_reference_cyan: StandardMaterial3D
var mat_reference_violet: StandardMaterial3D
var mat_reference_gold: StandardMaterial3D


func _ready() -> void:
	super._ready()
	_build_reference_fx_materials()
	_rebind_base_vfx_materials()
	_build_vault_stage()
	_build_control_stage()
	_build_cable_stage()
	_build_end_stage()
	_build_tree_stage()
	_build_headset()
	_prepare_wardrobe_dissolve()
	_set_reference_visibility(-1)
	ready_to_render = true


func _build_reference_fx_materials() -> void:
	mat_reference_green = _make_material(Color("1b7b54"), 0.24, 0.08, Color("37f2a0"), 1.6)
	mat_reference_cyan = _make_material(Color("26768a"), 0.22, 0.06, Color("51d9ff"), 2.0)
	mat_reference_violet = _make_material(Color("5d3d91"), 0.25, 0.05, Color("b17bff"), 1.8)
	mat_reference_gold = _make_material(Color("a87022"), 0.28, 0.45, Color("ffb72c"), 2.2)


func _rebind_base_vfx_materials() -> void:
	for index in range(transform_ribbons.size()):
		var ribbon_mesh := transform_ribbons[index].mesh as CylinderMesh
		ribbon_mesh.material = mat_reference_green if index % 3 == 0 else (mat_reference_cyan if index % 3 == 1 else mat_reference_violet)
	for segment in rope_segments:
		(segment.mesh as CylinderMesh).material = mat_reference_green
	for index in range(throne_tendrils.size()):
		(throne_tendrils[index].mesh as CylinderMesh).material = mat_reference_green if index % 5 else mat_reference_cyan


func set_cutscene_active(active: bool) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		_set_reference_visibility(-1)
		current_shot = -1


func update_shot(shot: int, progress: float, timeline_seconds: float) -> void:
	if not ready_to_render or shot < 0 or shot >= shot_count:
		return
	if shot != current_shot:
		_set_reference_visibility(shot)
		current_shot = shot
	_update_papers(timeline_seconds)
	_update_wardrobe(timeline_seconds)
	_update_headset(timeline_seconds)
	_update_reference_vfx(shot, progress, timeline_seconds)
	_update_reference_actor_camera(shot, progress, timeline_seconds)


func _build_vault_stage() -> void:
	vault_stage = Node3D.new()
	vault_stage.name = "ReferenceVault"
	stage.add_child(vault_stage)
	_box(vault_stage, "VaultFloor", Vector3(0, -0.16, 0), Vector3(7.5, 0.28, 6.0), mat_dark)
	_box(vault_stage, "VaultWall", Vector3(0, 2.5, -2.4), Vector3(8.0, 5.2, 0.24), mat_navy)
	for index in range(5):
		var torus := TorusMesh.new()
		torus.inner_radius = 1.65 + index * 0.18
		torus.outer_radius = 1.70 + index * 0.18
		torus.rings = 48
		torus.ring_segments = 8
		torus.material = mat_metal if index % 2 else mat_dark
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.position = Vector3(0, 2.2, -2.18 + index * 0.015)
		ring.rotation_degrees.x = 90.0
		vault_stage.add_child(ring)
	var red := OmniLight3D.new()
	red.position = Vector3(-2.3, 2.2, 0.8)
	red.light_color = Color("c64224")
	red.light_energy = 5.2
	red.omni_range = 6.0
	vault_stage.add_child(red)
	var teal := OmniLight3D.new()
	teal.position = Vector3(2.2, 2.6, 0.4)
	teal.light_color = Color("2a8c91")
	teal.light_energy = 4.5
	teal.omni_range = 6.0
	vault_stage.add_child(teal)


func _build_control_stage() -> void:
	control_stage = Node3D.new()
	control_stage.name = "ReferenceControl"
	stage.add_child(control_stage)
	_box(control_stage, "ControlFloor", Vector3(0, -0.16, 0), Vector3(9.0, 0.28, 6.5), mat_dark)
	_box(control_stage, "ControlWall", Vector3(0, 2.5, -2.6), Vector3(9.2, 5.2, 0.28), mat_emerald_dim)
	for column in range(7):
		var x := -3.6 + column * 1.2
		_box(control_stage, "ControlPanel_%02d" % column, Vector3(x, 2.25, -2.40), Vector3(0.88, 3.65, 0.12), mat_metal)
		for row in range(5):
			_box(control_stage, "ControlSlot", Vector3(x, 1.0 + row * 0.58, -2.30), Vector3(0.60, 0.08, 0.05), mat_cyan if row == 2 else mat_dark)
	var hatch := TorusMesh.new()
	hatch.inner_radius = 1.42
	hatch.outer_radius = 1.62
	hatch.rings = 64
	hatch.ring_segments = 10
	hatch.material = mat_metal
	var hatch_mesh := MeshInstance3D.new()
	hatch_mesh.name = "ControlHatch"
	hatch_mesh.mesh = hatch
	hatch_mesh.position = Vector3(2.5, 2.25, -2.1)
	hatch_mesh.rotation_degrees.x = 90.0
	control_stage.add_child(hatch_mesh)
	_box(control_stage, "BadgeReader", Vector3(1.03, 1.35, -2.14), Vector3(0.24, 0.42, 0.12), mat_emerald)


func _build_cable_stage() -> void:
	cable_stage = Node3D.new()
	cable_stage.name = "ReferenceCables"
	stage.add_child(cable_stage)
	_box(cable_stage, "CableWalkway", Vector3(0, -0.12, -3.0), Vector3(3.0, 0.22, 18.0), mat_dark)
	for index in range(18):
		var z := 4.8 - index * 0.72
		for side in [-1.0, 1.0]:
			_box(cable_stage, "WalkwayLight", Vector3(side * 1.32, 0.02, z), Vector3(0.11, 0.07, 0.32), mat_gold)
	cable_spire = _cylinder(cable_stage, "CoreSpire", Vector3(0, 4.4, -11.2), 0.34, 8.8, mat_reference_green)
	for index in range(74):
		var side := -1.0 if index % 2 == 0 else 1.0
		var rank := float(index) / 73.0
		var start := Vector3(side * (1.9 + rank * 7.0), 0.4 + fmod(index * 0.53, 5.2), 5.0 - rank * 19.0)
		var finish := Vector3(side * (0.45 + rank * 1.8), 1.0 + fmod(index * 0.31, 4.4), -10.8)
		var cable := _cylinder(cable_stage, "StaticCable_%03d" % index, Vector3.ZERO, 0.012 + float(index % 4) * 0.004, 1.0, mat_emerald_dim if index % 5 else mat_reference_green)
		_set_segment(cable, start, finish, 0.012 + float(index % 4) * 0.004)
		cable.set_meta("base_start", start)
		cable.set_meta("base_finish", finish)
		static_cables.append(cable)
	var cable_light := OmniLight3D.new()
	cable_light.position = Vector3(0, 3.0, -7.0)
	cable_light.light_color = Color("2dff9a")
	cable_light.light_energy = 8.0
	cable_light.omni_range = 18.0
	cable_stage.add_child(cable_light)


func _build_end_stage() -> void:
	end_stage = Node3D.new()
	end_stage.name = "ReferenceEnd"
	stage.add_child(end_stage)
	_box(end_stage, "EndFloor", Vector3(0, -0.18, -3.0), Vector3(15.0, 0.30, 15.0), mat_dark)
	for index in range(10):
		var step := _box(end_stage, "ExecutiveStep_%02d" % index, Vector3(0, 0.14 + index * 0.24, -0.6 - index * 0.72), Vector3(3.2, 0.26, 0.78), mat_metal)
		end_steps.append(step)
	var throne_back := _box(end_stage, "ReferenceThroneBack", Vector3(0, 3.15, -9.0), Vector3(2.7, 5.6, 0.72), mat_reference_gold)
	throne_back.rotation.z = 0.03
	_box(end_stage, "ReferenceThroneSeat", Vector3(0, 1.12, -8.25), Vector3(2.7, 0.38, 1.65), mat_dark)
	for side in [-1.0, 1.0]:
		_box(end_stage, "ThroneArm", Vector3(side * 1.48, 1.55, -8.15), Vector3(0.42, 1.05, 1.85), mat_reference_gold)
	var throne_ring := TorusMesh.new()
	throne_ring.inner_radius = 3.05
	throne_ring.outer_radius = 3.18
	throne_ring.rings = 64
	throne_ring.ring_segments = 9
	throne_ring.material = mat_reference_gold
	var ring_mesh := MeshInstance3D.new()
	ring_mesh.name = "BrokenExecutiveRing"
	ring_mesh.mesh = throne_ring
	ring_mesh.position = Vector3(0, 3.0, -9.35)
	ring_mesh.rotation_degrees.x = 90.0
	end_stage.add_child(ring_mesh)


func _build_tree_stage() -> void:
	tree_stage = Node3D.new()
	tree_stage.name = "ReferenceTree"
	stage.add_child(tree_stage)
	var trunk_points := [Vector3(0, -0.3, -8.0), Vector3(0, 1.2, -8.0), Vector3(0, 2.8, -8.0), Vector3(0, 4.4, -8.0)]
	for index in range(trunk_points.size() - 1):
		var trunk := _cylinder(tree_stage, "NetworkTrunk_%02d" % index, Vector3.ZERO, 0.13 - index * 0.018, 1.0, mat_reference_green)
		_set_segment(trunk, trunk_points[index], trunk_points[index + 1], 0.13 - index * 0.018)
		tree_branches.append(trunk)
	for index in range(72):
		var side := -1.0 if index % 2 == 0 else 1.0
		var level := float(index / 2 % 18) / 17.0
		var rank := float(index) / 71.0
		var start := Vector3(side * level * 0.24, 0.65 + level * 3.8, -8.0)
		var length := 1.2 + level * 4.5 + fmod(index * 0.37, 0.9)
		var lift := 0.25 + sin(index * 1.73) * 0.65 + (1.0 - level) * 0.25
		var finish := start + Vector3(side * length, lift, sin(index * 1.7) * 1.15)
		var branch := _cylinder(tree_stage, "NetworkBranch_%03d" % index, Vector3.ZERO, 0.020 + (1.0 - rank) * 0.045, 1.0, mat_reference_green if index % 6 else mat_reference_violet)
		_set_segment(branch, start, finish, 0.020 + (1.0 - rank) * 0.045)
		branch.set_meta("final_scale", branch.scale)
		tree_branches.append(branch)
	for index in range(24):
		var side := -1.0 if index % 2 == 0 else 1.0
		var rank := float(index) / 23.0
		var root := _cylinder(tree_stage, "NetworkRoot_%03d" % index, Vector3.ZERO, 0.028 + (1.0 - rank) * 0.035, 1.0, mat_reference_green if index % 5 else mat_reference_violet)
		_set_segment(root, Vector3(side * 0.08, 0.35, -8.0), Vector3(side * (1.2 + rank * 4.8), -0.45 - rank * 2.1, -8.0 + sin(index * 1.9) * 1.4), 0.028 + (1.0 - rank) * 0.035)
		tree_branches.append(root)
	for index in range(120):
		var angle := float(index) * 2.39996
		var radius := 1.5 + fmod(index * 0.73, 7.5)
		_sphere(tree_stage, "TreeStar_%03d" % index, Vector3(cos(angle) * radius, 0.4 + fmod(index * 0.47, 7.0), -8.0 + sin(angle) * 1.8), 0.025 + float(index % 4) * 0.008, mat_reference_violet if index % 5 == 0 else mat_reference_green)
	var tree_light := OmniLight3D.new()
	tree_light.position = Vector3(0, 3.2, -7.0)
	tree_light.light_color = Color("42ff9c")
	tree_light.light_energy = 7.0
	tree_light.omni_range = 18.0
	tree_stage.add_child(tree_light)


func _build_headset() -> void:
	var attachment := BoneAttachment3D.new()
	attachment.name = "EffectiveHeadsetAttachment"
	attachment.bone_name = "mixamorig_Head"
	hero_skeleton.add_child(attachment)
	headset = Node3D.new()
	headset.name = "EffectiveHeadset"
	headset.position = Vector3(0, 0.13, 0)
	attachment.add_child(headset)
	var band_mesh := TorusMesh.new()
	band_mesh.inner_radius = 0.125
	band_mesh.outer_radius = 0.155
	band_mesh.rings = 32
	band_mesh.ring_segments = 7
	band_mesh.material = mat_gold
	var band := MeshInstance3D.new()
	band.name = "HeadsetBand"
	band.mesh = band_mesh
	band.rotation_degrees = Vector3(90, 0, 0)
	headset.add_child(band)
	antenna_left = _build_antenna(headset, "AntennaLeft", -1.0)
	antenna_right = _build_antenna(headset, "AntennaRight", 1.0)
	headset.visible = false


func _build_antenna(parent: Node3D, label: String, side: float) -> Node3D:
	var antenna := Node3D.new()
	antenna.name = label
	antenna.position = Vector3(side * 0.10, 0.08, 0)
	parent.add_child(antenna)
	var points := [Vector3.ZERO, Vector3(side * 0.06, 0.13, 0), Vector3(side * 0.11, 0.26, -0.01), Vector3(side * 0.12, 0.39, 0.03)]
	for index in range(points.size() - 1):
		var segment := _cylinder(antenna, "%sSegment%d" % [label, index], Vector3.ZERO, 0.014, 1.0, mat_gold)
		_set_segment(segment, points[index], points[index + 1], 0.014)
	return antenna


func _prepare_wardrobe_dissolve() -> void:
	_override_wardrobe_materials(hero_intern, false, intern_dissolve_materials)
	_override_wardrobe_materials(hero_suit, true, suit_dissolve_materials)


func _override_wardrobe_materials(mesh_instance: MeshInstance3D, reveal_new: bool, output: Array[ShaderMaterial]) -> void:
	if mesh_instance == null or mesh_instance.mesh == null:
		return
	for surface in range(mesh_instance.mesh.get_surface_count()):
		var original := mesh_instance.get_active_material(surface) as StandardMaterial3D
		var material := ShaderMaterial.new()
		material.shader = WARDROBE_SHADER
		material.set_shader_parameter("reveal_new", reveal_new)
		material.set_shader_parameter("edge_color", Color("44ff99") if reveal_new else Color("ffb04a"))
		if original != null:
			material.set_shader_parameter("albedo_color", original.albedo_color)
			material.set_shader_parameter("has_texture", original.albedo_texture != null)
			if original.albedo_texture != null:
				material.set_shader_parameter("albedo_texture", original.albedo_texture)
		else:
			material.set_shader_parameter("has_texture", false)
		mesh_instance.set_surface_override_material(surface, material)
		output.append(material)


func _set_reference_visibility(shot: int) -> void:
	var active := shot >= 0
	vault_stage.visible = active and shot <= 1
	control_stage.visible = active and shot == 2
	gold_stage.visible = active and shot >= 3 and shot <= 11
	cable_stage.visible = active and shot >= 12 and shot <= 23
	end_stage.visible = active and shot >= 24 and shot <= 28
	green_stage.visible = false
	tree_stage.visible = active and shot >= 29
	hero.visible = active and shot not in [11, 12, 17, 21, 22, 29, 30]
	for node in transform_ribbons + transform_sparks + rope_segments + throne_tendrils + burst_rays:
		node.visible = false


func _update_wardrobe(timeline_seconds: float) -> void:
	var progress := reference_timeline.outfit_progress(timeline_seconds)
	hero_intern.visible = progress < 0.999
	hero_suit.visible = progress > 0.001
	for material in intern_dissolve_materials:
		material.set_shader_parameter("progress", progress)
	for material in suit_dissolve_materials:
		material.set_shader_parameter("progress", progress)


func _update_headset(timeline_seconds: float) -> void:
	var headset_progress := reference_timeline.headset_progress(timeline_seconds)
	var antenna_progress := reference_timeline.antenna_progress(timeline_seconds)
	headset.visible = headset_progress > 0.001 and hero.visible
	headset.scale = Vector3.ONE * maxf(headset_progress, 0.001)
	antenna_left.scale = Vector3.ONE * maxf(antenna_progress, 0.001)
	antenna_right.scale = Vector3.ONE * maxf(antenna_progress, 0.001)


func _update_reference_actor_camera(shot: int, progress: float, timeline_seconds: float) -> void:
	if hero_skeleton != null:
		hero_skeleton.clear_bones_global_pose_override()
	camera.fov = 42.0
	match shot:
		0:
			_pose_actor("Idle", timeline_seconds, Vector3(0, 0, -0.25), 0.08)
			_set_camera(Vector3(0.08, 1.73, 2.05 - progress * 0.16), Vector3(0, 1.48, 0), 30.0)
		1:
			_pose_actor("Idle", timeline_seconds, Vector3(0, 0, -0.20), lerpf(0.08, 0.52, progress))
			_set_camera(Vector3(0.03, 1.78, 1.40 - progress * 0.12), Vector3(0, 1.56, 0), 30.0)
		2:
			_pose_actor("Walk", timeline_seconds, Vector3(lerpf(-1.1, 0.48, progress), 0, -0.15), lerpf(0.7, 2.05, progress))
			_set_camera(Vector3(0.15, 1.42, 3.0), Vector3(lerpf(-0.25, 0.60, progress), 1.25, -0.4), 42.0)
		3:
			_pose_actor("Walk", timeline_seconds, Vector3(0, 0, lerpf(-3.6, -0.3, progress)), 0)
			_set_camera(Vector3(0, 1.75, lerpf(9.5, 8.3, progress)), Vector3(0, 2.3, 0), 40.0)
		4:
			_pose_actor("Walk", timeline_seconds, Vector3(0, 0, lerpf(-0.3, 3.0, progress)), 0)
			_set_camera(Vector3(0.05, 1.42, hero.position.z + 2.6), hero.position + Vector3(0, 1.32, 0), 34.0)
		5:
			_pose_actor("Walk", timeline_seconds, Vector3(lerpf(-1.25, 1.25, progress), 0, 2.9), PI * 0.5)
			_set_camera(Vector3(hero.position.x, 1.32, 6.15), hero.position + Vector3(0, 1.15, 0), 30.0)
		6:
			_pose_actor("Idle", timeline_seconds, Vector3(0, 0, 3.1), 0)
			_set_camera(Vector3(0, 1.62, 5.15 - progress * 0.25), hero.position + Vector3(0, 1.50, 0), 30.0)
		7:
			_pose_actor("TemporalReach", timeline_seconds, Vector3(0, 0, 3.15), 0)
			_set_camera(Vector3(0, 1.72, 5.85 - progress * 0.3), hero.position + Vector3(0, 1.58, 0), 38.0)
			_pose_story_reach(0.45 + progress * 0.45)
		8:
			_pose_actor("TemporalReach", timeline_seconds, Vector3(0, 0, 3.15), PI)
			_set_camera(Vector3(0.28, 1.45, 1.35 - progress * 0.25), hero.position + Vector3(0, 2.0, 4.0), 50.0)
			_pose_story_reach(0.88)
		9:
			_pose_actor("TemporalReach", timeline_seconds, Vector3(0, 0, 3.15), 0)
			_set_camera(Vector3(0, 1.74, 4.28), hero.position + Vector3(0, 1.68, 0), 36.0)
			_pose_story_reach(1.0)
		10:
			_pose_actor("TemporalReach", timeline_seconds, Vector3(0, 0, 3.15), PI)
			_set_camera(Vector3(0.55, 0.95, 1.65), hero.position + Vector3(-0.25, 2.6, 4.0), 55.0)
		11:
			_set_camera(Vector3(0, 5.5, 3.5), Vector3(0, 3.2, -3.0), 42.0)
		12:
			_set_camera(Vector3(0.05, 0.75, 1.2 - progress * 0.25), Vector3(-1.5 + progress, 9.0, -10.0), 62.0)
		13:
			_pose_actor("Idle", timeline_seconds, Vector3(0, 0, 1.1), PI * 0.42)
			_set_camera(Vector3(1.15, 2.9, 2.35), hero.position + Vector3(0, 1.25, 0), 32.0)
		14:
			_pose_actor("Idle", timeline_seconds, Vector3(0, 0, 0.2), PI)
			_set_camera(Vector3(0, 1.65, 4.9), hero.position + Vector3(0, 1.1, 0), 48.0)
		15:
			_pose_actor("TemporalReach", timeline_seconds, Vector3(0, 0, -0.5), 0)
			_set_camera(Vector3(0.9, 1.45, 2.3), hero.position + Vector3(0.2, 1.2, 0), 38.0)
			_pose_story_reach(0.62 + progress * 0.28)
		16:
			_pose_actor("Walk", timeline_seconds, Vector3(0, 0, lerpf(-1.0, -5.6, progress)), 0)
			_set_camera(Vector3(0.15, 1.45, hero.position.z + 3.2), hero.position + Vector3(0, 1.15, 0), 42.0)
		17:
			_set_camera(Vector3(0.2, 0.35, lerpf(1.0, -3.8, progress)), Vector3(0, 2.4, -8.0), 54.0)
		18:
			_pose_actor("Idle", timeline_seconds, Vector3(0, 0, -5.8), PI * 0.5)
			_set_camera(Vector3(-1.55, 1.58, -4.8), hero.position + Vector3(0, 1.4, 0), 30.0)
		19:
			_pose_actor("Walk", timeline_seconds, Vector3(0, 0, lerpf(-5.4, -7.4, progress)), 0)
			_set_camera(Vector3(0.55, 0.26, hero.position.z + 1.0), hero.position + Vector3(0, 0.22, 0), 28.0)
		20:
			_pose_actor("Walk", timeline_seconds, Vector3(0, 0, lerpf(-7.4, -8.8, progress)), 0)
			_set_camera(Vector3(0, 1.7, 3.6), Vector3(0, 1.1, -8.5), 48.0)
		21:
			_set_camera(Vector3(0, 2.0, 2.5), Vector3(0, 3.0, -11.0), 45.0)
		22:
			_set_camera(Vector3(0.7 * sin(progress * 12.0), 1.7, -3.5), Vector3(0, 2.2, -9.0), 46.0)
		23:
			_pose_actor("TemporalReach", timeline_seconds, Vector3(0, 0, -8.4), 0)
			_set_camera(Vector3(0, 1.55, -5.7), hero.position + Vector3(0, 1.2, 0), 34.0)
			_pose_story_reach(0.95)
		24:
			_pose_actor("Walk", timeline_seconds, Vector3(0, 0, lerpf(2.8, -2.8, progress)), 0)
			_set_camera(Vector3(0.2, 1.65, hero.position.z + 4.0), hero.position + Vector3(0, 1.15, 0), 45.0)
		25:
			_pose_actor("Walk", timeline_seconds, Vector3(0, lerpf(0.0, 2.25, progress), lerpf(-2.8, -7.0, progress)), 0)
			_set_camera(Vector3(-1.0, 0.65, hero.position.z + 2.3), hero.position + Vector3(0, 1.2, 0), 42.0)
		26:
			_pose_actor("Walk", timeline_seconds, Vector3(0, 2.25, lerpf(-6.7, -8.0, progress)), 0)
			_set_camera(Vector3(1.8, 1.15, -5.0), Vector3(0, 2.8, -8.4), 36.0)
		27:
			_pose_actor("Idle", timeline_seconds, Vector3(0, 2.25, -8.0), 0)
			_set_camera(Vector3(0, 2.9, -3.4), Vector3(0, 3.0, -8.5), 46.0)
		28:
			_pose_actor("ExecutiveStillness", timeline_seconds, Vector3(0, 1.45, -8.30), 0)
			_set_camera(Vector3(0, 3.0, -2.6 - progress * 0.8), Vector3(0, 2.6, -8.5), 42.0)
		29:
			_set_camera(Vector3(0, 3.0, 1.0 - progress * 3.0), Vector3(0, 3.2, -8.0), 58.0)
		30:
			_set_camera(Vector3(0, 3.0, lerpf(1.2, 4.4, progress)), Vector3(0, 3.4, -8.0), lerpf(46.0, 54.0, progress))


func _pose_actor(animation_name: String, time: float, position_value: Vector3, yaw: float) -> void:
	_play_sampled(animation_name, time, 1.0, true)
	hero.position = position_value
	hero.rotation = Vector3(0, yaw, 0)


func _set_camera(position_value: Vector3, target: Vector3, fov_value: float) -> void:
	camera.position = position_value
	camera.fov = fov_value
	_camera_look(target)


func _update_reference_vfx(shot: int, progress: float, timeline_seconds: float) -> void:
	_update_reference_portal(shot, progress, timeline_seconds)
	_update_reference_transform(shot, progress, timeline_seconds)
	_update_reference_cables(shot, progress, timeline_seconds)
	_update_reference_end(shot, progress, timeline_seconds)
	_update_reference_tree(shot, progress, timeline_seconds)


func _update_reference_portal(shot: int, progress: float, timeline_seconds: float) -> void:
	var active := shot >= 3 and shot <= 11
	for index in range(portal_rings.size()):
		var ring := portal_rings[index]
		ring.visible = active
		ring.rotation_degrees.z = timeline_seconds * (15.0 + index * 2.7) * (-1.0 if index % 2 else 1.0)
	var opening := clampf((timeline_seconds - 9.3) / 1.2, 0.0, 1.0)
	portal_doors[0].position.x = -0.94 - smoothstep(0.0, 1.0, opening) * 1.65
	portal_doors[1].position.x = 0.94 + smoothstep(0.0, 1.0, opening) * 1.65
	gold_backlight.light_energy = 8.0 + sin(timeline_seconds * 4.6) * 1.8 + (10.0 if shot in [8, 9, 10, 11] else 0.0)


func _update_reference_transform(shot: int, progress: float, timeline_seconds: float) -> void:
	var active := shot >= 4 and shot <= 10
	var strength := 0.35 + 0.65 * sin(clampf(reference_timeline.outfit_progress(timeline_seconds), 0.0, 1.0) * PI)
	var center := hero.position + Vector3(0, 1.05, 0)
	for index in range(transform_ribbons.size()):
		var segment := transform_ribbons[index]
		segment.visible = active and index < int(4 + strength * 11.0)
		if segment.visible:
			var rank := float(index) / float(transform_ribbons.size())
			var angle := rank * TAU * 3.0 + timeline_seconds * 2.4
			var start := center + Vector3(cos(angle) * (0.28 + strength * 0.18), -0.78 + rank * 1.56, sin(angle) * 0.26)
			var finish := start + Vector3(cos(angle + 0.7) * 0.24, 0.18, -0.16 - strength * 0.24)
			_set_segment(segment, start, finish, 0.008 + strength * 0.010)
	for index in range(transform_sparks.size()):
		var spark := transform_sparks[index]
		spark.visible = active and index < int(4 + strength * 9.0)
		if spark.visible:
			var angle := float(index) / transform_sparks.size() * TAU + timeline_seconds * 1.9
			spark.position = center + Vector3(cos(angle) * (0.42 + strength * 0.36), -0.72 + fmod(index * 0.31 + timeline_seconds * 0.35, 1.50), sin(angle) * 0.3 - 0.32)
			spark.scale = Vector3.ONE * (0.42 + strength * 0.38)


func _update_reference_cables(shot: int, progress: float, timeline_seconds: float) -> void:
	var cable_active := shot >= 15 and shot <= 24
	var center := hero.position + Vector3(0, 1.05, 0)
	var active_count := 0
	if shot == 15:
		active_count = 3
	elif shot == 16:
		active_count = 6
	elif shot == 17:
		active_count = 12
	elif shot in [18, 19, 20]:
		active_count = 8
	elif shot in [22, 23, 24]:
		active_count = 18
	for index in range(rope_segments.size()):
		var segment := rope_segments[index]
		segment.visible = cable_active and index < active_count
		if segment.visible:
			var side := -1.0 if index % 2 == 0 else 1.0
			var rank := float(index) / float(rope_segments.size() - 1)
			var start := center + Vector3(side * 0.28, 0.05 + rank * 0.4, 0)
			var finish := Vector3(side * (1.4 + rank * 4.0), 0.6 + fmod(index * 0.47, 3.4), hero.position.z - 0.8 - rank * 4.0)
			finish.y += sin(timeline_seconds * 3.0 + index) * (0.08 + (0.25 if shot == 22 else 0.0))
			_set_segment(segment, start, finish, 0.008 + (1.0 - rank) * 0.008)
	for index in range(static_cables.size()):
		var cable := static_cables[index]
		cable.visible = shot >= 12 and shot <= 23
		if shot == 22:
			var start: Vector3 = cable.get_meta("base_start")
			var finish: Vector3 = cable.get_meta("base_finish")
			start.x += sin(timeline_seconds * 6.0 + index) * 0.22
			finish.y += cos(timeline_seconds * 7.0 + index) * 0.18
			_set_segment(cable, start, finish, 0.014 + float(index % 4) * 0.004)
	cable_spire.visible = shot in [12, 13, 14, 18, 19, 20, 21, 22, 23]
	cable_spire.scale = Vector3.ONE * (1.0 + (0.08 * sin(timeline_seconds * 18.0) if shot in [21, 22] else 0.0))


func _update_reference_end(shot: int, progress: float, timeline_seconds: float) -> void:
	var active := shot >= 24 and shot <= 29
	var origin := Vector3(0, 3.0, -9.0)
	for index in range(throne_tendrils.size()):
		var segment := throne_tendrils[index]
		segment.visible = active and shot >= 28
		if segment.visible:
			var side := -1.0 if index % 2 == 0 else 1.0
			var rank := float(index) / float(throne_tendrils.size() - 1)
			var start := origin + Vector3(side * 0.12, rank * 0.6, 0)
			var finish := origin + Vector3(side * (1.1 + rank * 6.2), 0.4 + rank * 4.1 + sin(timeline_seconds + index) * 0.16, -rank * 2.3)
			_set_segment(segment, start, finish, 0.018 + (1.0 - rank) * 0.05)
	var burst := 0.0
	if shot == 11:
		burst = progress
	elif shot == 21:
		burst = 1.0 - absf(progress - 0.5) * 2.0
	elif shot == 29:
		burst = sin(progress * PI)
	for index in range(burst_rays.size()):
		var ray := burst_rays[index]
		ray.visible = burst > 0.01
		if ray.visible:
			var angle := float(index) / burst_rays.size() * TAU
			var tilt := -0.72 + float(index % 9) / 8.0 * 1.44
			var direction := Vector3(cos(angle) * cos(tilt), sin(tilt), sin(angle) * cos(tilt)).normalized()
			var burst_origin := Vector3(0, 3.0, -9.0) if shot == 29 else Vector3(0, 2.6, -3.0)
			_set_segment(ray, burst_origin, burst_origin + direction * (1.2 + burst * 8.0), 0.015 + burst * 0.055)


func _update_reference_tree(shot: int, progress: float, timeline_seconds: float) -> void:
	if shot < 29:
		return
	var reveal := progress if shot == 30 else 0.04
	for index in range(tree_branches.size()):
		var branch := tree_branches[index]
		var rank := float(index) / float(maxi(tree_branches.size() - 1, 1))
		var scale_value := clampf((reveal - rank * 0.42) / 0.30, 0.0, 1.0)
		branch.scale = Vector3.ONE * maxf(scale_value, 0.001)
	tree_stage.rotation.y = sin(timeline_seconds * 0.12) * 0.035
