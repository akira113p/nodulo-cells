extends CanvasLayer
## O celular do estagiário dentro do jogo (tecla [M]): a conversa com o "RH Nódulo". O RH manda as boas-vindas do dia 1, as mensagens
## dos gatilhos das promessas, as da Mesa do RH e os avisos de atualização; o estagiário responde com 2 ou 3 botões rápidos, e a resposta
## volta gravada para a Mesa. Modal: congela o estagiário como a Central de Chamados. Mouse (clique nos botões, roda rola) e teclado
## (1, 2 e 3 respondem, setas rolam, M ou Esc fecham). O estado todo está em scripts/jornada/jornada.gd.

const Assets := preload("res://scripts/world/dc_assets.gd")
const Pacote := preload("res://scripts/jornada/pacote.gd")

const OURO := Color(1.0, 0.82, 0.38)
const CIANO := Color(0.45, 0.92, 0.95)
const FUNDO := Color(0.06, 0.07, 0.09)
const BARRA := Color(0.11, 0.13, 0.17)
const BOLHA_RH := Color(0.2, 0.22, 0.27)
const BOLHA_EU := Color(0.13, 0.42, 0.38)
const TECLA := KEY_M
const FONE := Rect2(440.0, 8.0, 400.0, 690.0)
const AREA := Rect2(450.0, 88.0, 380.0, 470.0)
const LARGURA_BOLHA := 300.0

var sistema: Node = null
var jornada: RefCounted = null
var aberto := false
var rolagem := 0.0      # pixels acima do fim da conversa (0 = vendo a mensagem mais nova)
var quadros := 0
var ui: Control
var area: Control
var _botoes: Array[Rect2] = []
var _trava := false
var _n_msgs := 0


func _init() -> void:
	layer = 76
	name = "CelularHud"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.draw.connect(_desenhar)
	add_child(ui)
	area = Control.new()
	area.position = AREA.position
	area.size = AREA.size
	area.clip_contents = true
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.draw.connect(_desenhar_conversa)
	ui.add_child(area)
	visible = false


## Pode abrir? Não durante abertura, final, cena, luta, notebook, desafio, diálogo, quiz, elevador, pausa nem com outro modal aberto.
static func pode_abrir(s: Node) -> bool:
	if s == null or s.game == null:
		return false
	var e: Dictionary = s.estado()
	for k in ["abertura", "final", "cena", "luta", "notebook", "dialogo", "quiz", "elevador", "banner", "pausado"]:
		if bool(e.get(k, false)):
			return false
	if String(e.get("desafio", "fora")) != "fora":
		return false
	if s.regulatorias != null and s.regulatorias.ativa:
		return false
	if s.conflito != null and s.conflito.ativa:
		return false
	return not ((s.celular != null and s.celular.aberto) or (s.mesa != null and s.mesa.aberta))


func alternar() -> void:
	if aberto:
		fechar()
	elif pode_abrir(sistema):
		abrir()


func abrir() -> bool:
	if aberto or jornada == null:
		return false
	aberto = true
	visible = true
	rolagem = 0.0
	_n_msgs = jornada.mensagens.size()
	jornada.marcar_lidas()
	_travar(true)
	return true


func fechar() -> void:
	if not aberto:
		return
	aberto = false
	visible = false
	_travar(false)


func _travar(sim: bool) -> void:
	if sim == _trava:
		return
	_trava = sim
	if sistema != null and sistema.regulatorias != null:
		sistema.regulatorias.ativa = sim  # o jogo congela o estagiário enquanto isto é verdade


func _process(_d: float) -> void:
	if not aberto:
		return
	if jornada.mensagens.size() != _n_msgs:
		_n_msgs = jornada.mensagens.size()
		rolagem = 0.0
	jornada.marcar_lidas()
	ui.queue_redraw()
	area.queue_redraw()


func responder(i: int) -> bool:
	var m: Dictionary = jornada.pendente()
	if m.is_empty():
		return false
	return jornada.responder(int(m["id"]), i)


func _input(event: InputEvent) -> void:
	if not aberto:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			for i in _botoes.size():
				if _botoes[i].has_point(event.position):
					responder(i)
					return
			if not FONE.has_point(event.position):
				fechar()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			rolagem += 60.0
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			rolagem = maxf(rolagem - 60.0, 0.0)
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if k == TECLA or k == KEY_ESCAPE:
		fechar()
	elif k >= KEY_1 and k <= KEY_3:
		responder(k - KEY_1)
	elif k == KEY_UP:
		rolagem += 60.0
	elif k == KEY_DOWN:
		rolagem = maxf(rolagem - 60.0, 0.0)


# ------------------------------------------------------------------ desenho

func _rr(c: CanvasItem, r: Rect2, raio: float, cor: Color) -> void:
	c.draw_rect(Rect2(r.position.x + raio, r.position.y, r.size.x - 2.0 * raio, r.size.y), cor)
	c.draw_rect(Rect2(r.position.x, r.position.y + raio, r.size.x, r.size.y - 2.0 * raio), cor)
	for dx in [raio, r.size.x - raio]:
		for dy in [raio, r.size.y - raio]:
			c.draw_circle(r.position + Vector2(dx, dy), raio, cor)


## O texto com quebras de linha: a fonte de bitmap desenha o "\n" como um glifo estranho, então cada linha é desenhada sozinha.
## Devolve a altura total. max_linhas vale para cada linha do texto (quebra automática).
static func desenhar_texto(c: CanvasItem, f: Font, s: int, base: Vector2, texto: String, larg: float, cor: Color, max_linhas := -1, desenhar := true) -> float:
	var y := 0.0
	for linha in texto.split("\n"):
		var h := f.get_multiline_string_size(linha if linha != "" else " ", HORIZONTAL_ALIGNMENT_LEFT, larg, s).y
		if desenhar and linha != "":
			c.draw_multiline_string(f, base + Vector2(0.0, y), linha, HORIZONTAL_ALIGNMENT_LEFT, larg, s, max_linhas, cor)
		y += h
	return y


## Os balões da conversa de cima para baixo: {y, h, minha, texto, dia, origem}. A resposta escolhida vira um balão do estagiário.
func balao_lista(f: Font, s: int) -> Array:
	var itens: Array = []
	var y := 10.0
	for m in jornada.mensagens:
		var h := desenhar_texto(null, f, s, Vector2.ZERO, String(m["texto"]), LARGURA_BOLHA - 24.0, Color.WHITE, -1, false) + 24.0
		itens.append({"y": y, "h": h, "minha": false, "texto": String(m["texto"]), "dia": int(m["dia"]), "origem": String(m["origem"])})
		y += h + 24.0
		if int(m["resposta"]) >= 0:
			var t := String((m["respostas"] as Array)[int(m["resposta"])])
			var h2 := desenhar_texto(null, f, s, Vector2.ZERO, t, LARGURA_BOLHA - 24.0, Color.WHITE, -1, false) + 24.0
			itens.append({"y": y, "h": h2, "minha": true, "texto": t, "dia": int(m["dia"]), "origem": ""})
			y += h2 + 12.0
	return itens


func _desenhar() -> void:
	quadros += 1
	_botoes.clear()
	var f := Assets.font("dosis_18")
	var s := Assets.font_size("dosis_18")
	var vp := ui.size
	ui.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.05, 0.72))
	_rr(ui, FONE.grow(6.0), 30.0, Color(0.02, 0.02, 0.03))
	_rr(ui, FONE, 26.0, FUNDO)
	var cab := Rect2(FONE.position.x + 4.0, FONE.position.y + 4.0, FONE.size.x - 8.0, 74.0)
	_rr(ui, cab, 22.0, BARRA)
	ui.draw_circle(cab.position + Vector2(40.0, 38.0), 22.0, OURO)
	ui.draw_string(f, cab.position + Vector2(30.0, 46.0), "RH", HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(0.1, 0.1, 0.12))
	ui.draw_string(f, cab.position + Vector2(76.0, 34.0), "RH Nódulo", HORIZONTAL_ALIGNMENT_LEFT, -1, s + 3, Color(1, 1, 1))
	ui.draw_string(f, cab.position + Vector2(76.0, 56.0), "%s  ·  v%s" % [Pacote.nome(), Pacote.versao_publicada()], HORIZONTAL_ALIGNMENT_LEFT, 280.0, s - 3, Color(0.7, 0.74, 0.8))
	var pend: Dictionary = jornada.pendente() if jornada != null else {}
	var rs: Array = pend.get("respostas", [])
	var y0 := FONE.position.y + FONE.size.y - 20.0 - float(rs.size()) * 38.0
	if rs.is_empty():
		ui.draw_string(f, Vector2(FONE.position.x, FONE.end.y - 62.0), "Nada para responder agora.", HORIZONTAL_ALIGNMENT_CENTER, FONE.size.x, s - 2, Color(0.6, 0.64, 0.72))
	for i in rs.size():
		var r := Rect2(FONE.position.x + 20.0, y0 + float(i) * 38.0, FONE.size.x - 40.0, 32.0)
		_botoes.append(r)
		_rr(ui, r, 14.0, Color(0.16, 0.2, 0.26))
		ui.draw_rect(r.grow(-1.0), Color(0.16, 0.2, 0.26))
		ui.draw_string(f, r.position + Vector2(0.0, 22.0), "%d  ·  %s" % [i + 1, String(rs[i])], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, s, CIANO)
	ui.draw_string(f, Vector2(FONE.position.x, FONE.end.y - 4.0), "M ou Esc fecha  ·  1 2 3 respondem  ·  setas rolam", HORIZONTAL_ALIGNMENT_CENTER, FONE.size.x, s - 5, Color(0.5, 0.54, 0.62))


func _desenhar_conversa() -> void:
	if jornada == null:
		return
	var f := Assets.font("dosis_18")
	var s := Assets.font_size("dosis_18")
	var itens := balao_lista(f, s)
	var total := 20.0
	if not itens.is_empty():
		var u: Dictionary = itens[itens.size() - 1]
		total = float(u["y"]) + float(u["h"]) + 30.0
	var vis := AREA.size.y
	rolagem = clampf(rolagem, 0.0, maxf(total - vis, 0.0))
	var base := (vis - total + rolagem) if total > vis else 0.0
	for it in itens:
		var h := float(it["h"])
		var minha := bool(it["minha"])
		var x := (AREA.size.x - LARGURA_BOLHA - 10.0) if minha else 10.0
		var r := Rect2(x, float(it["y"]) + base, LARGURA_BOLHA, h)
		if r.end.y < 0.0 or r.position.y > vis:
			continue
		_rr(area, r, 14.0, BOLHA_EU if minha else BOLHA_RH)
		desenhar_texto(area, f, s, r.position + Vector2(12.0, 12.0 + f.get_ascent(s)), String(it["texto"]), LARGURA_BOLHA - 24.0, Color(1, 1, 1))
		if not minha:
			area.draw_string(f, Vector2(r.position.x + 6.0, r.end.y + 15.0), "RH  ·  dia %d" % int(it["dia"]), HORIZONTAL_ALIGNMENT_LEFT, -1, s - 5, Color(0.55, 0.6, 0.68))
	if itens.is_empty():
		area.draw_string(f, Vector2(0.0, 40.0), "Sem mensagens.", HORIZONTAL_ALIGNMENT_CENTER, AREA.size.x, s, Color(0.6, 0.64, 0.72))
