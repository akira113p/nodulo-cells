class_name GtaFireCameo
extends Node2D

signal completed
signal started
signal door_reaction(active: bool)
signal npc_reaction(active: bool, intensity: float)

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const Timeline := preload("res://scripts/gta_fire_cameo_timeline.gd")
const ACTOR_SCENE := preload("res://scenes/gta_fire_actor_3d.tscn")
const GlassShardsScript := preload("res://scripts/gta_glass_shards_3d.gd")
const FOOTFALL_STONE := preload("res://addons/terralux_fx/presets/3d/footfall_stone.tscn")
const Assets := preload("res://scripts/world/dc_assets.gd")
const COMPOSITE_SHADER := preload("res://assets/shaders/gta_cameo_composite.gdshader")
const SCREAM_STREAM := preload("res://assets/audio/gta_cameo/cj_on_fire_supplied.mp3")
const FIRE_STREAM := preload("res://assets/audio/gta_cameo/fire_loop_original.wav")
## passos originais do CJ (banco 0 do pak FEET do GTA SA, tools/extract_gta_audio.py)
const STEP_DIR := "res://assets/audio/gta_cameo/"
const STEP_COUNT := 9
## o pulo pela janela (tools/mix_cj_janela_audio.py, sons originais do GTA SA): o voo em câmera
## lenta, o vidro estourando e o grito dele indo embora na queda (com o carro lá embaixo)
const LEAP_SOUNDS := {"salto": "cj_salto.wav", "vidro": "cj_vidro.wav", "queda": "cj_queda.wav"}
## volume do grito gravado antes de abaixar (depois do vidro quem grita é a queda)
const SCREAM_DB := -2.0

const VIEWPORT_SIZE := Vector2i(1280, 720)
const WORLD_LEFT := -5.55
const WORLD_RIGHT := 5.55
const FLOOR_PLANE_Y := 0.0
const FOOT_SOLE_OFFSET := -0.12
const MAX_GROUND_CORRECTION_PER_APPLY := 0.24
const CAMERA_WIDE_SIZE := 6.6
const CAMERA_WIDE_Y := 3.15
const LETTERBOX_MAX_HEIGHT := 42.0
## na frente da linha dos NPCs o CJ desce na tela (o piso visto de cima, 2,5D)
const NEAR_DROP := 0.9

## o vidro da janela da recepção estourou (posição no mundo 2D)
signal window_smash(world_pos: Vector2)
## o pé dele pisou em chamas no piso (posição no mundo 2D e o tamanho dele na tela)
signal footprint(world_pos: Vector2, size: float)

var actor_normalized_x := 1.18
var _prev_scene_t := 0.0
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
var _steps: Array[AudioStream] = []
var _step_player: AudioStreamPlayer3D
var _leap_players := {}
var _last_step := 0.0
## altura do ator com a sola no piso (sem o 2,5D da frente da cena e sem o salto)
var _ground_y := 0.0
var shards: GtaGlassShards3D
var footfall: TerraluxFootfall3D
var _prev_foot_pos := Vector3.ZERO
var _respect_node: Node2D
var _depth := 0.0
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
	# só som do GTA: a gravação do CJ pegando fogo (grito + fogo) e os passos do pak FEET;
	# as camadas sintetizadas antigas (fire_loop_original) ficam desligadas
	_scream.play()
	_apply_state(timeline.sample(0.0))
	started.emit()


func reset_event() -> void:
	_prev_scene_t = 0.0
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
	if shards != null:
		shards.clear()
	if footfall != null:
		footfall.reset()
	_prev_foot_pos = Vector3.ZERO
	if actor != null:
		actor.reset_actor()
		actor.scale = Vector3.ONE * 0.84
		actor.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		actor.position = _world_position(actor_normalized_x)
		_ground_actor(true)
		actor.position.y = _ground_y
	if contact_shadow != null:
		contact_shadow.position = _shadow_position(actor_normalized_x)
	if camera != null:
		camera.size = CAMERA_WIDE_SIZE
		camera.position = Vector3(0.0, CAMERA_WIDE_Y, 10.0)
		camera.look_at(Vector3(0.0, 1.85, 0.0), Vector3.UP)
	for player in [_scream, _fire_a, _fire_b, _step_player]:
		if player != null:
			player.stop()
			player.pitch_scale = 1.0
	if _scream != null:
		_scream.volume_db = SCREAM_DB
	for k in _leap_players:
		(_leap_players[k] as AudioStreamPlayer).stop()
	if _respect_node != null:
		_respect_node.queue_redraw()
	if display != null:
		display.visible = false
		display.position = Vector2.ZERO
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func is_running() -> bool:
	return _running


## Fator de tempo da cena agora (câmera lenta no salto); os cacos do vidro usam o mesmo.
func current_time_scale() -> float:
	return Timeline.time_scale_at(timeline.elapsed) if _running else 1.0


func advance_time(delta: float) -> void:
	if not _running:
		return
	actor.advance_panic(delta)
	var state = timeline.advance(delta)
	_apply_state(state)
	if state.just_completed:
		_finish_event()


func _process(delta: float) -> void:
	if not _running:
		return
	# câmera lenta no salto do mergulho: a cena e o grito desaceleram juntos
	var scale := Timeline.time_scale_at(timeline.elapsed)
	for player in [_scream, _fire_a, _fire_b]:
		if player != null:
			player.pitch_scale = scale * (1.08 if player == _fire_b else (0.93 if player == _fire_a else 1.0))
	# depois do vidro o grito gravado vai sumindo: quem grita agora é a queda lá fora
	var gone := clampf((timeline.elapsed - Timeline.GLASS_HIT) / (Timeline.LEAP_SLOWMO_END - Timeline.GLASS_HIT), 0.0, 1.0)
	_scream.volume_db = lerpf(SCREAM_DB, -48.0, gone)
	advance_time(delta * scale)


func _apply_state(state) -> void:
	actor_normalized_x = state.actor_x
	camera_closeup_amount = state.closeup_amount
	letterbox_amount = state.letterbox_amount
	var previous_impact := step_impact
	step_impact = state.step_impact
	_set_letterbox(letterbox_amount)
	actor.visible = state.visible
	contact_shadow.visible = state.visible
	# animação original do ped.ifp no instante que a cena pede
	actor.play_clip(state.clip, state.clip_time)
	actor.position = _world_position(actor_normalized_x)
	# voltas pelo oval (vem para a frente e cresce, volta para a linha dos NPCs) e o salto pela
	# janela: vira de costas, "afasta" (encolhe) e sobe; lá fora, cai
	actor.rotation_degrees = Vector3(0.0, state.actor_yaw, 0.0)
	var depth: float = state.actor_depth
	_depth = depth
	actor.scale = Vector3.ONE * 0.84 * lerpf(1.0, 0.6, depth)
	actor.position.z = -depth * Timeline.DEPTH_TO_Z
	# inclina para dentro das curvas
	actor.apply_performance(state.actor_tilt, 0.0)
	if state.clip == &"sprint_panic":
		_ground_actor(state.time < Timeline.ENTRY_START + 0.05)
	else:
		# impulso, voo e queda: a altura vem da animação e do arco do salto
		_measure_grounding_error()
	var drop := near_drop(depth)
	actor.position.y = _ground_y + drop + state.actor_rise
	contact_shadow.visible = state.visible and state.actor_rise < 0.03 and not state.window_clip
	contact_shadow.position = Vector3(actor.position.x, FLOOR_PLANE_Y + 0.012 + drop, actor.position.z)
	contact_shadow.scale.x = contact_shadow.scale.x * actor.scale.x / 0.84
	_update_window_clip(state.window_clip)
	if _crossed(Timeline.LAUNCH_START, state.time) and footfall != null:
		var launch_foot := actor.get_lowest_foot_global()
		launch_foot.y = FLOOR_PLANE_Y + drop
		footfall.ground_y = launch_foot.y
		footfall.land(launch_foot, 7.5)
	if _crossed(Timeline.LEAP_SLOWMO_START, state.time):
		_play_leap("salto", -3.0)
	if _crossed(Timeline.GLASS_HIT, state.time):
		_play_leap("vidro", 0.0)
		window_smash.emit(_impact_point())
		# cacos de verdade: os de fora vão com ele, os de dentro espirram na recepção
		if shards != null:
			shards.burst(actor.chest_global(), _flight_dir(), state.fire_strength)
	if _crossed(Timeline.LEAP_SLOWMO_END, state.time):
		_play_leap("queda", 1.0)
	_prev_scene_t = state.time
	# fogo do GTA pela força do jogo (fire / fire_med / fire_large) e a fumaça ao apagar
	actor.set_sa_strength(state.fire_strength)
	actor.set_smoke(state.smoke)
	effect_strength_changed(state.fire_strength)
	if step_impact > 0.6 and previous_impact <= 0.6 and state.visible:
		_play_step()
		if state.running:
			_emit_footprint(drop, state.actor_tilt)
	if _respect_node != null:
		_respect_node.queue_redraw()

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


func _crossed(mark: float, now: float) -> bool:
	return now >= mark and _prev_scene_t < mark


## Onde o corpo dele bate no vidro, em px do mundo 2D (o meio do tronco).
func _impact_point() -> Vector2:
	return display.position + camera.unproject_position(actor.chest_global())


## Onde está o CJ no mundo 2D (px): o peito, ou a altura height_m acima do peito.
func actor_screen_pos(height_m := 0.0) -> Vector2:
	if actor == null or camera == null or display == null:
		return Vector2.ZERO
	return display.position + camera.unproject_position(actor.chest_global() + Vector3(0.0, height_m, 0.0))


## O ponto do piso embaixo dele (com o 2,5D da frente da cena), em px do mundo 2D.
func actor_floor_screen_pos() -> Vector2:
	if actor == null or camera == null or display == null:
		return Vector2.ZERO
	return display.position + camera.unproject_position(Vector3(actor.position.x, FLOOR_PLANE_Y + near_drop(_depth), actor.position.z))


## Quanto o CJ desce na tela na frente da linha dos NPCs (m; o piso em perspectiva).
static func near_drop(depth: float) -> float:
	return minf(depth, 0.0) * NEAR_DROP


## Rumo do voo pela janela no palco 3D (do impulso até o meio do vidro).
func _flight_dir() -> Vector3:
	var d: Vector2 = Vector2(Timeline.WINDOW_X, Timeline.GLASS_DEPTH) - Timeline.TAKEOFF_POINT
	return Vector3(d.x * Timeline.WORLD_WIDTH, -0.15, -d.y * Timeline.DEPTH_TO_Z).normalized()


## A sola que acabou de pisar, no piso (com o 2,5D da frente da cena), em px do mundo 2D.
func _emit_footprint(drop: float, actor_tilt := 0.0) -> void:
	var foot := actor.get_lowest_foot_global()
	foot.y = FLOOR_PLANE_Y + drop
	if footfall != null:
		footfall.ground_y = foot.y
		var move_dir := foot - _prev_foot_pos
		move_dir.y = 0.0
		if absf(actor_tilt) > 0.10 and _prev_foot_pos != Vector3.ZERO and move_dir.length_squared() > 0.002:
			footfall.skid(foot, move_dir.normalized())
		else:
			footfall.step(foot)
		_prev_foot_pos = foot
	footprint.emit(display.position + camera.unproject_position(foot), actor.scale.x / 0.84)


func _play_leap(key: String, db: float) -> void:
	var p: AudioStreamPlayer = _leap_players.get(key)
	if p != null and p.stream != null:
		p.volume_db = db
		p.play()


## Depois de atravessar o vidro, o CJ só existe dentro do vão da janela (do lado de fora).
func _update_window_clip(on: bool) -> void:
	var mat := display.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("clip_on", 1.0 if on else 0.0)
	if on:
		var xf := get_viewport().get_canvas_transform()
		var vp := get_viewport_rect().size
		var r: Rect2 = Timeline.WINDOW_RECT
		var a := xf * r.position
		var b := xf * r.end
		mat.set_shader_parameter("clip_rect", Vector4(a.x / vp.x, a.y / vp.y, b.x / vp.x, b.y / vp.y))


func effect_strength_changed(strength: float) -> void:
	var fire_volume := clampf(strength / 1.7, 0.0, 1.0)
	if _fire_a != null:
		_fire_a.volume_db = lerpf(-40.0, -8.0, fire_volume)
	if _fire_b != null:
		_fire_b.volume_db = lerpf(-40.0, -12.0, fire_volume)


func _play_step() -> void:
	if _steps.is_empty() or _step_player == null:
		return
	_step_player.stream = _steps[randi() % _steps.size()]
	_step_player.pitch_scale = randf_range(0.94, 1.06)
	_step_player.play()


func _finish_event() -> void:
	_running = false
	if _door_active:
		_door_active = false
		door_reaction.emit(false)
	if _npc_active:
		_npc_active = false
		npc_reaction.emit(false, 0.0)
	for player in [_scream, _fire_a, _fire_b, _step_player]:
		player.stop()
		player.pitch_scale = 1.0
	actor.reset_actor()
	if shards != null:
		shards.fade_out()
	if footfall != null:
		footfall.reset()
	_prev_foot_pos = Vector3.ZERO
	letterbox_amount = 0.0
	step_impact = 0.0
	_set_letterbox(0.0)
	if _respect_node != null:
		_respect_node.queue_redraw()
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
	_respect_node = Node2D.new()
	_respect_node.name = "RespectPopup"
	_respect_node.draw.connect(_draw_respect)
	_cinematic_canvas.add_child(_respect_node)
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
	shards = GlassShardsScript.new() as GtaGlassShards3D
	shards.name = "GlassShards3D"
	add_child(shards)
	shards.setup(viewport, stage, camera)
	shards.floor_k = NEAR_DROP / Timeline.DEPTH_TO_Z
	shards.time_scale_source = current_time_scale

	Terralux.sun_direction = -key.global_transform.basis.z
	footfall = FOOTFALL_STONE.instantiate() as TerraluxFootfall3D
	footfall.name = "CJFootfallDust"
	footfall.surface = &"ash"
	footfall.autoplay = false
	footfall.preview_in_editor = false
	footfall.use_ground_y = true
	footfall.ground_y = FLOOR_PLANE_Y
	footfall.opacity = 0.58
	footfall.step_radius = 0.24
	footfall.step_rise = 0.16
	footfall.land_radius = 0.52
	footfall.land_rise = 0.26
	footfall.skid_length = 0.56
	footfall.grit_count = 5
	footfall.grit_size = 0.026
	var surf := TerraluxSurfaces.new()
	surf.overrides = {
		&"ash": {
			"dust": Color(0.64, 0.54, 0.46),
			"grit": Color(0.28, 0.22, 0.18),
			"density": 0.95,
			"rise": 0.95,
			"grit_scale": 0.9,
		}
	}
	footfall.surfaces = surf
	stage.add_child(footfall)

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
	for i in range(STEP_COUNT):
		var path := String("%ssa_step_%d.wav" % [STEP_DIR, i + 1])
		var stream: AudioStream = Arquivos.audio(path)
		if stream != null:
			_steps.append(stream)
	_step_player = _audio_player("SAFootsteps", null, -4.0, 1.0, false)
	for key in LEAP_SOUNDS:
		var leap := AudioStreamPlayer.new()
		leap.name = "Leap_" + key
		var leap_path := String(STEP_DIR + String(LEAP_SOUNDS[key]))
		if Arquivos.existe(leap_path):
			leap.stream = Arquivos.audio(leap_path)
		add_child(leap)
		_leap_players[key] = leap
	for player in [_scream, _fire_a, _fire_b, _step_player]:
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
	if stream != null:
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
	_ground_y = target_y if snap else move_toward(_ground_y, target_y, MAX_GROUND_CORRECTION_PER_APPLY)
	grounding_error = _ground_y + sole_local_y * actor.scale.y - FLOOR_PLANE_Y
	_update_contact_shadow()


func _measure_grounding_error() -> void:
	if actor == null or not actor.is_ground_probe_ready():
		grounding_error = 0.0
		return
	var sole_local_y := actor.get_lowest_foot_local_y() + FOOT_SOLE_OFFSET
	grounding_error = _ground_y + sole_local_y * actor.scale.y - FLOOR_PLANE_Y
	_update_contact_shadow()


func _update_contact_shadow() -> void:
	if contact_shadow != null:
		var contact_strength := 1.0 - clampf(absf(grounding_error) / 0.12, 0.0, 1.0)
		contact_shadow.scale = Vector3(lerpf(0.82, 1.0, contact_strength), 1.0, lerpf(0.82, 1.0, contact_strength))
		contact_shadow.transparency = lerpf(0.32, 0.0, contact_strength)


## Paródia do aviso de status do GTA: "RESPEITO +" com a barrinha enchendo, logo depois do
## vidro (fonte do próprio jogo, nada da fonte do GTA).
func _draw_respect() -> void:
	if not _running:
		return
	var st = timeline.sample(timeline.elapsed)
	var k: float = st.respect
	if k <= 0.001:
		return
	var age := timeline.elapsed - Timeline.RESPECT_START
	var vp := get_viewport_rect().size
	var font := Assets.font("berylium_48")
	var fs := Assets.font_size("berylium_48")
	var text := "RESPEITO +"
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pop := 1.0 + 0.35 * (1.0 - smoothstep(0.0, 0.22, age))
	var anchor := Vector2(vp.x - 56.0, LETTERBOX_MAX_HEIGHT + 64.0)
	_respect_node.draw_set_transform(anchor, 0.0, Vector2.ONE * pop)
	var pos := Vector2(-tw, 0.0)
	var ink := Color(0.03, 0.03, 0.05, 0.9 * k)
	for o in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3), Vector2(-2, -2), Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2)]:
		_respect_node.draw_string(font, pos + o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	_respect_node.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.97, 0.9, k))
	# a barrinha de status enchendo um pouco
	var bar := Rect2(Vector2(-232.0, 14.0), Vector2(232.0, 12.0))
	var fill := lerpf(0.42, 0.61, smoothstep(0.15, 0.95, age))
	_respect_node.draw_rect(bar.grow(3.0), ink)
	_respect_node.draw_rect(bar, Color(0.12, 0.16, 0.22, 0.9 * k))
	_respect_node.draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill, bar.size.y)), Color(0.55, 0.85, 1.0, k))
	var glow := 1.0 - smoothstep(0.15, 0.95, age)
	if glow > 0.0:
		_respect_node.draw_rect(Rect2(bar.position + Vector2(bar.size.x * 0.42, 0.0), Vector2(bar.size.x * (fill - 0.42), bar.size.y)), Color(1.0, 1.0, 1.0, 0.6 * glow * k))
	_respect_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
