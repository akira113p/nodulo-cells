class_name GtaFireActor3D
extends Node3D

const CJ_SCENE := preload("res://assets/models/gta_cameo/cj_fire_cameo.glb")
const HEAT_HAZE_SHADER := preload("res://assets/shaders/gta_heat_haze.gdshader")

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
var model: Node3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var effect_strength := 1.0
var _panic_active := false
var _fire_light: OmniLight3D
var _particles: Array[GPUParticles3D] = []


func _ready() -> void:
	model = CJ_SCENE.instantiate() as Node3D
	model.name = "CJModel"
	add_child(model)
	skeleton = _find_by_type(model, "Skeleton3D") as Skeleton3D
	animation_player = _find_by_type(model, "AnimationPlayer") as AnimationPlayer
	var rig := model.find_child("CJ_Rig", true, false)
	if skeleton == null or animation_player == null or rig == null:
		push_error("GTA_FIRE_ACTOR_CONTRACT: CJ rig, skeleton or AnimationPlayer missing")
		return
	_build_fire_rig()
	_build_ember_trail()
	ready_to_play = true
	reset_actor()


func play_panic() -> void:
	if not ready_to_play:
		return
	_panic_active = true
	animation_player.play(&"sprint_panic")
	set_effect_strength(1.0)


func reset_actor() -> void:
	_panic_active = false
	if animation_player != null:
		animation_player.stop()
		animation_player.seek(0.0, true)
	set_effect_strength(0.0)


func set_effect_strength(value: float) -> void:
	effect_strength = clampf(value, 0.0, 1.0)
	for particles in _particles:
		particles.emitting = effect_strength > 0.01
		particles.amount_ratio = effect_strength
	if _fire_light != null:
		_fire_light.light_energy = 3.2 * effect_strength


func _process(_delta: float) -> void:
	if _panic_active and animation_player != null and not animation_player.is_playing():
		animation_player.play(&"sprint_panic")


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
			attachment.add_child(_make_heat_haze())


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
	process_material.direction = Vector3(-0.7, 0.8, 0.0)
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
	particles.amount = 24
	particles.lifetime = 0.58
	particles.randomness = 0.58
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
	process_material.scale_min = 0.24
	process_material.scale_max = 0.48
	process_material.color_ramp = _gradient_texture([
		Color("fff3b0"), Color("ff982b"), Color("d52a08"), Color(0.17, 0.01, 0.0, 0.0)
	])
	particles.process_material = process_material
	particles.draw_pass_1 = _particle_quad(Vector2(0.22, 0.62), true)
	_particles.append(particles)
	return particles


func _make_smoke(node_name: String) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = node_name
	particles.amount = 16
	particles.lifetime = 1.15
	particles.randomness = 0.82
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
	process_material.scale_min = 0.28
	process_material.scale_max = 0.72
	process_material.color_ramp = _gradient_texture([
		Color(0.11, 0.09, 0.08, 0.58), Color(0.05, 0.045, 0.04, 0.34), Color(0.03, 0.03, 0.03, 0.0)
	])
	particles.process_material = process_material
	particles.draw_pass_1 = _particle_quad(Vector2(0.58, 0.58), false)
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
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color.WHITE
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.emission_enabled = true
		material.emission = Color("ff761b")
		material.emission_energy_multiplier = 1.35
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
