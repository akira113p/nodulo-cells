extends "res://scripts/andares/andares_tela.gd"
## Quadro de riscos do andar 4: o Ganondorf quer ver o estagiário agir antes que o prazo estoure. Seis post-its de risco, três
## colunas (Comunicar, Plano, Escalar; teclas 1, 2, 3 ou o mouse) e um relógio de 40 s; cada erro custa 5 s. O resultado
## ({acertos, total, bonus, pulado}) baixa o nível do computador na luta, como na triagem.

const Riscos := preload("res://scripts/andares/riscos_logica.gd")

const PAINEL := Rect2(110, 60, 1060, 600)
const DESTINOS := ["comunicar", "plano", "escalar"]
const CORES := {"comunicar": Color(0.3, 0.82, 0.95), "plano": Color(0.45, 0.9, 0.5), "escalar": Color(1.0, 0.66, 0.3)}
const TECLAS := ["1", "2", "3"]

var dados := {}
var cartas: Array = []
var i := 0
var fase := "jogando"  # jogando, fim
var usado := 0.0
var erros := 0
var acertou := 0
var estourou := false
var resultados: Array = []  # true/false por carta respondida

var _voando := {}
var _msg := ""
var _msg_ok := true
var _msg_t := 99.0
var _entrada := 0.0


func iniciar(d: Dictionary) -> void:
	dados = d
	cartas = (d.get("cartas", []) as Array).duplicate()
	cartas.shuffle()


func restante() -> float:
	return Riscos.tempo_restante(float(dados.get("limite", 40.0)), usado, erros, float(dados.get("penalidade", 5.0)))


func resultado(pulado := false) -> Dictionary:
	var n := 0 if pulado else acertou
	return {"acertos": n, "total": cartas.size(), "bonus": 0 if pulado else Riscos.bonus_cpu(n, cartas.size()),
		"pulado": pulado, "estourou": estourou, "tempo": usado}


func concluir(pulado := false) -> void:
	terminou.emit(resultado(pulado))


## Põe a carta atual na coluna `destino` ("comunicar", "plano" ou "escalar").
func responder(destino: String) -> void:
	if fase != "jogando" or i >= cartas.size() or not (destino in DESTINOS):
		return
	var carta: Dictionary = cartas[i]
	var certo := Riscos.avaliar(carta, destino)
	resultados.append(certo)
	if certo:
		acertou += 1
		clarear(Color(0.4, 1.0, 0.6, 0.12))
	else:
		erros += 1
		chacoalhar(0.6)
		clarear(Color(1.0, 0.25, 0.2, 0.25))
	_msg = ("Certo: " if certo else "Não era esse (−5 s): ") + String(carta["porque"])
	_msg_ok = certo
	_msg_t = 0.0
	_voando = {"t": 0.0, "texto": String(carta["texto"]), "destino": destino, "certo": certo}
	i += 1
	_entrada = 0.0
	if i >= cartas.size():
		fase = "fim"


func _atualizar(delta: float) -> void:
	_msg_t += delta
	_entrada = minf(1.0, _entrada + delta * 4.0)
	if not _voando.is_empty():
		_voando["t"] = float(_voando["t"]) + delta
		if float(_voando["t"]) > 0.32:
			_voando = {}
	if fase != "jogando":
		return
	usado += delta
	if restante() <= 0.0:
		estourou = true
		fase = "fim"
		chacoalhar(1.0)
		clarear(Color(1.0, 0.2, 0.15, 0.4))


# --- entrada ------------------------------------------------------------------------------------------

func _colunas() -> Array[Rect2]:
	var saida: Array[Rect2] = []
	for k in 3:
		saida.append(Rect2(PAINEL.position.x + 36.0 + k * 340.0, PAINEL.position.y + 372.0, 320.0, 190.0))
	return saida


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if fase == "fim":
				concluir(false)
			else:
				var col := _colunas()
				for k in 3:
					if col[k].has_point(event.position):
						responder(DESTINOS[k])
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if fase == "fim":
		if k in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			concluir(false)
		return
	if k == KEY_ESCAPE:
		concluir(true)
	elif k in [KEY_1, KEY_KP_1]:
		responder("comunicar")
	elif k in [KEY_2, KEY_KP_2]:
		responder("plano")
	elif k in [KEY_3, KEY_KP_3]:
		responder("escalar")


# --- desenho ------------------------------------------------------------------------------------------

func _desenhar_tela(c: CanvasItem) -> void:
	caixa(c, "box_collector", PAINEL, 10, Color(1, 1, 1, 0.98))
	txt(c, "berylium_27", Vector2(PAINEL.position.x + 36.0, PAINEL.position.y + 46.0), String(dados.get("titulo", "")), GOLD)
	txt(c, "dosis_18", Vector2(PAINEL.position.x + 36.0, PAINEL.position.y + 78.0), String(dados.get("cenario", "")), Color(0.85, 0.95, 0.95), HORIZONTAL_ALIGNMENT_LEFT, PAINEL.size.x - 72.0)
	_desenhar_relogio(c)
	_desenhar_colunas(c)
	if fase == "jogando" and i < cartas.size():
		_desenhar_post_it(c, String(cartas[i]["texto"]), Vector2(PAINEL.get_center().x, PAINEL.position.y + 232.0), 1.0, _entrada)
	if not _voando.is_empty():
		_desenhar_voo(c)
	if _msg != "" and _msg_t < 4.0 and fase == "jogando":
		txt(c, "dosis_18", Vector2(PAINEL.position.x + 36.0, PAINEL.position.y + 338.0), _msg, VERDE if _msg_ok else VERMELHO, HORIZONTAL_ALIGNMENT_CENTER, PAINEL.size.x - 72.0)
	if fase == "fim":
		_desenhar_fim(c)


func _desenhar_relogio(c: CanvasItem) -> void:
	var limite := float(dados.get("limite", 40.0))
	var sobra := restante()
	var barra := Rect2(PAINEL.position.x + 36.0, PAINEL.position.y + 124.0, PAINEL.size.x - 72.0, 16.0)
	c.draw_rect(barra.grow(3.0), Color(0.02, 0.03, 0.03, 0.9))
	var p := clampf(sobra / limite, 0.0, 1.0)
	var aperto := sobra < 10.0 and fase == "jogando"
	var cor := VERMELHO if aperto else TEAL
	if aperto and int(t * 4.0) % 2 == 0:
		cor = cor.lightened(0.25)
	c.draw_rect(Rect2(barra.position, Vector2(barra.size.x * p, barra.size.y)), cor)
	txt(c, "adys_18", Vector2(barra.position.x, barra.position.y - 6.0), "PRAZO", GOLD)
	txt(c, "adys_18", Vector2(barra.position.x, barra.position.y - 6.0), "00:%02d" % int(ceil(sobra)), cor, HORIZONTAL_ALIGNMENT_RIGHT, barra.size.x)
	# um quadradinho por carta: verde acertou, vermelho errou, cinza ainda não
	for k in cartas.size():
		var q := Rect2(barra.position.x + float(k) * 22.0, barra.end.y + 10.0, 16.0, 10.0)
		var col := Color(0.3, 0.33, 0.38, 0.9)
		if k < resultados.size():
			col = VERDE if bool(resultados[k]) else VERMELHO
		c.draw_rect(q, col)


func _desenhar_colunas(c: CanvasItem) -> void:
	var col := _colunas()
	var nomes: Dictionary = dados.get("destinos", {})
	var expl: Dictionary = dados.get("explicacoes", {})
	for k in 3:
		var d: String = DESTINOS[k]
		var r := col[k]
		var cor: Color = CORES[d]
		c.draw_rect(r, Color(cor.r * 0.18, cor.g * 0.18, cor.b * 0.18, 0.9))
		c.draw_rect(r, cor, false, 3.0)
		tecla(c, r.position + Vector2(16.0, 14.0), TECLAS[k])
		txt(c, "berylium_27", r.position + Vector2(70.0, 38.0), String(nomes.get(d, d)).to_upper(), cor)
		paragrafo(c, "dosis_18", r.position + Vector2(18.0, 82.0), String(expl.get(d, "")), r.size.x - 36.0, Color(0.92, 0.95, 0.95), 3)
		txt(c, "adys_12", r.position + Vector2(18.0, r.size.y - 14.0), "%d na coluna" % _contar(d), Color(0.75, 0.8, 0.82))


func _contar(destino: String) -> int:
	var n := 0
	for j in mini(i, cartas.size()):
		if String(cartas[j]["destino"]) == destino and bool(resultados[j]):
			n += 1
	return n


func _desenhar_post_it(c: CanvasItem, texto: String, centro: Vector2, escala: float, entrada: float, alfa := 1.0) -> void:
	var tam := Vector2(560, 150) * escala
	var k := 1.0 - pow(1.0 - clampf(entrada, 0.0, 1.0), 3.0)
	var pos := centro + _desl + Vector2(0.0, (1.0 - k) * -70.0)
	c.draw_set_transform(pos, -0.03, Vector2.ONE)
	var papel := Color(1.0, 0.9, 0.5, alfa * k)
	c.draw_rect(Rect2(-tam * 0.5 + Vector2(6, 8), tam), Color(0, 0, 0, 0.35 * alfa * k))
	c.draw_rect(Rect2(-tam * 0.5, tam), papel)
	c.draw_rect(Rect2(-tam * 0.5, Vector2(tam.x, 14.0 * escala)), Color(0.95, 0.78, 0.3, alfa * k))
	c.draw_rect(Rect2(Vector2(tam.x * 0.5 - 28.0 * escala, tam.y * 0.5 - 28.0 * escala), Vector2(28, 28) * escala), Color(0.85, 0.68, 0.25, alfa * k))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if escala >= 0.9:
		paragrafo(c, "dosis_18", pos + Vector2(-tam.x * 0.5 + 26.0, -tam.y * 0.5 + 54.0), texto, tam.x - 52.0, Color(0.18, 0.13, 0.05, k), 4)


func _desenhar_voo(c: CanvasItem) -> void:
	var k := clampf(float(_voando["t"]) / 0.32, 0.0, 1.0)
	var col := _colunas()
	var alvo := col[DESTINOS.find(String(_voando["destino"]))].get_center()
	var de := Vector2(PAINEL.get_center().x, PAINEL.position.y + 232.0)
	var pos := de.lerp(alvo, k * k)
	_desenhar_post_it(c, "", pos, lerpf(1.0, 0.25, k), 1.0, 1.0 - k * 0.4)


func _desenhar_fim(c: CanvasItem) -> void:
	var r := Rect2(PAINEL.position.x + 170.0, PAINEL.position.y + 150.0, PAINEL.size.x - 340.0, 330.0)
	c.draw_rect(r, Color(0.03, 0.05, 0.07, 0.98))
	c.draw_rect(r, VERMELHO if estourou else GOLD, false, 3.0)
	var bonus := Riscos.bonus_cpu(acertou, cartas.size())
	txt(c, "berylium_27", Vector2(r.position.x, r.position.y + 52.0), "O PRAZO ESTOUROU!" if estourou else "QUADRO FECHADO", VERMELHO if estourou else GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(c, "berylium_48", Vector2(r.position.x, r.position.y + 124.0), "%d de %d certos" % [acertou, cartas.size()], VERDE if bonus > 0 else VERMELHO, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var frase := "Sem bônus: risco comunicado vira plano, risco escondido vira crise."
	if bonus == 1:
		frase = "Bônus: seu adversário começa 1 nível mais fraco."
	elif bonus >= 2:
		frase = "Bônus: seu adversário começa %d níveis mais fraco." % bonus
	txt(c, "dosis_18", Vector2(r.position.x, r.position.y + 170.0), frase, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(c, "dosis_18", Vector2(r.position.x, r.position.y + 204.0), "Prazo combinado é prazo cumprido. Se vai atrasar, avise antes.", TEAL, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var w := tecla(c, Vector2(r.get_center().x - 70.0, r.end.y - 44.0), "E")
	txt(c, "adys_12", Vector2(r.get_center().x - 70.0 + w + 8.0, r.end.y - 26.0), "continuar", Color(0.8, 0.9, 0.9))
