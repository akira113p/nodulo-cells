extends "res://scripts/andares/andares_tela.gd"
## Triagem de phishing do andar 3: a caixa de entrada do Meta Knight. Seis e-mails, três golpes; o jogador marca cada um
## como phishing ou legítimo (teclas 1 e 2, ou o mouse), vê as pistas e, ao errar, uma ameaça cai na barra de integridade.
## Ao fim, o resultado ({acertos, total, bonus, pulado}) vai para quem chamou; o bônus baixa o nível do computador na luta.

const Triagem := preload("res://scripts/andares/triagem_logica.gd")
const ITENS := "res://assets/rea/subsolo_itens/"

const PAINEL := Rect2(110, 60, 1060, 600)
const LISTA := Rect2(134, 164, 308, 396)
const LEITURA := Rect2(462, 164, 684, 396)
const BOTAO_FRASE := Rect2(0, 0, 300, 58)

var dados := {}
var emails: Array = []
var i := 0
var fase := "ler"  # ler, feedback, fim
var decisoes: Array = []
var integridade := 100.0
var queda := {}

var _ultimo := {}
var _tex_item: Texture2D
var _quadros_item := 1
var _alvo_queda := Vector2.ZERO


func iniciar(d: Dictionary) -> void:
	dados = d
	emails = d.get("emails", [])
	decisoes.resize(emails.size())
	decisoes.fill(null)
	_tex_item = carregar_png(ITENS + "explodingtag.png")
	var cat = JSON.parse_string(FileAccess.get_file_as_string(ITENS + "catalogo_itens.json"))
	if cat is Dictionary:
		_quadros_item = maxi(1, int((cat.get("explodingtag", {}) as Dictionary).get("frames", 1)))
	_alvo_queda = Vector2(PAINEL.end.x - 150.0, PAINEL.position.y + 50.0)


func acertos() -> int:
	var n := 0
	for d in decisoes:
		if d != null and bool(d["certo"]):
			n += 1
	return n


func resultado(pulado := false) -> Dictionary:
	var n := 0 if pulado else acertos()
	return {"acertos": n, "total": emails.size(), "bonus": 0 if pulado else Triagem.bonus_cpu(n, emails.size()),
		"pulado": pulado, "integridade": integridade}


# --- lógica da tela -----------------------------------------------------------------------------------

func decidir(decisao: String) -> void:
	if fase != "ler" or i >= emails.size():
		return
	var r: Dictionary = Triagem.avaliar(emails[i], decisao)
	decisoes[i] = {"certo": bool(r["certo"]), "decisao": decisao}
	_ultimo = r
	fase = "feedback"
	if bool(r["certo"]):
		clarear(Color(0.4, 1.0, 0.6, 0.16))
		fx.tocar("poeira_estrelas", Vector2(LEITURA.position.x + 150.0, LEITURA.end.y - 140.0), 0.9)
	else:
		queda = {"t": 0.0}
		clarear(Color(1.0, 0.2, 0.15, 0.28))
		chacoalhar(0.7)


func proximo() -> void:
	var prox := _indefinido_a_partir_de(i + 1, 1)
	if prox < 0:
		fase = "fim"
		return
	i = prox
	fase = "ler"


func mover(passo: int) -> void:
	if fase != "ler":
		return
	var alvo := _indefinido_a_partir_de(i + passo, passo)
	if alvo >= 0:
		i = alvo


func _indefinido_a_partir_de(inicio: int, passo: int) -> int:
	var n := emails.size()
	for k in n:
		var j := posmod(inicio + k * passo, n)
		if decisoes[j] == null:
			return j
	return -1


func concluir(pulado := false) -> void:
	terminou.emit(resultado(pulado))


func _atualizar(delta: float) -> void:
	if queda.is_empty():
		return
	queda["t"] = float(queda["t"]) + delta
	if float(queda["t"]) >= 0.5:
		integridade = maxf(0.0, integridade - 17.0)
		chacoalhar(1.0)
		clarear(Color(1.0, 0.3, 0.2, 0.35))
		fx.tocar("expl_3", _alvo_queda, 1.8)
		queda = {}


# --- entrada ------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_clique(event.position)
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	var k: int = event.keycode
	match fase:
		"ler":
			if k == KEY_ESCAPE:
				concluir(true)
			elif k in [KEY_W, KEY_UP]:
				mover(-1)
			elif k in [KEY_S, KEY_DOWN]:
				mover(1)
			elif k in [KEY_1, KEY_KP_1, KEY_J]:
				decidir("phishing")
			elif k in [KEY_2, KEY_KP_2, KEY_K]:
				decidir("legitimo")
		"feedback":
			if k in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				proximo()
			elif k == KEY_ESCAPE:
				concluir(true)
		"fim":
			if k in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
				concluir(false)


func _botoes() -> Array[Rect2]:
	var y := LEITURA.end.y - 84.0
	return [Rect2(LEITURA.position.x + 22.0, y, 300, 58), Rect2(LEITURA.position.x + 344.0, y, 300, 58)]


func _clique(p: Vector2) -> void:
	match fase:
		"ler":
			for k in emails.size():
				if Rect2(LISTA.position.x, LISTA.position.y + k * 66.0, LISTA.size.x, 60.0).has_point(p) and decisoes[k] == null:
					i = k
			var b := _botoes()
			if b[0].has_point(p):
				decidir("phishing")
			elif b[1].has_point(p):
				decidir("legitimo")
		"feedback":
			proximo()
		"fim":
			concluir(false)


# --- desenho ------------------------------------------------------------------------------------------

func _desenhar_tela(c: CanvasItem) -> void:
	caixa(c, "box_collector", PAINEL, 10, Color(1, 1, 1, 0.98))
	txt(c, "berylium_27", Vector2(PAINEL.position.x + 36.0, PAINEL.position.y + 46.0), String(dados.get("titulo", "")), GOLD)
	txt(c, "dosis_18", Vector2(PAINEL.position.x + 36.0, PAINEL.position.y + 78.0), String(dados.get("instrucao", "")), Color(0.85, 0.95, 0.95), HORIZONTAL_ALIGNMENT_LEFT, PAINEL.size.x - 72.0)
	_desenhar_integridade(c)
	_desenhar_lista(c)
	c.draw_rect(LEITURA, Color(0.04, 0.06, 0.09, 0.92))
	c.draw_rect(LEITURA, Color(GOLD.r, GOLD.g, GOLD.b, 0.45), false, 2.0)
	if i < emails.size():
		_desenhar_email(c, emails[i])
	match fase:
		"ler":
			_desenhar_botoes(c)
		"feedback":
			_desenhar_feedback(c)
		"fim":
			_desenhar_fim(c)
	_desenhar_queda(c)


func _desenhar_integridade(c: CanvasItem) -> void:
	var x := PAINEL.end.x - 260.0
	var y := PAINEL.position.y + 22.0
	txt(c, "adys_12", Vector2(x, y + 10.0), "INTEGRIDADE", TEAL)
	var barra := Rect2(x, y + 16.0, 210.0, 12.0)
	c.draw_rect(barra.grow(2.0), Color(0.02, 0.03, 0.03, 0.9))
	var p := clampf(integridade / 100.0, 0.0, 1.0)
	c.draw_rect(Rect2(barra.position, Vector2(barra.size.x * p, barra.size.y)), VERMELHO.lerp(VERDE, p))


func _desenhar_lista(c: CanvasItem) -> void:
	for k in emails.size():
		var r := Rect2(LISTA.position.x, LISTA.position.y + k * 66.0, LISTA.size.x, 60.0)
		c.draw_rect(r, Color(0.05, 0.08, 0.1, 0.8))
		if k == i and fase != "fim":
			caixa(c, "box_select", r.grow(2.0), 6)
		var feita = decisoes[k]
		var cor := Color.WHITE if feita == null else Color(0.6, 0.65, 0.7)
		txt(c, "adys_18", r.position + Vector2(14, 25), String(emails[k]["de"]).get_slice(" <", 0), cor, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 90.0)
		txt(c, "adys_12", r.position + Vector2(14, 47), String(emails[k]["assunto"]), TEAL, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 26.0)
		if feita != null:
			var ok: bool = bool(feita["certo"])
			txt(c, "adys_12", r.position + Vector2(0, 24), "CERTO" if ok else "ERRO", VERDE if ok else VERMELHO, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 12.0)


func _desenhar_email(c: CanvasItem, e: Dictionary) -> void:
	var x := LEITURA.position.x + 22.0
	var y := LEITURA.position.y + 36.0
	txt(c, "adys_12", Vector2(x, y), "DE", TEAL)
	txt(c, "dosis_18", Vector2(x + 90.0, y), String(e["de"]), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, LEITURA.size.x - 130.0)
	y += 30.0
	txt(c, "adys_12", Vector2(x, y), "ASSUNTO", TEAL)
	txt(c, "dosis_18", Vector2(x + 90.0, y), String(e["assunto"]), GOLD, HORIZONTAL_ALIGNMENT_LEFT, LEITURA.size.x - 130.0)
	c.draw_rect(Rect2(x, y + 14.0, LEITURA.size.x - 44.0, 2.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.4))
	y += 46.0
	var linhas := paragrafo(c, "dosis_18", Vector2(x, y), String(e["corpo"]), LEITURA.size.x - 44.0, Color(0.95, 0.95, 0.9), 6)
	y += float(linhas) * float(Assets.font("dosis_18").get_height(Assets.font_size("dosis_18"))) + 12.0
	var anexo := String(e.get("anexo", ""))
	if anexo != "":
		var r := Rect2(x, y, largura("adys_12", "ANEXO  " + anexo) + 24.0, 28.0)
		c.draw_rect(r, Color(0.35, 0.08, 0.08, 0.85))
		c.draw_rect(r, VERMELHO, false, 2.0)
		txt(c, "adys_12", r.position + Vector2(12, 19), "ANEXO  " + anexo, Color(1, 0.85, 0.8))


func _desenhar_botoes(c: CanvasItem) -> void:
	var b := _botoes()
	var rotulos := [["1", "É PHISHING", Color(0.42, 0.1, 0.1, 0.92), VERMELHO], ["2", "É LEGÍTIMO", Color(0.1, 0.32, 0.18, 0.92), VERDE]]
	for k in 2:
		c.draw_rect(b[k], rotulos[k][2])
		c.draw_rect(b[k], rotulos[k][3], false, 2.0)
		var w: float = 36.0 + largura("berylium_27", String(rotulos[k][1]))
		tecla(c, Vector2(b[k].get_center().x - w * 0.5, b[k].position.y + 17.0), String(rotulos[k][0]))
		txt(c, "berylium_27", Vector2(b[k].get_center().x - w * 0.5 + 38.0, b[k].position.y + 38.0), String(rotulos[k][1]), Color.WHITE)
	txt(c, "adys_12", Vector2(LEITURA.position.x, LEITURA.end.y - 12.0), "W / S escolhem o e-mail  •  Esc pula a triagem", Color(0.7, 0.78, 0.8), HORIZONTAL_ALIGNMENT_CENTER, LEITURA.size.x)


func _desenhar_feedback(c: CanvasItem) -> void:
	var ok: bool = bool(_ultimo.get("certo", false))
	var r := Rect2(LEITURA.position.x + 14.0, LEITURA.end.y - 168.0, LEITURA.size.x - 28.0, 154.0)
	c.draw_rect(r, Color(0.03, 0.05, 0.07, 0.97))
	c.draw_rect(r, VERDE if ok else VERMELHO, false, 3.0)
	var tremor := 0.0 if ok else sin(t * 70.0) * 2.0
	txt(c, "berylium_27", Vector2(r.position.x + 20.0 + tremor, r.position.y + 36.0), "CERTO!" if ok else "AMEAÇA DETECTADA", VERDE if ok else VERMELHO)
	var y := r.position.y + 64.0
	for pista in _ultimo.get("pistas", []):
		txt(c, "dosis_18", Vector2(r.position.x + 24.0, y), "•  " + String(pista), Color(0.95, 0.95, 0.9), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 48.0)
		y += 24.0
	var w := tecla(c, Vector2(r.end.x - 150.0, r.end.y - 34.0), "E")
	txt(c, "adys_12", Vector2(r.end.x - 150.0 + w + 8.0, r.end.y - 16.0), "próximo", Color(0.8, 0.9, 0.9))


func _desenhar_fim(c: CanvasItem) -> void:
	var r := Rect2(LEITURA.position.x + 60.0, LEITURA.position.y + 60.0, LEITURA.size.x - 120.0, 270.0)
	c.draw_rect(r, Color(0.03, 0.05, 0.07, 0.98))
	c.draw_rect(r, GOLD, false, 3.0)
	var n := acertos()
	var bonus := Triagem.bonus_cpu(n, emails.size())
	txt(c, "berylium_27", Vector2(r.position.x, r.position.y + 50.0), "TRIAGEM CONCLUÍDA", GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(c, "berylium_48", Vector2(r.position.x, r.position.y + 118.0), "%d de %d certos" % [n, emails.size()], VERDE if bonus > 0 else VERMELHO, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var frase := "Sem bônus: releia as pistas e tente com mais calma."
	if bonus == 1:
		frase = "Bônus: seu adversário começa 1 nível mais fraco."
	elif bonus >= 2:
		frase = "Bônus: seu adversário começa %d níveis mais fraco." % bonus
	txt(c, "dosis_18", Vector2(r.position.x, r.position.y + 160.0), frase, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(c, "dosis_18", Vector2(r.position.x, r.position.y + 192.0), "Golpe educado e com pressa: confirme por outro canal.", TEAL, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var w := tecla(c, Vector2(r.get_center().x - 70.0, r.end.y - 40.0), "E")
	txt(c, "adys_12", Vector2(r.get_center().x - 70.0 + w + 8.0, r.end.y - 22.0), "continuar", Color(0.8, 0.9, 0.9))


func _desenhar_queda(c: CanvasItem) -> void:
	if queda.is_empty():
		return
	var k := clampf(float(queda["t"]) / 0.5, 0.0, 1.0)
	var pos := Vector2(_alvo_queda.x, lerpf(PAINEL.position.y - 50.0, _alvo_queda.y, k * k))
	quadro_de_tira(c, _tex_item, _quadros_item, int(t * 15.0), pos, 3.0, Color.WHITE, k * 9.0)
