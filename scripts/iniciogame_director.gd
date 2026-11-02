extends Node3D

## Director para a recriação 3D cinematográfica do vídeo iniciogame.mp4
## Baseado na cena clássica de Peter Parker (Spider-Man 2, 2004) chegando ao apartamento.

const GLB_FILE_PATH := "res://assets/models/iniciogame/iniciogame_apartment_scene.glb"
const AUDIO_PATH := "res://assets/audio/iniciogame/iniciogame_audio.ogg"
const NEXT_SCENE := "res://scenes/main.tscn"

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var audio_player: AudioStreamPlayer = $AudioPlayer
@onready var ui_canvas: CanvasLayer = $UICanvas
@onready var subtitle_label: Label = $UICanvas/SubtitleLabel
@onready var skip_hint: Label = $UICanvas/SkipHint
@onready var fade_rect: ColorRect = $UICanvas/FadeRect

var apartment_instance: Node3D
var active_camera: Camera3D
var anim_players: Array[AnimationPlayer] = []
var elapsed_time: float = 0.0
var total_duration: float = 24.98
var is_fading_out: bool = false

# Legendas sincronizadas com os momentos do vídeo iniciogame.mp4
const TIMELINE_CUES := [
	{"time": 0.5, "text": "*(A porta se abre... a luz suave do corredor revela o apartamento)*"},
	{"time": 3.8, "text": "*(Peter entra cansado, segurando a máscara e a mochila)*"},
	{"time": 8.5, "text": "*(Apoiando os mantimentos na bancada e fechando a porta com cuidado)*"},
	{"time": 14.0, "text": "*(Caminhando devagar até a cama... o peso do dia sobre os ombros)*"},
	{"time": 19.0, "text": "*(O silêncio solitário do quarto em Nova York)*"}
]

func _ready() -> void:
	_setup_3d_environment()
	_load_apartment_scene()
	_setup_audio()
	_start_fade_in()

func _setup_3d_environment() -> void:
	if not world_env:
		world_env = WorldEnvironment.new()
		add_child(world_env)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.03, 0.04, 1.0)
	
	# Iluminação ambiente equilibrada
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.22, 0.20, 1.0)
	env.ambient_light_energy = 0.18
	
	# Tonemapper Filmic
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	
	# Brilho e Glow suave
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_bloom = 0.08
	
	# Ambient Occlusion (SSAO) com maior profundidade
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.0
	env.ssao_power = 1.5
	
	# Iluminação Indireta (SSIL) para rebatimento de cor
	env.ssil_enabled = true
	env.ssil_radius = 2.5
	env.ssil_intensity = 0.9
	
	# Reflexos em Tempo Real (SSR) no assoalho envernizado
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 1.5
	
	# Névoa Atmosférica Volumétrica (God Rays e atmosfera cinematográfica)
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.016
	env.volumetric_fog_albedo = Color(0.95, 0.88, 0.78, 1.0)
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 12.0
	
	# Profundidade de Campo (Depth of Field / Bokeh)
	var cam_attr := CameraAttributesPractical.new()
	cam_attr.dof_blur_far_enabled = true
	cam_attr.dof_blur_far_distance = 3.8
	cam_attr.dof_blur_far_transition = 1.4
	cam_attr.dof_blur_amount = 0.07
	cam_attr.dof_blur_near_enabled = false
	world_env.camera_attributes = cam_attr
	
	world_env.environment = env

func _load_apartment_scene() -> void:
	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	var err := gltf.append_from_file(GLB_FILE_PATH, state)
	if err == OK:
		var scene_root := gltf.generate_scene(state)
		if scene_root:
			apartment_instance = scene_root as Node3D
			add_child(apartment_instance)
			_setup_cameras(apartment_instance)
			_setup_lights(apartment_instance)
			_find_and_play_animations(apartment_instance)
			print("[InicioGame3D] Cena GLTF carregada e instanciada com sucesso!")
	else:
		print("[InicioGame3D] Aviso: Erro ao carregar GLTF: ", err)

func _setup_cameras(node: Node) -> void:
	for child in node.find_children("*", "Camera3D", true, false):
		if child is Camera3D:
			active_camera = child as Camera3D
			active_camera.current = true
			active_camera.fov = 50.0
			break
	if not active_camera:
		active_camera = Camera3D.new()
		active_camera.name = "FallbackCamera"
		active_camera.position = Vector3(-0.25, 1.25, -2.75)
		active_camera.current = true
		active_camera.fov = 50.0
		add_child(active_camera)

func _setup_lights(node: Node) -> void:
	for child in node.find_children("*", "Light3D", true, false):
		if child is Light3D:
			var l := child as Light3D
			if l.name == "Light_Hallway":
				l.light_energy = 4.5
				l.light_volumetric_fog_energy = 2.5
				l.shadow_enabled = true
				if l is OmniLight3D:
					l.omni_range = 8.5
			elif l.name == "Light_Desk_Lamp":
				l.light_energy = 2.0
				l.light_volumetric_fog_energy = 0.8
				l.shadow_enabled = true
				if l is OmniLight3D:
					l.omni_range = 4.5
			elif l.name == "Light_Room_Fill":
				l.light_energy = 0.8
				l.shadow_enabled = false
				if l is OmniLight3D:
					l.omni_range = 6.0
			elif l.name == "Light_Window_Blue":
				l.light_energy = 2.2
				l.light_volumetric_fog_energy = 1.8
				l.shadow_enabled = true
				if l is SpotLight3D:
					l.spot_range = 9.0
			elif l.name == "Light_Rim":
				l.light_energy = 1.2
				l.shadow_enabled = false
			else:
				l.light_energy = clampf(l.light_energy / 2000.0, 0.5, 4.0)
			print("[InicioGame3D] Luz calibrada: ", l.name, " -> energy: ", l.light_energy)

func _find_and_play_animations(node: Node) -> void:
	if node is AnimationPlayer:
		var player := node as AnimationPlayer
		anim_players.append(player)
		var anim_list: PackedStringArray = player.get_animation_list()
		if anim_list.is_empty():
			return
		
		# Combina todas as trilhas (câmera, porta, personagem) em uma animação unificada
		var combined := Animation.new()
		combined.length = total_duration
		for anim_name in anim_list:
			var anim := player.get_animation(anim_name)
			for t_idx in anim.get_track_count():
				var new_t := combined.add_track(anim.track_get_type(t_idx))
				combined.track_set_path(new_t, anim.track_get_path(t_idx))
				combined.track_set_interpolation_type(new_t, anim.track_get_interpolation_type(t_idx))
				for k_idx in anim.track_get_key_count(t_idx):
					var t := anim.track_get_key_time(t_idx, k_idx)
					var val = anim.track_get_key_value(t_idx, k_idx)
					var trans := anim.track_get_key_transition(t_idx, k_idx)
					combined.track_insert_key(new_t, t, val, trans)
		
		var lib: AnimationLibrary = player.get_animation_library("")
		if not lib:
			lib = AnimationLibrary.new()
			player.add_animation_library("", lib)
		lib.add_animation("iniciogame_full", combined)
		player.play("iniciogame_full")
		print("[InicioGame3D] Reproduzindo iniciogame_full com ", combined.get_track_count(), " trilhas ativas sincronizadas.")
	for child in node.get_children():
		_find_and_play_animations(child)

func _setup_audio() -> void:
	if not audio_player:
		audio_player = AudioStreamPlayer.new()
		add_child(audio_player)
	if ResourceLoader.exists(AUDIO_PATH):
		var stream := load(AUDIO_PATH) as AudioStream
		if stream:
			audio_player.stream = stream
			audio_player.play()

func _start_fade_in() -> void:
	if fade_rect:
		fade_rect.modulate = Color(1, 1, 1, 1)
		var tween := create_tween()
		tween.tween_property(fade_rect, "modulate:a", 0.0, 1.5)

func _process(delta: float) -> void:
	elapsed_time += delta
	_update_subtitles()
	_apply_camera_breathing(delta)

	if elapsed_time >= total_duration and not is_fading_out:
		_finish_intro()

func _apply_camera_breathing(delta: float) -> void:
	if not active_camera:
		return
	# Sutil micro-movimento orgânico de respiração manual da câmera 35mm
	var sway_x := sin(elapsed_time * 1.1) * 0.008
	var sway_y := cos(elapsed_time * 0.85) * 0.008
	active_camera.h_offset = sway_x
	active_camera.v_offset = sway_y

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		if not is_fading_out:
			_finish_intro()

func _update_subtitles() -> void:
	if not subtitle_label:
		return
	var current_text := ""
	for cue in TIMELINE_CUES:
		if elapsed_time >= cue["time"]:
			current_text = cue["text"]
	subtitle_label.text = current_text

func _finish_intro() -> void:
	is_fading_out = true
	if fade_rect:
		var tween := create_tween()
		tween.tween_property(fade_rect, "modulate:a", 1.0, 1.0)
		if audio_player:
			tween.parallel().tween_property(audio_player, "volume_db", -30.0, 1.0)
		tween.tween_callback(self._on_fade_out_completed)
	else:
		_on_fade_out_completed()

func _on_fade_out_completed() -> void:
	if ResourceLoader.exists(NEXT_SCENE):
		get_tree().change_scene_to_file(NEXT_SCENE)
