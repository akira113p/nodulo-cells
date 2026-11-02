extends SceneTree

const Polish := preload("res://scripts/subsolo/subsolo_polish.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var fx: Node2D = Polish.new()
	root.add_child(fx)
	await process_frame

	fx.configurar("corredor_racks", Mapa.area("corredor_racks"))
	var jogador := Vector2(1200.0, 570.0)
	var a: Dictionary = fx.amostra(jogador, 4.25)
	var b: Dictionary = fx.amostra(jogador, 4.25)
	expect(a == b, "a composição procedural é determinística")
	expect((a["energia"] as Array).size() > 0, "o corredor tem energia nos cabos e racks")
	var curto_rack: Vector2 = Polish.deslocamento_arco("corredor_racks")
	var arco_poco: Vector2 = Polish.deslocamento_arco("poco_a")
	expect(is_zero_approx(curto_rack.x) and absf(curto_rack.y) <= 32.0, "racks têm curtos verticais compactos, sem raios de lado")
	expect(is_zero_approx(arco_poco.x) and arco_poco.y > 60.0, "poços preservam descargas verticais nos cabos")
	expect((a["glitch"] as Array).size() > 0, "o corredor tem fantasmas digitais decorativos")
	for grupo in a.values():
		if not grupo is Array:
			continue
		for item in grupo:
			var p: Vector2 = item.get("pos", jogador)
			expect(absf(p.x - jogador.x) <= Polish.MARGEM_X, "efeito respeita culling horizontal")
			expect(absf(p.y - jogador.y) <= Polish.MARGEM_Y, "efeito respeita culling vertical")

	fx.configurar("poco_a", Mapa.area("poco_a"))
	var alto: Dictionary = fx.amostra(Vector2(640.0, 250.0), 2.0)
	for arco in alto["energia"]:
		expect(absf(float((arco["pos"] as Vector2).y) - 250.0) <= Polish.MARGEM_Y, "poço não desenha descargas fora da câmera")

	fx.configurar("fuga", Mapa.area("fuga"))
	fx.definir_fogo(true, 1320.0)
	var fuga: Dictionary = fx.amostra(Vector2(1500.0, 470.0), 8.0)
	expect(is_equal_approx(float(fuga["fogo_x"]), 1320.0), "polimento usa exatamente o x da parede autoritativa")
	expect((fuga["brasas"] as Array).size() > 0, "a fuga tem brasas originais")
	expect((fuga["queimado"] as Array).size() > 0, "a parede deixa marcas nas plataformas")
	expect((fuga["fumaca"] as Array).size() > 0, "a parede deixa fumaça escura perto da frente de perigo")
	expect((fuga["vendor"] as Array).any(func(v): return String(v["id"]) == "pyre_firestorm_wall"), "a parede integra diretamente o fogo PYRECAST")
	expect(fx.textura_vendor("pyre_firestorm_wall") is Texture2D, "o atlas PYRECAST carrega no compositor")
	expect(fx.textura_vendor("smoke_wisp") is Texture2D, "a fumaça PLUME carrega no compositor")

	var perto: float = float(fx.forca_tremor(Vector2(100.0, 100.0), Vector2(130.0, 100.0), true))
	var longe: float = float(fx.forca_tremor(Vector2(100.0, 100.0), Vector2(1000.0, 100.0), true))
	expect(perto > longe and longe >= 0.0, "tremor cai com a distância")
	for i in 80:
		fx.explosao(Vector2(500.0 + i, 500.0), i % 9 == 0)
	expect(fx.contagem_eventos() <= Polish.LIMITE_EVENTOS, "eventos procedurais respeitam teto global")

	var fonte := FileAccess.get_file_as_string("res://scripts/subsolo/subsolo_polish.gd")
	expect(fonte.contains("SubsoloFxAssets"), "compositor integra os samplers aprovados pelo usuário")
	expect(not fonte.contains("sprinkler") and not fonte.contains("terminal") and not fonte.contains("vapor"), "itens omitidos ficam fora do compositor")

	fx.queue_free()
	await process_frame
	if falhas > 0:
		push_error("SUBSOLO_POLISH falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_POLISH ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
