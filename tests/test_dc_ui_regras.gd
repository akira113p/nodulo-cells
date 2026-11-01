extends SceneTree

# Regras puras da interface do escritório (scripts/ui/dc_ui_regras.gd): atalhos de debug escondidos do jogador,
# rótulos de NPC empilhados sem colisão e sombra de contato sob os pés dos NPCs.

const Regras := preload("res://scripts/ui/dc_ui_regras.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	expect(not Regras.atalhos_visiveis(PackedStringArray([])), "sem --debug os atalhos B/L ficam escondidos")
	expect(not Regras.atalhos_visiveis(PackedStringArray(["--sem-menu"])), "outros argumentos não mostram os atalhos")
	expect(Regras.atalhos_visiveis(PackedStringArray(["--debug"])), "com --debug os atalhos aparecem")

	# três rótulos do mesmo tamanho, sobrepostos: nenhum cobre o outro e todos sobem (nunca descem)
	var juntos: Array = [Rect2(100, 300, 260, 52), Rect2(220, 300, 260, 52), Rect2(330, 300, 260, 52)]
	var desl: Array = Regras.empilhar_rotulos(juntos, 4.0)
	expect(desl.size() == 3, "um deslocamento por rótulo")
	for i in 3:
		expect(float(desl[i]) <= 0.0, "o rótulo %d só sobe" % i)
	for i in 3:
		for j in range(i + 1, 3):
			var a: Rect2 = (juntos[i] as Rect2)
			var b: Rect2 = (juntos[j] as Rect2)
			a.position.y += float(desl[i])
			b.position.y += float(desl[j])
			expect(not a.intersects(b), "os rótulos %d e %d não se cobrem" % [i, j])
	# o da esquerda não se mexe: quem chega primeiro (da esquerda) fica no lugar
	expect(float(desl[0]) == 0.0, "o primeiro rótulo da esquerda fica no lugar")
	# rótulos longe um do outro não mudam
	var longe: Array = Regras.empilhar_rotulos([Rect2(0, 300, 200, 50), Rect2(600, 300, 200, 50)], 4.0)
	expect(float(longe[0]) == 0.0 and float(longe[1]) == 0.0, "rótulos distantes ficam onde estão")
	# a ordem de entrada não importa: o resultado vale para o índice original
	var invertido: Array = Regras.empilhar_rotulos([juntos[2], juntos[1], juntos[0]], 4.0)
	expect(float(invertido[2]) == 0.0, "a ordem de entrada não muda quem fica no lugar (o mais à esquerda)")
	expect(Regras.empilhar_rotulos([], 4.0).is_empty(), "sem rótulos, sem deslocamentos")

	var s: Dictionary = Regras.sombra_npc(Rect2(400, 380, 120, 150))
	expect(is_equal_approx(float(s["centro"].x), 460.0), "a sombra fica no meio do sprite")
	expect(absf(float(s["centro"].y) - 530.0) <= 6.0, "a sombra fica nos pés")
	var larg: float = float(s["rx"]) * 2.0 / 120.0
	expect(larg >= 0.5 and larg <= 0.9, "a sombra tem de 50%% a 90%% da largura do sprite (%.2f)" % larg)

	# a luz de contorno vem do lado da luminária mais próxima
	var lampadas: Array = [[560, 130, "dome"], [860, 150, "dome"], [1100, 130, "dome"]]
	expect(Regras.lado_da_luz(600.0, lampadas) == -1.0, "luminária à esquerda: o brilho quente vem da esquerda")
	expect(Regras.lado_da_luz(820.0, lampadas) == 1.0, "luminária à direita: o brilho quente vem da direita")
	expect(Regras.lado_da_luz(300.0, []) == 0.0, "sem luminária não há luz de contorno")
	expect(Regras.lado_da_luz(860.0, lampadas) == 0.0, "embaixo da luminária o brilho é igual dos dois lados")

	# o jogo não mostra os atalhos de debug sem --debug
	root.size = Vector2i(1280, 720)
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for _i in 3:
		await process_frame
	game._cancel_gta_cameo()
	expect(game.dc_overlay.has_method("atalhos_visiveis") and not game.dc_overlay.atalhos_visiveis(), "o HUD do jogo esconde B/L")
	game.queue_free()
	await process_frame
	if falhas > 0:
		push_error("DC_UI_REGRAS falhou: %d" % falhas)
		quit(1)
		return
	print("DC_UI_REGRAS ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
