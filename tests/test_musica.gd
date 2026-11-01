extends SceneTree

# A trilha do prédio (scripts/sistema/musica.gd e barramentos.gd): a decisão pura do que toca em cada estado do jogo, os buses, o
# crossfade sem empilhar faixas, o intro+loop do duelo, o ducking e o abafamento do elevador, e o mapa só cita arquivos que existem.

const Musica := preload("res://scripts/sistema/musica.gd")
const Barramentos := preload("res://scripts/sistema/barramentos.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dados = JSON.parse_string(FileAccess.get_file_as_string(Musica.DADOS))
	var faixas: Dictionary = dados["faixas"]
	for sala in faixas:
		expect(ResourceLoader.exists(String(faixas[sala])), "a faixa de %s existe e foi importada" % sala)
	expect(ResourceLoader.exists(String(dados["duelo"]["intro"])) and ResourceLoader.exists(String(dados["duelo"]["loop"])), "o duelo tem intro e loop")
	expect(faixas.size() == 6, "uma faixa para cada um dos seis andares do prédio")

	# decisão pura
	var normal := {"sala": "salao", "viajando": false, "dialogo": false, "desafio": "fora", "luta": false, "notebook": false, "final": false, "abertura": false}
	expect(Musica.decidir(normal, faixas) == {"faixa": "salao", "duck": false, "abafar": false, "tensao": 0.0}, "no Open Space toca a faixa do Open Space")
	expect(Musica.decidir(_com(normal, {"dialogo": true}), faixas)["duck"] == true, "diálogo abaixa a música")
	expect(Musica.decidir(_com(normal, {"desafio": "triagem"}), faixas)["duck"] == true, "a triagem abaixa a música")
	expect(Musica.decidir(_com(normal, {"desafio": "duelo"}), faixas)["faixa"] == "duelo", "o duelo troca para a música do Colecionador")
	expect(Musica.decidir(_com(normal, {"viajando": true}), faixas) == {"faixa": "salao", "duck": false, "abafar": true, "tensao": 0.0}, "o elevador abafa a música")
	for chave in ["final", "abertura", "luta"]:
		expect(Musica.decidir(_com(normal, {chave: true}), faixas)["faixa"] == "", "%s: silêncio" % chave)
	expect(Musica.decidir(_com(normal, {"sala": "datacenter"}), faixas)["faixa"] == "", "o Data Center não tem faixa de andar")
	# tensão: a triagem e o quadro de riscos têm relógio e aceleram a faixa; o duelo tem faixa própria
	expect(Musica.decidir(_com(normal, {"desafio": "triagem"}), faixas)["tensao"] == 1.0, "a triagem tem relógio: a música acelera")
	expect(Musica.decidir(_com(normal, {"desafio": "riscos"}), faixas)["tensao"] == 1.0, "o quadro de riscos também")
	for outro in [{"desafio": "duelo"}, {"desafio": "arcade"}, {"luta": true}, {"dialogo": true}]:
		expect(Musica.decidir(_com(normal, outro), faixas)["tensao"] == 0.0, "sem tensão em %s" % str(outro))
	# reverb por sala
	var tabela: Dictionary = dados["reverb"]
	for sala in ["saguao", "salao", "laboratorio", "seguranca", "crise", "gabinete", "datacenter"]:
		expect(tabela.has(sala), "tem reverb para %s" % sala)
	expect(Musica.reverb_da_sala("desconhecida", tabela) == {"sala": 0.4, "umido": 0.0}, "sala desconhecida: sem reverb")
	expect(float(Musica.reverb_da_sala("datacenter", tabela)["sala"]) > float(Musica.reverb_da_sala("laboratorio", tabela)["sala"]), "o Data Center é maior que o Laboratório")
	var absurdo: Dictionary = Musica.reverb_da_sala("x", {"x": {"sala": 5.0, "umido": 9.0}})
	expect(float(absurdo["sala"]) == 1.0 and float(absurdo["umido"]) == 0.5, "valores absurdos ficam limitados")

	# buses
	Barramentos.garantir()
	Barramentos.garantir()
	var n_musica := 0
	for i in AudioServer.bus_count:
		if AudioServer.get_bus_name(i) == Barramentos.MUSICA:
			n_musica += 1
	expect(n_musica == 1 and AudioServer.get_bus_index(Barramentos.EFEITOS) >= 0, "os buses são criados uma vez só")
	Barramentos.definir_volume(Barramentos.MUSICA, 0.0)
	expect(Barramentos.volume(Barramentos.MUSICA) == 0.0, "volume 0 é silêncio de verdade")
	Barramentos.definir_volume(Barramentos.MUSICA, 0.5)
	expect(absf(Barramentos.volume(Barramentos.MUSICA) - 0.5) < 0.01, "o volume volta ao valor pedido")
	Barramentos.definir_volume(Barramentos.MUSICA, 1.0)
	Barramentos.reverb(0.8, 0.2)
	var rv: Dictionary = Barramentos.reverb_atual()
	expect(rv["ligado"] and absf(float(rv["sala"]) - 0.8) < 0.01 and absf(float(rv["umido"]) - 0.2) < 0.01, "o reverb dos efeitos liga com o tamanho pedido")
	Barramentos.reverb(0.8, 0.0)
	expect(not Barramentos.reverb_atual()["ligado"], "molhado 0 desliga o reverb")

	# o tocador
	var m: Node = Musica.new()
	root.add_child(m)
	await process_frame
	m.tocar("saguao")
	expect(m.faixa == "saguao" and m.tocando(), "a faixa da recepção toca")
	for i in 40:
		m._process(0.05)
	expect(m.volume_db_atual() > -16.0, "depois do fade o volume chega perto do alvo (%.1f dB)" % m.volume_db_atual())
	m.tocar("saguao")
	expect(m.faixa == "saguao", "pedir a mesma faixa não reinicia")
	m.tocar("salao")
	expect(m.faixa == "salao" and m.saindo(), "trocar de andar põe a antiga para sair")
	m.tocar("laboratorio")
	m.tocar("crise")
	for i in 80:
		m._process(0.05)
	expect(m.faixa == "crise" and m.tocando() and not m.saindo(), "trocas rápidas não empilham faixas")
	# ducking
	var antes: float = m.volume_db_atual()
	m.duck = true
	for i in 40:
		m._process(0.05)
	expect(m.volume_db_atual() < antes - 6.0, "o ducking abaixa pelo menos 6 dB (%.1f → %.1f)" % [antes, m.volume_db_atual()])
	m.duck = false
	for i in 60:
		m._process(0.05)
	expect(absf(m.volume_db_atual() - antes) < 1.0, "e volta ao normal")
	# tensão: a faixa acelera 4% e volta
	m.tensao = 1.0
	for i in 60:
		m._process(0.05)
	expect(absf(m.pitch_atual() - 1.04) < 0.005, "com tensão a faixa acelera 4%% (%.3f)" % m.pitch_atual())
	m.tensao = 0.0
	for i in 60:
		m._process(0.05)
	expect(absf(m.pitch_atual() - 1.0) < 0.005, "e sem tensão volta ao ritmo normal (%.3f)" % m.pitch_atual())
	# o reverb acompanha a sala, e só muda quando a sala muda
	m.ajustar_reverb("gabinete")
	expect(m.sala_do_reverb == "gabinete" and Barramentos.reverb_atual()["ligado"] and float(Barramentos.reverb_atual()["sala"]) > 0.8, "na Diretoria o reverb é de sala grande")
	m.ajustar_reverb("sala_sem_tabela")
	expect(not Barramentos.reverb_atual()["ligado"], "sala sem tabela: reverb desligado")
	# abafamento
	m.abafar(true)
	expect(Barramentos.passa_baixa_ligado(), "o passa-baixa liga")
	m.abafar(false)
	expect(not Barramentos.passa_baixa_ligado(), "e desliga")
	# duelo: intro e depois loop
	m.tocar("duelo")
	expect(m.faixa == "duelo" and m.tocando(), "o duelo começa pelo intro")
	m._a.stop()
	m._process(0.05)
	expect(m.tocando() and m._a.stream == m._loop_do_duelo, "acabado o intro, segue o loop")
	m.tocar("")
	for i in 80:
		m._process(0.05)
	expect(not m.tocando(), "pedir silêncio para tudo")
	m.queue_free()
	await create_timer(0.8).timeout  # deixa o servidor de áudio soltar as faixas antes de sair
	if falhas > 0:
		push_error("MUSICA falhou: %d" % falhas)
		quit(1)
		return
	print("MUSICA ok")
	quit(0)


func _com(base: Dictionary, mudancas: Dictionary) -> Dictionary:
	var d := base.duplicate()
	d.merge(mudancas, true)
	return d


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
