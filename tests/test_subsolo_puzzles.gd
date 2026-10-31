extends SceneTree

# Os três puzzles de energia do hub (estado puro) e a sua ligação com o DcSubsolo: qualquer ordem, uma só fuga.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const P := preload("res://scripts/subsolo/subsolo_puzzles.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var falhas := 0
var game: Node
var sub: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_energia()
	_resfriamento()
	_backups()
	_hub()
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	sub = game.sacrificio.subsolo
	await _no_hub()
	game.queue_free()
	await process_frame
	Mapa.esvaziar_cache()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("SUBSOLO_PUZZLES falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_PUZZLES ok")
	quit(0)


func _energia() -> void:
	var e = P.Energia.new([2, 0, 1])
	expect(e.apertar(2) == "ok" and e.progresso() == 1, "energia: 1º acerto")
	expect(e.apertar(1) == "errou" and e.progresso() == 0 and not e.resolvido(), "energia: errar volta ao início")
	expect(e.apertar(2) == "ok" and e.apertar(0) == "ok" and e.apertar(1) == "completo" and e.resolvido(), "energia: completa na sequência")
	expect(e.apertar(0) == "completo" and e.progresso() == 3, "energia: depois de resolvida nada muda")


func _resfriamento() -> void:
	var r = P.Resfriamento.new([0, 2, 3])
	r.alternar(0)
	r.alternar(2)
	expect(not r.resolvido(), "resfriamento: faltou uma válvula")
	r.alternar(3)
	expect(r.resolvido() and r.abertas() == [0, 2, 3], "resfriamento: conjunto exato resolve")
	r.alternar(1)
	expect(not r.resolvido(), "resfriamento: válvula a mais desfaz")
	r.alternar(1)
	expect(r.resolvido(), "resfriamento: alternar duas vezes desfaz")


func _backups() -> void:
	var b = P.Backups.new(3)
	expect(b.pegar(1) and b.carregando() == 1, "backups: pegar o módulo 1")
	expect(not b.pegar(0), "backups: com outro na mão não pega")
	expect(b.entregar(2) == "errado" and b.carregando() == -1, "backups: baia errada devolve o módulo")
	expect(b.pegar(1), "backups: o módulo devolvido pode ser pego de novo")
	expect(b.entregar(1) == "ok" and not b.resolvido(), "backups: baia certa")
	expect(not b.pegar(1), "backups: módulo já entregue não sai de novo")
	b.pegar(0)
	b.entregar(0)
	b.pegar(2)
	expect(b.entregar(2) == "completo" and b.resolvido(), "backups: três entregues resolvem")


func _hub() -> void:
	var nomes := ["energia", "resfriamento", "backups"]
	var ordens := [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
	for o in ordens:
		var h = P.Hub.new()
		var r := []
		for i in o:
			r.append(h.registrar(nomes[i]))
		expect(r == [false, false, true] and h.completo() and h.religadas() == 3, "hub: ordem %s completa só na terceira (%s)" % [str(o), str(r)])
		expect(not h.registrar(nomes[o[0]]) and h.religadas() == 3, "hub: registrar de novo não conta")
	var h2 = P.Hub.new()
	expect(not h2.registrar("nao_existe") and h2.religadas() == 0, "hub: ala desconhecida é ignorada")


func _objeto(tipo: String, idx: int) -> Dictionary:
	for o in sub.objetos_do_hub():
		if String(o["tipo"]) == tipo and int(o["idx"]) == idx:
			return o
	return {}


func _perto_de(o: Dictionary) -> void:
	game.player.position = Vector2(float(o["x"]), float(game.ground_y))
	game.player.velocity = Vector2.ZERO


func _no_hub() -> void:
	sub.entrar("hub")
	var fugas := []
	sub.fuga_iniciada.connect(func(): fugas.append(1))
	expect(not bool(sub.requisitos.get("hub_completo", false)), "a porta do hub começa trancada")
	var seq: Array = Mapa.area("hub")["puzzles"]["energia"]["sequencia"]
	# energia: errar e depois acertar
	_perto_de(_objeto("disjuntor", (int(seq[0]) + 1) % 3))
	expect(sub.interagir(), "interagir perto de um disjuntor consome o [E]")
	expect(sub.puzzles.energia.progresso() == 0, "disjuntor errado não avança")
	for i in seq:
		_perto_de(_objeto("disjuntor", int(i)))
		sub.interagir()
	expect(sub.puzzles.energia.resolvido() and sub.hub.religadas() == 1, "energia religada (%d)" % sub.hub.religadas())
	expect(fugas.is_empty(), "uma ala só não dispara a fuga")
	# sair e voltar não reseta
	sub.entrar("poco_a")
	sub.entrar("hub")
	expect(sub.puzzles.energia.resolvido() and sub.hub.religadas() == 1, "reentrar no hub mantém as alas religadas")
	# backups
	var n: int = int(Mapa.area("hub")["puzzles"]["backups"]["n"])
	for i in n:
		_perto_de(_objeto("modulo", i))
		sub.interagir()
		_perto_de(_objeto("baia", i))
		sub.interagir()
	expect(sub.puzzles.backups.resolvido() and sub.hub.religadas() == 2, "backups religados")
	# resfriamento
	for v in Mapa.area("hub")["puzzles"]["resfriamento"]["alvo"]:
		_perto_de(_objeto("valvula", int(v)))
		sub.interagir()
	expect(sub.hub.completo() and bool(sub.requisitos.get("hub_completo", false)), "as três alas abrem a porta do hub")
	expect(fugas == [1], "a fuga é iniciada exatamente uma vez (%d)" % fugas.size())
	sub.entrar("hub")
	_perto_de(_objeto("valvula", 0))
	sub.interagir()
	expect(fugas == [1], "reentrar e interagir não dispara a fuga de novo")
	# longe de qualquer objeto o [E] não é consumido
	game.player.position = Vector2(60.0, float(game.ground_y))
	expect(not sub.interagir(), "longe dos objetos o [E} segue para o jogo")


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
