extends SceneTree
## A cena do CJ rodando de verdade: pés no chão nas voltas (inclusive pela frente da cena),
## animações originais, pegadas, os cacos 3D do vidro e o fim com o áudio fornecido.

const CAMEO_SCENE := preload("res://scenes/gta_fire_cameo.tscn")
const Timeline := preload("res://scripts/gta_fire_cameo_timeline.gd")

var failures := 0
var completions := 0
var door_open_events := 0
var npc_active_events := 0
var door_active_state := false
var npc_active_state := false
var footprints := 0
var smashes := 0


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
	cameo.footprint.connect(func(_pos: Vector2, _size: float): footprints += 1)
	cameo.window_smash.connect(func(_pos: Vector2): smashes += 1)

	cameo.start_event()
	expect(cameo.is_running(), "start_event must activate the cameo")
	expect(cameo._scream.stream.get_length() > 10.0, "CJ must use the supplied 10.37-second on-fire audio")
	expect(cameo.actor.rotation_degrees.y > 80.0, "CJ must face left while running right-to-left")
	# pés no chão nas voltas: pela linha dos NPCs e pela frente da cena
	var sampled_support_heights: Array[float] = []
	var t0 := Timeline.turn_time(0)
	var t1 := Timeline.turn_time(1)
	for grounding_time in [1.1, 1.3, (t0 + t1) * 0.5, 5.6]:
		cameo.reset_event()
		cameo.start_event()
		for i in range(int(grounding_time / 0.05)):
			cameo.advance_time(0.05)
		var grounding_error = cameo.get("grounding_error")
		expect(typeof(grounding_error) == TYPE_FLOAT, "cameo must expose numeric grounding_error")
		if typeof(grounding_error) == TYPE_FLOAT:
			expect(absf(grounding_error) <= 0.06, "CJ sole must meet the floor at %.2f seconds (%.3f)" % [grounding_time, grounding_error])
		sampled_support_heights.append(cameo.actor.get_lowest_foot_local_y())
	expect(sampled_support_heights.max() - sampled_support_heights.min() > 0.005, "grounding samples must exercise different animated support poses")

	# animações originais e as voltas: vira de frente para a câmera e passa pela frente da cena
	cameo.reset_event()
	cameo.start_event()
	cameo.advance_time(t0)
	expect(cameo.actor.current_clip == &"sprint_panic", "the laps play the original sprint_panic")
	expect(absf(cameo.actor.rotation_degrees.y) > 150.0, "in the first turn he faces the camera")
	expect(cameo.actor.sa_strength > 1.0, "CJ keeps burning while he runs in circles")
	cameo.advance_time((t1 - t0) * 0.5)
	expect(cameo.actor.position.z > 0.4 and cameo.actor.scale.x > 0.88, "along the front of the scene he is closer to the camera (bigger)")
	expect(cameo.actor_floor_screen_pos().y > 572.0, "and lower on screen, on the floor in front of the NPCs")
	var previous_x: float = INF
	# até a 1ª curva ele só vai para a esquerda
	for motion_time in [0.5, 1.0, 1.5, 2.0, t0 - 0.4]:
		cameo.reset_event()
		cameo.start_event()
		cameo.advance_time(motion_time)
		expect(cameo.actor_normalized_x <= previous_x + 0.0001, "travel to the first turn must not reverse at %.2f" % motion_time)
		previous_x = cameo.actor_normalized_x

	cameo.reset_event()
	door_open_events = 0
	npc_active_events = 0
	footprints = 0
	cameo.start_event()
	cameo.advance_time(0.5)
	expect(not cameo.actor.visible, "CJ must still be behind the emergency door")
	cameo.advance_time(0.5)
	expect(cameo.actor.visible and cameo.actor_normalized_x > 0.85, "CJ must burst out of the emergency door on the right")
	for i in range(int((Timeline.LAUNCH_START - 1.0) / 0.03)):
		cameo.advance_time(0.03)
	expect(footprints >= 12, "every step leaves a burning footprint (%d)" % footprints)
	expect(is_equal_approx(cameo.camera.size, 6.6), "the isolated 3D camera must remain wide during the game-camera close-up")
	expect(is_zero_approx(cameo.camera.position.x), "the isolated 3D camera must not track CJ independently")
	expect(door_open_events == 1, "door must open exactly once on approach")
	expect(npc_active_events >= 1, "NPC reaction must activate and update with distance")
	# o pulo pela janela: animações do pulo correndo do jogo e o vidro estourando em cacos 3D
	cameo.advance_time(Timeline.TAKEOFF + 0.1 - cameo.timeline.elapsed)
	expect(cameo.actor.current_clip == &"JUMP_glide", "he throws himself at the window with the game's running jump")
	expect(not cameo.shards.is_active(), "the glass is still whole in the air")
	cameo.advance_time(Timeline.GLASS_HIT + 0.02 - cameo.timeline.elapsed)
	expect(smashes == 1, "the window smashes once")
	expect(cameo.shards.is_active() and cameo.shards.inside_display.visible, "the glass bursts into real 3D shards")
	for i in range(60):
		cameo.shards.step(0.05, 0.05)
	expect(cameo.shards.resting_count() >= 6, "shards that flew into the reception land on the floor (%d)" % cameo.shards.resting_count())
	var thrown_out := 0
	for s in cameo.shards._shards:
		if not bool(s["inside"]) and (s["node"] as Node3D).position.z < -1.4:
			thrown_out += 1
	expect(thrown_out >= 10, "shards fly out to the street with him (%d)" % thrown_out)
	cameo.advance_time(Timeline.DURATION - cameo.timeline.elapsed)
	expect(completions == 1, "completion must emit once")
	expect(not cameo.is_running(), "cameo must stop after the complete supplied audio")
	cameo.advance_time(3.0)
	expect(completions == 1, "completion must not duplicate after stopping")

	cameo.reset_event()
	expect(not cameo.is_running(), "reset must leave the cameo idle")
	expect(not cameo.shards.is_active(), "reset must clear the shards")
	expect(is_equal_approx(cameo.actor_normalized_x, 1.18), "reset must restore the right-side off-screen position")
	expect(not cameo.actor.visible or is_zero_approx(cameo.actor.sa_strength), "reset must hide the fire")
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
