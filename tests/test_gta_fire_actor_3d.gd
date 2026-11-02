extends SceneTree
## O CJ 3D: modelo real do GTA SA, animações do ped.ifp e o fogo original do jogo.

const ACTOR_SCENE := preload("res://scenes/gta_fire_actor_3d.tscn")
const REQUIRED_SOCKETS := [
	"FireSocket_Torso",
	"FireSocket_Back",
	"FireSocket_ShoulderL",
	"FireSocket_ShoulderR",
	"FireSocket_ArmL",
	"FireSocket_ArmR",
	"FireSocket_LegL",
	"FireSocket_LegR",
]
const CLIPS := [&"sprint_panic", &"EV_dive", &"getup_front", &"IDLE_tired", &"run_player", &"FALL_fall", &"JUMP_launch_R", &"JUMP_glide"]

var failures := 0


func _initialize() -> void:
	var actor := ACTOR_SCENE.instantiate()
	root.add_child(actor)
	await process_frame

	for method in ["play_panic", "play_clip", "reset_actor", "set_effect_strength", "set_sa_strength", "set_smoke",
			"get_lowest_foot_local_y", "is_ground_probe_ready", "advance_panic", "seek_panic_scene_time", "apply_performance",
			"get_lowest_foot_global", "chest_global"]:
		expect(actor.has_method(method), "actor must expose %s" % method)
	expect(actor.get("ready_to_play") == true, "actor contract must initialize")
	expect(actor.find_child("CJ_Rig", true, false) != null, "CJ rig must be present")
	expect(actor.find_child("CJ_Torso", true, false) is MeshInstance3D, "CJ base torso must restore the original arms")
	expect(actor.find_child("CJ_Vest", true, false) is MeshInstance3D, "CJ must wear the original white vest mesh from player.img")
	expect(actor.find_child("CJ_Hands", true, false) is MeshInstance3D, "CJ must have the original hands mesh (hands.dff) from player.img")
	expect(actor.find_child("FireLight", true, false) is OmniLight3D, "fire light must exist")
	expect(actor.find_child("HeatHaze", true, false) is MeshInstance3D, "bounded heat haze must exist")

	# animações originais do ped.ifp dentro do GLB
	var animation_player := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	expect(animation_player != null, "AnimationPlayer must be present")
	for clip in CLIPS:
		expect(animation_player != null and animation_player.has_animation(clip), "GLB must carry the original %s" % clip)

	# o fogo do GTA: um ponto de fogo por osso, com os emissores do effects.fxp
	for socket_name in REQUIRED_SOCKETS:
		expect(actor.find_child(socket_name, true, false) is BoneAttachment3D, "%s must follow a CJ bone" % socket_name)
		var anchor := actor.find_child(socket_name + "_Fire", true, false)
		expect(anchor != null and anchor.find_child("SA_fire", false, false) != null, "%s must carry the GTA fire" % socket_name)
		if anchor != null:
			var emitters := anchor.find_children("*", "GPUParticles3D", true, false)
			expect(not emitters.is_empty(), "%s fire must have emitters" % socket_name)
			for e in emitters:
				var quad := (e as GPUParticles3D).draw_pass_1 as QuadMesh
				var mat := quad.material as StandardMaterial3D if quad != null else null
				expect(mat != null and mat.albedo_texture != null, "%s emitters must use a GTA texture" % socket_name)
	var torso := actor.find_child("FireSocket_Torso_Fire", true, false)
	for system in ["SA_fire_med", "SA_fire_large", "SA_smoke"]:
		expect(torso != null and torso.find_child(system, false, false) != null, "torso must own %s" % system)

	# um sistema por vez no tronco, pela força (como o gta_sa.exe)
	actor.set_sa_strength(0.8)
	expect(_emitting(torso, "SA_fire") and not _emitting(torso, "SA_fire_med") and not _emitting(torso, "SA_fire_large"), "strength 0.8 must use fire only")
	actor.set_sa_strength(1.5)
	expect(not _emitting(torso, "SA_fire") and _emitting(torso, "SA_fire_med") and not _emitting(torso, "SA_fire_large"), "strength 1.5 must use fire_med only")
	actor.set_sa_strength(2.5)
	expect(not _emitting(torso, "SA_fire_med") and _emitting(torso, "SA_fire_large"), "strength 2.5 must use fire_large")
	actor.set_sa_strength(0.0)
	expect(not _emitting(torso, "SA_fire") and not _emitting(torso, "SA_fire_large"), "strength 0 must put the fire out")
	actor.set_smoke(1.0)
	expect(_emitting(torso, "SA_smoke"), "smoke must emit when asked")
	actor.set_smoke(0.0)

	# pés no chão: sonda nos dois pés e poses diferentes ao correr
	expect(actor.is_ground_probe_ready(), "both original GTA foot bones must resolve")
	actor.play_panic()
	var feet: Array[float] = []
	for sample_time in [0.0, 0.08, 0.16, 0.24, 0.32]:
		actor.seek_panic_scene_time(sample_time)
		var foot_y: float = actor.get_lowest_foot_local_y()
		expect(is_finite(foot_y) and foot_y > -2.0 and foot_y < 1.0, "foot sample at %.2f must stay in bounds" % sample_time)
		feet.append(foot_y)
	expect(feet.max() - feet.min() > 0.005, "ground probe must observe distinct sprint_panic support poses")
	for clip in CLIPS:
		actor.play_clip(clip, 0.3)
		expect(animation_player.current_animation == String(clip), "play_clip must pose %s" % clip)

	# sobreposição de cena limitada
	var performance_root := actor.get("performance_root") as Node3D
	var before_position: Vector3 = actor.position
	actor.apply_performance(1.0, 1.0)
	expect(performance_root != null and absf(performance_root.rotation.z) <= 0.181 and performance_root.position.y <= 0.141, "performance overlay must stay bounded")
	expect(actor.position.is_equal_approx(before_position), "performance overlay must not move the actor root")

	actor.reset_actor()
	expect(not animation_player.is_playing(), "reset_actor must stop the animation")
	expect(is_zero_approx(actor.effect_strength) and is_zero_approx(actor.sa_strength), "reset_actor must put the fire out")
	expect(performance_root.position.is_zero_approx() and performance_root.rotation.is_zero_approx(), "reset must clear the overlay")

	if failures == 0:
		print("GTA_FIRE_ACTOR_3D PASS")
		quit(0)
	else:
		push_error("GTA_FIRE_ACTOR_3D failed: %d assertion(s)" % failures)
		quit(1)


func _emitting(holder: Node, system: String) -> bool:
	var node := holder.find_child(system, false, false) if holder != null else null
	if node == null:
		return false
	for e in node.find_children("*", "GPUParticles3D", true, false):
		if (e as GPUParticles3D).emitting:
			return true
	return false


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
