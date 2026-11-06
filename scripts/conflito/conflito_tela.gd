extends CanvasLayer
## A Central de Chamados (Sala de Problemas): cinco problemas reais de início de carreira, cada um ligado a uma promessa da vaga e a um
## padrão de turnover. O estagiário resolve conversando (Ouvir, Investigar, Propor, Combinar) numa janela de chat; depois de cada verbo o
## problema "reage" com um ataque de mensagens que a Célula dourada desvia dentro da janela (esquiva = resiliência). Ninguém é derrotado:
## quem esgota recebe uma dica e tenta de novo. Resolvido o chamado, vem a checagem de realidade ("isso acontece no seu estágio?").
## Modal no padrão do regulatoria.gd (CanvasLayer + _draw + _input, mouse e teclado). Lógica em conflito_logica.gd e conflito_padroes.gd.
## Enquanto está aberta, liga `sistema.regulatorias.ativa` só para congelar o estagiário (game.gd já lê esse sinal; a tela não toca em game.gd).

signal resolvido(res: Dictionary)
signal checagem_feita(id: String, opcao: String)
signal fechou

const Assets := preload("res://scripts/world/dc_assets.gd")
const Padroes := preload("res://scripts/conflito/conflito_padroes.gd")
const Logica := preload("res://scripts/conflito/conflito_logica.gd")
const Audio := preload("res://scripts/conflito/conflito_audio.gd")

const OURO := Color(1.0, 0.82, 0.38)
const VERDE := Color(0.45, 0.9, 0.6)
const VERMELHO := Color(1.0, 0.45, 0.42)
const CIANO := Color(0.45, 0.92, 0.95)
const CINZA := Color(0.6, 0.62, 0.7)
const VP := Vector2(1280.0, 720.0)
const CENTRO_CAIXA := Vector2(860.0, 262.0)
const VERBOS := ["ouvir", "investigar", "propor", "combinar"]
const DIR := "res://assets/conflito/"

var ativa := false
var sistema: Node = null
var kpis: RefCounted = null
var reduzir := false
var dados: Dictionary = {}
var ch: Dictionary = {}
var e: Dictionary = {}
var fase := ""          # fila | menu | opcoes | retorno | ataque | fim | checagem | pausa
var sel := 0
var passo_atual := ""   # verbo cujas opções estão na tela
var retorno: Dictionary = {}
var mensagens: Array = []
var ataque: Dictionary = {}
var aviso := ""
var aviso_t := 0.0
var motivo_pausa := ""
var res_final: Dictionary = {}
var audio: Node
var ui: Control

var _t := 0.0
var _rects: Array[Rect2] = []
var _cs := Vector2(440.0, 240.0)
var _tremor := 0.0
var _falas := {}
var _texs := {}
var _es := 1.0
var _off := Vector2.ZERO
var _musica_antes := false
var _trava := false
var quadros := 0         # quantas vezes a tela foi desenhada (os testes conferem que desenha sem erro)


func _init() -> void:
	layer = 71
	name = "Conflito"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ui.draw.connect(_desenhar)
	add_child(ui)
	audio = Audio.new()
	add_child(audio)
	visible = false


# ------------------------------------------------------------------ ciclo

func abrir() -> bool:
	if ativa:
		return false
	dados = Logica.carregar()
	if not Logica.validar(dados).is_empty():
		return false
	if sistema != null and "opcoes" in sistema:
		reduzir = bool(sistema.opcoes.get("reduzir_efeitos", false))
	fase = "fila"
	sel = 0
	ativa = true
	visible = true
	_travar(true)
	_silenciar_musica(true)
	return true


func fechar() -> void:
	if not ativa:
		return
	ativa = false
	visible = false
	fase = ""
	ataque = {}
	_travar(false)
	_silenciar_musica(false)
	if audio != null:
		audio.musica(false)
	fechou.emit()


func _travar(sim: bool) -> void:
	if sim == _trava:
		return
	_trava = sim
	if sistema != null and "regulatorias" in sistema and sistema.regulatorias != null:
		sistema.regulatorias.ativa = sim  # o jogo congela o estagiário enquanto isto é verdade


func _silenciar_musica(sim: bool) -> void:
	var g = sistema.game if sistema != null and "game" in sistema else null
	var m = g.get("musica") if g != null else null
	if m == null:
		return
	if sim:
		_musica_antes = bool(m.ativa)
		if _musica_antes:
			m.ativa = false
			m.tocar("")
	else:
		m.ativa = _musica_antes


func chamados() -> Array:
	return dados.get("chamados", [])


func resolvidos() -> int:
	return (kpis.conflitos as Dictionary).size() if kpis != null else 0


func iniciar(i: int) -> void:
	if i < 0 or i >= chamados().size():
		return
	ch = chamados()[i]
	e = Logica.novo(ch, 11 + i)
	mensagens = []
	_falas = {}
	_dizer("problema", String(ch["abertura"]))
	fase = "menu"
	sel = 0
	aviso = ""
	audio.musica(true, float(ch.get("tom", 1.0)))


func _dizer(de: String, texto: String) -> void:
	mensagens.append({"de": de, "t": texto})
	if mensagens.size() > 12:
		mensagens.pop_front()


func _aviso(txt: String) -> void:
	aviso = txt
	aviso_t = 3.0


# ------------------------------------------------------------------ ações

func escolher_verbo(v: String) -> void:
	if fase != "menu":
		return
	var tr: Dictionary = dados.get("travas", {})
	var disp := Logica.disponivel(e, v, tr)
	if not bool(disp["ok"]):
		_aviso(String(disp["motivo"]))
		audio.tocar("erro")
		return
	if v == "ouvir":
		var r := Logica.ouvir(e, ch)
		var txt := String(r["pista"])
		if txt != "":
			_dizer("problema", txt)
			retorno = {"txt": txt, "delta": 0, "ok": true, "titulo": "Pista"}
			audio.tocar("pista")
		else:
			retorno = {"txt": "Já ouvi tudo o que dava. Ficar enrolando só aumenta a pressão.", "delta": int(r["delta"]), "ok": false, "titulo": "Sem novidade"}
			audio.tocar("tensao", 0.8)
		fase = "retorno"
		return
	passo_atual = v
	var fala := String(ch["turnos"][v]["fala"])
	if not _falas.has(v):
		_falas[v] = true
		_dizer("problema", fala)
		audio.tocar("texto", float(ch.get("tom", 1.0)))
	fase = "opcoes"
	sel = 0


## `pos` é a posição na tela (a ordem das opções é embaralhada por chamado).
func escolher_opcao(pos: int) -> void:
	if fase != "opcoes":
		return
	var ord := Logica.ordem(e, passo_atual)
	if pos < 0 or pos >= ord.size():
		return
	var idx := int(ord[pos])
	var op: Dictionary = ch["turnos"][passo_atual]["opcoes"][idx]
	var r := Logica.escolher(e, ch, passo_atual, idx)
	if not bool(r.get("valida", false)):
		audio.tocar("erro")
		return
	_dizer("voce", String(op["t"]))
	_dizer("problema", String(r["retorno"]))
	var certa := bool(r["certa"])
	retorno = {"txt": String(r["retorno"]), "delta": int(r["delta"]), "ok": certa, "titulo": "Certo" if certa else "Ainda não"}
	if certa:
		audio.tocar("confirmar")
	else:
		audio.tocar("erro")
		_tremor = 0.0 if reduzir else 0.5
	audio.tocar("tensao", 1.2 if int(r["delta"]) < 0 else 0.8)
	fase = "retorno"


func continuar() -> void:
	match fase:
		"retorno":
			var f := Logica.fim(e)
			if f == "resolvido":
				res_final = Logica.resultado(e, ch)
				fase = "fim"
				audio.tocar("resolvido")
				resolvido.emit(res_final)
			elif f != "":
				_pausar(f)
			else:
				_comecar_ataque()
		"fim":
			fase = "checagem"
			sel = 0
		_:
			pass


func _pausar(motivo: String) -> void:
	motivo_pausa = motivo
	fase = "pausa"
	sel = 0
	ataque = {}
	audio.tocar("esgotado")


func opcoes_pausa() -> Array:
	var l: Array = ["Tentar de novo"]
	if Logica.oferece_apoio(e):
		l.append("Modo Apoio (dano pela metade) e tentar de novo")
	l.append("Voltar à fila")
	return l


func responder_pausa(i: int) -> void:
	if fase != "pausa":
		return
	var l := opcoes_pausa()
	if i < 0 or i >= l.size():
		return
	var t := String(l[i])
	if t.begins_with("Voltar"):
		_voltar_fila()
		return
	if t.begins_with("Modo Apoio"):
		e["apoio"] = true
	Logica.tentar_de_novo(e)
	mensagens = []
	_falas = {}
	_dizer("problema", String(ch["abertura"]))
	for k in int(e["pistas"]):
		_dizer("problema", String(ch["pistas"][k]))
	fase = "menu"
	sel = 0


func responder_checagem(i: int) -> void:
	if fase != "checagem":
		return
	var ops: Array = dados["checagem"]["opcoes"]
	if i < 0 or i >= ops.size():
		return
	audio.tocar("confirmar")
	checagem_feita.emit(String(ch["id"]), String(ops[i]["id"]))
	_voltar_fila()


func _voltar_fila() -> void:
	fase = "fila"
	ataque = {}
	audio.musica(false)
	sel = 0


# ------------------------------------------------------------------ ataque

func _comecar_ataque() -> void:
	var tensao := float(e["tensao"])
	var def := Padroes.escolher(ch["padroes"], tensao, int(e["turno"]))
	var caixa := Padroes.caixa_de(def)
	ataque = {"def": def, "t": 0.0, "tw": 0.0, "dur": Padroes.duracao(tensao), "k": Padroes.intensidade(tensao), "caixa": caixa,
		"jog": Vector2(caixa.x * 0.5, caixa.y - 24.0), "inv": 0.0, "bal": PackedFloat32Array(), "guiada": Padroes.guiada_nova(), "hits": 0}
	fase = "ataque"
	audio.tocar("aviso")


func _direcao() -> Vector2:
	var d := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		d.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		d.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		d.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		d.y += 1.0
	return d.limit_length(1.0)


## Um passo do ataque (os testes chamam com `dir` fixo e `dt` fixo). Devolve true se o ataque acabou.
func atualizar_ataque(dt: float, dir := Vector2.ZERO, devagar := false) -> bool:
	if ataque.is_empty() or not ataque.has("def"):
		return true
	var def: Dictionary = ataque["def"]
	var caixa: Vector2 = ataque["caixa"]
	var k := float(ataque["k"])
	ataque["tw"] = float(ataque["tw"]) + dt
	var ts := dt * (0.5 if reduzir else 1.0)  # "Reduzir efeitos": metade da velocidade
	ataque["t"] = float(ataque["t"]) + ts
	var vel := Padroes.JOGADOR_VEL * (0.5 if devagar else 1.0)
	var jog: Vector2 = ataque["jog"]
	jog += dir * vel * dt
	jog.x = clampf(jog.x, Padroes.JOGADOR_R, caixa.x - Padroes.JOGADOR_R)
	jog.y = clampf(jog.y, Padroes.JOGADOR_R, caixa.y - Padroes.JOGADOR_R)
	ataque["jog"] = jog
	ataque["inv"] = maxf(0.0, float(ataque["inv"]) - dt)
	var t := float(ataque["t"])
	var bal: PackedFloat32Array
	if String(def["id"]) == "guiada":
		Padroes.guiada_passo(ataque["guiada"], def, t, ts, jog, k, caixa)
		bal = Padroes.guiada_balas(ataque["guiada"], def, t, k)
	else:
		bal = Padroes.balas(def, t, k, caixa)
	ataque["bal"] = bal
	if float(ataque["inv"]) <= 0.0 and Padroes.atingido(jog, Padroes.JOGADOR_R, bal):
		ataque["inv"] = 1.0
		ataque["hits"] = int(ataque["hits"]) + 1
		Logica.dano(e, Padroes.dano(def))
		audio.tocar("hit")
		if not reduzir:
			_tremor = 0.6
	var f := Logica.fim(e)
	if f == "esgotado" or f == "escalou":
		_pausar(f)
		return true
	if float(ataque["tw"]) >= float(ataque["dur"]):
		ataque = {}
		fase = "menu"
		e["turno"] = int(e["turno"])
		return true
	return false


# ------------------------------------------------------------------ laço

func _process(delta: float) -> void:
	_t += delta
	if not ativa:
		return
	aviso_t = maxf(0.0, aviso_t - delta)
	_tremor = maxf(0.0, _tremor - delta * 2.5)
	var alvo := Padroes.CAIXA
	if fase == "ataque" and not ataque.is_empty():
		alvo = ataque["caixa"]
	_cs = _cs.lerp(alvo, 1.0 - exp(-12.0 * delta))
	if not e.is_empty():
		audio.tensao_alvo = float(e["tensao"])
	if fase == "ataque":
		atualizar_ataque(minf(delta, 1.0 / 30.0), _direcao(), Input.is_key_pressed(KEY_SHIFT))
	if ui != null:
		ui.queue_redraw()


func _ativar(i: int) -> void:
	match fase:
		"fila":
			iniciar(i)
		"menu":
			if i >= 0 and i < VERBOS.size():
				escolher_verbo(VERBOS[i])
		"opcoes":
			escolher_opcao(i)
		"retorno", "fim":
			continuar()
		"checagem":
			responder_checagem(i)
		"pausa":
			responder_pausa(i)


func _qtd() -> int:
	match fase:
		"fila":
			return chamados().size()
		"menu":
			return VERBOS.size()
		"opcoes":
			return 3
		"checagem":
			return 3
		"pausa":
			return opcoes_pausa().size()
	return 1


func _input(event: InputEvent) -> void:
	if not ativa:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		var p := _mouse(event.position)
		for i in _rects.size():
			if _rects[i].has_point(p) and fase != "retorno" and fase != "fim":
				sel = i
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p := _mouse(event.position)
		for i in _rects.size():
			if _rects[i].has_point(p):
				sel = i
				_ativar(i)
				return
		if fase == "retorno" or fase == "fim":
			continuar()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if k == KEY_ESCAPE:
		_voltar_ou_sair()
		return
	if fase == "ataque":
		return
	var n := _qtd()
	if k in [KEY_UP, KEY_W, KEY_LEFT, KEY_A]:
		sel = (sel + n - 1) % maxi(n, 1)
	elif k in [KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D]:
		sel = (sel + 1) % maxi(n, 1)
	elif k >= KEY_1 and k <= KEY_5 and k - KEY_1 < n:
		sel = k - KEY_1
		_ativar(sel)
	elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]:
		_ativar(sel)


func _voltar_ou_sair() -> void:
	match fase:
		"fila":
			fechar()
		"opcoes":
			fase = "menu"
			sel = 0
		"fim":
			continuar()
		_:
			_voltar_fila()


func _mouse(p: Vector2) -> Vector2:
	return (p - _off) / _es


# ------------------------------------------------------------------ desenho

func _tex(nome: String) -> Texture2D:
	if _texs.has(nome):
		return _texs[nome]
	var caminho := DIR + nome + ".png"
	var t: Texture2D = load(caminho) if ResourceLoader.exists(caminho) else null
	_texs[nome] = t
	return t


func _hex(c: CanvasItem, ctr: Vector2, r: float, cor: Color, cheio := true) -> void:
	var pts := PackedVector2Array()
	for i in 6:
		pts.append(ctr + Vector2.from_angle(-PI * 0.5 + i * TAU / 6.0) * r)
	if cheio:
		c.draw_colored_polygon(pts, cor)
	else:
		pts.append(pts[0])
		c.draw_polyline(pts, cor, 1.5)


func _cor_medalha(m: String) -> Color:
	return OURO if m == "ouro" else (Color(0.8, 0.85, 0.95) if m == "prata" else Color(0.85, 0.55, 0.3))


func _cor_tensao(t: float) -> Color:
	return VERDE.lerp(OURO, clampf(t / 50.0, 0.0, 1.0)) if t < 50.0 else OURO.lerp(VERMELHO, clampf((t - 50.0) / 50.0, 0.0, 1.0))


func _txt(f: Font, pos: Vector2, s: String, tam: int, cor: Color, w := -1.0) -> void:
	ui.draw_string(f, pos + Vector2(1, 2), s, HORIZONTAL_ALIGNMENT_LEFT, w, tam, Color(0, 0, 0, 0.7))
	ui.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, w, tam, cor)


func _par(f: Font, pos: Vector2, s: String, w: float, tam: int, cor: Color, linhas := 6) -> float:
	ui.draw_multiline_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, w, tam, linhas, cor)
	return f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, tam).y


func _desenhar() -> void:
	quadros += 1
	_rects.clear()
	var vp := ui.size
	_es = minf(vp.x / VP.x, vp.y / VP.y)
	_off = (vp - VP * _es) * 0.5
	ui.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, 0.94))
	var tr := Vector2(sin(_t * 61.0), cos(_t * 53.0)) * 6.0 * _tremor
	ui.draw_set_transform(_off + tr, 0.0, Vector2(_es, _es))
	if fase == "fila":
		_d_fila()
	elif fase != "":
		_d_chamado()
	ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _d_fila() -> void:
	var f := Assets.font("dosis_18")
	var s := Assets.font_size("dosis_18")
	var ft := Assets.font("adys_27")
	var st := Assets.font_size("adys_27")
	_txt(f, Vector2(140, 64), "NÓDULO-VERSO  ·  SALA DE PROBLEMAS", s, CIANO)
	_txt(ft, Vector2(140, 104), "Central de Chamados", st + 6, OURO)
	var feitos: Dictionary = kpis.conflitos if kpis != null else {}
	var meta := int(dados.get("meta", {}).get("resolvidos_para_missao", 3))
	_txt(f, Vector2(140, 134), "Resolva conversando. Os chamados são opcionais; %d resolvidos concluem a missão (%d de 5 resolvidos)." % [meta, feitos.size()], s, CINZA)
	for i in chamados().size():
		var c: Dictionary = chamados()[i]
		var r := Rect2(140, 160 + i * 100, 1000, 90)
		_rects.append(r)
		var on := i == sel
		ui.draw_rect(r, Color(0.16, 0.2, 0.32) if on else Color(0.1, 0.11, 0.18))
		if on:
			ui.draw_rect(r, OURO, false, 2.0)
		var tex := _tex(String(c["sprite"]))
		if tex != null:
			ui.draw_texture_rect_region(tex, Rect2(r.position + Vector2(14, 13), Vector2(64, 64)), Rect2(0, 0, 48, 48))
		_txt(ft, r.position + Vector2(98, 36), "%d  %s" % [i + 1, String(c["nome"])], st, Color(1, 1, 1))
		_txt(f, r.position + Vector2(98, 62), "Promessa da vaga: %s   ·   %s" % [String(c["promessa"]), String(c["padrao_nome"])], s, CIANO)
		var feito: bool = feitos.has(String(c["id"]))
		var rot := "novo"
		var cor := CINZA
		if feito:
			rot = "resolvido: medalha de %s" % String(feitos[String(c["id"])]["medalha"])
			cor = _cor_medalha(String(feitos[String(c["id"])]["medalha"]))
			ui.draw_circle(r.position + Vector2(r.size.x - 40, 30), 14.0, cor)
		_txt(f, r.position + Vector2(r.size.x - 260, 76), rot, s, cor)
	_txt(f, Vector2(140, 680), "[1-5] ou [W/S] e [Enter] abre o chamado   ·   [Esc] sai", s, CINZA)


func _d_chamado() -> void:
	var f := Assets.font("dosis_18")
	var s := Assets.font_size("dosis_18")
	var ft := Assets.font("adys_27")
	var st := Assets.font_size("adys_27")
	var tensao := float(e["tensao"])
	# cabeçalho: título, promessa, tensão e calma
	_txt(ft, Vector2(40, 46), String(ch["nome"]), st, OURO)
	_txt(f, Vector2(40, 72), "Promessa da vaga: %s   ·   %s" % [String(ch["promessa"]), String(ch["padrao_nome"])], s - 2, CIANO)
	_txt(f, Vector2(560, 34), "Tensão do problema  %d" % int(tensao), s - 2, Color(0.85, 0.86, 0.92))
	var barra := Rect2(560, 42, 300, 14)
	ui.draw_rect(barra, Color(0.15, 0.16, 0.22))
	ui.draw_rect(Rect2(barra.position, Vector2(barra.size.x * tensao / 100.0, barra.size.y)), _cor_tensao(tensao))
	ui.draw_rect(barra, CINZA.darkened(0.4), false, 1.0)
	_txt(f, Vector2(900, 34), "Calma", s - 2, Color(0.85, 0.86, 0.92))
	var calma := int(ceil((100.0 - float(e["estresse"])) / 10.0))
	for i in 10:
		_hex(ui, Vector2(912 + i * 26, 50), 10.0, VERDE if i < calma else Color(0.2, 0.22, 0.3), true)
	# cartão do problema
	var card := Rect2(40, 92, 400, 296)
	ui.draw_rect(card, Color(0.08, 0.09, 0.15, 0.97))
	ui.draw_rect(card, CIANO.darkened(0.45), false, 2.0)
	var tex := _tex(String(ch["sprite"]))
	var bob := sin(_t * 2.4) * 3.0
	var frame := int(_t * 3.0) % 3
	if tex != null:
		ui.draw_texture_rect_region(tex, Rect2(168, 106 + bob, 144, 144), Rect2(frame * 48, 0, 48, 48))
	else:
		ui.draw_rect(Rect2(168, 106 + bob, 144, 144), Color(0.3, 0.3, 0.4))
	var bolha := Rect2(56, 268, 368, 108)
	ui.draw_rect(bolha, Color(0.14, 0.15, 0.24))
	var ultima := ""
	for m in mensagens:
		if String(m["de"]) == "problema":
			ultima = String(m["t"])
	_par(f, bolha.position + Vector2(12, 26), ultima, 344.0, s, Color(1, 1, 1), 4)
	# menu dos verbos
	var tr: Dictionary = dados.get("travas", {})
	for i in VERBOS.size():
		var v: String = VERBOS[i]
		var r := Rect2(40, 400 + i * 70, 400, 62)
		var disp := Logica.disponivel(e, v, tr)
		var livre := bool(disp["ok"]) and fase == "menu"
		if fase == "menu":
			_rects.append(r)
		var on := fase == "menu" and i == sel
		ui.draw_rect(r, Color(0.16, 0.2, 0.32) if on else Color(0.1, 0.11, 0.18))
		if on:
			ui.draw_rect(r, OURO, false, 2.0)
		var cor := Color(1, 1, 1) if bool(disp["ok"]) else Color(0.5, 0.52, 0.6)
		_txt(f, r.position + Vector2(14, 38), "%d" % (i + 1), s, OURO if livre else CINZA)
		_txt(ft, r.position + Vector2(50, 30), String(dados["verbos"][v]["nome"]), st - 3, cor)
		_txt(f, r.position + Vector2(50, 52), _hab_nome(String(dados["verbos"][v]["habilidade"])), s - 4, CINZA)
	# a janela de chat
	_d_janela()
	_d_painel(f, s, ft, st)


func _hab_nome(h: String) -> String:
	return {"comunicacao": "comunicação", "pensamento_critico": "pensamento crítico", "resolucao": "resolução independente",
		"agenda": "gestão de agenda", "resiliencia": "resiliência", "flexibilidade": "flexibilidade"}.get(h, h)


func _d_janela() -> void:
	var f := Assets.font("dosis_18")
	var s := Assets.font_size("dosis_18")
	var box := Rect2(CENTRO_CAIXA - _cs * 0.5, _cs)
	var barra := Rect2(box.position.x, box.position.y - 26, box.size.x, 26)
	ui.draw_rect(barra, Color(0.16, 0.2, 0.32))
	for i in 3:
		ui.draw_circle(barra.position + Vector2(14 + i * 16, 13), 4.0, [VERMELHO, OURO, VERDE][i])
	var n := 1
	var cs := chamados()
	for i in cs.size():
		if String(cs[i]["id"]) == String(ch["id"]):
			n = i + 1
	_txt(f, barra.position + Vector2(70, 19), "#chamado-%d   %s" % [n, String(ch["nome"])], s - 2, Color(0.9, 0.92, 1.0))
	ui.draw_rect(box, Color(0.04, 0.05, 0.1))
	ui.draw_rect(box, CIANO.darkened(0.2) if fase == "ataque" else CIANO.darkened(0.5), false, 2.0)
	if fase != "ataque" or ataque.is_empty():
		var y := box.end.y - 10.0
		for i in range(mensagens.size() - 1, -1, -1):
			var m: Dictionary = mensagens[i]
			var tam := f.get_multiline_string_size(String(m["t"]), HORIZONTAL_ALIGNMENT_LEFT, 300.0, s - 2)
			var w := minf(tam.x, 300.0) + 20.0
			var h := tam.y + 14.0
			y -= h
			if y < box.position.y + 4.0:
				break
			var mine := String(m["de"]) == "voce"
			var r := Rect2(box.end.x - 10.0 - w if mine else box.position.x + 10.0, y, w, h)
			ui.draw_rect(r, Color(0.45, 0.36, 0.14) if mine else Color(0.16, 0.18, 0.28))
			_par(f, r.position + Vector2(10, 22), String(m["t"]), 300.0, s - 2, Color(1, 1, 1), 4)
			y -= 6.0
		return
	# ataque: avisos, balas e a Célula
	var a := ataque
	var t := float(a["t"])
	var def: Dictionary = a["def"]
	for av in Padroes.grade_aviso(def, t, float(a["k"]), a["caixa"]):
		var rr: Rect2 = av["rect"]
		rr.position += box.position
		var ativo := bool(av["ativo"])
		var cor := Color(0.2, 0.9, 0.5, 0.18) if bool(av["seguro"]) else Color(1.0, 0.3, 0.3, 0.45 if ativo else 0.16 + 0.1 * sin(_t * 14.0))
		ui.draw_rect(rr, cor)
	if t < Padroes.AVISO:
		_txt(f, box.position + Vector2(box.size.x * 0.5 - 70, 28), "Atenção: lá vem", s, OURO.lerp(Color(1, 1, 1), 0.5 + 0.5 * sin(_t * 18.0)))
	var tb := _tex("balas")
	var bal: PackedFloat32Array = a["bal"]
	var i := 0
	while i + 3 < bal.size():
		var bx := bal[i]
		var by := bal[i + 1]
		var br := bal[i + 2]
		if bx > -br and bx < box.size.x + br and by > -br and by < box.size.y + br:
			var pos := box.position + Vector2(bx, by)
			if tb != null:
				var sz := br * 2.0 + 6.0
				ui.draw_texture_rect_region(tb, Rect2(pos - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Rect2(int(bal[i + 3]) * 16, 0, 16, 16))
			else:
				ui.draw_circle(pos, br, VERMELHO)
		i += 4
	var jog: Vector2 = box.position + (a["jog"] as Vector2)
	var piscando := float(a["inv"]) > 0.0 and int(_t * 16.0) % 2 == 0
	if not piscando:
		var ta := _tex("alma")
		if ta != null:
			ui.draw_texture_rect_region(ta, Rect2(jog - Vector2(9, 9), Vector2(18, 18)), Rect2(int(_t * 3.0) % 2 * 16, 0, 16, 16))
		else:
			_hex(ui, jog, 8.0, OURO, true)
			ui.draw_circle(jog, 3.0, Color(1, 0.95, 0.7))


func _d_painel(f: Font, s: int, ft: Font, st: int) -> void:
	var p := Rect2(480, 410, 760, 270)
	ui.draw_rect(p, Color(0.08, 0.09, 0.15, 0.97))
	ui.draw_rect(p, CIANO.darkened(0.45), false, 2.0)
	var x := p.position.x + 24.0
	var y := p.position.y + 38.0
	var iw := p.size.x - 48.0
	match fase:
		"menu":
			_txt(ft, Vector2(x, y), "O que você faz agora?", st - 4, OURO)
			var v: String = VERBOS[clampi(sel, 0, VERBOS.size() - 1)]
			_par(f, Vector2(x, y + 44), String(dados["verbos"][v]["ajuda"]), iw, s + 2, Color(1, 1, 1), 3)
			if aviso_t > 0.0:
				_par(f, Vector2(x, y + 130), aviso, iw, s + 2, VERMELHO, 3)
			_txt(f, Vector2(x, p.end.y - 20), "[1-4] ou [W/S] e [Enter]   ·   [Esc] volta à fila", s - 2, CINZA)
		"opcoes":
			_txt(f, Vector2(x, y), String(ch["turnos"][passo_atual]["fala"]), s + 2, CIANO, iw)
			var ord := Logica.ordem(e, passo_atual)
			var yy := y + 24.0
			for pos in ord.size():
				var idx := int(ord[pos])
				var texto := String(ch["turnos"][passo_atual]["opcoes"][idx]["t"])
				var usada: bool = (e["usadas"] as Dictionary).has("%s:%d" % [passo_atual, idx])
				var h := f.get_multiline_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, iw - 70.0, s).y + 20.0
				var r := Rect2(x, yy, iw, h)
				_rects.append(r)
				var on := pos == sel
				ui.draw_rect(r, Color(0.16, 0.2, 0.32) if on and not usada else Color(0.1, 0.11, 0.18))
				if on and not usada:
					ui.draw_rect(r, OURO, false, 2.0)
				_txt(f, r.position + Vector2(14, h * 0.5 + 6), "%d" % (pos + 1), s, CINZA if usada else OURO)
				_par(f, r.position + Vector2(50, 22), texto, iw - 70.0, s, Color(0.5, 0.52, 0.6) if usada else Color(1, 1, 1), 3)
				yy += h + 8.0
			_txt(f, Vector2(x, p.end.y - 14), "[1-3] ou [W/S] e [Enter]   ·   [Esc] volta", s - 2, CINZA)
		"retorno":
			var ok := bool(retorno["ok"])
			_txt(ft, Vector2(x, y + 6), String(retorno["titulo"]), st, VERDE if ok else VERMELHO)
			_par(f, Vector2(x, y + 56), String(retorno["txt"]), iw, s + 2, Color(1, 1, 1), 4)
			var d := int(retorno["delta"])
			if d != 0:
				_txt(f, Vector2(x, y + 150), "Tensão %s%d" % ["+" if d > 0 else "", d], s + 2, VERMELHO if d > 0 else VERDE)
			_txt(f, Vector2(x, p.end.y - 20), "[Enter] continua   ·   depois vem a pressão: desvie das mensagens", s - 2, CINZA)
		"ataque":
			_txt(ft, Vector2(x, y + 4), "Desvie!", st, OURO)
			_par(f, Vector2(x, y + 50), "[W A S D] ou setas movem a Célula dourada; [Shift] vai devagar. Cada batida sobe o estresse.", iw, s + 2, Color(1, 1, 1), 3)
			if not ataque.is_empty():
				var barra := Rect2(x, p.end.y - 40.0, iw, 10.0)
				ui.draw_rect(barra, Color(0.15, 0.16, 0.22))
				ui.draw_rect(Rect2(barra.position, Vector2(barra.size.x * float(ataque["tw"]) / float(ataque["dur"]), barra.size.y)), CIANO)
		"fim":
			var m := String(res_final.get("medalha", "bronze"))
			ui.draw_circle(Vector2(x + 34, y + 20), 28.0, _cor_medalha(m))
			_txt(ft, Vector2(x + 84, y + 14), "Problema resolvido", st + 2, VERDE)
			_txt(f, Vector2(x + 84, y + 44), "Medalha de %s  ·  estresse final %d" % [m, int(res_final.get("estresse", 0))], s, _cor_medalha(m))
			var h1 := _par(f, Vector2(x, y + 96), "Na vida real: %s" % String(ch["real"]), iw, s, Color(1, 1, 1), 3)
			_par(f, Vector2(x, y + 96 + h1 + 14), "Lição: %s" % String(ch["licao"]), iw, s + 1, OURO, 2)
			_txt(f, Vector2(x, p.end.y - 20), "[Enter] segue para a checagem de realidade", s - 2, CINZA)
		"checagem":
			_txt(f, Vector2(x, y), "Promessa da vaga: %s" % String(ch["promessa"]), s, CIANO)
			_txt(ft, Vector2(x, y + 40), String(dados["checagem"]["pergunta"]), st - 5, OURO, iw)
			var ops: Array = dados["checagem"]["opcoes"]
			for i in ops.size():
				var r := Rect2(x + i * (iw / 3.0), y + 80, iw / 3.0 - 12.0, 84)
				_rects.append(r)
				var on := i == sel
				ui.draw_rect(r, Color(0.16, 0.2, 0.32) if on else Color(0.1, 0.11, 0.18))
				if on:
					ui.draw_rect(r, OURO, false, 2.0)
				_par(f, r.position + Vector2(12, 34), "%d  %s" % [i + 1, String(ops[i]["t"])], r.size.x - 20, s, Color(1, 1, 1), 2)
			_txt(f, Vector2(x, p.end.y - 20), "Sua resposta vai para o RH como dado da jornada.   [1-3] ou [A/D] e [Enter]", s - 2, CINZA)
		"pausa":
			_txt(ft, Vector2(x, y + 4), "Preciso de uma pausa", st, OURO)
			var motivo := "A pressão passou do limite." if motivo_pausa == "esgotado" else "O problema escalou antes de ser entendido."
			_txt(f, Vector2(x, y + 36), motivo + " Ninguém perdeu: respire e tente de novo.", s, CINZA)
			var h2 := _par(f, Vector2(x, y + 70), "Dica: %s" % String(ch["dica"]), iw, s + 1, Color(1, 1, 1), 3)
			var yy2 := y + 70.0 + h2 + 14.0
			var l := opcoes_pausa()
			for i in l.size():
				var r := Rect2(x, yy2, iw, 38)
				_rects.append(r)
				var on := i == sel
				ui.draw_rect(r, Color(0.16, 0.2, 0.32) if on else Color(0.1, 0.11, 0.18))
				if on:
					ui.draw_rect(r, OURO, false, 2.0)
				_txt(f, r.position + Vector2(14, 25), "%d  %s" % [i + 1, String(l[i])], s, Color(1, 1, 1))
				yy2 += 44.0
