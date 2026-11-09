extends SceneTree
## A abertura sem mocap: menu sobre o quarto escuro, "Iniciar" roda os hand-keyed (porta, luz,
## sons), o celular aparece com as mensagens, cartão "no dia seguinte" e o jogo começa na recepção.
## O corpo é animado à mão, sem mocap (ver memory/abertura-sem-mocap-2026-11-06.md).

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Salvar := preload("res://scripts/sistema/salvar.gd")

var failures := 0


func _initialize() -> void:
	Salvar.caminho_atual = "user://save_inexistente_intro.cfg"
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	expect(game.title_screen == null and not game.intro_active, "tests (--script) start straight in the reception")
	game._cancel_gta_cameo()
	game._open_title()
	var intro = game.title_screen
	expect(intro != null and intro.state == "menu", "the title opens on the menu")
	expect(game.intro_active and game.is_player_control_frozen(), "the menu holds the game")
	await process_frame
	intro.seek(0.0)
	expect(absf(intro.door.rotation.y) < 0.01, "the door starts closed")
	expect(intro.lights["sala"].light_energy < 0.01, "the room starts dark")
	intro.start_scene()
	expect(intro.state == "cena" and intro.t == 0.0, "a new game starts the scene at its first frame")
	intro.seek(2.0)
	expect(rad_to_deg(intro.door.rotation.y) > 45.0, "the door is pushed open (hand-keyed ~51° at 2 s)")
	intro.seek(3.0)
	expect(intro.lights["sala"].light_energy > 1.2, "the switch turned the room light on at 2.27 s")
	intro.seek(7.0)
	expect(absf(intro.door.rotation.y) < 0.02, "the door is closed again")
	# o estagiário animado à mão: visível, dentro do quarto, com os pés no chão; depois sentado na beira da cama
	expect(intro.human.visible, "the intern is visible (hand-keyed animation)")
	var pel: Vector3 = intro._global("pelvis").origin
	expect(pel.z > 0.3 and pel.y > 0.8, "at 7 s he stands inside the room (%s)" % pel)
	var feet := minf(intro.human.foot_world("L").y, intro.human.foot_world("R").y)
	expect(absf(feet) < 0.08, "standing feet touch the floor (%.3f)" % feet)
	intro.seek(16.0)
	pel = intro._global("pelvis").origin
	expect(pel.z > 1.9 and pel.y < 0.75, "after 15 s he sits on the foot of the bed (%s)" % pel)
	# objetos invisíveis sem mocap (nenhuma mão os segura)
	for nm in ["Chaves", "Papel", "Capacete", "Mochila"]:
		expect(not intro.props[nm].visible, "%s stays hidden without mocap" % nm)
	# celular aparece na janela do close
	intro.seek(intro.INSERT + 0.5)
	expect(intro.phone.visible, "phone shows up on the insert")
	intro.seek(intro.CHAT + 5.6)
	expect(intro.phone.visible, "phone stays visible while messages arrive")
	intro.seek(intro.BACK + 2.5)
	expect(not intro.phone.visible, "phone hides after the back cut")
	# fim: o jogo volta e a camada some
	var ended := [false]
	intro.finished.connect(func(): ended[0] = true)
	intro.state = "cena"
	intro.t = intro.END - 0.01
	for i in 4:
		await process_frame
	expect(ended[0], "the scene finishes")
	expect(game.title_screen == null and not game.intro_active and game.current_room_idx == 0, "the game starts in the reception")
	await create_timer(2.2).timeout
	expect(not is_instance_valid(intro), "the title layer goes away after the fade")
	if failures == 0:
		print("INTRO_QUARTO ok")
		quit(0)
	else:
		push_error("INTRO_QUARTO failed: %d assertion(s)" % failures)
		quit(1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
