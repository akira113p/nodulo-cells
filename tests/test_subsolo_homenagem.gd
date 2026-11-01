extends SceneTree

# A homenagem (SubsoloHomenagem): corredor de honra, despedida e epílogo com o elenco, nunca na câmara do Núcleo.

const Homenagem := preload("res://scripts/subsolo/subsolo_homenagem.gd")
const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")
const Sacrificio := preload("res://scripts/world/dc_sacrificio.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	# as constantes espelham o dc_sacrificio
	expect(Homenagem.DOOR_X == Sacrificio.DOOR_X, "DOOR_X igual ao do dc_sacrificio")
	expect(Homenagem.HONRA_X0 >= Sacrificio.FORJA_X and Homenagem.HONRA_X1 <= Sacrificio.ANTE_X0, "o corredor de honra fica entre o Forja e a porta de aço")
	expect(Homenagem.DESPEDIDA_X1 < Sacrificio.BUDDY_X, "a despedida deixa o Buddy livre")
	expect(Sacrificio.CALL_T == 17.6 and Sacrificio.BREAK_T == 19.9, "CALL_T e BREAK_T não mudam")

	var h: Node2D = Homenagem.new()
	root.add_child(h)
	var elenco: Array = Elenco.carregar()
	h.montar(elenco)
	var ids_elenco := []
	for p in elenco:
		ids_elenco.append(String(p["id"]))

	for m in ["corredor", "despedida", "epilogo"]:
		_layout(h, m)
	for id in ["mestre_forja", "colecionador", "guilhermina", "lia", "decapitado", "ryder", "v1"]:
		expect(not (id in ids_elenco), "%s saiu do elenco" % id)
	expect(_ids(h.posicoes("corredor")).size() == ids_elenco.size(), "corredor: o elenco inteiro")
	expect(_ids(h.posicoes("despedida")).size() == ids_elenco.size(), "despedida: o elenco inteiro")
	for id in ["sonic", "fox", "falco", "bowser", "luigi"]:
		expect(id in ids_elenco, "%s entrou no elenco" % id)
	for jogo in ["Super Smash Flash 2", "GTA San Andreas", "Minecraft", "ULTRAKILL"]:
		var achou := false
		for p in elenco:
			if String(p["jogo"]) == jogo and String(p["id"]) in _ids(h.posicoes("despedida")):
				achou = true
		expect(achou, "%s está na despedida" % jogo)

	await _fala(h)
	await _gestos(h)
	await _despedida(h)
	var c: Dictionary = Homenagem.camera(1300.0, 570.0)
	expect(float(c["zoom"]) < 1.0 and float(c["letterbox"]) > 0.0, "a câmera abre no corredor de honra")
	expect(float(Homenagem.camera(300.0, 570.0)["zoom"]) == 1.0, "fora do corredor a câmera é a normal")
	expect(Homenagem.altura("minos_prime") > Homenagem.altura("mario") and Homenagem.altura("kirby") < Homenagem.altura("mario"), "escala de palco: o Minos Prime é maior e o Kirby menor")

	h.queue_free()
	Elenco.carregar()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("SUBSOLO_HOMENAGEM falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_HOMENAGEM ok")
	quit(0)


func _ids(pos: Array) -> Array:
	var r := []
	for p in pos:
		r.append(String(p["id"]))
	return r


## ninguém passa de DOOR_X - 60, ninguém fora da faixa e sem sobreposição na mesma fila
func _layout(h: Node2D, m: String) -> void:
	var pos: Array = h.posicoes(m)
	expect(not pos.is_empty(), "%s: tem posições" % m)
	var faixa: Array = Homenagem.FAIXA[m]
	for p in pos:
		expect(float(p["x"]) < Homenagem.DOOR_X - Homenagem.MARGEM_PORTA, "%s: %s fica antes da porta (x=%s)" % [m, p["id"], p["x"]])
		expect(float(p["x"]) >= float(faixa[0]) - 0.01 and float(p["x"]) <= float(faixa[1]) + 0.01, "%s: %s dentro da faixa" % [m, p["id"]])
	var filas := {}
	for p in pos:
		if not filas.has(p["lado"]):
			filas[p["lado"]] = []
		filas[p["lado"]].append(p)
	for lado in filas:
		var fila: Array = filas[lado]
		fila.sort_custom(func(a, b): return float(a["x"]) < float(b["x"]))
		for i in range(1, fila.size()):
			var a: Dictionary = fila[i - 1]
			var b: Dictionary = fila[i]
			var folga := float(b["x"]) - float(a["x"])
			var minimo := (Homenagem.largura_corpo(String(a["id"])) + Homenagem.largura_corpo(String(b["id"]))) * 0.5 * 0.8
			expect(folga > minimo, "%s %s: %s e %s não se sobrepõem (%.0f > %.0f)" % [m, lado, a["id"], b["id"], folga, minimo])


func _fala(h: Node2D) -> void:
	h.modo("corredor")
	h.mostrar_todos()
	var ditas := []
	h.fala_dita.connect(func(id): ditas.append(id))
	var mx := float(h.membro("mario")["x"])
	h.passar(mx)
	expect(ditas.size() >= 1 and ditas[0] == "mario" and h.falando("mario"), "o Mario fala ao passar (%s)" % str(ditas))
	for _i in 40:
		h.avancar(0.05, mx, 570.0)
	expect("luigi" in ditas and h.falando("luigi"), "o Luigi responde ao Mario (%s)" % str(ditas))
	for _i in 100:
		h.avancar(0.05, 100.0, 570.0)
	expect(not h.falando("mario") and not h.falando("luigi"), "o balão some depois de uns segundos")
	expect(not h.falar("sonic") == false, "qualquer um com fala pode falar")
	var vozes: Array = h.membro("donkey_kong")["item"].get("vozes", [])
	expect(vozes.size() >= 2 and load(String(vozes[0])) is AudioStream, "o Donkey Kong tem as vozes reais do SSF2")
	# dois balões ao mesmo tempo não se cobrem
	h.falar("sweet")
	h.falar("falco")
	h.falar("kirby")
	var caixas: Array[Rect2] = []
	h.avancar(0.1, 100.0, 570.0)
	for f in h._falas:
		var r: Rect2 = h.caixa_do_balao(f, caixas)
		for o in caixas:
			expect(not o.intersects(r.grow(-1.0)), "o balão de %s não cobre os outros" % f["id"])
		caixas.append(r)
	for id in ["cj", "sweet", "smoke", "v2", "gabriel", "minos_prime"]:
		var v: Array = h.membro(id)["item"].get("vozes", [])
		expect(v.size() >= 1 and load(String(v[0])) is AudioStream, "%s tem voz real do jogo dele" % id)
	h.modo("")


func _gestos(h: Node2D) -> void:
	h.modo("corredor")
	expect(h.visible and h.modo_atual == "corredor", "o modo liga a homenagem")
	h.mostrar_todos()
	var alvo := String(h.posicoes("corredor")[0]["id"])
	var x := float(h.membro(alvo)["x"])
	expect(h.passar(x - 121.0).is_empty(), "a 121 px ninguém reage")
	var comecou: Array = h.passar(x - 119.0)
	expect(alvo in comecou, "a 119 px o gesto começa")
	expect(not (alvo in h.passar(x)), "o gesto acontece uma só vez por passagem")
	expect(not (alvo in h.passar(x + 130.0)), "ainda dentro do raio de rearme: sem repetir")
	h.passar(x + 260.0)
	h.membro(alvo)["gesto_t"] = -1.0
	expect(alvo in h.passar(x + 100.0), "depois de se afastar e voltar, gesta de novo")
	# o gesto termina sozinho
	h.membro(alvo)["gesto_t"] = 0.0
	for _i in 400:
		h.avancar(0.05, x - 400.0, 570.0)
	expect(float(h.membro(alvo)["gesto_t"]) < 0.0, "o gesto acaba e volta para a parada")
	# cada um dos que ele cruza gesta uma vez só ao atravessar o corredor inteiro
	h.modo("corredor")
	h.mostrar_todos()
	var cont := {}
	var px := Homenagem.HONRA_X0 - 200.0
	while px < Homenagem.HONRA_X1 + 200.0:
		for id in h.passar(px):
			cont[id] = int(cont.get(id, 0)) + 1
			h.membro(id)["gesto_t"] = -1.0
		px += 6.0
	for p in h.posicoes("corredor"):
		expect(int(cont.get(p["id"], 0)) == 1, "%s gesta uma vez ao atravessar (%s)" % [p["id"], cont.get(p["id"], 0)])


func _despedida(h: Node2D) -> void:
	h.modo("despedida")
	h.mostrar_todos()
	h.avancar(0.1, Homenagem.DOOR_X - 10.0, 570.0)
	for p in h.posicoes("despedida"):
		expect(int(h.membro(p["id"])["olha"]) == 1, "%s olha para o estagiário na porta" % p["id"])
	h.avancar(0.1, 400.0, 570.0)
	for p in h.posicoes("despedida"):
		expect(int(h.membro(p["id"])["olha"]) == -1, "%s vira se ele estiver atrás" % p["id"])
	# aparecem aos poucos
	h.modo("despedida")
	h.avancar(0.05, Homenagem.DOOR_X - 10.0, 570.0)
	var antes := 0
	for p in h.posicoes("despedida"):
		if float(h.membro(p["id"])["alfa"]) > 0.0:
			antes += 1
	expect(antes < h.posicoes("despedida").size(), "a despedida os faz aparecer em sequência (%d)" % antes)
	for _i in 120:
		h.avancar(0.05, Homenagem.DOOR_X - 10.0, 570.0)
	for p in h.posicoes("despedida"):
		expect(float(h.membro(p["id"])["alfa"]) > 0.99, "%s terminou de aparecer" % p["id"])
	h.todos_gesto(0.1)
	for _i in 30:
		h.avancar(0.05, Homenagem.DOOR_X - 10.0, 570.0)
	var gestando := 0
	for p in h.posicoes("despedida"):
		if float(h.membro(p["id"])["gesto_t"]) >= 0.0:
			gestando += 1
	expect(gestando >= 3, "todos fazem o gesto em sequência (%d gestando)" % gestando)
	await process_frame
	h.queue_redraw()
	await process_frame
	h.modo("")
	expect(not h.visible, "modo vazio esconde")


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
