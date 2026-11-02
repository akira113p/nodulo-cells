extends SceneTree

# Cenário vivo dos andares do meio (scripts/andares/andares_cenario.gd): 3 câmeras de CFTV no 3º andar que seguem o estagiário
# (±35°), 2 TVs de alerta e uma sirene no 4º, células douradas do lado de fora da janela no 5º; a decoração extra dos layouts.

const Cenario := preload("res://scripts/andares/andares_cenario.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0
var game: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	# regras puras
	for dx in [-900.0, -300.0, 0.0, 300.0, 900.0]:
		var a: float = Cenario.angulo_camera(Vector2(900, 126), Vector2(900.0 + dx, 520.0))
		expect(absf(a) <= deg_to_rad(35.0) + 0.0001, "a câmera nunca passa de 35° (dx %d → %.1f°)" % [int(dx), rad_to_deg(a)])
	expect(Cenario.angulo_camera(Vector2(900, 126), Vector2(900, 520)) == 0.0, "alvo bem embaixo: a câmera aponta para baixo")
	expect(Cenario.angulo_camera(Vector2(900, 126), Vector2(1100, 520)) > 0.0, "alvo à direita: a câmera vira para a direita")
	expect(Cenario.angulo_camera(Vector2(900, 126), Vector2(700, 520)) < 0.0, "alvo à esquerda: a câmera vira para a esquerda")
	expect(Cenario.trecho_da_faixa(0, 22).length() == 22 and Cenario.trecho_da_faixa(500, 22).length() == 22, "a faixa de notícias sempre tem o tamanho pedido")
	expect(Cenario.trecho_da_faixa(0, 8) != Cenario.trecho_da_faixa(3, 8), "a faixa rola")
	for k in Cenario.NUM_CELULAS:
		for tempo in [0.0, 3.0, 11.0, 47.0]:
			expect(Cenario.JANELA_CELULAS.has_point(Cenario.posicao_celula(k, tempo)), "a célula %d fica dentro da janela (t=%.0f)" % [k, tempo])

	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var cenario = game.andares.get("cenario") if game.get("andares") != null else null
	expect(cenario != null, "o controlador dos andares tem o cenário vivo")
	if cenario != null:
		var contagens := {"seguranca": ["camera", 3], "crise": ["tv_alerta", 2], "gabinete": ["celula", 12]}
		var larguras := {"seguranca": 1480.0, "crise": 1600.0, "gabinete": 1280.0}
		for id in contagens:
			game.load_room(_sala(id), 600.0)
			for i in 4:
				await process_frame
			var tipo: String = contagens[id][0]
			var n := 0
			for p in cenario.props():
				expect(float(p["pos"].x) >= 0.0 and float(p["pos"].x) <= float(larguras[id]), "%s mantém o adereço vivo dentro da sala" % id)
				if String(p["tipo"]) == tipo:
					n += 1
			expect(n == int(contagens[id][1]), "%s tem %d adereços do tipo %s (%d)" % [id, contagens[id][1], tipo, n])
		game.load_room(_sala("crise"), 600.0)
		await process_frame
		var sirenes := 0
		for p in cenario.props():
			if String(p["tipo"]) == "sirene":
				sirenes += 1
		expect(sirenes == 1, "a sala de crise tem a sirene")
		# os andares sem adereços não têm nada
		for id in ["saguao", "salao", "laboratorio", "datacenter"]:
			game.load_room(_sala(id), 400.0)
			await process_frame
			expect(cenario.props().is_empty(), "%s não tem adereços do cenário vivo" % id)
		# as câmeras seguem o estagiário
		game.load_room(_sala("seguranca"), 400.0)
		game.player.position.x = 1300.0
		for i in 90:
			await process_frame
		expect(float(cenario.angulos[2]) != 0.0 or absf(1300.0 - Cenario.CAMERAS_X[2]) < 1.0, "a câmera da direita gira para o estagiário")
		expect(float(cenario.angulos[0]) > 0.0, "a câmera da esquerda vira para a direita, onde ele está")
	# decoração extra dos andares 3 e 4 (layout)
	var Layouts := preload("res://scripts/world/dc_layouts.gd")
	expect((Layouts.ROOMS["seguranca"]["decor"] as Array).size() >= 10, "o 3º andar tem mais móveis")
	expect((Layouts.ROOMS["crise"]["decor"] as Array).size() >= 10, "o 4º andar tem mais móveis")
	game.queue_free()
	await process_frame
	if falhas > 0:
		push_error("ANDARES_CENARIO falhou: %d" % falhas)
		quit(1)
		return
	print("ANDARES_CENARIO ok")
	quit(0)


func _sala(id: String) -> int:
	for i in game.config["salas"].size():
		if String(game.config["salas"][i].get("id", "")) == id:
			return i
	return -1


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
