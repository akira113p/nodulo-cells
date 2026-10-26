class_name GtaFireCameo
extends Node2D

signal completed
signal door_reaction(active: bool)
signal npc_reaction(active: bool, intensity: float)

const Timeline := preload("res://scripts/gta_fire_cameo_timeline.gd")
const ACTOR_SCENE := preload("res://scenes/gta_fire_actor_3d.tscn")
const SCREAM_STREAM := preload("res://assets/audio/gta_cameo/panic_scream_original.wav")
const FIRE_STREAM := preload("res://assets/audio/gta_cameo/fire_loop_original.wav")
const FOOTSTEP_STREAM := preload("res://assets/audio/gta_cameo/panic_footsteps_original.wav")

const VIEWPORT_SIZE := Vector2i(1280, 720)
const WORLD_LEFT := -6.75
const WORLD_RIGHT := 6.75
const FLOOR_Y := 0.0

var actor_normalized_x := -0.18
var timeline := Timeline.new()
var actor: GtaFireActor3D
var viewport: SubViewport
var display: Sprite2D
var camera: Camera3D
var contact_shadow: MeshInstance3D
var _running := false
var _door_active := false
var _npc_active := false
var _scream: AudioStreamPlayer3D
var _fire_a: AudioStreamPlayer3D
var _fire_b: AudioStreamPlayer3D
var _footsteps: AudioStreamPlayer3D


func _ready() -> void:
	z_index = 80
	_build_viewport()
	_build_stage()
	reset_event()


func start_event() -> void:
	if display == null or viewport == null or actor == null:
		return
	reset_event()
	_running = true
	display.visible = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	actor.play_panic()
	_scream.play()
	_fire_a.play()
	_fire_b.play()
	_footsteps.play()
	_apply_state(timeline.sample(0.0))


func reset_event() -> void:
	_running = false
	timeline.reset()
	actor_normalized_x = -0.18
	_door_active = false
	_npc_active = false
	if actor != null:
		actor.reset_actor()
		actor.position = _world_position(actor_normalized_x)
	if contact_shadow != null:
		contact_shadow.position = _shadow_position(actor_normalized_x)
	for player in [_scream, _fire_a, _fire_b, _footsteps]:
		if player != null:
			player.stop()
	if display != null:
		display.visible = false
		display.position = Vector2.ZERO
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func is_running() -> bool:
	return _running


func advance_time(delta: float) -> void:
	if not _running:
		return
	var state = timeline.advance(delta)
	_apply_state(state)
	if state.just_completed:
		_finish_event()


func _process(delta: float) -> void:
	advance_time(delta)


func _apply_state(state) -> void:
	actor_normalized_x = state.actor_x
	actor.position = _world_position(actor_normalized_x)
	contact_shadow.position = _shadow_position(actor_normalized_x)
	var fire_strength: float = 1.0
	if state.phase == &"entry":
		fire_strength = lerpf(0.55, 1.0, inverse_lerp(0.5, 1.0, state.time))
	elif state.phase == &"exit":
		fire_strength = lerpf(1.0, 0.42, inverse_lerp(4.0, 5.0, state.time))
	actor.set_effect_strength(fire_strength)

	if state.door_open != _door_active:
		_door_active = state.door_open
		door_reaction.emit(_door_active)
	if state.npc_reacting != _npc_active:
		_npc_active = state.npc_reacting
		var intensity := clampf(1.0 - absf(actor_normalized_x - 0.5) * 1.25, 0.28, 1.0)
		npc_reaction.emit(_npc_active, intensity if _npc_active else 0.0)

	var impulse := 0.0
	if state.time >= 0.5 and state.time < 1.25:
		impulse = sin(state.time * 58.0) * (1.25 - state.time) * 2.2
	display.position = Vector2(0.0, impulse)


func _finish_event() -> void:
	_running = false
	if _door_active:
		_door_active = false
		door_reaction.emit(false)
	if _npc_active:
		_npc_active = false
		npc_reaction.emit(false, 0.0)
	for player in [_scream, _fire_a, _fire_b, _footsteps]:
		player.stop()
	actor.reset_actor()
	display.visible = false
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	completed.emit()


func _build_viewport() -> void:
	viewport = SubViewport.new()
	viewport.name = "Gta3DViewport"
	viewport.size = VIEWPORT_SIZE
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)

	display = Sprite2D.new()
	display.name = "Gta3DComposite"
	display.centered = false
	display.texture = viewport.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(display)


func _build_stage() -> void:
	var stage := Node3D.new()
	stage.name = "GtaSAEventStage"
	viewport.add_child(stage)

	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("8da0a8")
	environment.ambient_light_energy = 0.72
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.glow_enabled = false
	world_environment.environment = environment
	stage.add_child(world_environment)

	camera = Camera3D.new()
	camera.name = "GtaSideCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.6
	camera.near = 0.05
	camera.far = 40.0
	camera.position = Vector3(0.0, 3.15, 10.0)
	stage.add_child(camera)
	camera.look_at(Vector3(0.0, 1.85, 0.0), Vector3.UP)
	camera.current = true

	var key := DirectionalLight3D.new()
	key.name = "GtaWarmKey"
	key.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
	key.light_color = Color("ffd0a0")
	key.light_energy = 1.15
	key.shadow_enabled = true
	stage.add_child(key)

	var fill := DirectionalLight3D.new()
	fill.name = "GtaCoolFill"
	fill.rotation_degrees = Vector3(-18.0, 142.0, 0.0)
	fill.light_color = Color("7395b8")
	fill.light_energy = 0.52
	stage.add_child(fill)

	contact_shadow = _make_contact_shadow()
	stage.add_child(contact_shadow)

	actor = ACTOR_SCENE.instantiate() as GtaFireActor3D
	actor.name = "CJFireActor"
	actor.scale = Vector3.ONE * 0.84
	actor.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	stage.add_child(actor)
	_build_audio()


func _make_contact_shadow() -> MeshInstance3D:
	var shadow := MeshInstance3D.new()
	shadow.name = "CJContactShadow"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.08, 0.48)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.01, 0.012, 0.014, 0.42)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	plane.material = material
	shadow.mesh = plane
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shadow


func _build_audio() -> void:
	_scream = _audio_player("PanicScream", SCREAM_STREAM, -2.0, 1.0, false)
	_fire_a = _audio_player("FireLayerA", FIRE_STREAM, -8.0, 0.93, true)
	_fire_b = _audio_player("FireLayerB", FIRE_STREAM, -12.0, 1.08, true)
	_footsteps = _audio_player("PanicFootsteps", FOOTSTEP_STREAM, -7.0, 1.0, true)
	for player in [_scream, _fire_a, _fire_b, _footsteps]:
		actor.add_child(player)


func _audio_player(
	node_name: String,
	stream: AudioStream,
	volume_db: float,
	pitch: float,
	looped: bool
) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = node_name
	var local_stream := stream.duplicate(true)
	if looped and local_stream is AudioStreamWAV:
		(local_stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	player.stream = local_stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.unit_size = 2.2
	player.max_distance = 28.0
	player.attenuation_filter_cutoff_hz = 7200.0
	return player


func _world_position(normalized_x: float) -> Vector3:
	return Vector3(lerpf(WORLD_LEFT, WORLD_RIGHT, normalized_x), FLOOR_Y, 0.0)


func _shadow_position(normalized_x: float) -> Vector3:
	return Vector3(lerpf(WORLD_LEFT, WORLD_RIGHT, normalized_x), FLOOR_Y + 0.012, 0.0)
