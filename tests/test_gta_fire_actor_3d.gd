extends SceneTree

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

var failures := 0


func _initialize() -> void:
	var actor := ACTOR_SCENE.instantiate()
	root.add_child(actor)
	await process_frame

	expect(actor.has_method("play_panic"), "actor must expose play_panic")
	expect(actor.has_method("reset_actor"), "actor must expose reset_actor")
	expect(actor.has_method("set_effect_strength"), "actor must expose set_effect_strength")
	expect(actor.has_method("get_lowest_foot_local_y"), "actor must expose the animated lowest-foot ground probe")
	expect(actor.has_method("is_ground_probe_ready"), "actor must expose ground-probe readiness")
	expect(actor.has_method("advance_panic"), "actor must expose deterministic manual animation advance")
	expect(actor.has_method("seek_panic_scene_time"), "actor must expose deterministic scene-time pose seeking")
	expect(actor.has_method("apply_performance"), "actor must expose a bounded cinematic root overlay")
	expect(actor.get("ready_to_play") == true, "actor contract must initialize")
	expect(actor.find_child("CJ_Rig", true, false) != null, "CJ rig must be present")
	expect(actor.find_child("CJ_Torso", true, false) is MeshInstance3D, "CJ base torso must restore the original arms and hands")
	expect(actor.find_child("CJ_Vest", true, false) is MeshInstance3D, "CJ must wear the original white vest mesh from player.img")
	expect(actor.find_child("EmberTrail", true, false) is GPUParticles3D, "ember trail must exist")
	var ember_trail := actor.find_child("EmberTrail", true, false) as GPUParticles3D
	if ember_trail != null:
		var ember_material := ember_trail.process_material as ParticleProcessMaterial
		expect(ember_material != null and ember_material.direction.x > 0.0, "embers must trail behind a CJ running right-to-left")
	expect(actor.find_child("FireLight", true, false) is OmniLight3D, "fire light must exist")
	expect(actor.find_child("HeatHaze", true, false) is MeshInstance3D, "bounded heat haze must exist")

	for socket_name in REQUIRED_SOCKETS:
		var socket := actor.find_child(socket_name, true, false)
		expect(socket is BoneAttachment3D, "%s must be a BoneAttachment3D" % socket_name)
		if socket is BoneAttachment3D:
			expect(socket.get_child_count() > 0, "%s must own VFX" % socket_name)
			var flames := socket.find_child("Flames", false, false) as GPUParticles3D
			expect(flames != null, "%s must own a flame emitter" % socket_name)
			if flames != null:
				expect(flames.amount <= 7, "%s flames must preserve the actor silhouette" % socket_name)
				var flame_quad := flames.draw_pass_1 as QuadMesh
				expect(flame_quad != null and flame_quad.size.y <= 0.36, "%s flame quads must not cover the full body" % socket_name)

	if actor.has_method("get_lowest_foot_local_y"):
		var idle_foot_y: float = actor.get_lowest_foot_local_y()
		expect(is_finite(idle_foot_y), "idle ground-probe baseline must be finite before playback")
	actor.play_panic()
	await process_frame
	var animation_player := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	expect(animation_player != null, "AnimationPlayer must be present")
	if animation_player != null:
		expect(animation_player.current_animation == "sprint_panic", "play_panic must play sprint_panic")
		expect(animation_player.speed_scale >= 1.4, "the original sprint_panic must run faster for visible desperation")
	if actor.has_method("get_lowest_foot_local_y") and actor.has_method("is_ground_probe_ready") and actor.has_method("seek_panic_scene_time"):
		expect(actor.is_ground_probe_ready(), "both original GTA foot bones must resolve")
		var sampled_feet: Array[float] = []
		for sample_time in [0.0, 0.2, 0.4]:
			actor.seek_panic_scene_time(sample_time)
			var foot_y: float = actor.get_lowest_foot_local_y()
			sampled_feet.append(foot_y)
			expect(is_finite(foot_y), "lowest-foot sample at %.2f must be finite" % sample_time)
			expect(foot_y > -2.0 and foot_y < 1.0, "lowest-foot sample at %.2f must remain in actor-local bounds" % sample_time)
		expect(sampled_feet.max() - sampled_feet.min() > 0.005, "ground probe must observe distinct sprint_panic support poses")
	if actor.has_method("apply_performance"):
		var actor_position_before: Vector3 = actor.position
		var actor_rotation_before: Vector3 = actor.rotation
		actor.apply_performance(4.0, 3.0)
		var performance_root = actor.get("performance_root")
		expect(performance_root is Node3D, "performance overlay must use a dedicated child root")
		if performance_root is Node3D:
			expect(absf(performance_root.rotation.z) <= 0.181, "performance tilt must remain bounded")
			expect(performance_root.position.y <= 0.141, "performance lift must remain bounded")
		expect(actor.position.is_equal_approx(actor_position_before), "performance overlay must not move the gameplay actor root")
		expect(actor.rotation.is_equal_approx(actor_rotation_before), "performance overlay must not rotate the gameplay actor root")
	actor.reset_actor()
	expect(not animation_player.is_playing(), "reset_actor must leave panic animation stopped")
	expect(is_zero_approx(actor.effect_strength), "reset_actor must disable fire effects")
	expect(is_finite(actor.get_lowest_foot_local_y()), "reset ground-probe baseline must remain finite")
	var reset_performance_root = actor.get("performance_root")
	if reset_performance_root is Node3D:
		expect(reset_performance_root.position.is_zero_approx(), "reset must clear cinematic lift")
		expect(reset_performance_root.rotation.is_zero_approx(), "reset must clear cinematic tilt")

	if failures == 0:
		print("GTA_FIRE_ACTOR_3D PASS")
		quit(0)
	else:
		push_error("GTA_FIRE_ACTOR_3D failed: %d assertion(s)" % failures)
		quit(1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
