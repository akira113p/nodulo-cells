extends SceneTree
## Coreografia da participação do CJ: animações originais em ordem, voltas em pânico pela
## recepção andando o que as animações andam (o pé não desliza), o pulo correndo pela janela,
## fogo pela escala do jogo, câmera lenta, câmera e o "RESPEITO +".

const Timeline := preload("res://scripts/gta_fire_cameo_timeline.gd")
const SaFx := preload("res://scripts/gta_sa_fx.gd")

var failures := 0


func _initialize() -> void:
	var timeline := Timeline.new()

	# animações originais do ped.ifp, na ordem da cena
	expect_clip(timeline.sample(0.5), &"offscreen_audio", &"sprint_panic", false)
	expect_clip(timeline.sample(1.2), &"laps", &"sprint_panic", true)
	expect_clip(timeline.sample(4.0), &"laps", &"sprint_panic", true)
	expect_clip(timeline.sample(Timeline.LAUNCH_START + 0.1), &"window_launch", &"JUMP_launch_R", true)
	expect_clip(timeline.sample(Timeline.TAKEOFF + 0.2), &"window_leap", &"JUMP_glide", true)
	expect_clip(timeline.sample(Timeline.FALL_START + 0.2), &"window_leap", &"FALL_fall", true)
	expect_clip(timeline.sample(9.0), &"offscreen_audio", &"FALL_fall", false)
	expect(timeline.sample(Timeline.DURATION).complete, "the scene must complete with the supplied audio")

	# ele nunca para: corre o tempo todo até o impulso, com as passadas do sprint_panic
	expect(absf(Timeline.run_scale - 1.0) < 0.03, "the laps must match the animation's stride (scale %.3f)" % Timeline.run_scale)
	var sprint_speed := (timeline.sample(1.1).actor_x - timeline.sample(1.4).actor_x) / 0.3 * Timeline.WORLD_WIDTH
	expect(sprint_speed > 3.5 and sprint_speed < 5.0, "the sprint must move like the original animation (%.2f m/s)" % sprint_speed)
	var turns := 0
	var prev_dir := 0.0
	var max_step := 0.0
	var prev := timeline.sample(Timeline.ENTRY_START)
	for i in range(1, int((Timeline.TAKEOFF - Timeline.ENTRY_START) * 100.0)):
		var t := Timeline.ENTRY_START + float(i) * 0.01
		var cur := timeline.sample(t)
		var dx := cur.actor_x - prev.actor_x
		var step := Vector2(dx * Timeline.WORLD_WIDTH, (cur.actor_depth - prev.actor_depth) * Timeline.DEPTH_TO_Z).length()
		max_step = maxf(max_step, step)
		expect(step > 0.012, "CJ never stands still before the leap (%.2f)" % t)
		if absf(dx) > 0.0005:
			if prev_dir != 0.0 and signf(dx) != prev_dir:
				turns += 1
			prev_dir = signf(dx)
		prev = cur
	expect(turns >= 3, "he runs in laps around the reception (%d turns)" % turns)
	expect(max_step < 0.07, "no teleport along the laps (max %.3f m per 10 ms)" % max_step)
	# o oval: a 1ª curva vem para a frente da cena (de cara para a câmera), a 2ª volta para o fundo
	var t0 := Timeline.turn_time(0)
	var t1 := Timeline.turn_time(1)
	expect(t0 > 2.0 and t0 < 3.6 and t1 > t0 + 1.0, "the turns happen while he runs (%.2f, %.2f)" % [t0, t1])
	expect(absf(timeline.sample(t0).actor_yaw) > 150.0, "in the first turn he faces the camera, screaming")
	expect(absf(timeline.sample(t1).actor_yaw) < 30.0, "in the far turn he shows his back")
	expect(timeline.sample(t0).actor_tilt > 0.08, "he leans into the turns")
	var near := timeline.sample((t0 + t1) * 0.5)
	expect(near.actor_depth < -0.2 and near.actor_yaw < -80.0, "between the turns he runs back along the front of the scene")
	var left_end := timeline.sample(t0).actor_x * 1280.0
	expect(left_end > 260.0, "the left turn passes in front of the reception desk, not through it (%.0f px)" % left_end)

	# o pulo: impulso correndo, voo e o vidro no meio da janela
	var takeoff_speed := _speed(timeline, Timeline.TAKEOFF - 0.1, Timeline.TAKEOFF)
	var air_speed := _speed(timeline, Timeline.TAKEOFF, Timeline.TAKEOFF + 0.1)
	expect(takeoff_speed > 2.0 and air_speed > 2.0, "he takes off at full run (%.2f / %.2f m/s)" % [takeoff_speed, air_speed])
	expect(absf(timeline.sample(Timeline.GLASS_HIT).actor_x - Timeline.WINDOW_X) < 0.01, "he hits the middle of the window")
	expect(absf(timeline.sample(Timeline.TAKEOFF + 0.2).actor_yaw) < 30.0, "in the air he faces the window")
	expect(timeline.sample(Timeline.GLASS_HIT).actor_rise > 0.95, "the leap must clear the window sill")
	expect(timeline.sample(Timeline.GLASS_HIT + 0.6).actor_rise < 0.3, "outside he falls")
	var outside := timeline.sample(Timeline.GLASS_HIT + 0.3)
	expect(outside.window_clip and outside.actor_depth > 0.6, "after the glass he only shows through the window frame")
	expect(not timeline.sample(Timeline.GLASS_HIT - 0.2).window_clip, "before the glass he is still inside the reception")
	expect(Timeline.time_scale_at(Timeline.GLASS_HIT - 0.1) < 0.6, "the leap plays in slow motion")
	expect(is_equal_approx(Timeline.time_scale_at(3.0), 1.0), "the laps play at normal speed")

	# fogo na escala do gta_sa.exe: <= 1 fire, <= 2 fire_med, acima fire_large
	expect(SaFx.system_for_strength(0.8) == "fire" and SaFx.system_for_strength(1.0) == "fire", "strength up to 1 uses fire")
	expect(SaFx.system_for_strength(1.5) == "fire_med" and SaFx.system_for_strength(2.0) == "fire_med", "strength up to 2 uses fire_med")
	expect(SaFx.system_for_strength(2.3) == "fire_large", "strength above 2 uses fire_large")
	expect(SaFx.system_for_strength(timeline.sample(1.2).fire_strength) == "fire_med", "CJ must arrive burning (fire_med)")
	expect(SaFx.system_for_strength(timeline.sample(5.0).fire_strength) == "fire_large", "the more he runs, the worse it burns (fire_large)")
	expect(SaFx.system_for_strength(timeline.sample(Timeline.GLASS_HIT).fire_strength) == "fire_large", "he dives through the glass burning")
	expect(timeline.sample(5.2).smoke > 0.3, "the big fire leaves a smoke trail in the laps")
	expect(is_zero_approx(timeline.sample(Timeline.DURATION).smoke), "smoke must clear by the end")

	# câmera: não vê a entrada, alcança atrás, close na 1ª curva, plano aberto, janela
	expect(is_zero_approx(timeline.sample(0.7).focus_blend), "the camera must miss the entrance at first")
	var catch_up := timeline.sample(1.2)
	expect(catch_up.camera_focus_x > catch_up.actor_x, "catch-up framing must stay behind a left-moving CJ")
	var close := timeline.sample(t0)
	expect(is_equal_approx(close.camera_zoom, 1.0) and close.letterbox_amount >= 0.95, "the first turn is a letterboxed close-up on his face")
	expect(absf(close.camera_focus_x - close.actor_x) < 0.02, "the close-up frames him")
	expect(timeline.sample((t0 + t1) * 0.5 + 0.4).camera_zoom <= 0.12, "the laps play in a wide shot of the whole reception")
	var glass := timeline.sample(Timeline.GLASS_HIT)
	expect(glass.camera_zoom > 0.55 and glass.camera_zoom < 0.7 and absf(glass.camera_focus_x - Timeline.WINDOW_X) < 0.01, "a moderate push-in on the window for the leap")
	expect(timeline.sample(Timeline.GLASS_HIT + 0.05).camera_impulse > 0.5, "the glass smash jolts the camera")
	expect(timeline.sample(Timeline.TAKEOFF + 0.3).reaction_hold >= 0.95, "the whole reception stops to watch the leap")
	expect(is_zero_approx(timeline.sample(0.4).letterbox_amount), "no letterbox before the entrance")
	expect(is_zero_approx(timeline.sample(Timeline.DURATION).letterbox_amount), "letterbox must clear at the end")
	expect(is_zero_approx(timeline.sample(Timeline.DURATION).camera_impulse), "the camera settles at the end")

	# "RESPEITO +" logo depois do vidro, e some
	expect(is_zero_approx(timeline.sample(Timeline.GLASS_HIT).respect), "no respect popup before the glass")
	expect(timeline.sample(Timeline.RESPECT_START + 0.5).respect > 0.95, "RESPEITO + shows after the leap")
	expect(is_zero_approx(timeline.sample(Timeline.DURATION).respect), "the popup is gone at the end")

	# relógio da cena
	var big_step = timeline.advance(99.0)
	expect(big_step.just_completed and timeline.is_complete(), "a large delta must clamp and report completion")
	expect(not timeline.advance(1.0).just_completed, "the completion edge must fire once")
	timeline.reset()
	expect(is_zero_approx(timeline.elapsed) and not timeline.is_complete(), "reset must rewind")
	expect(timeline.advance(Timeline.DURATION).just_completed, "replay must complete again")

	if failures == 0:
		print("GTA_FIRE_CAMEO_TIMELINE PASS")
		quit(0)
	else:
		push_error("GTA_FIRE_CAMEO_TIMELINE failed: %d assertion(s)" % failures)
		quit(1)


## Velocidade no palco (m/s) entre a e b, somando x e profundidade.
func _speed(timeline, a: float, b: float) -> float:
	var p = timeline.sample(a)
	var q = timeline.sample(b)
	return Vector2((q.actor_x - p.actor_x) * Timeline.WORLD_WIDTH, (q.actor_depth - p.actor_depth) * Timeline.DEPTH_TO_Z).length() / (b - a)


func expect_clip(state, phase: StringName, clip: StringName, visible: bool) -> void:
	expect(state.phase == phase, "phase at %.2f: %s != %s" % [state.time, state.phase, phase])
	expect(state.clip == clip, "clip at %.2f: %s != %s" % [state.time, state.clip, clip])
	expect(state.visible == visible, "visibility at %.2f" % state.time)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
