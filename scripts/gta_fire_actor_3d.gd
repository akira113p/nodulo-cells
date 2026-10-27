class_name GtaFireActor3D
extends Node3D

const CJ_SCENE := preload("res://assets/models/gta_cameo/cj_fire_cameo.glb")
const HEAT_HAZE_SHADER := preload("res://assets/shaders/gta_heat_haze.gdshader")
const FLAME_SHADER := preload("res://assets/shaders/gta_flame_particle.gdshader")
const SMOKE_SHADER := preload("res://assets/shaders/gta_smoke_particle.gdshader")
const PANIC_ANIMATION_SPEED := 1.45
const FOOT_BONES := [&"L Foot", &"R Foot"]
const MAX_PERFORMANCE_TILT := 0.18
const MAX_PERFORMANCE_LIFT := 0.14

const SOCKET_BONES := {
	"FireSocket_Torso": "Spine 2",
	"FireSocket_Back": "Spine 1",
	"FireSocket_ShoulderL": "Bip01 L Clavicle",
	"FireSocket_ShoulderR": "Bip01 R Clavicle",
	"FireSocket_ArmL": "L UpperArm",
	"FireSocket_ArmR": "R UpperArm",
	"FireSocket_LegL": "L Thigh",
	"FireSocket_LegR": "R Thigh",
}

var ready_to_play := false
var performance_root: Node3D
var model: Node3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var effect_strength := 1.0
var _panic_active := false
var _panic_scene_time := 0.0
var _fire_light: OmniLight3D
var _heat_haze: MeshInstance3D
var _particles: Array[GPUParticles3D] = []
var _foot_bone_indices := PackedInt32Array()


func _ready() -> void:
	performance_root = Node3D.new()
	performance_root.name = "CJPerformanceRoot"
	add_child(performance_root)
	model = CJ_SCENE.instantiate() as Node3D
	model.name = "CJModel"
	performance_root.add_child(model)
	skeleton = _find_by_type(model, "Skeleton3D") as Skeleton3D
	animation_player = _find_by_type(model, "AnimationPlayer") as AnimationPlayer
	var rig := model.find_child("CJ_Rig", true, false)
	if skeleton == null or animation_player == null or rig == null:
		push_error("GTA_FIRE_ACTOR_CONTRACT: CJ rig, skeleton or AnimationPlayer missing")
		return
	animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for foot_bone in FOOT_BONES:
		var resolved_name := _resolve_bone_name(foot_bone)
		var bone_index := skeleton.find_bone(resolved_name)
		if bone_index >= 0:
			_foot_bone_indices.append(bone_index)
	_build_fire_rig()
	_build_ember_trail()
	ready_to_play = true
	reset_actor()


func play_panic() -> void:
	if not ready_to_play:
		return
	_panic_active = true
	_panic_scene_time = 0.0
	animation_player.speed_scale = PANIC_ANIMATION_SPEED
	animation_player.play(&"sprint_panic")
	animation_player.seek(0.0, true)
	set_effect_strength(1.0)


func reset_actor() -> void:
	_panic_active = false
	_panic_scene_time = 0.0
	if animation_player != null:
		animation_player.speed_scale = 1.0
		animation_player.stop()
		animation_player.seek(0.0, true)
	apply_performance(0.0, 0.0)
	set_effect_strength(0.0)


func apply_performance(tilt: float, lift: float) -> void:
	if performance_root == null:
		return
	performance_root.rotation = Vector3(0.0, 0.0, clampf(tilt, -MAX_PERFORMANCE_TILT, MAX_PERFORMANCE_TILT))
	performance_root.position = Vector3(0.0, clampf(lift, 0.0, MAX_PERFORMANCE_LIFT), 0.0)


func set_effect_strength(value: float) -> void:
	effect_strength = clampf(value, 0.0, 1.0)
	for particles in _particles:
		particles.emitting = effect_strength > 0.01
		particles.amount_ratio = effect_strength
	if _fire_light != null:
		_fire_light.light_energy = 3.2 * effect_strength
	if _heat_haze != null:
		_heat_haze.visible = effect_strength > 0.05


func advance_panic(delta: float) -> void:
	if not _panic_active or animation_player == null:
		return
	seek_panic_scene_time(_panic_scene_time + maxf(delta, 0.0))


func seek_panic_scene_time(time_seconds: float) -> void:
	if animation_player == null or not animation_player.has_animation(&"sprint_panic"):
		return
	_panic_scene_time = maxf(time_seconds, 0.0)
	if _panic_active and not animation_player.is_playing():
		animation_player.play(&"sprint_panic")
	var panic_animation := animation_player.get_animation(&"sprint_panic")
	var loop_length := maxf(panic_animation.length, 0.001)
	var animation_time := fposmod(_panic_scene_time * PANIC_ANIMATION_SPEED, loop_length)
	animation_player.seek(animation_time, true)


func is_ground_probe_ready() -> bool:
	return skeleton != null and _foot_bone_indices.size() == FOOT_BONES.size()


func get_lowest_foot_local_y() -> float:
	if not is_ground_probe_ready():
		return 0.0
	var lowest_y := INF
	for bone_index in _foot_bone_indices:
		var skeleton_local_position := skeleton.get_bone_global_pose(bone_index).origin
		var world_position := skeleton.to_global(skeleton_local_position)
		lowest_y = minf(lowest_y, to_local(world_position).y)
	return lowest_y


func _build_fire_rig() -> void:
	for socket_name in SOCKET_BONES:
		var attachment := BoneAttachment3D.new()
		attachment.name = socket_name
		attachment.bone_name = _resolve_bone_name(SOCKET_BONES[socket_name])
		skeleton.add_child(attachment)
		attachment.add_child(_make_flames("Flames"))
		if socket_name in ["FireSocket_Torso", "FireSocket_Back", "FireSocket_ShoulderL", "FireSocket_ShoulderR"]:
			attachment.add_child(_make_smoke("Smoke"))

		if socket_name == "FireSocket_Torso":
			_fire_light = OmniLight3D.new()
			_fire_light.name = "FireLight"
			_fire_light.light_color = Color("ff6b1a")
			_fire_light.light_energy = 3.2
			_fire_light.omni_range = 2.4
			_fire_light.shadow_enabled = true
			attachment.add_child(_fire_light)
			_heat_haze = _make_heat_haze()
			attachment.add_child(_heat_haze)


func _build_ember_trail() -> void:
	var embers := GPUParticles3D.new()
	embers.name = "EmberTrail"
	embers.amount = 42
	embers.lifetime = 0.72
	embers.randomness = 0.72
	embers.local_coords = false
	embers.fixed_fps = 30
	embers.visibility_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 6, 6))

	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process_material.emission_sphere_radius = 0.26
	process_material.direction = Vector3(0.7, 0.8, 0.0)
	process_material.spread = 55.0
	process_material.initial_velocity_min = 0.7
	process_material.initial_velocity_max = 1.8
	process_material.gravity = Vector3(0.0, -1.8, 0.0)
	process_material.scale_min = 0.035
	process_material.scale_max = 0.095
	process_material.color_ramp = _gradient_texture([
		Color("fff2a6"), Color("ff6a13"), Color(0.22, 0.03, 0.01, 0.0)
	])
	embers.process_material = process_material
	embers.draw_pass_1 = _particle_quad(Vector2(0.07, 0.07), true)
	embers.position = Vector3(0.0, 0.72, 0.0)
	add_child(embers)
	_particles.append(embers)


func _make_flames(node_name: String) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = node_name
	particles.amount = 7
	particles.lifetime = 0.58
	particles.randomness = 0.58
	particles.local_coords = true
	particles.fixed_fps = 30
	particles.visibility_aabb = AABB(Vector3(-1.2, -1.2, -1.2), Vector3(2.4, 3.2, 2.4))

	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process_material.emission_sphere_radius = 0.13
	process_material.direction = Vector3(0.0, 1.0, 0.0)
	process_material.spread = 24.0
	process_material.initial_velocity_min = 1.15
	process_material.initial_velocity_max = 2.35
	process_material.gravity = Vector3(0.0, 1.25, 0.0)
	process_material.scale_min = 0.10
	process_material.scale_max = 0.20
	process_material.color_ramp = _gradient_texture([
		Color("ffb423"), Color("ff6815"), Color("d52a08"), Color(0.17, 0.01, 0.0, 0.0)
	])
	particles.process_material = process_material
	particles.draw_pass_1 = _particle_quad(Vector2(0.14, 0.35), true)
	_particles.append(particles)
	return particles


func _make_smoke(node_name: String) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = node_name
	particles.amount = 5
	particles.lifetime = 1.15
	particles.randomness = 0.82
	particles.local_coords = true
	particles.fixed_fps = 24
	particles.visibility_aabb = AABB(Vector3(-1.7, -1.2, -1.7), Vector3(3.4, 4.5, 3.4))

	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process_material.emission_sphere_radius = 0.17
	process_material.direction = Vector3(-0.25, 1.0, 0.0)
	process_material.spread = 34.0
	process_material.initial_velocity_min = 0.38
	process_material.initial_velocity_max = 1.05
	process_material.gravity = Vector3(0.0, 0.52, 0.0)
	process_material.scale_min = 0.15
	process_material.scale_max = 0.32
	process_material.color_ramp = _gradient_texture([
		Color(0.11, 0.09, 0.08, 0.58), Color(0.05, 0.045, 0.04, 0.34), Color(0.03, 0.03, 0.03, 0.0)
	])
	particles.process_material = process_material
	particles.draw_pass_1 = _particle_quad(Vector2(0.46, 0.46), false)
	_particles.append(particles)
	return particles


func _make_heat_haze() -> MeshInstance3D:
	var haze := MeshInstance3D.new()
	haze.name = "HeatHaze"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.15, 1.85)
	var material := ShaderMaterial.new()
	material.shader = HEAT_HAZE_SHADER
	quad.material = material
	haze.mesh = quad
	haze.position = Vector3(0.0, 0.38, 0.18)
	return haze


func _particle_quad(size: Vector2, additive: bool) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = size
	var material := ShaderMaterial.new()
	material.shader = FLAME_SHADER if additive else SMOKE_SHADER
	quad.material = material
	return quad


func _gradient_texture(colors: Array[Color]) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray(colors)
	var offsets := PackedFloat32Array()
	for index in range(colors.size()):
		offsets.append(float(index) / float(maxi(colors.size() - 1, 1)))
	gradient.offsets = offsets
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture


func _resolve_bone_name(wanted: String) -> String:
	var wanted_normalized := wanted.strip_edges().to_lower()
	for index in range(skeleton.get_bone_count()):
		var candidate := String(skeleton.get_bone_name(index))
		if candidate.strip_edges().to_lower() == wanted_normalized:
			return candidate
	push_error("GTA_FIRE_ACTOR_CONTRACT: bone not found: %s" % wanted)
	return wanted


func _find_by_type(node: Node, type_name: String) -> Node:
	if node.is_class(type_name):
		return node
	for child in node.get_children():
		var found := _find_by_type(child, type_name)
		if found != null:
			return found
	return null
