extends SceneTree

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Timeline := preload("res://scripts/gta_fire_cameo_timeline.gd")

var failures := 0


func _initialize() -> void:
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame

	var cameo := game.get_node_or_null("GtaFireCameo") as GtaFireCameo
	expect(cameo != null, "game must own GtaFireCameo")
	if cameo == null:
		quit(1)
		return
	expect(not game.intro_active, "the game must start directly without The Office opening")
	expect(cameo.is_running(), "cameo must start directly when the game opens")
	var old_intro_key := InputEventKey.new()
	old_intro_key.keycode = KEY_O
	old_intro_key.pressed = true
	game._unhandled_input(old_intro_key)
	expect(not game.intro_active, "the removed opening must not return through the old O shortcut")
	expect(cameo.is_running(), "the removed opening shortcut must not interrupt the CJ scene")

	cameo.set_process(false)
	var viewport_width: float = game.get_viewport_rect().size.x
	var normal_camera_x: float = clampf(game.player.position.x, viewport_width * 0.5, maxf(viewport_width * 0.5, game.room_width - viewport_width * 0.5))
	cameo.reset_event()
	cameo.start_event()
	cameo.advance_time(0.70)
	game._process(0.0)
	expect(absf(game.camera.position.x - normal_camera_x) < 3.0,
		"documentary camera must initially miss the unexpected entrance")
	cameo.reset_event()
	cameo.start_event()
	cameo.advance_time(1.20)
	game._process(0.0)
	var catch_state = cameo.timeline.sample(1.20)
	var catch_half_w: float = viewport_width / (2.0 * game.camera.zoom.x)
	var expected_catch_x := clampf(catch_state.camera_focus_x * game.room_width, catch_half_w, maxf(catch_half_w, game.room_width - catch_half_w))
	expect(absf(game.camera.position.x - expected_catch_x) < 3.0,
		"camera must catch up using the authored focus instead of direct CJ tracking")
	expect(catch_state.camera_focus_x > catch_state.actor_x,
		"catch-up framing must remain briefly behind a left-moving CJ")
	# voltas em plano aberto: a recepção inteira no quadro
	var laps_t := (Timeline.turn_time(0) + Timeline.turn_time(1)) * 0.5 + 0.4
	cameo.reset_event()
	cameo.start_event()
	cameo.advance_time(laps_t)
	game._process(0.0)
	expect(game.camera.zoom.x < 1.1, "the laps play in a wide shot (zoom %.2f)" % game.camera.zoom.x)

	# close na 1ª curva, de cara para a câmera
	var close_t := Timeline.turn_time(0)
	cameo.reset_event()
	cameo.start_event()
	cameo.advance_time(close_t)
	game._process(0.0)
	expect(game.camera.zoom.x > 1.45, "the main game camera must perform the CJ close-up")
	var close_half_w: float = viewport_width / (2.0 * game.camera.zoom.x)
	var cinematic_x: float = clampf(cameo.timeline.sample(close_t).camera_focus_x * game.room_width, close_half_w, maxf(close_half_w, game.room_width - close_half_w))
	expect(absf(game.camera.position.x - cinematic_x) < 3.0, "the main game camera must track CJ during the close-up")
	expect(game.camera.position.y > 410.0, "the main game camera must frame CJ near the office floor")
	var letterbox_amount = cameo.get("letterbox_amount")
	var step_impact = cameo.get("step_impact")
	expect(letterbox_amount != null and letterbox_amount > 0.95, "close shot must activate cinematic letterbox")
	expect(step_impact != null and step_impact >= 0.0, "close shot must retain a normalized legacy footstep signal")
	var top_bar := cameo.find_child("TopBar", true, false) as ColorRect
	var bottom_bar := cameo.find_child("BottomBar", true, false) as ColorRect
	expect(top_bar != null and top_bar.size.y >= 40.0, "top cinematic bar must be visible during the close shot")
	expect(bottom_bar != null and bottom_bar.size.y >= 40.0, "bottom cinematic bar must be visible during the close shot")
	expect(is_equal_approx(cameo.camera.size, 6.6), "the 3D overlay camera must stay wide while the whole game view zooms")
	# a recepcionista leva o susto quando ele faz a curva na frente do balcão
	var guilhermina: Dictionary = game.gta_scares.get("recepcionista", {})
	expect(not guilhermina.is_empty() and float(guilhermina["amt"]) >= 0.9, "Guilhermina gets scared when he turns in front of the desk")

	# o vidro estourando dá um tranco na câmera
	cameo.reset_event()
	cameo.start_event()
	cameo.advance_time(Timeline.GLASS_HIT + 0.05)
	game._process(0.0)
	expect(absf(game.camera.rotation) > 0.003 and absf(game.camera.rotation) <= 0.0061, "the glass smash adds one bounded cinematic camera impulse")

	# sustos: o Pac-Man (do lado da porta de emergência) primeiro, a recepcionista ainda não
	cameo.reset_event()
	game.gta_scares.clear()
	cameo.start_event()
	cameo.advance_time(1.1)
	game._process(0.0)
	var pacman: Dictionary = game.gta_scares.get("ssf2_pacman", {})
	var first_desk: Dictionary = game.gta_scares.get("recepcionista", {})
	expect(not pacman.is_empty() and float(pacman["amt"]) >= 0.9 and int(pacman["count"]) == 1, "Pac-Man jumps first: CJ bursts out right next to him")
	expect(first_desk.is_empty() or float(first_desk["amt"]) <= 0.05, "the receptionist is not scared before he gets there")
	expect(game.gta_scare_hop("ssf2_pacman") >= 0.0, "scare hop must be bounded")
	game._process(0.2)
	expect(game.gta_scare_hop("ssf2_pacman") > 20.0, "Pac-Man hops in fright")
	cameo.reset_event()
	cameo.start_event()
	var hold_t := Timeline.TAKEOFF + 0.14
	cameo.advance_time(hold_t)
	game._process(0.0)
	var hold_state = cameo.timeline.sample(hold_t)
	var hold_half_w: float = viewport_width / (2.0 * game.camera.zoom.x)
	var expected_hold_x := clampf(hold_state.camera_focus_x * game.room_width, hold_half_w, maxf(hold_half_w, game.room_width - hold_half_w))
	expect(absf(game.camera.position.x - expected_hold_x) < 3.0,
		"camera must follow CJ back to the reception window")
	expect(game.camera.zoom.x > 1.10 and game.camera.zoom.x < 1.45,
		"the window leap uses a moderate push-in, not the close-up zoom")
	for id in game.gta_scares:
		var amt := float(game.gta_scares[id]["amt"])
		expect(amt >= 0.0 and amt <= 1.0, "%s scare must remain bounded" % id)
	cameo.reset_event()
	game._process(0.0)
	expect(game.camera.zoom.is_equal_approx(Vector2.ONE), "reset during close must restore neutral zoom")
	expect(is_zero_approx(game.camera.rotation), "reset during close must restore neutral camera roll")
	expect(is_zero_approx(cameo.letterbox_amount) and is_zero_approx(cameo.step_impact), "reset during close must clear cinematic state")
	expect(top_bar != null and is_zero_approx(top_bar.size.y), "reset during close must clear top bar")
	expect(bottom_bar != null and is_zero_approx(bottom_bar.size.y), "reset during close must clear bottom bar")

	cameo.start_event()
	game._process(0.0)

	cameo.advance_time(2.5)
	var cameo_x: float = cameo.actor_normalized_x * game.room_width
	game.player.position.x = cameo_x
	game.player.velocity.x = game.player.roll_speed
	game.player.is_rolling = true
	game.player.roll_timer = game.player.roll_duration_max
	var position_before_overlap: Vector2 = game.player.position
	var velocity_before_overlap: Vector2 = game.player.velocity
	var roll_timer_before_overlap: float = game.player.roll_timer
	var collision_blocked: bool = game._apply_gta_cameo_collision_block()
	expect(not collision_blocked, "CJ cameo must be visual-only and never block overlap")
	expect(game.player.position.is_equal_approx(position_before_overlap), "CJ must not push the player")
	expect(game.player.velocity.is_equal_approx(velocity_before_overlap), "CJ must not alter player momentum")
	expect(game.player.is_rolling, "CJ must not cancel an active roll")
	expect(is_equal_approx(game.player.roll_timer, roll_timer_before_overlap), "CJ must not alter roll timing")
	expect(not game.is_player_control_frozen(), "CJ overlap must not freeze player control")
	game._try_interact()
	expect(game.pending_door.is_empty(), "interaction must stay disabled while the cameo runs")

	cameo.advance_time(2.5)
	expect(cameo.is_running(), "cameo must keep running while the supplied audio is playing")
	cameo.advance_time(5.37)
	game._process(0.0)
	expect(not cameo.is_running(), "cameo must finish")
	expect(game.camera.zoom.is_equal_approx(Vector2.ONE), "main camera must return to normal after the mini-cutscene")
	expect(is_zero_approx(game.camera.rotation), "main camera roll must reset after the mini-cutscene")
	letterbox_amount = cameo.get("letterbox_amount")
	step_impact = cameo.get("step_impact")
	expect(letterbox_amount != null and step_impact != null and is_zero_approx(letterbox_amount) and is_zero_approx(step_impact), "cinematic state must reset after completion")
	expect(top_bar != null and is_zero_approx(top_bar.size.y), "top cinematic bar must clear after completion")
	expect(bottom_bar != null and is_zero_approx(bottom_bar.size.y), "bottom cinematic bar must clear after completion")
	expect(not game.is_player_control_frozen(), "normal player control must return")
	expect(not game.intro_active, "intro must remain stopped")
	expect(game.pending_door.is_empty(), "cameo door reaction must not trigger a room transition")
	expect(game.current_room_idx == 0, "cameo must remain in reception")
	game.queue_free()
	for _frame in range(20):
		await process_frame

	if failures == 0:
		print("GAME_GTA_CAMEO_INTEGRATION PASS")
		quit(0)
	else:
		push_error("GAME_GTA_CAMEO_INTEGRATION failed: %d assertion(s)" % failures)
		quit(1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
