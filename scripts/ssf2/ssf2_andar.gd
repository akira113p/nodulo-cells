extends Node
## As lutas do SSF2 nos andares 3 (Meta Knight, segurança) e 4 (Ganondorf, crise) dentro do onboarding: as falas
## 1–2 do chefe, a provocação real dele (o taunt neutro com a voz, na escala do NPC do escritório; o andar com "demonstracao" não tem provocação), o corte para o
## Desk, a luta (ssf2_cena + ssf2_hud), o resultado e, na vitória, a missão concluída e a fala 3; na derrota, o
## cartão com a lição do especial que mais acertou o estagiário e "Tentar de novo" com o computador um nível
## abaixo; "Sair da luta" volta ao andar sem concluir. Da provocação à volta, nenhuma tecla chega ao escritório.
## Os dados de cada andar estão em data/ssf2_lutas.json; os ganchos do game.gd, em docs/ssf2/ganchos_game.patch.

const SSF2Cena := preload("res://scripts/ssf2/ssf2_cena.gd")
const SSF2Hud := preload("res://scripts/ssf2/ssf2_hud.gd")
const SSF2Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const Transicao := preload("res://scripts/sistema/transicao_genero.gd")
const DcAssets := preload("res://scripts/world/dc_assets.gd")
const LUTAS := "res://data/ssf2_lutas.json"
const RAIZ := "res://assets/rea/ssf2/luta/"
const PASSO := 1.0 / 30.0
const PX := 2.0  # px das folhas da luta por px do SSF2
const CORTE_SEGUNDOS := 0.75  # o escritório se fecha num ponto (CRT) e some no preto antes do Desk
const SONS_DA_PROVOCACAO := 3

var game: Node2D
var player: Node2D
var estado := "fora"  # fora, provocacao, transicao, luta, cartao, volta
var nivel_atual := {}  # andar → nível do computador (cai um a cada derrota, no mínimo 1)
var bonus_por_andar := {}  # andar → níveis a menos no computador, ganhos no desafio do andar (triagem, quadro de riscos)
var andar := ""  # a sala com luta em que o estagiário está ("seguranca", "crise") ou ""
var cena: CanvasLayer = null
var hud: CanvasLayer = null

var _lutas := {}
var _npc := {}
var _npc_fora := false  # o chefe saiu de game.active_npcs (o taunt é desenhado aqui)
var _venceu := false
var _acertos := {}
var _taunt: Sprite2D = null
var _taunt_anim := {}
var _taunt_q := 0
var _taunt_fim := 0
var _taunt_acc := 0.0
var _taunt_sons := {}  # quadro → [caminho do som]
var _tocadores: Array = []
var _preto: CanvasLayer = null
var _corte_t := 0.0
var _crt: Node = null  # a transição de CRT da provocação para a luta


func setup(g: Node2D, p: Node2D) -> void:
	game = g
	player = p
	var d = JSON.parse_string(FileAccess.get_file_as_string(LUTAS))
	_lutas = d if d is Dictionary else {}
	for id in _lutas:
		nivel_atual[id] = int((_lutas[id] as Dictionary).get("nivel_cpu", 5))


func on_room_loaded(room_id: String) -> void:
	if estado != "fora":
		_encerrar(false)  # trocou de sala no meio (o chefe não volta para a sala nova)
	andar = room_id if _lutas.has(room_id) else ""


func _dados() -> Dictionary:
	return _lutas.get(andar, {})


func _eh_chefe(npc: Dictionary) -> bool:
	var missao := String(_dados().get("missao", ""))
	return missao != "" and String(npc.get("missao_id", "")) == missao


func _vencido() -> bool:
	return bool(game.completed_missions.get(String(_dados().get("missao", "")), false))


## As falas do chefe do andar: antes da vitória, as falas_antes; depois, só a fala_depois. [] = não é o chefe.
func falas(npc: Dictionary) -> Array:
	if not _eh_chefe(npc):
		return []
	var todas: Array = npc.get("dialogos", [])
	var d := _dados()
	var idx: Array = [int(d.get("fala_depois", 2))] if _vencido() else d.get("falas_antes", [0, 1])
	var out := []
	for i in idx:
		if int(i) >= 0 and int(i) < todas.size():
			out.append(todas[int(i)])
	return out


## Fim das falas do chefe: começa a provocação e a luta. true = o jogo não conclui a missão por conta própria.
func fim_do_dialogo(npc: Dictionary) -> bool:
	if not _eh_chefe(npc):
		return false
	if not _vencido() and estado == "fora":
		_npc = npc
		var desafios = game.get("andares")
		if desafios != null and desafios.pede_desafio(andar):
			desafios.iniciar(andar, _apos_o_desafio)  # a triagem/o quadro de riscos vêm antes da provocação
		else:
			_comecar_provocacao()
	return true


## O desafio do andar acabou (ou foi pulado): guarda o bônus e começa a provocação.
func _apos_o_desafio(resultado: Dictionary) -> void:
	if andar == "" or estado != "fora":
		return
	bonus_por_andar[andar] = int(resultado.get("bonus", bonus_por_andar.get(andar, 0)))
	_comecar_provocacao()


## O nível do computador na luta: o do andar (cai um a cada derrota) menos o bônus do desafio, no mínimo 1.
func nivel_efetivo() -> int:
	return maxi(1, int(nivel_atual.get(andar, 5)) - int(bonus_por_andar.get(andar, 0)))


## Da provocação à volta, o escritório não recebe nada.
func handle_input(_event: InputEvent) -> bool:
	return estado != "fora"


func locks_player() -> bool:
	return estado != "fora"


# a cena e o placar (filhos deste nó) leem a tecla antes; daqui ela não passa (nem para o menu admin, os
# glitches ou o _unhandled_input do jogo)
func _input(event: InputEvent) -> void:
	if estado != "fora" and event is InputEventKey:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	match estado:
		"provocacao":
			_taunt_acc += delta
			while _taunt_acc >= PASSO and estado == "provocacao":
				_taunt_acc -= PASSO
				_passo_da_provocacao()
		"transicao":
			_corte_t += delta
			if _corte_t >= CORTE_SEGUNDOS:
				_nova_partida()


func _exit_tree() -> void:
	if cena != null:
		cena.liberar()


# --- provocação: o taunt neutro do chefe no escritório ------------------------------------------------

func _comecar_provocacao() -> void:
	if _dados().has("demonstracao"):  # o andar tem demonstração no palco: sem provocação, o corte vai direto para ela
		_cortar()
		return
	estado = "provocacao"
	var d: Dictionary = SSF2Dados.lutador(String(_dados().get("chefe", "")))
	_taunt_anim = (d.get("animacoes", {}) as Dictionary).get("taunt", {})
	if _taunt_anim.is_empty():
		_cortar()
		return
	var scripts: Dictionary = _taunt_anim.get("scripts", {})
	_taunt_q = int((_taunt_anim.get("rotulos", {}) as Dictionary).get("taunt_neutral", 0))
	_taunt_fim = int(_taunt_anim.get("quadros", 1)) - 1
	for q in scripts:  # a provocação neutra vai até o primeiro endAttack do script
		for c in scripts[q]:
			if c is Array and String(c[0]) == "endAttack" and int(q) > _taunt_q:
				_taunt_fim = mini(_taunt_fim, int(q))
	_taunt_sons = {}
	for q in scripts:
		for c in scripts[q]:
			if c is Array and String(c[0]) == "playSound" and c.size() > 1 and c[1] is String:
				var rel := String((d.get("sons", {}) as Dictionary).get(c[1], (SSF2Dados.comum().get("sons", {}) as Dictionary).get(c[1], "")))
				if rel != "":
					(_taunt_sons.get_or_add(int(q), []) as Array).append(rel)
	for i in SONS_DA_PROVOCACAO:
		var a := AudioStreamPlayer.new()
		add_child(a)
		_tocadores.append(a)
	_tirar_npc()
	var npc_x := float(_npc.get("x", 0.0))
	var escala := float(DcAssets.entry("anims", String(_npc.get("sprite", ""))).get("escala", 2.5))
	var face := -1 if player.position.x < npc_x else 1
	_taunt = Sprite2D.new()
	_taunt.centered = false
	_taunt.region_enabled = true
	_taunt.z_index = 50
	_taunt.texture = SSF2Cena._textura(RAIZ + String(_taunt_anim["tira"]))
	_taunt.offset = -Vector2(float(_taunt_anim["origem"][0]), float(_taunt_anim["origem"][1]))
	_taunt.scale = Vector2(escala * face / PX, escala / PX)  # a folha é 2 px por px do SSF2; o NPC, 1 × escala
	_taunt.position = Vector2(npc_x, float(game.ground_y))
	game.add_child(_taunt)
	_taunt_acc = 0.0
	_mostrar_quadro_da_provocacao()


func _passo_da_provocacao() -> void:
	_taunt_q += 1
	if _taunt_q > _taunt_fim:
		_cortar()
		return
	_mostrar_quadro_da_provocacao()


func _mostrar_quadro_da_provocacao() -> void:
	SSF2Cena._quadro_da_folha(_taunt, _taunt_anim, _taunt_q)
	for rel in _taunt_sons.get(_taunt_q, []):
		var stream := SSF2Cena._ogg(String(rel))
		for a in _tocadores:
			if not (a as AudioStreamPlayer).playing and stream != null:
				a.stream = stream
				a.play()
				break


# o escritório se desfaz: corte para o preto, e o Desk entra
func _cortar() -> void:
	estado = "transicao"
	_limpar_provocacao()
	_preto = CanvasLayer.new()
	_preto.layer = 29
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.size = Vector2(1280, 720)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preto.add_child(r)
	add_child(_preto)
	_corte_t = 0.0
	# a troca de universo tem assinatura: a tela se fecha como uma TV de tubo e o narrador diz "Ready?"
	_crt = Transicao.new()
	game.add_child(_crt)  # fora deste nó: os filhos dele são só a cena e o placar da luta
	_crt.tocar("crt")
	_crt.terminou.connect(_soltar_crt)


func _soltar_crt() -> void:
	if _crt != null and is_instance_valid(_crt):
		game.remove_child(_crt)
		_crt.queue_free()
	_crt = null


func _limpar_provocacao() -> void:
	if _taunt != null:
		_taunt.queue_free()
		_taunt = null
	for a in _tocadores:
		(a as AudioStreamPlayer).stop()
		remove_child(a)
		(a as Node).queue_free()
	_tocadores.clear()


func _tirar_npc() -> void:
	var i := (game.active_npcs as Array).find(_npc)
	if i >= 0:
		(game.active_npcs as Array).remove_at(i)
		_npc_fora = true


func _devolver_npc() -> void:
	if _npc_fora and not (game.active_npcs as Array).has(_npc):
		(game.active_npcs as Array).append(_npc)
	_npc_fora = false


# --- a luta -------------------------------------------------------------------------------------------

func _nova_partida(com_demo := true) -> void:
	_liberar_luta()
	_soltar_crt()
	cena = SSF2Cena.new()
	add_child(cena)
	cena.iniciar(String(_dados().get("chefe", "")), nivel_efetivo(), _opcoes_da_luta(com_demo))
	hud = SSF2Hud.new()
	add_child(hud)
	hud.ligar(cena)
	cena.terminou.connect(_ao_terminar)
	cena.pediu_sair.connect(_ao_sair)
	hud.resultado_fechado.connect(_ao_fechar_resultado)
	hud.tentar_de_novo.connect(_ao_tentar_de_novo)
	if _preto != null:
		remove_child(_preto)
		_preto.queue_free()
		_preto = null
	_venceu = false
	_acertos = {}
	estado = "luta"


## O que o andar manda para a cena: palco, nome e visual do chefe, perigos e, na primeira luta, a demonstração.
func _opcoes_da_luta(com_demo: bool) -> Dictionary:
	var d := _dados()
	var o := {"palco": String(d.get("palco", "desk"))}
	for chave in ["nome_chefe", "visual_chefe", "perigos"]:
		if d.has(chave):
			o[chave] = d[chave]
	if com_demo and d.has("demonstracao"):
		o["demonstracao"] = d["demonstracao"]
	var sis = game.get("sistema")
	if sis != null:
		o["reduzir_efeitos"] = bool((sis.opcoes as Dictionary).get("reduzir_efeitos", false))
		o["sfx_glitch"] = sis.get("sfx_glitch")
	return o


func _liberar_luta() -> void:
	if cena != null:
		cena.liberar()
		remove_child(cena)
		cena.queue_free()
		cena = null
	if hud != null:
		remove_child(hud)
		hud.queue_free()
		hud = null


func _ao_terminar(venceu: bool, acertos: Dictionary) -> void:
	_venceu = venceu
	_acertos = acertos.duplicate()


func _ao_fechar_resultado() -> void:
	if _venceu:
		_voltar(true)
	else:
		estado = "cartao"
		hud.cartao(licao_da_derrota(_acertos))


func _ao_tentar_de_novo() -> void:
	nivel_atual[andar] = maxi(1, int(nivel_atual.get(andar, 5)) - 1)
	_nova_partida(false)  # a demonstração só passa na primeira vez


func _ao_sair() -> void:
	_voltar(false)


## A lição do cartão: a do especial do chefe que mais acertou o estagiário (o aéreo conta como o do chão); se
## nenhum especial acertou, a lição geral do andar (a fala 1 do chefe).
func licao_da_derrota(acertos: Dictionary) -> String:
	var licoes: Dictionary = _dados().get("licoes", {})
	var conta := {}
	for golpe in acertos:
		var base := String(golpe).trim_suffix("_air")
		if licoes.has(base):
			conta[base] = int(conta.get(base, 0)) + int(acertos[golpe])
	var melhor := ""
	for base in licoes:
		if int(conta.get(base, 0)) > int(conta.get(melhor, 0)):
			melhor = base
	if melhor != "":
		return String((licoes[melhor] as Dictionary).get("cartao", ""))
	var todas: Array = _npc.get("dialogos", [])
	var i := int(_dados().get("licao_geral", 0))
	return String(todas[i]) if i >= 0 and i < todas.size() else ""


# --- a volta ao escritório ----------------------------------------------------------------------------

func _voltar(venceu: bool) -> void:
	estado = "volta"
	_encerrar(true)
	if venceu:
		var missao := String(_dados().get("missao", ""))
		game.completed_missions[missao] = true
		game._show_toast("Missão concluída: %s" % missao.replace("_", " ").capitalize(), 3.5)
		game._start_dialogue(_npc)


func _encerrar(devolver_npc: bool) -> void:
	_liberar_luta()
	_limpar_provocacao()
	if _preto != null:
		remove_child(_preto)
		_preto.queue_free()
		_preto = null
	if devolver_npc:
		_devolver_npc()
	_npc_fora = false
	estado = "fora"
