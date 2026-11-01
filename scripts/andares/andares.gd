extends Node
## Os desafios dos andares do meio: a triagem de phishing (andar 3, antes da luta com o Meta Knight), o quadro de riscos
## (andar 4, antes da luta com o Ganondorf) e o duelo de perguntas do Colecionador (andar 5, no lugar do quiz antigo).
## Cada desafio é uma tela modal; enquanto ela está aberta, o escritório não recebe nenhuma tecla e o estagiário fica parado.
## Os dados estão em data/andares_desafios.json; os ganchos do game.gd, em docs/andares/ganchos_game.gd.patch.

const Dados := preload("res://scripts/andares/desafio_dados.gd")
const TriagemTela := preload("res://scripts/andares/andares_triagem.gd")
const RiscosTela := preload("res://scripts/andares/andares_riscos.gd")
const DueloTela := preload("res://scripts/andares/andares_duelo.gd")
const CenarioScript := preload("res://scripts/andares/andares_cenario.gd")
const PropsScript := preload("res://scripts/andares/andares_props.gd")
const ArcadeTela := preload("res://scripts/andares/andares_arcade.gd")
const PropsLogica := preload("res://scripts/andares/props_logica.gd")
const Transicao := preload("res://scripts/sistema/transicao_genero.gd")

## sala → desafio que abre antes da luta
const ANTES_DA_LUTA := {"seguranca": "triagem", "crise": "riscos"}

var game: Node2D
var player: Node2D
var estado := "fora"  # fora, triagem, riscos, duelo
var dados := {}
var tela: Node = null
var props: Node2D  # adereços com [E], balões dos colegas e o recorde da Célula (andares 0–2)
var cenario: Node2D  # câmeras de CFTV, TVs de alerta, sirene e células na janela dos andares 3, 4 e 5
var feitos := {}  # sala → resultado do desafio já concluído (depois de uma derrota na luta ele não se repete)

var _andar := ""
var _ao_terminar := Callable()


func setup(g: Node2D, p: Node2D) -> void:
	game = g
	player = p
	dados = Dados.carregar()
	cenario = CenarioScript.new()
	cenario.name = "Cenario"
	add_child(cenario)
	cenario.setup(g)
	props = PropsScript.new()
	props.name = "Props"
	add_child(props)
	props.setup(g, self)


func on_room_loaded(room_id: String) -> void:
	if estado != "fora":
		encerrar()
	if cenario != null:
		cenario.on_room_loaded(room_id)
	if props != null:
		props.on_room_loaded(room_id)


func locks_player() -> bool:
	if estado == "fora":
		return false
	# no duelo o estagiário se mexe enquanto desvia das células
	return not (tela != null and tela.has_method("libera_o_jogador") and tela.libera_o_jogador())


func pede_desafio(andar: String) -> bool:
	return ANTES_DA_LUTA.has(andar) and not feitos.has(andar) and not dados.is_empty()


## Abre o desafio da sala; `ao_terminar` recebe o resultado ({acertos, total, bonus, pulado, andar}). Sem desafio a abrir,
## chama `ao_terminar` na hora com {}.
func iniciar(andar: String, ao_terminar: Callable) -> void:
	if estado != "fora":
		return
	if not pede_desafio(andar):
		if ao_terminar.is_valid():
			ao_terminar.call({})
		return
	_andar = andar
	_ao_terminar = ao_terminar
	var tipo := String(ANTES_DA_LUTA[andar])
	tela = _nova_tela(tipo)
	tela.iniciar(dados[tipo])
	tela.terminou.connect(_ao_fim_da_tela)
	estado = tipo
	add_child(tela)


## [E] num adereço dos andares 0–2 (bebedouro, impressora, fliperama, segredos). true = tratou a tecla.
func try_interact() -> bool:
	return estado == "fora" and props != null and props.try_interact()


## O fliperama do Laboratório: o recorde de pontos fica em user://progresso.cfg.
func iniciar_arcade() -> void:
	if estado != "fora":
		return
	# a ficha cai e brilha por cima do fliperama que se abre
	var ficha := Transicao.new()
	add_child(ficha)
	ficha.tocar("ficha")
	ficha.terminou.connect(ficha.queue_free)
	tela = ArcadeTela.new()
	tela.iniciar(int(Time.get_ticks_msec()), int(props.progresso.get("recorde_arcade", 0)))
	tela.terminou.connect(_ao_fim_do_arcade)
	estado = "arcade"
	add_child(tela)


func _ao_fim_do_arcade(res: Dictionary) -> void:
	encerrar()
	var pontos := int(res.get("pontos", 0))
	if pontos > int(props.progresso.get("recorde_arcade", 0)):
		props.progresso["recorde_arcade"] = pontos
		PropsLogica.gravar_progresso(props.progresso, props.caminho_progresso)
		game._show_toast("Colisão Arcade: %d pontos — novo recorde!" % pontos, 4.0)
	elif pontos > 0:
		game._show_toast("Colisão Arcade: %d pontos (recorde: %d)" % [pontos, int(props.progresso.get("recorde_arcade", 0))], 4.0)


## O duelo do Colecionador no lugar do quiz antigo. false = não abriu (já concluído ou sem dados): o jogo cai no quiz.
func iniciar_duelo(npc: Dictionary) -> bool:
	if estado != "fora" or dados.is_empty() or not dados.has("duelo"):
		return false
	if bool(game.completed_missions.get("aprovacao_diretor", false)):
		return false
	_andar = "gabinete"
	tela = DueloTela.new()
	tela.iniciar(game, npc, dados["duelo"])
	tela.terminou.connect(_ao_fim_do_duelo)
	estado = "duelo"
	add_child(tela)
	return true


func _ao_fim_do_duelo(res: Dictionary) -> void:
	encerrar()
	if bool(res.get("venceu", false)):
		# o mesmo caminho do quiz antigo: conclui a missão, libera o Subsolo e começa o alarme
		game._answer_quiz(int(game.quiz_data.get("correta", 1)))


func _nova_tela(tipo: String) -> Node:
	match tipo:
		"triagem":
			return TriagemTela.new()
		"riscos":
			return RiscosTela.new()
	return null


func _ao_fim_da_tela(res: Dictionary) -> void:
	var r := res.duplicate()
	r["andar"] = _andar
	if not bool(r.get("pulado", false)):
		feitos[_andar] = r
	var volta := _ao_terminar
	encerrar()
	if volta.is_valid():
		volta.call(r)


func encerrar() -> void:
	if tela != null:
		if tela.get_parent() == self:
			remove_child(tela)
		tela.queue_free()
		tela = null
	estado = "fora"
	_ao_terminar = Callable()


# as telas (filhas deste nó) leem a tecla antes; o que sobrar não passa daqui
func _input(event: InputEvent) -> void:
	if estado != "fora" and event is InputEventKey:
		get_viewport().set_input_as_handled()
