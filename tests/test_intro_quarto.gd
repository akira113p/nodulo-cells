extends SceneTree
## A abertura: o menu sobre o quarto escuro é o primeiro quadro da cena; "Iniciar" toca a cena da
## referência com o movimento capturado do vídeo (porta abre, luz acende, chaves e papel na
## cômoda, porta fecha, capacete e mochila no chão, ele senta de costas; close; o celular vibra
## com a mensagem do RH; cartão "no dia seguinte") e o jogo volta na recepção.
## Também confere a qualidade do movimento: sem estalo e com os pés parados nos apoios.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Salvar := preload("res://scripts/sistema/salvar.gd")

var failures := 0


func _initialize() -> void:
	# o menu muda com um save ("Continuar" no lugar de "Iniciar"): o teste usa um caminho sem save, nunca o de quem joga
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
	expect(intro.body.frames.size() == 457 and intro.body.bones.size() >= 48, "body capture: 457 frames, body + finger bones")
	intro.seek(0.0)
	expect(absf(intro.door.rotation.y) < 0.01, "the door starts closed")
	expect(intro.lights["sala"].light_energy < 0.01, "the room starts dark")
	expect(intro.mats["VidroFosco"].emission_energy_multiplier > 1.0, "the frosted glass glows with the hallway light")
	var jogar := [0]
	intro.jogar_pedido.connect(func(): jogar[0] += 1)
	intro._choose(0)
	expect(jogar[0] == 1 and intro.state == "menu", "Jogar asks for the slots screen and the menu stays")
	intro.start_scene()
	expect(intro.state == "cena" and intro.t == 0.0, "a new game starts the scene at its first frame")
	intro.seek(2.0)
	expect(rad_to_deg(intro.door.rotation.y) > 45.0, "the door is pushed open into the room (measured ~51° at 2 s)")
	intro.seek(2.1)
	expect(intro.lights["sala"].light_energy < 0.01, "the light is still off before the switch")
	intro.seek(3.0)
	expect(intro.lights["sala"].light_energy > 1.2, "the switch turned the room light on at 2.27 s")
	intro.seek(4.0)
	expect(intro.props["Chaves"].global_position.y > 0.75 and intro.props["Chaves"].global_position.x < -0.4, "the keys are on the dresser")
	intro.seek(7.0)
	expect(absf(intro.door.rotation.y) < 0.02, "he closed the door")
	intro.seek(10.5)
	expect(intro.props["Capacete"].global_position.y < 0.2, "the helmet is on the floor")
	intro.seek(12.5)
	expect(intro.props["Mochila"].global_position.y < 0.3, "the backpack is on the floor")
	expect(not intro.vest.visible, "game style: shirt only, no rigid vest")
	intro.seek(16.0)
	var pel: Vector3 = intro.sk.get_bone_global_pose(intro.sk.find_bone("pelvis")).origin
	expect(pel.y < 0.7 and pel.z > 1.9 and pel.z < 2.6, "he sits on the foot of the bed")
	# qualidade: sem estalo (amostra a 120 Hz o plano aberto inteiro) e pés parados nos apoios
	var worst := 0.0
	var worst_t := 0.0
	var prev: Dictionary = intro.body.sample(intro.body.t0)
	var tt: float = intro.body.t0 + 1.0 / 120.0
	while tt < intro.CUT:
		var cur: Dictionary = intro.body.sample(tt)
		var ra: Array = prev["rot"]
		var rb: Array = cur["rot"]
		for j in mini(18, ra.size()):
			var ang := rad_to_deg((ra[j] as Quaternion).angle_to(rb[j]))
			if ang > worst:
				worst = ang
				worst_t = tt
		prev = cur
		tt += 1.0 / 120.0
	expect(worst < 9.0, "no bone jumps more than 9° in 1/120 s (worst %.1f° at %.2f s)" % [worst, worst_t])
	var slide := 0.0
	for s in intro.body.contacts:
		for seg in intro.body.contacts[s]:
			var a0 := (float(seg[0]) - 1.0) / 30.0
			var a1 := (float(seg[1]) - 1.0) / 30.0
			if a1 - a0 < 0.1 or a0 > 14.5:
				continue
			intro.seek(a0)
			var f0: Vector3 = intro.sk.get_bone_global_pose(intro.sk.find_bone("foot_" + s)).origin
			intro.seek(a1)
			var f1: Vector3 = intro.sk.get_bone_global_pose(intro.sk.find_bone("foot_" + s)).origin
			slide = maxf(slide, Vector2(f1.x - f0.x, f1.z - f0.z).length())
	expect(slide < 0.03, "planted feet do not slide (worst %.1f cm)" % (slide * 100.0))
	intro.seek(17.5)
	var head: Vector3 = intro.sk.get_bone_global_pose(intro.sk.find_bone("head")).origin
	expect(intro.camera.global_position.distance_to(head) < 1.2, "close-up after the cut")
	expect(intro.post.get_shader_parameter("fade") < 0.01, "the close-up is not dark")
	# o celular: notificação, conversa com o RH e a reação
	var text := ""
	for m in intro.phone.MSGS:
		text += String(m[1]) + " "
	expect(text.contains("estágio") and text.contains("8h") and text.contains("arrumado"), "the message says he got the internship, 8h, dressed up")
	intro.seek(intro.INSERT + 0.5)
	expect(intro.phone.visible and intro.phone._t < 0.0, "the insert opens on the lock-screen notification")
	intro.seek(intro.CHAT + 5.6)
	expect(intro.phone.visible and intro.phone._t > 5.0, "the insert shows the phone with all messages")
	var ph: Transform3D = intro.phone.global_transform
	var cam_local: Vector3 = ph.affine_inverse() * intro.camera.global_position
	expect(cam_local.z > 0.2 and cam_local.z < 0.36 and Vector2(cam_local.x, cam_local.y).length() < 0.03,
		"the camera faces the screen up close, so the messages can be read")
	for b in ["index_03_r", "middle_03_r", "ring_03_r", "pinky_03_r", "thumb_03_r"]:
		var tip: Vector3 = ph.affine_inverse() * intro.sk.get_bone_global_pose(intro.sk.find_bone(b)).origin
		var over_screen: bool = absf(tip.x) < intro.phone.SIZE.x * 0.5 - 0.004 and absf(tip.y) < intro.phone.SIZE.y * 0.5 and tip.z > 0.0
		expect(not over_screen, "%s does not cover the screen" % b)
	intro.seek(intro.BACK + 2.5)
	expect(not intro.phone.visible, "back on his face for the reaction")
	expect(intro._face_values(intro.BACK + 2.5).get("mouthSmileLeft", 0.0) > 0.4, "he smiles when he reads it")
	intro.seek(intro.CARD + 1.0)
	expect(intro.post.get_shader_parameter("fade") > 0.95, "black under the 'next day' card")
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
