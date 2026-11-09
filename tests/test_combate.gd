extends SceneTree

# O combate do Subsolo: dados e sprites coerentes, monstros só onde devem (nunca nas áreas dos NPCs), equilíbrio (quase a mesma vida e dano),
# golpe, tiro e café do estagiário, nenhum ataque durante uma tarefa, morte volta ao checkpoint e a cena dos NPCs entrega o equipamento.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Inimigo := preload("res://scripts/combate/inimigo.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var falhas := 0
var game: Node
var sub: Node
var cb: Node2D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dados = JSON.parse_string(FileAccess.get_file_as_string("res://data/combate.json"))
	_dados(dados)
	_inimigo_puro(dados)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	sub = game.sacrificio.subsolo
	cb = sub.combate
	await _areas()
	await _jogador()
	await _tarefa_e_morte()
	await _entrega()
	await _gerado()
	await _reentrada()
	game.queue_free()
	await process_frame
	Mapa.esvaziar_cache()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("COMBATE falhou: %d" % falhas)
		quit(1)
		return
	print("COMBATE ok")
	quit(0)


func _dados(d: Dictionary) -> void:
	var inim: Dictionary = d["inimigos"]
	expect(inim.size() >= 7, "os sete monstros pedidos existem (%d)" % inim.size())
	for id in ["zumbi", "arqueiro", "granadeiro", "corredor", "lacerador", "escorpiao", "verme"]:
		expect(inim.has(id), "monstro %s" % id)
	for id in inim:
		var def: Dictionary = inim[id]
		var meta := Inimigo.meta(String(def["pasta"]))
		expect(not meta.is_empty(), "%s: anim.json" % id)
		for papel in def["anim"]:
			var a := String(def["anim"][papel])
			expect(meta.has(a), "%s: animação %s (%s)" % [id, a, papel])
			expect(FileAccess.file_exists(Inimigo.PASTA + String(def["pasta"]) + "/" + a + "_strip.png"), "%s: tira de %s" % [id, a])
		# equilíbrio: ninguém é muito mais forte que os outros
		expect(float(def["vida"]) == 90.0, "%s: vida igual para todos" % id)
		expect(float(def["dano"]) >= 10.0 and float(def["dano"]) <= 14.0, "%s: dano entre 10 e 14" % id)
	var areas: Dictionary = d["areas"]
	for id in ["antecamara", "final"]:
		expect((areas[id] as Array).is_empty(), "sem monstros em %s (área dos NPCs)" % id)
	for id in areas:
		if id == "nota":
			continue
		for e in areas[id]:
			expect(inim.has(String(e["t"])), "%s: monstro desconhecido %s" % [id, e["t"]])
	# os mais fortes só aparecem perto do fim
	var primeira := {}
	var ordem: Array = Mapa.carregar()["ordem"]
	for i in ordem.size():
		for e in areas.get(String(ordem[i]), []):
			if not primeira.has(String(e["t"])):
				primeira[String(e["t"])] = i
	for novo in ["corredor", "lacerador", "escorpiao", "verme"]:
		for velho in ["zumbi", "arqueiro", "granadeiro"]:
			expect(int(primeira[novo]) > int(primeira[velho]), "%s aparece depois de %s" % [novo, velho])


func _inimigo_puro(d: Dictionary) -> void:
	var z = Inimigo.new("zumbi", d["inimigos"]["zumbi"], 500.0, 570.0)
	var golpes := 0
	var alvo := Vector2(440.0, 570.0)
	for i in 240:
		for ev in z.atualizar(1.0 / 60.0, alvo, true):
			if ev["tipo"] == "golpe":
				golpes += 1
				expect((ev["ret"] as Rect2).intersects(Rect2(alvo.x - 20.0, alvo.y - 100.0, 40.0, 100.0)), "o golpe do zumbi alcança o estagiário")
	expect(golpes >= 1, "o zumbi ataca quem está perto (%d)" % golpes)
	var z2 = Inimigo.new("zumbi", d["inimigos"]["zumbi"], 500.0, 570.0)
	var g2 := 0
	for i in 400:
		g2 += z2.atualizar(1.0 / 60.0, alvo, false).size()
	expect(g2 == 0, "sem poder atacar (tarefa/cena) o zumbi não faz nada")
	var a = Inimigo.new("arqueiro", d["inimigos"]["arqueiro"], 900.0, 570.0)
	var flechas := 0
	for i in 400:
		for ev in a.atualizar(1.0 / 60.0, Vector2(600.0, 570.0), true):
			if ev["tipo"] == "flecha":
				flechas += 1
	expect(flechas >= 1, "o arqueiro atira")
	var gr = Inimigo.new("granadeiro", d["inimigos"]["granadeiro"], 900.0, 570.0)
	var granadas := 0
	for i in 400:
		for ev in gr.atualizar(1.0 / 60.0, Vector2(600.0, 570.0), true):
			if ev["tipo"] == "granada":
				granadas += 1
	expect(granadas >= 1, "o granadeiro joga granada")
	var l = Inimigo.new("lacerador", d["inimigos"]["lacerador"], 500.0, 570.0)
	l.receber_golpe(25.0, 400.0, 100.0)
	expect(l.vida == 65.0 and l.estado == "dano", "o golpe tira vida e interrompe o monstro")
	l.receber_golpe(40.0, 400.0, 100.0)
	expect(l.receber_golpe(40.0, 400.0, 100.0) and not l.vivo, "três golpes de combo matam (25+40+40 >= 90)")


func _passo(s: float) -> void:
	var t := 0.0
	while t < s:
		cb._process(1.0 / 60.0)
		t += 1.0 / 60.0


func _areas() -> void:
	sub.entrar("antecamara")
	await process_frame
	expect(cb.inimigos.is_empty(), "antecâmara (NPCs): nenhum monstro")
	sub.entrar("corredor_racks")
	await process_frame
	expect(cb.inimigos.size() == 8, "corredor dos racks: 8 monstros (%d)" % cb.inimigos.size())
	var tipos := {}
	for m in cb.inimigos:
		tipos[m.id] = true
	expect(tipos.keys().size() == 3 and not tipos.has("corredor") and not tipos.has("lacerador"), "no começo só os monstros iniciais (%s)" % str(tipos.keys()))
	expect(cb.equipado(), "entrar numa área de monstros sem passar pelos NPCs ainda dá o equipamento (atalho de teste)")
	sub.entrar("hub")
	await process_frame
	var tipos_hub := {}
	for m in cb.inimigos:
		tipos_hub[m.id] = true
	expect(tipos_hub.has("corredor") and tipos_hub.has("lacerador") and tipos_hub.has("escorpiao"), "no hub entram os mais fortes")
	sub.entrar("fuga")
	await process_frame
	expect(cb.inimigos.size() >= 1, "a fuga tem monstros nas plataformas")
	for m in cb.inimigos:
		expect(not m.plat.is_empty(), "monstro da fuga está sobre uma plataforma")
	# a plataforma cai e ele cai junto
	var m0 = cb.inimigos[0]
	game.active_platforms.erase(m0.plat)
	_passo(0.1)
	expect(m0.caindo, "o monstro cai junto com a plataforma")
	sub.entrar("final")
	await process_frame
	expect(cb.inimigos.is_empty(), "final (NPCs): nenhum monstro")


func _jogador() -> void:
	sub.entrar("corredor_racks")
	await process_frame
	cb.inimigos.clear()
	cb.dar("espada")
	cb.dar("arco")
	cb.dar("cafe")
	var pl = game.player
	pl.position = Vector2(300.0, game.ground_y)
	pl.facing = 1
	var def: Dictionary = cb.dados["inimigos"]["zumbi"]
	var z = Inimigo.new("zumbi", def, 360.0, game.ground_y)
	z.estado = "parado"
	sub._inv_estrela = 999.0
	cb.inimigos.append(z)
	cb._espada()
	_passo(0.5)
	expect(z.vida == 65.0, "o 1º golpe da espada tira 25 (vida %.0f)" % z.vida)
	# combo: o segundo e o terceiro golpes entram em fila
	cb._espada()
	_passo(0.12)
	cb._espada()
	_passo(0.9)
	expect(not z.vivo, "o combo de 3 golpes mata o zumbi (vida %.0f)" % z.vida)
	expect(cb.abates == 1, "contou o abate")
	# tiro
	var a = Inimigo.new("zumbi", def, 700.0, game.ground_y)
	a.estado = "parado"
	cb.inimigos.append(a)
	cb._arco()
	_passo(1.2)
	expect(a.vida == 68.0, "o estilingue tira 22 (vida %.0f)" % a.vida)
	# café
	sub.vida = 40.0
	cb.cafe = 3
	cb._beber()
	_passo(1.1)
	expect(is_equal_approx(sub.vida, 95.0) and cb.cafe == 2, "o café cura 55 e gasta uma carga (vida %.0f, café %d)" % [sub.vida, cb.cafe])
	sub.vida = 100.0
	cb._beber()
	expect(cb.beber_t < 0.0, "com a vida cheia o café não é gasto")


func _tarefa_e_morte() -> void:
	sub.entrar("corredor_racks")
	await process_frame
	var pl = game.player
	# nenhum bicho ataca durante uma tarefa
	sub.vida = 100.0
	sub._inv = 0.0
	sub._inv_estrela = 0.0
	sub.painel.ativa = true
	expect(not cb.pode_agir(), "com a tarefa aberta o combate para")
	expect(not sub.dano(30.0), "e o estagiário não leva dano")
	sub.painel.ativa = false
	# morrer volta ao checkpoint e os monstros voltam
	sub.checkpoint = Vector2(150.0, game.ground_y)
	var n: int = cb.inimigos.size()
	for m in cb.inimigos:
		m.receber_golpe(500.0, 0.0, 0.0)
	pl.position = Vector2(1000.0, game.ground_y)
	sub.vida = 5.0
	sub._inv = 0.0
	sub.dano(40.0)
	await process_frame
	expect(sub.vida == 100.0, "morreu: vida volta a 100")
	expect(pl.position.distance_to(sub.checkpoint) < 4.0, "morreu: volta ao checkpoint")
	expect(cb.inimigos.size() == n and cb.inimigos.all(func(m): return m.vivo), "morreu: os monstros do trecho voltam (%d de %d)" % [cb.inimigos.size(), n])
	# o que ele matou ANTES de um checkpoint seguem mortos; o que matou depois volta
	cb._dano_no_inimigo(cb.inimigos[0], 500.0, 0.0)
	cb._dano_no_inimigo(cb.inimigos[1], 500.0, 0.0)
	sub.checkpoint = Vector2(1650.0, game.ground_y)
	cb._process(0.016)
	expect(cb.mortos_fixos.size() == 2, "um novo checkpoint torna os abates definitivos (%d)" % cb.mortos_fixos.size())
	cb._dano_no_inimigo(cb.inimigos[2], 500.0, 0.0)
	sub._inv = 0.0
	sub._inv_estrela = 0.0
	sub.vida = 1.0
	sub.dano(50.0)
	await process_frame
	expect(cb.inimigos.size() == n - 2, "morreu: os dois de antes do checkpoint ficam mortos e o de depois volta (%d de %d)" % [cb.inimigos.size(), n - 2])


func _tecla(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	cb.entrega._input(ev)


## Roda a cena por `seg` segundos simulados (além do tempo real dos quadros).
func _correr(seg: float) -> void:
	var t := 0.0
	while t < seg and cb.entrega.ativa:
		cb.entrega._process(0.05)
		t += 0.05


func _entrega() -> void:
	cb.zerar()
	cb.entrega.resetar()
	sub.entrar("antecamara")
	await process_frame
	expect(not cb.equipado(), "antes dos NPCs não há equipamento")
	var pl = game.player
	var en = cb.entrega
	pl.position = Vector2(1100.0, game.ground_y)
	pl.on_ground = true
	for i in 3:
		await process_frame
	expect(not en.ativa, "longe do gatilho a cena não começa")
	pl.position = Vector2(1160.0, game.ground_y)
	pl.on_ground = true
	for i in 3:
		await process_frame
	expect(en.ativa, "passar do gatilho começa a cena")
	expect(sub.trava_jogador(), "durante a cena o estagiário fica parado (sem controle)")
	expect(is_equal_approx(game.sacrificio._letter_goal, 1.0), "as barras de cinema ligam")
	expect(en._fase == "andar" and pl.auto_move > 0.0, "o estagiário anda sozinho para a direita")
	var passos: Array = cb.dados["entrega"]["passos"]
	expect(passos.size() >= 10, "a cena tem falas suficientes (%d)" % passos.size())
	for p in passos:
		expect(String(p["fala"]).length() <= 110, "fala curta (<= 110 letras): %s" % String(p["fala"]).substr(0, 24))
	var t := 0.0
	while t < 6.0 and en._fase == "andar":
		await create_timer(0.1).timeout
		t += 0.1
	expect(en._fase == "fala" and absf(pl.position.x - 1300.0) < 40.0, "ele chega ao ponto da cena (x=%d)" % int(pl.position.x))
	expect(pl.auto_move == 0.0 and pl.facing == 1, "para e olha para a direita")
	# sem dano durante a cena
	var v0: float = sub.vida
	sub._inv = 0.0
	sub._inv_estrela = 0.0
	sub.dano(30.0, Vector2(1000.0, game.ground_y))
	expect(is_equal_approx(sub.vida, v0), "não há dano durante a cena")
	# Enter: completa o texto; Enter de novo: próxima fala
	expect(en._passo == 0, "a cena começa pela primeira fala")
	en._rev = 3.0
	_tecla(KEY_ENTER)
	expect(en._passo == 0 and en._rev >= float(en._total), "Enter completa o texto que ainda aparece")
	_tecla(KEY_ENTER)
	expect(en._passo == 1, "Enter com o texto completo vai para a próxima fala")
	# o texto aparece letra a letra
	en._rev = 0.0
	_correr(0.5)
	expect(en._rev > 5.0 and en._rev < float(en._total), "o texto aparece aos poucos (%d de %d)" % [int(en._rev), en._total])
	# anda a cena inteira com Enter; confere cada item na hora em que chega
	var vistos := []
	var guarda := 0
	while en.ativa and guarda < 400:
		guarda += 1
		if en._rev < float(en._total):
			_tecla(KEY_ENTER)
		var item: String = en._item
		if item != "" and not vistos.has(item):
			vistos.append(item)
			expect(en._item_estado == "voo", "o item %s sai da mão do NPC e voa" % item)
			_correr(cb.entrega.TEMPO_VOO + 0.1)
			expect(en._item_estado == "erguido" and en._cartao_t >= 0.0, "o item %s chega, é erguido e o cartão aparece" % item)
			expect((item == "espada" and cb.tem_espada) or (item == "arco" and cb.tem_arco) or (item == "cafe" and cb.cafe == 3), "o item %s foi entregue ao chegar" % item)
		_tecla(KEY_ENTER)
		_correr(0.05)
		if en._fase == "fala" and en._rev >= float(en._total) and en._item_estado == "feito":
			en._t = 999.0
			_correr(0.05)
	expect(vistos == ["espada", "arco", "cafe"], "os 3 itens chegam na ordem do roteiro (%s)" % str(vistos))
	expect(not en.ativa and en.concluida, "a cena termina")
	expect(cb.tem_espada and cb.tem_arco and cb.cafe == 3, "os NPCs entregam o abridor, o estilingue e 3 cafés")
	expect(is_equal_approx(game.sacrificio._letter_goal, 0.0), "as barras de cinema desligam")
	expect(cb.brilho_hud > 0.0, "o HUD brilha ao fim")
	await process_frame
	expect(not sub.trava_jogador(), "depois da cena o estagiário volta ao controle")
	# não repete
	pl.position = Vector2(1400.0, game.ground_y)
	pl.on_ground = true
	await process_frame
	await process_frame
	expect(not en.ativa, "a cena não repete")
	# Esc pula tudo e entrega o que faltar
	cb.zerar()
	en.resetar()
	pl.position = Vector2(1300.0, game.ground_y)
	pl.on_ground = true
	for i in 3:
		await process_frame
	expect(en.ativa, "a cena recomeça depois de resetar")
	await create_timer(0.3).timeout
	_tecla(KEY_ESCAPE)
	expect(not en.ativa and en.concluida, "Esc encerra a cena")
	expect(cb.tem_espada and cb.tem_arco and cb.cafe == 3, "Esc entrega tudo o que faltava")
	expect(is_equal_approx(game.sacrificio._letter_goal, 0.0) and pl.auto_move == 0.0, "Esc devolve barras e controle")


func _gerado() -> void:
	# o jogo de verdade sorteia o labirinto dos racks e o poço B: os monstros precisam nascer por esse layout
	var Spawns := preload("res://scripts/combate/combate_spawns.gd")
	Mapa.gerar = true
	Mapa.semente = 4242
	Mapa.esvaziar_cache()
	sub.entrar("corredor_racks")
	await process_frame
	var area: Dictionary = sub._area
	expect(area.has("grade"), "o labirinto foi gerado")
	expect(cb.inimigos.size() >= 3 and cb.inimigos.size() <= 30, "o labirinto tem monstros (%d)" % cb.inimigos.size())
	var tipos := {}
	for m in cb.inimigos:
		tipos[m.id] = true
		expect(not (m.pos.x < 1200.0 and is_equal_approx(m.pos.y, game.ground_y)), "nenhum monstro na sala onde o estagiário começa")
		expect(m.pos.x > 0.0 and m.pos.x < float(area["largura"]), "monstro dentro da área")
		if m.plat.is_empty():
			expect(is_equal_approx(m.chao_y, game.ground_y) or is_equal_approx(m.chao_y, game.ground_y - 720.0) or is_equal_approx(m.chao_y, game.ground_y - 1440.0), "monstro no piso de uma sala (y %.0f)" % m.chao_y)
			expect(m.x_max - m.x_min <= 1200.0, "monstro preso à sala dele")
		else:
			expect(game.active_platforms.has(m.plat), "monstro sobre uma plataforma que existe")
		for e in area["estacoes"]:
			expect(not (absf(float(e["y"]) - m.chao_y) < 60.0 and absf(float(e["x"]) - m.pos.x) < 100.0), "monstro longe das estações")
	expect(not tipos.has("corredor") and not tipos.has("lacerador"), "o labirinto só tem os monstros iniciais (%s)" % str(tipos.keys()))
	# mesma semente, mesmos monstros
	var a1 := Spawns.gerar(area, cb.dados["gerado"]["corredor_racks"], 99)
	var a2 := Spawns.gerar(area, cb.dados["gerado"]["corredor_racks"], 99)
	expect(a1 == a2 and not a1.is_empty(), "mesma semente, mesmos monstros")
	# parede entre ele e o estagiário: ninguém ataca nem atira através dela
	var sol: Array = area["solidos"]
	var r := Rect2(float(sol[0]["x"]), float(sol[0]["y"]), float(sol[0]["w"]), float(sol[0]["h"]))
	expect(cb._segmento_em_ret(Vector2(r.position.x - 200.0, r.position.y + 50.0), Vector2(r.end.x + 200.0, r.position.y + 50.0), r), "a parede bloqueia a linha")
	expect(not cb._segmento_em_ret(Vector2(r.position.x - 200.0, r.position.y - 50.0), Vector2(r.position.x - 100.0, r.position.y - 50.0), r), "e só ela")
	sub.entrar("poco_b")
	await process_frame
	expect(cb.inimigos.size() >= 2, "o poço B gerado tem monstros (%d)" % cb.inimigos.size())
	for m in cb.inimigos:
		expect(not m.plat.is_empty() and game.active_platforms.has(m.plat), "monstro do poço sobre uma plataforma")
	Mapa.gerar = false
	Mapa.semente = 0
	Mapa.esvaziar_cache()


## Entrar no Banco de Dados, sair pelo elevador e voltar: o Subsolo recomeça na área onde ele estava, com o equipamento.
func _reentrada() -> void:
	var s = game.sacrificio
	game.completed_missions["aprovacao_diretor"] = true
	s._begin("descer")
	game.load_room(s._room_index("datacenter"), 200.0)
	await process_frame
	expect(sub.ativo() and sub.area_id == "antecamara", "entrar no Banco de Dados começa o Subsolo")
	sub.entrar("hub")
	cb.dar("espada")
	game.load_room(0, 200.0)
	await process_frame
	expect(not sub.ativo() and s.phase == "descer", "sair do Banco de Dados volta a fase a 'descer' (fase %s)" % s.phase)
	game.load_room(s._room_index("datacenter"), 200.0)
	await process_frame
	expect(sub.ativo() and sub.area_id == "hub", "voltar retoma a área onde ele estava (%s)" % sub.area_id)
	expect(cb.tem_espada, "o equipamento continua com ele")
	game.load_room(0, 200.0)
	await process_frame


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
