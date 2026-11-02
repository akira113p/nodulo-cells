extends SceneTree

# A abertura que o jogo lembra de pular, o mosaico que abre o jogo, o azul do notebook e as opções novas (scripts/sistema/sistema.gd):
# na primeira vez a cena do quarto passa inteira; ao acabar o jogo anota "abertura vista" e liga "pular a abertura"; nas vezes seguintes a
# cena já escurece para o jogo (uma vez só) e a opção desligada devolve a cena. Ao fim da abertura o mosaico abre o jogo.

const Salvar := preload("res://scripts/sistema/salvar.gd")
const Opcoes := preload("res://scripts/sistema/opcoes.gd")
const PainelOpcoes := preload("res://scripts/sistema/painel_opcoes.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")
const OPC := "user://opcoes_abertura_teste.cfg"
const SAVE := "user://save_abertura_teste.cfg"

var falhas := 0
var game: Node


class FalsoTitulo extends Node:
	signal finished
	signal continuar_pedido
	var state := "menu"
	var pulos := 0

	func skip() -> void:
		pulos += 1


func _initialize() -> void:
	call_deferred("_run")


func _novo_titulo(estado: String) -> FalsoTitulo:
	var f := FalsoTitulo.new()
	f.state = estado
	game.add_child(f)
	game.title_screen = f
	return f


func _limpar(f: FalsoTitulo) -> void:
	game.title_screen = null
	f.queue_free()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var s: Node = game.sistema
	Salvar.caminho_atual = SAVE
	for c in [OPC, SAVE]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(c))
	s.caminho_opcoes = OPC
	s.grava_opcoes = true
	s.recarregar_opcoes()

	# opções novas: padrão e ida e volta
	expect(not bool(s.opcoes["pular_abertura"]) and not bool(s.opcoes["abertura_vista"]) and bool(s.opcoes["controle"]), "padrão: abertura inteira, controle ligado")
	var d: Dictionary = Opcoes.ler(OPC)
	d["pular_abertura"] = true
	d["controle"] = false
	Opcoes.gravar(d, OPC)
	var lida: Dictionary = Opcoes.ler(OPC)
	expect(bool(lida["pular_abertura"]) and not bool(lida["controle"]) and not bool(lida["tutorial_visto"]), "as opções novas voltam do arquivo")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OPC))
	s.recarregar_opcoes()

	# primeira vez: a cena passa inteira
	var f1 := _novo_titulo("cena")
	s._process(0.1)
	expect(f1.pulos == 0, "na primeira vez a abertura não é pulada")
	f1.finished.emit()
	expect(bool(s.opcoes["abertura_vista"]) and not bool(s.opcoes["pular_abertura"]), "ao acabar, o jogo anota a abertura vista mas não liga o pulo sozinho")
	expect(bool(Opcoes.ler(OPC)["abertura_vista"]) and not bool(Opcoes.ler(OPC)["pular_abertura"]), "e grava no arquivo")
	expect(s.transicao != null and s.transicao.estilo == "mosaico" and s.transicao.ativa(), "o jogo abre em mosaico")
	_limpar(f1)
	s._process(0.1)

	# segunda vez: a cena passa inteira, a menos que o jogador ligue "Pular a abertura" nas Opções
	var f2 := _novo_titulo("menu")
	s._process(0.1)
	expect(f2.pulos == 0, "no menu a abertura ainda não começou, nada a pular")
	f2.state = "cena"
	s._process(0.1)
	s._process(0.1)
	expect(f2.pulos == 0, "na segunda vez a cena também passa inteira: o jogo não liga o pulo sozinho")
	f2.finished.emit()
	expect(bool(Opcoes.ler(OPC)["abertura_vista"]), "a abertura continua anotada como vista")
	_limpar(f2)
	s._process(0.1)

	# com "Pular a abertura" ligado nas Opções, a cena escurece direto para o jogo, uma vez só
	var o: Dictionary = Opcoes.ler(OPC)
	o["pular_abertura"] = true
	Opcoes.gravar(o, OPC)
	s.recarregar_opcoes()
	var f2b := _novo_titulo("cena")
	s._process(0.1)
	s._process(0.1)
	expect(f2b.pulos == 1, "com a opção ligada a cena é pulada, uma vez só")
	_limpar(f2b)
	s._process(0.1)
	# com a opção desligada de novo, a cena volta
	o["pular_abertura"] = false
	Opcoes.gravar(o, OPC)
	s.recarregar_opcoes()
	var f3 := _novo_titulo("cena")
	s._process(0.1)
	expect(f3.pulos == 0, "com 'Pular a abertura' desligado a cena passa inteira")
	_limpar(f3)
	s._process(0.1)

	# o painel tem as duas linhas novas e o controle liga e desliga na hora
	var chaves: Array = []
	for l in PainelOpcoes.LINHAS:
		chaves.append(l[0])
	expect("pular_abertura" in chaves and "controle" in chaves and chaves.back() == "voltar", "o painel tem 'Pular a abertura' e 'Controle', e termina em Voltar")
	var painel = PainelOpcoes.new()
	painel.game = game
	painel.caminho = OPC
	root.add_child(painel)
	await process_frame
	painel.linha = chaves.find("controle")
	painel.mudar(-1)
	expect(not bool(painel.opcoes["controle"]) and not s.controles.ligado, "desligar o controle nas opções vale na hora")
	painel.mudar(1)
	expect(bool(painel.opcoes["controle"]) and s.controles.ligado, "e ligar de novo também")
	painel.linha = chaves.find("pular_abertura")
	painel.mudar(1)
	painel.fechar()
	await process_frame
	expect(bool(Opcoes.ler(OPC)["pular_abertura"]) and not is_instance_valid(painel), "fechar o painel grava 'Pular a abertura' e o fecha")

	# o azul do notebook: toca na hora de abrir, não a cada quadro
	var win = game.win11_andar
	var estado_antes: String = String(win.estado)
	s.transicao = null
	win.estado = "aberto"
	s._checar_notebook()
	var azul_ok: bool = s.transicao != null and s.transicao.estilo == "azul"
	s.transicao.estilo = ""
	s._checar_notebook()
	var repetiu: bool = s.transicao.estilo != ""
	win.estado = estado_antes
	s._checar_notebook()
	expect(azul_ok, "abrir o notebook toca o véu azul do Windows")
	expect(not repetiu, "e só toca na hora de abrir, não a cada quadro")

	# Continuar: quem continua um jogo já sabe jogar
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OPC))
	s.recarregar_opcoes()
	game.completed_missions = {"cracha_recepcao": true}
	expect(s.salvar_agora(), "grava um save de teste")
	s.continuar_do_titulo()
	expect(bool(s.opcoes["tutorial_visto"]) and bool(Opcoes.ler(OPC)["tutorial_visto"]), "Continuar marca o tutorial como feito")

	for c in [OPC, SAVE]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(c))
	Salvar.caminho_atual = Salvar.CAMINHO
	Opcoes.aplicar(Opcoes.PADRAO)
	game.queue_free()
	await create_timer(0.4).timeout
	if falhas > 0:
		push_error("ABERTURA falhou: %d" % falhas)
		quit(1)
		return
	print("ABERTURA ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
