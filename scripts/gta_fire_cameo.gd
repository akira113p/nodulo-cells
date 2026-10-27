class_name GtaFireCameo
extends Node2D

signal completed
signal started
signal door_reaction(active: bool)
signal npc_reaction(active: bool, intensity: float)

const Timeline := preload("res://scripts/gta_fire_cameo_timeline.gd")
const ACTOR_SCENE := preload("res://scenes/gta_fire_actor_3d.tscn")
const COMPOSITE_SHADER := preload("res://assets/shaders/gta_cameo_composite.gdshader")
const SCREAM_STREAM := preload("res://assets/audio/gta_cameo/cj_on_fire_supplied.mp3")
const FIRE_STREAM := preload("res://assets/audio/gta_cameo/fire_loop_original.wav")
const FOOTSTEP_STREAM := preload("res://assets/audio/gta_cameo/panic_footsteps_original.wav")

const VIEWPORT_SIZE := Vector2i(1280, 720)
const WORLD_LEFT := -5.55
const WORLD_RIGHT := 5.55
const FLOOR_PLANE_Y := 0.0
const FOOT_SOLE_OFFSET := -0.12
const MAX_GROUND_CORRECTION_PER_APPLY := 0.24
const CAMERA_WIDE_SIZE := 6.6
const CAMERA_WIDE_Y := 3.15
const LETTERBOX_MAX_HEIGHT := 42.0

var actor_normalized_x := 1.18
var camera_closeup_amount := 0.0
var grounding_error := 0.0
var letterbox_amount := 0.0
var step_impact := 0.0
var timeline := Timeline.new()
var actor: GtaFireActor3D
var viewport: SubViewport
var display: Sprite2D
var camera: Camera3D
var contact_shadow: MeshInstance3D
var _running := false
var _door_active := false
var _npc_active := false
var _last_npc_intensity := 0.0
var _scream: AudioStreamPlayer3D
var _fire_a: AudioStreamPlayer3D
var _fire_b: AudioStreamPlayer3D
var _footsteps: AudioStreamPlayer3D
var _cinematic_canvas: CanvasLayer
var _top_bar: ColorRect
var _bottom_bar: ColorRect


func _ready() -> void:
	z_index = 80
	_build_viewport()
	_build_stage()
	_build_letterbox()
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
	started.emit()


func reset_event() -> void:
	var release_door := _door_active
	var release_npcs := _npc_active
	_running = false
	timeline.reset()
	actor_normalized_x = 1.18
	camera_closeup_amount = 0.0
	letterbox_amount = 0.0
	step_impact = 0.0
	_set_letterbox(0.0)
	_door_active = false
	_npc_active = false
	_last_npc_intensity = 0.0
	if release_door:
		door_reaction.emit(false)
	if release_npcs:
		npc_reaction.emit(false, 0.0)
	if actor != null:
		actor.reset_actor()
		actor.position = _world_position(actor_normalized_x)
		_ground_actor(true)
	if contact_shadow != null:
		contact_shadow.position = _shadow_position(actor_normalized_x)
	if camera != null:
		camera.size = CAMERA_WIDE_SIZE
		camera.position = Vector3(0.0, CAMERA_WIDE_Y, 10.0)
		camera.look_at(Vector3(0.0, 1.85, 0.0), Vector3.UP)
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
	actor.advance_panic(delta)
	var state = timeline.advance(delta)
	_apply_state(state)
	if state.just_completed:
		_finish_event()


func _process(delta: float) -> void:
	advance_time(delta)


func _apply_state(state) -> void:
	actor_normalized_x = state.actor_x
	camera_closeup_amount = state.closeup_amount
	letterbox_amount = state.letterbox_amount
	step_impact = state.step_impact
	_set_letterbox(letterbox_amount)
	actor.position = _world_position(actor_normalized_x)
	actor.apply_performance(state.actor_tilt, 0.0)
	_ground_actor(false)
	actor.apply_performance(state.actor_tilt, state.actor_lift)
	_measure_grounding_error()
	contact_shadow.position = _shadow_position(actor_normalized_x)
	var fire_strength: float = 0.68 + state.fire_accent * 0.32
	if state.phase == &"entry":
		fire_strength = lerpf(0.55, 0.76, inverse_lerp(0.5, 1.0, state.time)) + state.fire_accent * 0.24
	elif state.phase == &"exit":
		fire_strength = lerpf(0.72, 0.42, inverse_lerp(Timeline.EXIT_START, Timeline.DURATION, state.time)) + state.fire_accent * 0.22
	actor.set_effect_strength(fire_strength)

	if state.door_open != _door_active:
		_door_active = state.door_open
		door_reaction.emit(_door_active)
	var intensity := clampf(1.0 - absf(actor_normalized_x - 0.5) * 1.25, 0.28, 1.0) if state.npc_reacting else 0.0
	if state.npc_reacting != _npc_active or (state.npc_reacting and not is_equal_approx(intensity, _last_npc_intensity)):
		_npc_active = state.npc_reacting
		_last_npc_intensity = intensity
		npc_reaction.emit(_npc_active, intensity)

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
	letterbox_amount = 0.0
	step_impact = 0.0
	_set_letterbox(0.0)
	display.visible = false
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	completed.emit()


func _build_viewport() -> void:
	viewport = SubViewport.new()
	viewport.name = "Gta3DViewport"
	viewport.size = VIEWPORT_SIZE
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.audio_listener_enable_3d = true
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
	var composite_material := ShaderMaterial.new()
	composite_material.shader = COMPOSITE_SHADER
	display.material = composite_material
	add_child(display)


func _build_letterbox() -> void:
	_cinematic_canvas = CanvasLayer.new()
	_cinematic_canvas.name = "GtaCinematicCanvas"
	_cinematic_canvas.layer = 45
	add_child(_cinematic_canvas)

	_top_bar = ColorRect.new()
	_top_bar.name = "TopBar"
	_top_bar.color = Color(0.005, 0.006, 0.008, 0.96)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinematic_canvas.add_child(_top_bar)

	_bottom_bar = ColorRect.new()
	_bottom_bar.name = "BottomBar"
	_bottom_bar.color = Color(0.005, 0.006, 0.008, 0.96)
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinematic_canvas.add_child(_bottom_bar)
	_set_letterbox(0.0)


func _set_letterbox(amount: float) -> void:
	if _top_bar == null or _bottom_bar == null:
		return
	var viewport_size := get_viewport_rect().size
	var bar_height := LETTERBOX_MAX_HEIGHT * clampf(amount, 0.0, 1.0)
	_top_bar.position = Vector2.ZERO
	_top_bar.size = Vector2(viewport_size.x, bar_height)
	_bottom_bar.position = Vector2(0.0, viewport_size.y - bar_height)
	_bottom_bar.size = Vector2(viewport_size.x, bar_height)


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
	camera.size = CAMERA_WIDE_SIZE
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
	actor.rotation_degrees = Vector3(0.0, 90.0, 0.0)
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
	return Vector3(lerpf(WORLD_LEFT, WORLD_RIGHT, normalized_x), actor.position.y if actor != null else 0.0, 0.0)


func _shadow_position(normalized_x: float) -> Vector3:
	return Vector3(lerpf(WORLD_LEFT, WORLD_RIGHT, normalized_x), 0.012, 0.0)


func _ground_actor(snap: bool) -> void:
	if actor == null or not actor.is_ground_probe_ready():
		grounding_error = 0.0
		return
	var sole_local_y := actor.get_lowest_foot_local_y() + FOOT_SOLE_OFFSET
	var target_y := FLOOR_PLANE_Y - sole_local_y * actor.scale.y
	actor.position.y = target_y if snap else move_toward(
		actor.position.y,
		target_y,
		MAX_GROUND_CORRECTION_PER_APPLY
	)
	grounding_error = actor.position.y + sole_local_y * actor.scale.y - FLOOR_PLANE_Y
	_update_contact_shadow()


func _measure_grounding_error() -> void:
	if actor == null or not actor.is_ground_probe_ready():
		grounding_error = 0.0
		return
	var sole_local_y := actor.get_lowest_foot_local_y() + FOOT_SOLE_OFFSET
	grounding_error = actor.position.y + sole_local_y * actor.scale.y - FLOOR_PLANE_Y
	_update_contact_shadow()


func _update_contact_shadow() -> void:
	if contact_shadow != null:
		var contact_strength := 1.0 - clampf(absf(grounding_error) / 0.12, 0.0, 1.0)
		contact_shadow.scale = Vector3(lerpf(0.82, 1.0, contact_strength), 1.0, lerpf(0.82, 1.0, contact_strength))
		contact_shadow.transparency = lerpf(0.32, 0.0, contact_strength)
