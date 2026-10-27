extends SceneTree

const CAMEO_SCENE := preload("res://scenes/gta_fire_cameo.tscn")

var failures := 0
var completions := 0
var door_open_events := 0
var npc_active_events := 0
var door_active_state := false
var npc_active_state := false


func _initialize() -> void:
	var cameo := CAMEO_SCENE.instantiate()
	root.add_child(cameo)
	await process_frame

	cameo.completed.connect(func(): completions += 1)
	cameo.door_reaction.connect(func(active: bool):
		door_active_state = active
		if active:
			door_open_events += 1
	)
	cameo.npc_reaction.connect(func(active: bool, _intensity: float):
		npc_active_state = active
		if active:
			npc_active_events += 1
	)

	cameo.start_event()
	expect(cameo.is_running(), "start_event must activate the cameo")
	expect(cameo._scream.stream.get_length() > 10.0, "CJ must use the supplied 10.37-second on-fire audio")
	expect(cameo.actor.rotation_degrees.y > 80.0, "CJ must face left while running right-to-left")
	var sampled_support_heights: Array[float] = []
	for grounding_time in [1.1, 3.2, 5.3]:
		cameo.reset_event()
		cameo.start_event()
		cameo.advance_time(grounding_time)
		var grounding_error = cameo.get("grounding_error")
		expect(typeof(grounding_error) == TYPE_FLOAT, "cameo must expose numeric grounding_error")
		if typeof(grounding_error) == TYPE_FLOAT:
			expect(absf(grounding_error) <= 0.025, "CJ sole must meet the floor at %.2f seconds" % grounding_time)
		sampled_support_heights.append(cameo.actor.get_lowest_foot_local_y())
	expect(sampled_support_heights.max() - sampled_support_heights.min() > 0.005, "grounding samples must exercise different animated support poses")
	cameo.reset_event()
	cameo.start_event()
	cameo.advance_time(3.05)
	var stumble_root = cameo.actor.get("performance_root")
	expect(stumble_root is Node3D and absf(stumble_root.rotation.z) >= 0.07,
		"timeline stumble must reach the actor performance root")
	expect(cameo.actor.effect_strength >= 0.95, "stumble must flare the bone-attached fire")
	cameo.reset_event()
	cameo.start_event()
	cameo.advance_time(3.45)
	expect(cameo.grounding_error >= 0.055 and cameo.grounding_error <= 0.145,
		"recovery must allow one short bounded airborne phase")
	var previous_x: float = INF
	for motion_time in [0.5, 1.0, 2.7, 3.05, 3.25, 3.45, 4.4, 5.4, 6.4]:
		cameo.reset_event()
		cameo.start_event()
		cameo.advance_time(motion_time)
		expect(cameo.actor_normalized_x <= previous_x + 0.0001,
			"applied actor travel must never reverse at %.2f" % motion_time)
		previous_x = cameo.actor_normalized_x
	cameo.reset_event()
	cameo.start_event()
	cameo.advance_time(2.9)
	var previous_actor_y: float = cameo.actor.position.y
	for _support_sample in range(10):
		cameo.advance_time(0.055)
		var authored_lift: float = cameo.timeline.sample(cameo.timeline.elapsed).actor_lift * cameo.actor.scale.y
		if authored_lift > 0.025:
			expect(absf(cameo.grounding_error - authored_lift) <= 0.025,
				"authored recovery flight must remain bounded above the floor")
		else:
			expect(absf(cameo.grounding_error) <= 0.025, "support-foot contact must remain grounded")
		expect(absf(cameo.actor.position.y - previous_actor_y) <= cameo.MAX_GROUND_CORRECTION_PER_APPLY + 0.001, "support-foot correction must remain bounded")
		previous_actor_y = cameo.actor.position.y
	cameo.reset_event()
	door_open_events = 0
	npc_active_events = 0
	cameo.start_event()
	cameo.advance_time(1.0)
	expect(is_equal_approx(cameo.actor_normalized_x, 1.0), "actor must enter from the right edge at 1 second")
	cameo.advance_time(2.2)
	expect(cameo.actor_normalized_x > 0.49 and cameo.actor_normalized_x < 0.51, "actor must cross right-to-left")
	expect(is_equal_approx(cameo.camera.size, 6.6), "the isolated 3D camera must remain wide during the game-camera close-up")
	expect(is_zero_approx(cameo.camera.position.x), "the isolated 3D camera must not track CJ independently")
	expect(door_open_events == 1, "door must open exactly once on approach")
	expect(npc_active_events >= 1, "NPC reaction must activate and update with distance")
	cameo.advance_time(7.17)
	expect(completions == 1, "completion must emit once")
	expect(not cameo.is_running(), "cameo must stop after the complete supplied audio")
	cameo.advance_time(3.0)
	expect(completions == 1, "completion must not duplicate after stopping")

	cameo.reset_event()
	expect(not cameo.is_running(), "reset must leave the cameo idle")
	expect(is_equal_approx(cameo.actor_normalized_x, 1.18), "reset must restore the right-side off-screen position")
	var reset_root = cameo.actor.get("performance_root")
	if reset_root is Node3D:
		expect(reset_root.position.is_zero_approx() and reset_root.rotation.is_zero_approx(),
			"cameo reset must clear the actor performance overlay")
	cameo.start_event()
	cameo.advance_time(1.2)
	expect(door_active_state and npc_active_state, "reaction states must activate during crossing")
	cameo.reset_event()
	expect(not door_active_state and not npc_active_state, "reset must release external reaction states")
	cameo.start_event()
	cameo.advance_time(10.37)
	expect(completions == 2, "clean replay must complete once more")

	if failures == 0:
		print("GTA_FIRE_CAMEO_BEHAVIOR PASS")
		quit(0)
	else:
		push_error("GTA_FIRE_CAMEO_BEHAVIOR failed: %d assertion(s)" % failures)
		quit(1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
