extends SubViewport
class_name Scranton3DTakes

## Cutscene 3D dirigida pelo mapa de montagem do vídeo de referência. O vídeo
## nunca é exibido: câmera, personagem, roupa e VFX são renderizados no jogo.

const HERO_SCENE := preload("res://assets/models/cutscene/scranton_intern_cinematic.glb")
const SHOT_COUNT := 10

var stage: Node3D
var gold_stage: Node3D
var green_stage: Node3D
var camera: Camera3D
var hero: Node3D
var hero_intern: MeshInstance3D
var hero_suit: MeshInstance3D
var animation_player: AnimationPlayer
var hero_skeleton: Skeleton3D
var current_animation := ""
var current_shot := -1
var ready_to_render := false

var portal_doors: Array[MeshInstance3D] = []
var portal_rings: Array[MeshInstance3D] = []
var transform_ribbons: Array[MeshInstance3D] = []
var transform_sparks: Array[MeshInstance3D] = []
var rope_segments: Array[MeshInstance3D] = []
var throne_tendrils: Array[MeshInstance3D] = []
var burst_rays: Array[MeshInstance3D] = []
var paper_nodes: Array[MeshInstance3D] = []
var throne_front: MeshInstance3D
var gold_backlight: OmniLight3D
var emerald_key: OmniLight3D

var mat_navy: StandardMaterial3D
var mat_floor: StandardMaterial3D
var mat_wall: StandardMaterial3D
var mat_metal: StandardMaterial3D
var mat_dark: StandardMaterial3D
var mat_paper: StandardMaterial3D
var mat_emerald: StandardMaterial3D
var mat_emerald_dim: StandardMaterial3D
var mat_cyan: StandardMaterial3D
var mat_violet: StandardMaterial3D
var mat_gold: StandardMaterial3D
var mat_glass: StandardMaterial3D


func _ready() -> void:
	size = Vector2i(960, 540)
	transparent_bg = false
	use_hdr_2d = true
	msaa_3d = Viewport.MSAA_4X
	screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_build_materials()
	_build_world()
	_build_gold_stage()
	_build_green_stage()
	_build_hero()
	_build_vfx()
	_set_shot_visible(-1)
	ready_to_render = true


func set_cutscene_active(active: bool) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		_set_shot_visible(-1)
		current_shot = -1


func update_shot(shot: int, progress: float, timeline: float) -> void:
	if not ready_to_render or shot < 0 or shot >= SHOT_COUNT:
		return
	if shot != current_shot:
		_set_shot_visible(shot)
		current_shot = shot
	_update_papers(timeline)
	_update_portal(shot, progress, timeline)
	_update_transform_vfx(shot, progress, timeline)
	_update_rope(shot, progress, timeline)
	_update_throne_vfx(shot, progress, timeline)
	_update_hero_and_camera(shot, progress, timeline)


func _build_materials() -> void:
	mat_navy = _make_material(Color("#050b16"), 0.72, 0.12)
	mat_floor = _make_material(Color("#171f2b"), 0.48, 0.34)
	mat_wall = _make_material(Color("#514d45"), 0.84, 0.02)
	mat_metal = _make_material(Color("#303b43"), 0.36, 0.72)
	mat_dark = _make_material(Color("#02060a"), 0.58, 0.42)
	mat_paper = _make_material(Color("#eee7d4"), 0.92, 0.0)
	mat_emerald = _make_material(Color("#21e68d"), 0.18, 0.12, Color("#20ff99"), 7.5)
	mat_emerald_dim = _make_material(Color("#07392b"), 0.42, 0.18, Color("#0c674b"), 0.85)
	mat_cyan = _make_material(Color("#51d9ff"), 0.14, 0.06, Color("#40c9ff"), 6.0)
	mat_violet = _make_material(Color("#b17bff"), 0.18, 0.08, Color("#8d52ff"), 5.5)
	mat_gold = _make_material(Color("#e2aa3a"), 0.24, 0.72, Color("#ffb72c"), 4.0)
	mat_glass = _make_material(Color(0.13, 0.35, 0.31, 0.26), 0.10, 0.05, Color("#0d9c71"), 1.0, true)


func _make_material(
	color: Color,
	roughness: float,
	metallic: float,
	emission := Color.BLACK,
	emission_energy := 0.0,
	transparent := false
) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if emission_energy > 0.0:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = emission_energy
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _build_world() -> void:
	stage = Node3D.new()
	stage.name = "LokiReferenceCinematicStage"
	add_child(stage)

	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#010307")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#19394a")
	environment.ambient_light_energy = 0.43
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 1.15
	world_environment.environment = environment
	stage.add_child(world_environment)

	camera = Camera3D.new()
	camera.name = "ReferenceMatchedCamera"
	camera.fov = 43.0
	camera.near = 0.04
	camera.far = 80.0
	camera.current = true
	stage.add_child(camera)

	var warm_key := DirectionalLight3D.new()
	warm_key.rotation_degrees = Vector3(-42, -26, 0)
	warm_key.light_color = Color("#ffd092")
	warm_key.light_energy = 1.9
	warm_key.shadow_enabled = true
	stage.add_child(warm_key)

	var cool_rim := DirectionalLight3D.new()
	cool_rim.rotation_degrees = Vector3(-28, 152, 0)
	cool_rim.light_color = Color("#38ffad")
	cool_rim.light_energy = 1.15
	stage.add_child(cool_rim)


func _build_gold_stage() -> void:
	gold_stage = Node3D.new()
	gold_stage.name = "GoldenArchiveCauseway"
	stage.add_child(gold_stage)
	_box(gold_stage, "Causeway", Vector3(0, -0.18, -0.8), Vector3(7.4, 0.34, 13.0), mat_floor)
	_box(gold_stage, "ArchiveBackWall", Vector3(0, 2.8, -5.15), Vector3(10.5, 5.8, 0.25), mat_wall)
	for side in [-1.0, 1.0]:
		for row in range(5):
			var x: float = side * (2.7 + (row % 2) * 0.9)
			var z := -3.9 + row * 1.65
			_box(gold_stage, "DunderCabinet", Vector3(x, 0.72, z), Vector3(1.15, 1.45, 0.72), mat_metal)
			for drawer in range(3):
				_box(gold_stage, "Drawer", Vector3(x, 0.29 + drawer * 0.45, z + 0.38), Vector3(0.82, 0.29, 0.035), mat_dark)

	_box(gold_stage, "PortalFrameTop", Vector3(0, 4.43, -4.82), Vector3(4.25, 0.32, 0.42), mat_gold)
	_box(gold_stage, "PortalFrameLeft", Vector3(-1.98, 2.25, -4.82), Vector3(0.30, 4.36, 0.42), mat_gold)
	_box(gold_stage, "PortalFrameRight", Vector3(1.98, 2.25, -4.82), Vector3(0.30, 4.36, 0.42), mat_gold)
	portal_doors.append(_box(gold_stage, "PortalDoorLeft", Vector3(-0.94, 2.25, -4.69), Vector3(1.72, 4.08, 0.18), mat_metal))
	portal_doors.append(_box(gold_stage, "PortalDoorRight", Vector3(0.94, 2.25, -4.69), Vector3(1.72, 4.08, 0.18), mat_metal))

	var sign := Label3D.new()
	sign.text = "DUNDER MIFFLIN  •  ARQUIVO DAS HISTÓRIAS"
	sign.position = Vector3(0, 4.82, -4.59)
	sign.font_size = 42
	sign.pixel_size = 0.0047
	sign.modulate = Color("#f6d27b")
	sign.outline_modulate = Color("#07101a")
	sign.outline_size = 8
	gold_stage.add_child(sign)

	for i in range(6):
		var torus := TorusMesh.new()
		torus.inner_radius = 1.74 + i * 0.17
		torus.outer_radius = 1.79 + i * 0.17
		torus.rings = 48
		torus.ring_segments = 8
		torus.material = mat_gold if i % 2 == 0 else mat_emerald
		var ring := MeshInstance3D.new()
		ring.name = "TemporalPortalRing_%02d" % i
		ring.mesh = torus
		ring.position = Vector3(0, 2.25, -4.45 + i * 0.012)
		ring.rotation_degrees = Vector3(90, 0, 0)
		gold_stage.add_child(ring)
		portal_rings.append(ring)

	gold_backlight = OmniLight3D.new()
	gold_backlight.position = Vector3(0, 2.35, -4.25)
	gold_backlight.light_color = Color("#ffb73e")
	gold_backlight.light_energy = 9.0
	gold_backlight.omni_range = 9.5
	gold_backlight.shadow_enabled = true
	gold_stage.add_child(gold_backlight)
	_add_papers(gold_stage, 40, Vector3(7.0, 5.2, 10.0), Vector3(0, 2.5, -0.8), 771)


func _build_green_stage() -> void:
	green_stage = Node3D.new()
	green_stage.name = "EmeraldTimelineChamber"
	stage.add_child(green_stage)
	_box(green_stage, "DarkPlatform", Vector3(0, -0.18, -2.1), Vector3(10.0, 0.34, 10.0), mat_dark)
	for i in range(7):
		var radius := 1.6 + i * 0.72
		var torus := TorusMesh.new()
		torus.inner_radius = radius
		torus.outer_radius = radius + 0.035
		torus.rings = 48
		torus.ring_segments = 6
		torus.material = mat_emerald if i % 2 == 0 else mat_cyan
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.position = Vector3(0, 2.1, -4.5 - i * 0.15)
		ring.rotation_degrees = Vector3(90, 0, 0)
		green_stage.add_child(ring)

	for level in range(4):
		for side in [-1.0, 1.0]:
			var x: float = side * (0.72 + level * 0.38)
			var y := 0.38 + level * 0.34
			_box(green_stage, "ThroneDrawer", Vector3(x, y, -3.15), Vector3(1.02, 0.64, 0.90), mat_metal)
			_box(green_stage, "ThroneDrawerFace", Vector3(x, y, -2.68), Vector3(0.68, 0.21, 0.035), mat_dark)
	_box(green_stage, "ThroneBack", Vector3(0, 1.85, -3.48), Vector3(1.75, 3.15, 0.50), mat_metal)
	_box(green_stage, "ThroneSeat", Vector3(0, 0.83, -2.75), Vector3(1.90, 0.30, 1.30), mat_dark)
	throne_front = _box(green_stage, "ThroneFrontOccluder", Vector3(0, 0.35, -2.12), Vector3(2.15, 0.72, 0.30), mat_dark)
	_cylinder(green_stage, "DundieStem", Vector3(0, 3.85, -3.28), 0.11, 0.64, mat_gold)
	_sphere(green_stage, "DundieHead", Vector3(0, 4.24, -3.28), 0.26, mat_gold)
	_box(green_stage, "DundieBase", Vector3(0, 3.48, -3.28), Vector3(0.78, 0.16, 0.48), mat_gold)

	emerald_key = OmniLight3D.new()
	emerald_key.position = Vector3(0, 2.2, -2.1)
	emerald_key.light_color = Color("#28ffa0")
	emerald_key.light_energy = 7.5
	emerald_key.omni_range = 12.0
	emerald_key.shadow_enabled = true
	green_stage.add_child(emerald_key)
	_add_papers(green_stage, 32, Vector3(9.0, 6.0, 8.0), Vector3(0, 2.7, -2.7), 991)


func _build_hero() -> void:
	hero = HERO_SCENE.instantiate() as Node3D
	hero.name = "TripoCinematicHero"
	hero.scale = Vector3.ONE * 1.78
	stage.add_child(hero)
	hero_intern = hero.find_child("Hero_Intern", true, false) as MeshInstance3D
	hero_suit = hero.find_child("Hero_Suit", true, false) as MeshInstance3D
	animation_player = hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
	hero_skeleton = hero.find_child("Skeleton3D", true, false) as Skeleton3D
	if hero_intern == null or hero_suit == null or animation_player == null or hero_skeleton == null:
		push_error("CINEMATIC_HERO_CONTRACT: wardrobe meshes or AnimationPlayer missing")
		return
	hero_intern.visible = true
	hero_suit.visible = false


func _build_vfx() -> void:
	for i in range(30):
		var material: Material = mat_emerald
		if i % 3 == 1:
			material = mat_cyan
		elif i % 3 == 2:
			material = mat_violet
		var segment := _cylinder(stage, "WardrobeRibbon_%02d" % i, Vector3.ZERO, 0.022 + (i % 3) * 0.006, 1.0, material)
		transform_ribbons.append(segment)
	for i in range(22):
		var spark := _sphere(stage, "WardrobeSpark_%02d" % i, Vector3.ZERO, 0.035 + (i % 4) * 0.009, mat_gold if i % 4 == 0 else mat_emerald)
		transform_sparks.append(spark)
	for i in range(32):
		rope_segments.append(_cylinder(stage, "TemporalRope_%02d" % i, Vector3.ZERO, 0.028, 1.0, mat_emerald))
	for i in range(42):
		var tendril_material: Material = mat_emerald_dim
		if i % 7 == 0:
			tendril_material = mat_cyan
		elif i % 5 == 0:
			tendril_material = mat_emerald
		throne_tendrils.append(_cylinder(stage, "ThroneTendril_%02d" % i, Vector3.ZERO, 0.026, 1.0, tendril_material))
	for i in range(48):
		burst_rays.append(_cylinder(stage, "EmeraldBurst_%02d" % i, Vector3.ZERO, 0.018 + (i % 4) * 0.006, 1.0, mat_emerald if i % 2 else mat_gold))


func _set_shot_visible(shot: int) -> void:
	var active := shot >= 0
	gold_stage.visible = active and shot <= 6
	green_stage.visible = active and shot >= 7
	hero.visible = active
	for node in transform_ribbons + transform_sparks + rope_segments + throne_tendrils + burst_rays:
		node.visible = false
	if active:
		_set_wardrobe(shot <= 2)


func _set_wardrobe(show_intern: bool) -> void:
	if hero_intern != null:
		hero_intern.visible = show_intern
	if hero_suit != null:
		hero_suit.visible = not show_intern


func _play_sampled(animation_name: String, time: float, speed := 1.0, looping := true) -> void:
	if animation_player == null or not animation_player.has_animation(animation_name):
		return
	if current_animation != animation_name:
		animation_player.play(animation_name)
		current_animation = animation_name
	var length := animation_player.get_animation(animation_name).length
	var sample := time * speed
	if looping:
		sample = fposmod(sample, maxf(length, 0.001))
	else:
		sample = clampf(sample, 0.0, length)
	animation_player.seek(sample, true)


func _update_hero_and_camera(shot: int, progress: float, timeline: float) -> void:
	if hero_skeleton != null:
		hero_skeleton.clear_bones_global_pose_override()
	camera.fov = 43.0
	match shot:
		0:
			_set_wardrobe(true)
			_play_sampled("Walk", timeline, 1.0)
			hero.position = Vector3(0, 0, lerpf(-4.0, -3.15, progress))
			hero.rotation.y = 0.0
			camera.position = Vector3(0.0, 1.75, lerpf(7.4, 6.25, progress))
			_camera_look(hero.position + Vector3(0, 0.94, 0))
		1:
			_set_wardrobe(true)
			_play_sampled("Walk", timeline, 1.0)
			hero.position = Vector3(0, 0, lerpf(-2.0, -1.35, progress))
			hero.rotation.y = 0.0
			camera.fov = 38.0
			camera.position = Vector3(0.18, 1.55, lerpf(4.15, 3.65, progress))
			_camera_look(hero.position + Vector3(0, 0.98, 0))
		2:
			_set_wardrobe(true)
			_play_sampled("Walk", timeline, 1.0)
			hero.position = Vector3(0, 0, lerpf(-1.05, -0.20, progress))
			hero.rotation.y = 0.0
			camera.fov = 34.0
			camera.position = Vector3(-0.12, 1.52, lerpf(3.05, 2.62, progress))
			_camera_look(hero.position + Vector3(0, 1.02, 0))
		3:
			_set_wardrobe(progress < 0.49)
			_play_sampled("Walk" if progress < 0.58 else "TemporalReach", timeline, 0.92)
			hero.position = Vector3(lerpf(-0.85, 0.92, progress), 0, -0.55)
			# Perfil lateral como no take longo do vídeo, sem atravessar os armários.
			hero.rotation.y = PI * 0.5
			camera.fov = 40.0
			camera.position = Vector3(hero.position.x, 1.47, 3.15)
			_camera_look(hero.position + Vector3(0, 0.95, 0))
		4:
			_set_wardrobe(false)
			_play_sampled("TemporalReach", (timeline - 8.52) + 0.35, 0.86, false)
			hero.position = Vector3(0, 0, -0.55)
			hero.rotation.y = 0.0
			camera.fov = 31.0
			camera.position = Vector3(0.0, 1.57, lerpf(2.25, 1.82, progress))
			_camera_look(hero.position + Vector3(0, 1.14, 0))
		5:
			_set_wardrobe(false)
			_play_sampled("TemporalReach", (timeline - 9.52) + 0.95, 0.92, false)
			hero.position = Vector3(0, 0, -0.48)
			hero.rotation.y = 0.0
			camera.fov = 27.0
			camera.position = Vector3(0.06, 1.64, 1.58)
			_camera_look(hero.position + Vector3(0, 1.18, 0))
		6:
			_set_wardrobe(false)
			_play_sampled("TemporalReach", (timeline - 10.19) + 1.46, 0.9, false)
			hero.position = Vector3(0, 0, -0.44)
			hero.rotation.y = 0.0
			camera.fov = 30.0
			camera.position = Vector3(-0.10, 1.52, 1.72)
			_camera_look(hero.position + Vector3(0, 1.08, 0))
		7:
			_set_wardrobe(false)
			_play_sampled("TemporalReach", (timeline - 10.71) + 0.2, 0.62)
			hero.position = Vector3(0.05, 0, -2.05)
			hero.rotation.y = -0.20
			camera.fov = 37.0
			camera.position = Vector3(1.35, 1.55, 1.15)
			_camera_look(hero.position + Vector3(0, 1.05, 0))
		8:
			_set_wardrobe(false)
			_play_sampled("ExecutiveStillness", timeline - 12.76, 0.56)
			hero.position = Vector3(0, -0.12, -2.78)
			hero.rotation.y = 0.0
			camera.fov = 44.0
			camera.position = Vector3(0.0, 1.92, lerpf(5.8, 4.8, progress))
			_camera_look(Vector3(0, 1.12, -2.95))
		9:
			_set_wardrobe(false)
			_play_sampled("ExecutiveStillness", timeline - 16.05 + 1.0, 0.42)
			hero.position = Vector3(0, -0.12, -2.78)
			hero.rotation.y = 0.0
			camera.fov = 27.0
			camera.position = Vector3(0.08, 1.48, lerpf(1.65, 1.22, progress))
			_camera_look(Vector3(0, 1.10, -2.72))
	if shot in [4, 5, 6]:
		_pose_story_reach(0.72 + progress * 0.22)


func _pose_story_reach(weight: float) -> void:
	# Conserva tronco/pernas da animação Tripo e dirige os dois braços para a
	# lente, copiando a silhueta do close em que Loki segura as linhas do tempo.
	for side in [-1.0, 1.0]:
		var prefix := "Left" if side > 0.0 else "Right"
		var arm_index := hero_skeleton.find_bone("mixamorig_%sArm" % prefix)
		var forearm_index := hero_skeleton.find_bone("mixamorig_%sForeArm" % prefix)
		var hand_index := hero_skeleton.find_bone("mixamorig_%sHand" % prefix)
		if arm_index < 0 or forearm_index < 0 or hand_index < 0:
			continue
		var arm_pose := hero_skeleton.get_bone_global_pose(arm_index)
		var elbow_pose := hero_skeleton.get_bone_global_pose(forearm_index)
		var current_arm := (elbow_pose.origin - arm_pose.origin).normalized()
		var desired_arm := Vector3(side * 0.16, 0.10, 1.0).normalized()
		var arm_swing := Quaternion(current_arm, desired_arm)
		var aimed_arm := Transform3D(Basis(arm_swing) * arm_pose.basis, arm_pose.origin)
		hero_skeleton.set_bone_global_pose_override(arm_index, aimed_arm, weight, true)

		var forearm_pose := hero_skeleton.get_bone_global_pose(forearm_index)
		var hand_pose := hero_skeleton.get_bone_global_pose(hand_index)
		var current_forearm := (hand_pose.origin - forearm_pose.origin).normalized()
		var desired_forearm := Vector3(side * 0.07, 0.02, 1.0).normalized()
		var forearm_swing := Quaternion(current_forearm, desired_forearm)
		var aimed_forearm := Transform3D(Basis(forearm_swing) * forearm_pose.basis, forearm_pose.origin)
		hero_skeleton.set_bone_global_pose_override(forearm_index, aimed_forearm, weight, true)


func _camera_look(target: Vector3) -> void:
	if camera.position.distance_to(target) > 0.01:
		camera.look_at(target, Vector3.UP)


func _update_portal(shot: int, progress: float, timeline: float) -> void:
	var active := shot <= 3
	for i in range(portal_rings.size()):
		var ring := portal_rings[i]
		ring.visible = active
		ring.rotation_degrees.z = timeline * (15.0 + i * 2.7) * (-1.0 if i % 2 else 1.0)
		var pulse := 1.0 + sin(timeline * 4.0 + i) * 0.025
		ring.scale = Vector3(pulse, pulse, pulse)
	var opening := clampf(timeline / 1.05, 0.0, 1.0)
	portal_doors[0].position.x = -0.94 - ease(opening, -2.0) * 1.65
	portal_doors[1].position.x = 0.94 + ease(opening, -2.0) * 1.65
	gold_backlight.light_energy = 8.0 + sin(timeline * 4.6) * 1.8
	if shot in [4, 5, 6]:
		gold_backlight.position = hero.position + Vector3(0, 1.55, -1.7)
		gold_backlight.light_energy = 14.0 + progress * 6.0


func _update_transform_vfx(shot: int, progress: float, timeline: float) -> void:
	var active := shot == 3
	var center := hero.position + Vector3(0, 0.95, 0)
	var strength := smoothstep(0.0, 0.16, progress) * (1.0 - smoothstep(0.48, 0.70, progress))
	for i in range(transform_ribbons.size()):
		var segment := transform_ribbons[i]
		segment.visible = active and strength > float(i % 5) * 0.18
		if not active:
			continue
		var rank := float(i) / float(transform_ribbons.size())
		var angle := rank * TAU * 3.0 + timeline * (2.2 + (i % 4) * 0.18)
		var y0 := -0.78 + rank * 1.56
		var radius := 0.28 + strength * (0.30 + 0.08 * sin(i * 2.1))
		var start := center + Vector3(cos(angle) * radius, y0, sin(angle) * radius)
		var end := center + Vector3(cos(angle + 0.62) * (radius + 0.13), y0 + 0.24, sin(angle + 0.62) * (radius + 0.13))
		_set_segment(segment, start, end, 0.014 + strength * 0.026)
	for i in range(transform_sparks.size()):
		var spark := transform_sparks[i]
		spark.visible = active and strength > float(i % 4) * 0.22
		if not active:
			continue
		var angle := float(i) / transform_sparks.size() * TAU + timeline * (1.5 + (i % 3) * 0.2)
		var radius := 0.45 + strength * 0.48 + (i % 4) * 0.05
		spark.position = center + Vector3(cos(angle) * radius, -0.72 + fmod(i * 0.31 + timeline * 0.34, 1.52), sin(angle) * radius)
		spark.scale = Vector3.ONE * (0.65 + strength * 0.85)


func _update_rope(shot: int, progress: float, timeline: float) -> void:
	var active := shot == 7
	var center := hero.position + Vector3(0.34, 1.03, 0.28)
	for i in range(rope_segments.size()):
		var segment := rope_segments[i]
		segment.visible = active
		if not active:
			continue
		var a0 := float(i) / rope_segments.size() * TAU
		var a1 := float(i + 1) / rope_segments.size() * TAU
		var radius := 0.39 + sin(timeline * 4.0 + i * 0.55) * 0.035
		var start := center + Vector3(cos(a0) * radius, sin(a0) * 0.38, sin(a0 * 2.0 + timeline) * 0.18)
		var end := center + Vector3(cos(a1) * radius, sin(a1) * 0.38, sin(a1 * 2.0 + timeline) * 0.18)
		_set_segment(segment, start, end, 0.025 + 0.008 * sin(timeline * 7.0 + i))


func _update_throne_vfx(shot: int, progress: float, timeline: float) -> void:
	var active := shot >= 8
	var origin := Vector3(0, 1.45, -3.28)
	for i in range(throne_tendrils.size()):
		var segment := throne_tendrils[i]
		segment.visible = active
		if not active:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var rank := float(i) / float(throne_tendrils.size() - 1)
		var wave := sin(timeline * 1.3 + i * 0.77) * 0.20
		var end := origin + Vector3(side * (1.15 + rank * 6.3), 0.3 + rank * 4.3 + wave, -0.45 - rank * 2.6)
		var start := origin + Vector3(side * 0.18, rank * 0.92, 0)
		_set_segment(segment, start, end, 0.020 + (1.0 - rank) * 0.055)

	var burst := clampf(1.0 - absf(timeline - 15.28) / 0.56, 0.0, 1.0)
	for i in range(burst_rays.size()):
		var ray := burst_rays[i]
		ray.visible = active and burst > 0.01
		if not ray.visible:
			continue
		var angle := float(i) / burst_rays.size() * TAU
		var tilt := -0.65 + float(i % 9) / 8.0 * 1.3
		var direction := Vector3(cos(angle) * cos(tilt), sin(tilt), sin(angle) * cos(tilt)).normalized()
		var start := origin + direction * 0.16
		var end := origin + direction * (1.2 + burst * (5.5 + (i % 5) * 0.45))
		_set_segment(ray, start, end, 0.014 + burst * 0.05)
	emerald_key.light_energy = 7.0 + burst * 21.0 + sin(timeline * 3.0) * 0.8
	if throne_front != null:
		throne_front.visible = active


func _add_papers(parent: Node3D, count: int, spread: Vector3, center: Vector3, seed_offset: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19940324 + seed_offset
	for i in range(count):
		var pos := center + Vector3(
			rng.randf_range(-spread.x, spread.x),
			rng.randf_range(-spread.y, spread.y),
			rng.randf_range(-spread.z, spread.z)
		) * 0.5
		var paper := _box(parent, "FloatingPaper_%03d" % i, pos, Vector3(rng.randf_range(0.12, 0.24), 0.012, rng.randf_range(0.16, 0.31)), mat_paper)
		paper.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		paper.set_meta("base_position", pos)
		paper.set_meta("phase", rng.randf() * TAU)
		paper.set_meta("speed", rng.randf_range(0.50, 1.35))
		paper_nodes.append(paper)


func _update_papers(timeline: float) -> void:
	for paper in paper_nodes:
		if not paper.get_parent_node_3d().visible:
			continue
		var base: Vector3 = paper.get_meta("base_position")
		var phase: float = float(paper.get_meta("phase"))
		var speed: float = float(paper.get_meta("speed"))
		paper.position = base + Vector3(
			sin(timeline * speed + phase) * 0.26,
			cos(timeline * speed * 0.72 + phase) * 0.20,
			sin(timeline * 0.52 + phase) * 0.29
		)
		paper.rotation += Vector3(0.007, 0.013, 0.010) * speed


func _set_segment(instance: MeshInstance3D, start: Vector3, finish: Vector3, radius: float) -> void:
	var direction := finish - start
	if direction.length_squared() < 0.00001:
		return
	var mesh := instance.mesh as CylinderMesh
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = direction.length()
	instance.position = (start + finish) * 0.5
	instance.quaternion = Quaternion(Vector3.UP, direction.normalized())


func _box(parent: Node, label: String, pos: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return instance


func _cylinder(parent: Node, label: String, pos: Vector3, radius: float, height: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return instance


func _sphere(parent: Node, label: String, pos: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)
	return instance
