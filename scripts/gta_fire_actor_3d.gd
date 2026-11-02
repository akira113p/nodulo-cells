class_name GtaFireActor3D
extends Node3D
## O CJ de verdade (player.dff + roupas do player.img do GTA SA do autor, convertido por
## tools/convert_gta_cj_blender.py) com animações originais do ped.ifp e o fogo original
## do jogo (GtaSaFx: effects.fxp + effectsPC.txd). A força do fogo usa a mesma escala do
## gta_sa.exe: até 1 é "fire", até 2 é "fire_med", acima é "fire_large".

const CJ_SCENE := preload("res://assets/models/gta_cameo/cj_fire_cameo.glb")
const SaFx := preload("res://scripts/gta_sa_fx.gd")
const HEAT_HAZE_SHADER := preload("res://assets/shaders/gta_heat_haze.gdshader")
const ANIM_INFO_PATH := "res://assets/models/gta_cameo/cj_animations.json"
## corrida em pânico no ritmo em que o pé acompanha o chão (sem deslizar)
const PANIC_ANIMATION_SPEED := 0.85
const LOOPING := [&"sprint_panic", &"run_player", &"IDLE_tired", &"FALL_fall", &"JUMP_glide"]
const FOOT_BONES := [&"L Foot", &"R Foot"]
const MAX_PERFORMANCE_TILT := 0.18
const MAX_PERFORMANCE_LIFT := 0.14

## osso -> escala do fogo do SA naquele ponto do corpo
const SOCKET_BONES := {
	"FireSocket_Torso": ["Spine 2", 1.0],
	"FireSocket_Back": ["Spine 1", 0.75],
	"FireSocket_ShoulderL": ["Bip01 L Clavicle", 0.55],
	"FireSocket_ShoulderR": ["Bip01 R Clavicle", 0.55],
	"FireSocket_ArmL": ["L UpperArm", 0.42],
	"FireSocket_ArmR": ["R UpperArm", 0.42],
	"FireSocket_LegL": ["L Thigh", 0.45],
	"FireSocket_LegR": ["R Thigh", 0.45],
}

var ready_to_play := false
var performance_root: Node3D
var model: Node3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var effect_strength := 0.0
## força do fogo na escala do GTA SA (0 = apagado)
var sa_strength := 0.0
var smoke_amount := 0.0
var current_clip: StringName = &""
var anim_info: Dictionary = {}
var _panic_active := false
var _panic_scene_time := 0.0
var _fire_light: OmniLight3D
var _heat_haze: MeshInstance3D
var _fire_sets: Array = []   # [{"fire": Node3D, "med": Node3D|null, "large": Node3D|null}]
var _smoke: Node3D
var _foot_bone_indices := PackedInt32Array()
var _flicker := 0.0
## [BoneAttachment3D, Node3D]: o fogo segue a posição do osso, mas fica em pé no mundo
var _anchors: Array = []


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
		var bone_index := skeleton.find_bone(_resolve_bone_name(foot_bone))
		if bone_index >= 0:
			_foot_bone_indices.append(bone_index)
	var f := FileAccess.open(ANIM_INFO_PATH, FileAccess.READ)
	if f != null:
		var parsed = JSON.parse_string(f.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			anim_info = parsed.get("animations", {})
	_build_fire_rig()
	ready_to_play = true
	reset_actor()


func _process(delta: float) -> void:
	_sync_anchors()
	_flicker += delta
	if _fire_light != null:
		var k := 0.82 + 0.18 * sin(_flicker * 31.0) * sin(_flicker * 17.3)
		_fire_light.light_energy = (0.9 + sa_strength * 1.5) * k * (1.0 if sa_strength > 0.02 else 0.0)


## Distância que a animação original andou para a frente (metros, sem a escala do ator).
func clip_forward(clip: StringName, clip_time: float) -> float:
	var info: Dictionary = anim_info.get(String(clip), {})
	var curve: Array = info.get("root_forward_curve", [])
	if curve.is_empty():
		return 0.0
	var frames := clip_time * 30.0
	var total: float = float(curve[curve.size() - 1])
	var length := float(curve.size() - 1)
	var loops := 0.0
	if clip in LOOPING and frames > length:
		loops = floorf(frames / length)
		frames = fmod(frames, length)
	frames = clampf(frames, 0.0, length)
	var i := int(floor(frames))
	var j := mini(i + 1, curve.size() - 1)
	return loops * total + lerpf(float(curve[i]), float(curve[j]), frames - float(i))


func clip_length(clip: StringName) -> float:
	if animation_player != null and animation_player.has_animation(clip):
		return animation_player.get_animation(clip).length
	return float(anim_info.get(String(clip), {}).get("seconds", 1.0))


## Pose da animação original "clip" no instante clip_time (determinístico, para a cena).
func play_clip(clip: StringName, clip_time: float) -> void:
	if animation_player == null or not animation_player.has_animation(clip):
		return
	if current_clip != clip or not animation_player.is_playing():
		animation_player.play(clip)
		animation_player.speed_scale = 1.0
		current_clip = clip
	var length := maxf(animation_player.get_animation(clip).length, 0.001)
	# sem passar do último quadro: no fim exato o AnimationPlayer encerra a animação
	var t := fposmod(clip_time, length) if clip in LOOPING else clampf(clip_time, 0.0, length - 0.0005)
	animation_player.seek(t, true)
	_sync_anchors()


func _sync_anchors() -> void:
	for pair in _anchors:
		var bone: BoneAttachment3D = pair[0]
		var anchor: Node3D = pair[1]
		if is_instance_valid(bone) and is_instance_valid(anchor):
			anchor.global_position = bone.global_position


func play_panic() -> void:
	if not ready_to_play:
		return
	_panic_active = true
	_panic_scene_time = 0.0
	play_clip(&"sprint_panic", 0.0)
	animation_player.speed_scale = PANIC_ANIMATION_SPEED
	set_effect_strength(1.0)


func reset_actor() -> void:
	_panic_active = false
	_panic_scene_time = 0.0
	current_clip = &""
	if animation_player != null:
		animation_player.speed_scale = 1.0
		animation_player.stop()
		animation_player.seek(0.0, true)
	apply_performance(0.0, 0.0)
	set_sa_strength(0.0)
	set_smoke(0.0)
	effect_strength = 0.0


func apply_performance(tilt: float, lift: float) -> void:
	if performance_root == null:
		return
	performance_root.rotation = Vector3(0.0, 0.0, clampf(tilt, -MAX_PERFORMANCE_TILT, MAX_PERFORMANCE_TILT))
	performance_root.position = Vector3(0.0, clampf(lift, 0.0, MAX_PERFORMANCE_LIFT), 0.0)


## Compatibilidade: 0..1 vira a força do SA (1 = "fire_med" leve).
func set_effect_strength(value: float) -> void:
	effect_strength = clampf(value, 0.0, 1.0)
	set_sa_strength(effect_strength * 1.3)


## Força do fogo na escala do jogo: "fire" sempre que acesa, "fire_med" acima de 1 e
## "fire_large" acima de 2 (limites lidos no gta_sa.exe com o REA).
func set_sa_strength(strength: float) -> void:
	sa_strength = maxf(strength, 0.0)
	# como o jogo: só um sistema por vez no tronco, escolhido pela força
	var system := SaFx.system_for_strength(sa_strength) if sa_strength > 0.02 else ""
	var amount := clampf(sa_strength / 0.6, 0.0, 1.0)
	for entry in _fire_sets:
		var torso: bool = entry["med"] != null and entry["large"] != null
		if torso:
			SaFx.set_intensity(entry["fire"], amount if system == "fire" else 0.0)
			SaFx.set_intensity(entry["med"], 1.0 if system == "fire_med" else 0.0)
			SaFx.set_intensity(entry["large"], 1.0 if system == "fire_large" else 0.0)
		else:
			# membros: as línguas de chama do mesmo efeito, mais fracas quando o fogo é pequeno
			SaFx.set_intensity(entry["fire"], amount * 0.75)
			if entry["med"] != null:
				SaFx.set_intensity(entry["med"], 0.8 if system != "fire" and system != "" else 0.0)
	if _heat_haze != null:
		_heat_haze.visible = sa_strength > 0.3


## Fumaça preta do "fire_large" (quando o fogo está apagando).
func set_smoke(amount: float) -> void:
	smoke_amount = clampf(amount, 0.0, 1.0)
	SaFx.set_intensity(_smoke, smoke_amount)


func advance_panic(delta: float) -> void:
	if not _panic_active or animation_player == null:
		return
	seek_panic_scene_time(_panic_scene_time + maxf(delta, 0.0))


func seek_panic_scene_time(time_seconds: float) -> void:
	if animation_player == null or not animation_player.has_animation(&"sprint_panic"):
		return
	_panic_scene_time = maxf(time_seconds, 0.0)
	play_clip(&"sprint_panic", _panic_scene_time * PANIC_ANIMATION_SPEED)
	animation_player.speed_scale = PANIC_ANIMATION_SPEED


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


## Pé mais baixo no mundo 3D (onde fica a pegada queimada).
func get_lowest_foot_global() -> Vector3:
	var best := global_position
	var lowest := INF
	if skeleton == null:
		return best
	for bone_index in _foot_bone_indices:
		var p := skeleton.to_global(skeleton.get_bone_global_pose(bone_index).origin)
		if p.y < lowest:
			lowest = p.y
			best = p
	return best


## Posição de um osso no mundo 3D agora (com a pose e o transform atuais do ator).
func bone_global(bone: String) -> Vector3:
	if skeleton == null:
		return global_position
	var idx := skeleton.find_bone(_resolve_bone_name(bone))
	if idx < 0:
		return global_position
	return skeleton.to_global(skeleton.get_bone_global_pose(idx).origin)


## O peito do CJ (onde o fogo do tronco nasce).
func chest_global() -> Vector3:
	return bone_global("Spine 2")


## Ponto mais baixo do corpo inteiro (para o mergulho e o chão: o peito encosta no piso).
func get_lowest_body_local_y() -> float:
	if skeleton == null:
		return 0.0
	var lowest_y := INF
	for i in range(skeleton.get_bone_count()):
		var p := skeleton.to_global(skeleton.get_bone_global_pose(i).origin)
		lowest_y = minf(lowest_y, to_local(p).y)
	return lowest_y


## Como no jogo, um sistema "fire" completo fica no tronco (o fogo do pedestre); nos
## membros só as línguas de chama (prim "newfirecarbig") para o corpo todo arder.
func _build_fire_rig() -> void:
	for socket_name in SOCKET_BONES:
		var spec: Array = SOCKET_BONES[socket_name]
		var attachment := BoneAttachment3D.new()
		attachment.name = socket_name
		attachment.bone_name = _resolve_bone_name(String(spec[0]))
		skeleton.add_child(attachment)
		var anchor := Node3D.new()
		anchor.name = socket_name + "_Fire"
		add_child(anchor)
		_anchors.append([attachment, anchor])
		var holder: Node3D = anchor
		var s: float = spec[1]
		var torso: bool = socket_name == "FireSocket_Torso"
		var fire := SaFx.build("fire", 0.62 if torso else s * 0.62, [] if torso else ["newfirecarbig"])
		fire.name = "SA_fire"
		SaFx.set_local(fire, true)
		holder.add_child(fire)
		var entry := {"fire": fire, "med": null, "large": null}
		if torso:
			var med := SaFx.build("fire_med", 0.55)
			med.name = "SA_fire_med"
			SaFx.set_local(med, true)
			holder.add_child(med)
			entry["med"] = med
			var large := SaFx.build("fire_large", 0.4, [], ["heathaze", "smoke"])
			large.name = "SA_fire_large"
			SaFx.set_local(large, true)
			holder.add_child(large)
			entry["large"] = large
			_smoke = SaFx.build("fire_large", 0.45, ["smoke"], [])
			_smoke.name = "SA_smoke"
			holder.add_child(_smoke)
			_fire_light = OmniLight3D.new()
			_fire_light.name = "FireLight"
			_fire_light.light_color = Color("ff8a2a")
			_fire_light.omni_range = 3.0
			_fire_light.shadow_enabled = true
			holder.add_child(_fire_light)
			_heat_haze = _make_heat_haze()
			holder.add_child(_heat_haze)
		elif socket_name == "FireSocket_Back":
			var med := SaFx.build("fire_med", 0.45, ["newfirecarbig"])
			med.name = "SA_fire_med"
			SaFx.set_local(med, true)
			holder.add_child(med)
			entry["med"] = med
		_fire_sets.append(entry)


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
