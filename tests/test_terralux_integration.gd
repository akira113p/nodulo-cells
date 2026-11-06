extends SceneTree

const GtaCameoScript := preload("res://scripts/gta_fire_cameo.gd")
const EfetivadoCutsceneScript := preload("res://scripts/efetivado_cutscene.gd")
const IntroQuartoScript := preload("res://scripts/intro/intro_quarto.gd")

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _test_gta_cameo_footfall()
	await _test_efetivado_footfall()
	await _test_intro_quarto_footfall()
	# AudioStreamPlaybackOggVorbis encerra no mixer; dois ciclos extras evitam
	# contabilizar playbacks já parados como órfãos no encerramento headless.
	await create_timer(0.5).timeout

	if failures > 0:
		push_error("test_terralux_integration failed with %d error(s)" % failures)
		quit(1)
		return
	print("test_terralux_integration passed")
	quit(0)


func _test_gta_cameo_footfall() -> void:
	var cameo := GtaCameoScript.new()
	root.add_child(cameo)
	await process_frame
	await process_frame

	_expect(cameo.footfall != null, "GtaFireCameo must instantiate TerraluxFootfall3D")
	_expect(not cameo.footfall.autoplay, "GtaFireCameo footfall autoplay must be disabled")
	_expect(not cameo.footfall.preview_in_editor, "GtaFireCameo footfall preview_in_editor must be disabled")
	_expect(cameo.footfall.use_ground_y, "GtaFireCameo footfall must lock to ground_y")
	_expect(cameo.footfall.surface == &"ash", "GtaFireCameo footfall must use ash surface preset")

	var stats := {"footprints": 0}
	cameo.footprint.connect(func(_pos: Vector2, _sz: float) -> void: stats["footprints"] += 1)
	cameo.start_event()
	for _i in range(90):
		cameo.advance_time(0.03)
	_expect(stats["footprints"] > 0, "GtaFireCameo must emit footprints during panic sprint")
	_expect(cameo.footfall._steps > 0, "GtaFireCameo footfall must fire step/skid puffs during sprint")
	var last_slot: int = cameo.footfall._last_slot
	_expect(last_slot >= 0, "GtaFireCameo footfall must record _last_slot")
	var hit_a: Vector4 = cameo.footfall.hits().a[last_slot]
	_expect(absf(hit_a.y - cameo.footfall.ground_y) < 0.001, "GtaFireCameo footfall hit Y must match ground_y (no floating)")

	cameo.reset_event()
	_expect(cameo.footfall._steps == 0 and cameo.footfall._last_slot == -1, "GtaFireCameo reset_event must clear footfall hits")
	cameo.free()
	cameo = null
	await process_frame


func _test_efetivado_footfall() -> void:
	var cut := EfetivadoCutsceneScript.new()
	root.add_child(cut)
	await process_frame
	cut.start_cutscene()
	await process_frame

	_expect(cut.stage != null and cut.stage.footfall != null, "EfetivadoStage must instantiate TerraluxFootfall3D")
	var ff: TerraluxFootfall3D = cut.stage.footfall
	_expect(not ff.autoplay, "EfetivadoStage footfall autoplay must be disabled")
	_expect(ff.use_ground_y, "EfetivadoStage footfall must lock to ground_y")

	cut.seek(18.5)
	_expect(ff.surface == &"sand", "EfetivadoStage gold set must switch footfall surface to sand")
	for _i in range(45):
		cut._update_scene(1.0 / 30.0)
		cut.vt += 1.0 / 30.0
	_expect(ff._steps > 0, "EfetivadoCutscene walk in gold set must trigger footfall steps")

	cut.seek(34.4)
	cut._update_scene(1.0 / 30.0)
	cut.vt = 34.5
	cut._update_scene(1.0 / 30.0)
	_expect(cut._storm_skid_fired and ff._steps >= 2, "EfetivadoCutscene shot 9 storm push must trigger skid")

	cut.stop_cutscene()
	cut.free()
	cut = null
	await process_frame


func _test_intro_quarto_footfall() -> void:
	var intro := IntroQuartoScript.new()
	root.add_child(intro)
	await process_frame
	await process_frame

	_expect(intro.footfall != null, "IntroQuarto must instantiate TerraluxFootfall3D")
	_expect(not intro.footfall.autoplay, "IntroQuarto footfall autoplay must be disabled")
	_expect(intro.footfall.surface == &"wood_floor", "IntroQuarto footfall must use wood_floor surface")
	_expect(is_equal_approx(intro.footfall.ground_y, 0.0), "IntroQuarto footfall ground_y must be FLOOR_Y (0.0)")

	intro.start_scene()
	for _i in range(95):
		intro._process(1.0 / 30.0)
	# mocap foi tirado: sem corpo, não há passos (ver memory/abertura-sem-mocap-2026-11-06.md).
	# O footfall segue montado para quando um corpo voltar a ser animado à mão.
	_expect(intro.footfall._steps == 0, "IntroQuarto footfall has no mocap body driving steps")

	intro.free()
	intro = null
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
