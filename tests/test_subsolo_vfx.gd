extends SceneTree

# Os VFX do Subsolo (SubsoloVfx): orçamento de partículas, no máximo 3 flashes por segundo, "Reduzir efeitos",
# todos os efeitos do catálogo do REA carregando e o corredor final sem as faíscas antigas feitas à mão.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Vfx := preload("res://scripts/subsolo/subsolo_vfx.gd")
const NOMES := ["faisca_a", "faisca_b", "curto_eletrico", "fogo", "fumaca", "explosao_a", "explosao_b", "luz_emergencia"]

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _novo() -> Node2D:
	var v: Node2D = Vfx.new()
	root.add_child(v)
	return v


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var v := _novo()
	await process_frame
	for n in NOMES:
		expect(v.textura(n) is Texture2D, "o efeito %s carrega" % n)
	var alarme_a: Color = Vfx.cor_alarme(0.0, 0)
	var alarme_b: Color = Vfx.cor_alarme(0.0, 1)
	expect(alarme_a.r > alarme_a.g and alarme_b.g > alarme_b.b, "alarmas alternam vermelho e âmbar")

	# orçamento: o pior caso (fogo + 3 explosões + faíscas) e o teto duro
	v.fogo(Vector2(500, 500), 1.5)
	for i in 3:
		v.explosao(Vector2(600 + i * 120, 500), 1.3)
	for i in 12:
		v.faisca(Vector2(700, 400), 5.0)
	expect(v.contagem() > 20 and v.contagem() <= v.limite_particulas, "pior caso dentro do orçamento (%d)" % v.contagem())
	for i in 300:
		v.faisca(Vector2(700, 400), 8.0)
	expect(v.contagem() <= v.limite_particulas, "o teto duro de partículas vale (%d)" % v.contagem())
	var n_antes: int = v.contagem()
	for i in 7:
		v._process(1.0)
	expect(v.contagem() == 0, "tudo some depois de uns segundos sem novos efeitos (%d de %d)" % [v.contagem(), n_antes])

	# flashes: no máximo 3 por segundo mesmo com 6 explosões
	var recebidos := [0]
	v.flash.connect(func(_i): recebidos[0] += 1)
	for i in 6:
		v.explosao(Vector2(600, 500), 1.0)
	expect(v.flashes_no_ultimo_segundo() <= 3 and recebidos[0] <= 3, "no máximo 3 flashes em 1 s (%d)" % v.flashes_no_ultimo_segundo())
	expect(v.flashes_no_ultimo_segundo() >= 1, "mas o primeiro flash acontece")
	for i in 7:
		v._process(1.0)

	# "Reduzir efeitos": sem flashes e com a metade das faíscas
	var normal := _novo()
	var red := _novo()
	red.reduzido = true
	for i in 20:
		normal.faisca(Vector2(700, 400), 3.0)
		red.faisca(Vector2(700, 400), 3.0)
	expect(red.contagem() <= int(float(normal.contagem()) * 0.6), "reduzido tem no máximo 60%% das partículas (%d x %d)" % [red.contagem(), normal.contagem()])
	var rec2 := [0]
	red.flash.connect(func(_i): rec2[0] += 1)
	red.explosao(Vector2(600, 500), 1.0)
	expect(red.flashes_no_ultimo_segundo() == 0 and rec2[0] == 0, "reduzido não tem flash")
	expect(red.contagem() > 0, "reduzido ainda mostra a explosão")

	# o Núcleo corrompido: mais carga, mais arcos (monótono) e sempre dentro do teto
	var anterior := -1
	for carga in [0.0, 0.2, 0.4, 0.6, 0.8, 1.0, 1.2, 1.3]:
		var nv := _novo()
		nv.definir_nucleo(Vector2(500.0, 400.0))
		nv.nucleo(carga)
		for i in 10:
			nv._process(0.1)
		expect(nv.contagem() >= anterior and nv.contagem() <= nv.limite_particulas, "nucleo(%.1f): %d arcos (antes %d)" % [carga, nv.contagem(), anterior])
		anterior = nv.contagem()
		nv.queue_free()
	expect(anterior > 10, "no pico o Núcleo solta muitos arcos (%d)" % anterior)
	expect(Vfx.rachaduras(0.0).is_empty() and Vfx.rachaduras(0.3).size() < Vfx.rachaduras(1.0).size(), "as rachaduras crescem com a carga")
	for linha in Vfx.rachaduras(1.3):
		expect((linha as PackedVector2Array).size() >= 4, "cada rachadura é uma linha quebrada")

	# a despedida inteira: no máximo 3 flashes de tela por segundo e a quebra emite request_3d uma vez
	var jogo := MAIN_SCENE.instantiate()
	root.add_child(jogo)
	for i in 3:
		await process_frame
	jogo._cancel_gta_cameo()
	var sac = jogo.sacrificio
	sac.start_from_datacenter(2150.0)
	jogo.player.position.x = 2155.0
	sac._start_farewell()
	var pedidos := [0]
	sac.request_3d.connect(func(_f, _uv): pedidos[0] += 1)
	var picos: Array[float] = []
	var ultimo := 0.0
	var t_flicker := 0
	for i in 440:
		sac._process(0.05)
		jogo.player.update_player(0.05, jogo.room_width, jogo.active_platforms, jogo.is_player_control_frozen())
		sac.subsolo.vfx._process(0.05)
		if sac.flash > ultimo + 0.15:
			picos.append(sac.t)
		ultimo = sac.flash
		if sac._flicker:
			t_flicker += 1
	var pior := 0
	for p in picos:
		var n := 0
		for q in picos:
			if float(q) >= float(p) and float(q) < float(p) + 1.0:
				n += 1
		pior = maxi(pior, n)
	expect(pior <= 3, "no máximo 3 flashes de tela por segundo na despedida (%d)" % pior)
	expect(t_flicker > 0 and sac.FLICKERS.size() == 5, "as 5 falhas de dimensão continuam")
	expect(pedidos[0] == 1 and sac.phase == "corte", "a quebra pede o 3D uma só vez (%d)" % pedidos[0])
	expect(sac.subsolo.vfx.contagem() > 0 or picos.size() > 0, "o Núcleo e a quebra usam os efeitos do catálogo")
	jogo.queue_free()
	await process_frame

	# o corredor final usa os VFX novos
	var texto := FileAccess.get_file_as_string("res://scripts/world/dc_sacrificio.gd")
	expect(not texto.contains("_sparks") and not texto.contains("_draw_front"), "o dc_sacrificio não desenha mais faíscas à mão")
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var s = game.sacrificio
	s.start_from_datacenter(900.0)
	s._rack_burst()
	expect(s.subsolo.vfx.contagem() > 0, "um rack que estoura gera faíscas do catálogo (%d)" % s.subsolo.vfx.contagem())
	game.queue_free()
	await process_frame
	for nó in [v, normal, red]:
		nó.queue_free()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("SUBSOLO_VFX falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_VFX ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
