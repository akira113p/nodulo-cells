extends CanvasLayer
## O treinamento regulatório jogável (LGPD, ciber, assédio, compliance, fraude) e a pesquisa de pulso dos pontos de contato.
## Segue o que o especialista pediu: objetivo claro, regra instrutiva, feedback rápido depois de cada resposta e um problema por jogo.
## Cada treinamento é uma fila de cartas (data/regulatorias.json). Errou, explica e a carta volta no fim da fila: o treinamento só
## termina com todas acertadas (conclusão de 100%, o que a auditoria exige). A medalha vem do acerto de primeira; no fim vem a nota de
## utilidade (NTS). O cartão de e-mail do treinamento de ciber tem tempo por carta, como a simulação de phishing do Hacker Rangers.

signal concluida(res: Dictionary)
signal pulso_respondido(dia: int, nota: int)

const Assets := preload("res://scripts/world/dc_assets.gd")
const DADOS := "res://data/regulatorias.json"
const Pacote := preload("res://scripts/jornada/pacote.gd")

const OURO := Color(1.0, 0.82, 0.38)
const VERDE := Color(0.45, 0.9, 0.6)
const VERMELHO := Color(1.0, 0.45, 0.42)
const CIANO := Color(0.45, 0.92, 0.95)

var ativa := false
var estado := ""          # carta | feedback | nts | pulso | fim
var id := ""
var cfg: Dictionary = {}
var cartas: Array = []
var fila: Array = []
var primeira := {}        # índice da carta -> acertou de primeira
var sel := 0
var restante := 0.0
var ultimo_certo := false
var ultima_explica := ""
var res: Dictionary = {}
var pulso_dia := 0
var pulso_texto := ""
var _t := 0.0
var _rects: Array[Rect2] = []
var ui: Control


static func carregar() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(DADOS))
	return Pacote.aplicar_override(d) if typeof(d) == TYPE_DICTIONARY else {}  # o pacote da empresa troca o treinamento de dados (LGPD/RGPD)


func _init() -> void:
	layer = 70
	name = "Regulatoria"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.draw.connect(_desenhar)
	add_child(ui)
	visible = false


func abrir(treino_id: String) -> bool:
	var t: Dictionary = carregar().get("treinamentos", {}).get(treino_id, {})
	if t.is_empty() or ativa:
		return false
	id = treino_id
	cfg = t
	cartas = t["cartas"]
	fila = range(cartas.size())
	primeira = {}
	sel = 0
	_nova_carta()
	ativa = true
	visible = true
	return true


func abrir_pulso(dia: int) -> bool:
	var txt := String(carregar().get("pulsos", {}).get(str(dia), ""))
	if txt == "" or ativa:
		return false
	id = ""
	pulso_dia = dia
	pulso_texto = txt
	estado = "pulso"
	sel = 2
	ativa = true
	visible = true
	return true


func carta_atual() -> Dictionary:
	return cartas[int(fila[0])]


func opcoes_da_carta() -> Array:
	var c := carta_atual()
	return c["opcoes"] if c.has("opcoes") else cfg.get("opcoes_fixas", [])


func _nova_carta() -> void:
	estado = "carta"
	sel = 0
	restante = float(cfg.get("tempo_s", 0))


func responder(i: int) -> void:
	if estado != "carta" or i < 0 or i >= opcoes_da_carta().size():
		return
	var idx := int(fila[0])
	var c := carta_atual()
	ultimo_certo = i == int(c["certa"])
	ultima_explica = String(c["explica"])
	if not primeira.has(idx):
		primeira[idx] = ultimo_certo
	if ultimo_certo:
		fila.pop_front()
	else:
		fila.append(fila.pop_front())
	estado = "feedback"


func continuar() -> void:
	if estado != "feedback":
		return
	if fila.is_empty():
		estado = "nts"
		sel = 4
	else:
		_nova_carta()


func nota(n: int) -> void:
	if estado == "nts":
		var certas := 0
		for k in primeira:
			if primeira[k]:
				certas += 1
		var total := cartas.size()
		var medalha := "ouro" if certas == total else ("prata" if certas * 5 >= total * 3 else "bronze")
		res = {"id": id, "acertos": certas, "total": total, "medalha": medalha, "nts": clampi(n, 1, 5), "dia": int(cfg.get("dia", 0))}
		estado = "fim"
	elif estado == "pulso":
		var nt := clampi(n, 1, 5)
		pulso_respondido.emit(pulso_dia, nt)
		_fechar()


func _fechar() -> void:
	ativa = false
	visible = false
	estado = ""


func encerrar() -> void:
	var r := res
	_fechar()
	concluida.emit(r)


func _process(delta: float) -> void:
	_t += delta
	if not ativa:
		return
	if estado == "carta" and restante > 0.0:
		restante -= delta
		if restante <= 0.0:
			restante = 0.0
			responder_por_tempo()
	if ui != null:
		ui.queue_redraw()


func responder_por_tempo() -> void:
	var idx := int(fila[0])
	if not primeira.has(idx):
		primeira[idx] = false
	fila.append(fila.pop_front())
	ultimo_certo = false
	ultima_explica = "Tempo esgotado. Na vida real, a pressa é parte do golpe: respire e confira antes de agir."
	estado = "feedback"


func _input(event: InputEvent) -> void:
	if not ativa:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in _rects.size():
			if _rects[i].has_point(event.position):
				_escolher(i)
				return
		if estado == "feedback" or estado == "fim":
			_confirmar()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = event.keycode
	var n := _qtd()
	if k in [KEY_UP, KEY_W, KEY_LEFT, KEY_A]:
		sel = (sel + n - 1) % maxi(n, 1)
	elif k in [KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D]:
		sel = (sel + 1) % maxi(n, 1)
	elif k >= KEY_1 and k <= KEY_5 and k - KEY_1 < n:
		_escolher(k - KEY_1)
	elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]:
		_confirmar()


func _qtd() -> int:
	match estado:
		"carta":
			return opcoes_da_carta().size()
		"nts", "pulso":
			return 5
	return 1


func _escolher(i: int) -> void:
	sel = i
	_confirmar()


func _confirmar() -> void:
	match estado:
		"carta":
			responder(sel)
		"feedback":
			continuar()
		"nts", "pulso":
			nota(sel + 1)
		"fim":
			encerrar()


# ------------------------------------------------------------------ desenho

func _quebra(f: Font, s: int, texto: String, largura: float) -> float:
	return f.get_multiline_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, largura, s).y


func _desenhar() -> void:
	_rects.clear()
	var vp := ui.size
	ui.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, 0.82))
	var f := Assets.font("dosis_18")
	var s := Assets.font_size("dosis_18")
	var ft := Assets.font("adys_27")
	var st := Assets.font_size("adys_27")
	var w := 900.0
	var p := Rect2((vp.x - w) * 0.5, 70.0, w, vp.y - 140.0)
	ui.draw_rect(p, Color(0.07, 0.08, 0.14, 0.97))
	ui.draw_rect(p, CIANO.darkened(0.35), false, 2.0)
	var x := p.position.x + 36.0
	var iw := w - 72.0
	var y := p.position.y + 44.0
	if estado == "pulso":
		_pulso(ui, f, s, ft, st, x, y, iw, p)
		return
	ui.draw_string(f, Vector2(x, y), "NÓDULO-VERSO  ·  %s" % String(cfg.get("mundo", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, s, CIANO)
	ui.draw_string(ft, Vector2(x, y + 36), String(cfg.get("titulo", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, st, OURO)
	var total := cartas.size()
	for i in total:
		var cor := Color(0.3, 0.32, 0.4)
		if primeira.has(i):
			cor = VERDE if primeira[i] else VERMELHO
		ui.draw_circle(Vector2(p.end.x - 40.0 - (total - 1 - i) * 22.0, y - 6.0), 7.0, cor)
	y += 82.0
	match estado:
		"carta":
			y = _carta(ui, f, s, x, y, iw, p)
		"feedback":
			y = _feedback(ui, f, s, ft, st, x, y, iw)
		"nts":
			_nts(ui, f, s, ft, st, x, y, iw, "Antes de sair: este treinamento foi útil e dá para aplicar no seu trabalho?", "nada útil", "muito útil")
		"fim":
			_fim(ui, f, s, ft, st, x, y, iw)


func _carta(c: CanvasItem, f: Font, s: int, x: float, y: float, iw: float, p: Rect2) -> float:
	var carta := carta_atual()
	if carta.has("de"):
		c.draw_rect(Rect2(x, y - 26.0, iw, 150.0), Color(0.11, 0.12, 0.2))
		c.draw_string(f, Vector2(x + 16, y), "De: %s" % String(carta["de"]), HORIZONTAL_ALIGNMENT_LEFT, iw - 32, s, Color(0.7, 0.75, 0.9))
		c.draw_string(f, Vector2(x + 16, y + 30), "Assunto: %s" % String(carta["assunto"]), HORIZONTAL_ALIGNMENT_LEFT, iw - 32, s, Color(1, 1, 1))
		c.draw_multiline_string(f, Vector2(x + 16, y + 64), String(carta["corpo"]), HORIZONTAL_ALIGNMENT_LEFT, iw - 32, s, 3, Color(0.85, 0.86, 0.9))
		y += 160.0
		c.draw_string(f, Vector2(x, y), "Este e-mail é...", HORIZONTAL_ALIGNMENT_LEFT, -1, s, CIANO)
		y += 14.0
	else:
		var q := String(carta["pergunta"])
		c.draw_multiline_string(f, Vector2(x, y), q, HORIZONTAL_ALIGNMENT_LEFT, iw, s + 2, 4, Color(1, 1, 1))
		y += _quebra(f, s + 2, q, iw) + 24.0
	var ops := opcoes_da_carta()
	for i in ops.size():
		var altura := _quebra(f, s, String(ops[i]), iw - 70.0) + 20.0
		var r := Rect2(x, y, iw, altura)
		_rects.append(r)
		var on := i == sel
		c.draw_rect(r, Color(0.16, 0.2, 0.32) if on else Color(0.1, 0.11, 0.18))
		if on:
			c.draw_rect(r, OURO, false, 2.0)
		c.draw_string(f, Vector2(x + 14, y + altura * 0.5 + 6), "%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, s, OURO)
		c.draw_multiline_string(f, Vector2(x + 50, y + 22), String(ops[i]), HORIZONTAL_ALIGNMENT_LEFT, iw - 70.0, s, 3, Color(1, 1, 1))
		y += altura + 8.0
	if restante > 0.0:
		var cheio := float(cfg.get("tempo_s", 1))
		var bar := Rect2(x, p.end.y - 70.0, iw, 10.0)
		c.draw_rect(bar, Color(0.15, 0.16, 0.22))
		c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * restante / cheio, bar.size.y)), VERMELHO if restante < cheio * 0.3 else CIANO)
	c.draw_string(f, Vector2(x, p.end.y - 28.0), "[1-%d] escolhe  ou  [W/S] e [Enter]   ·   erro: explica e a carta volta" % ops.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(0.6, 0.62, 0.7))
	return y


func _feedback(c: CanvasItem, f: Font, s: int, ft: Font, st: int, x: float, y: float, iw: float) -> float:
	var cor := VERDE if ultimo_certo else VERMELHO
	c.draw_string(ft, Vector2(x, y + 10), "Certo!" if ultimo_certo else "Ainda não", HORIZONTAL_ALIGNMENT_LEFT, -1, st + 6, cor)
	c.draw_multiline_string(f, Vector2(x, y + 62), ultima_explica, HORIZONTAL_ALIGNMENT_LEFT, iw, s + 2, 6, Color(1, 1, 1))
	var falta := fila.size()
	var msg := "[Enter] continua" if falta > 0 else "[Enter] segue para a avaliação"
	if not ultimo_certo:
		msg += "   ·   esta carta volta no fim da fila"
	c.draw_string(f, Vector2(x, y + 320), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(0.6, 0.62, 0.7))
	return y


func _nts(c: CanvasItem, f: Font, s: int, ft: Font, st: int, x: float, y: float, iw: float, pergunta: String, baixo: String, alto: String) -> void:
	c.draw_multiline_string(f, Vector2(x, y), pergunta, HORIZONTAL_ALIGNMENT_LEFT, iw, s + 2, 3, Color(1, 1, 1))
	y += 110.0
	for i in 5:
		var r := Rect2(x + i * (iw / 5.0), y, iw / 5.0 - 12.0, 84.0)
		_rects.append(r)
		var on := i == sel
		c.draw_rect(r, Color(0.16, 0.2, 0.32) if on else Color(0.1, 0.11, 0.18))
		if on:
			c.draw_rect(r, OURO, false, 2.0)
		c.draw_string(ft, r.position + Vector2(r.size.x * 0.5 - 8, 54), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, OURO if on else Color(0.8, 0.8, 0.9))
	c.draw_string(f, Vector2(x, y + 116), baixo, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(0.6, 0.62, 0.7))
	c.draw_string(f, Vector2(x + iw - 120, y + 116), alto, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(0.6, 0.62, 0.7))
	c.draw_string(f, Vector2(x, y + 170), "[1-5] escolhe  ou  [A/D] e [Enter]", HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(0.6, 0.62, 0.7))


func _pulso(c: CanvasItem, f: Font, s: int, ft: Font, st: int, x: float, y: float, iw: float, p: Rect2) -> void:
	c.draw_string(f, Vector2(x, y), "PONTO DE CONTATO  ·  jornada de 90 dias", HORIZONTAL_ALIGNMENT_LEFT, -1, s, CIANO)
	c.draw_string(ft, Vector2(x, y + 40), "Como você está?", HORIZONTAL_ALIGNMENT_LEFT, -1, st, OURO)
	_nts(c, f, s, ft, st, x, y + 100.0, iw, pulso_texto, "nada a ver", "total")


func _fim(c: CanvasItem, f: Font, s: int, ft: Font, st: int, x: float, y: float, iw: float) -> void:
	var cor := OURO if res["medalha"] == "ouro" else (Color(0.8, 0.85, 0.95) if res["medalha"] == "prata" else Color(0.85, 0.55, 0.3))
	c.draw_circle(Vector2(x + 50, y + 40), 38.0, cor)
	c.draw_string(ft, Vector2(x + 120, y + 30), "Treinamento concluído", HORIZONTAL_ALIGNMENT_LEFT, -1, st, Color(1, 1, 1))
	c.draw_string(f, Vector2(x + 120, y + 66), "Medalha de %s  ·  %d de %d de primeira" % [res["medalha"], res["acertos"], res["total"]], HORIZONTAL_ALIGNMENT_LEFT, -1, s + 2, cor)
	c.draw_multiline_string(f, Vector2(x, y + 150), "Selo registrado na sua jornada. Conclusão regulatória sobe, e o seu RH recebe a nota de utilidade que você deu (%d de 5)." % int(res["nts"]), HORIZONTAL_ALIGNMENT_LEFT, iw, s + 2, 4, Color(0.85, 0.86, 0.92))
	c.draw_string(f, Vector2(x, y + 300), "[Enter] volta ao jogo", HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(0.6, 0.62, 0.7))
