extends CanvasLayer
## Troca de gênero com a assinatura de cada universo (por cima de tudo, ≤ 0,8 s, sem tela cheia piscando):
##   "crt"   — a luta do SSF2: a tela se fecha num risco e num ponto, como uma TV de tubo desligando, e o narrador diz "Ready?";
##   "ficha" — o fliperama: uma ficha cai, brilha e some;
##   "azul"  — o notebook: um véu azul do Windows com o círculo de carregamento.
## A geometria do CRT é pura (`area_crt`) e testada; o resto é desenho.

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const DURACAO := {"crt": 0.75, "ficha": 0.8, "azul": 0.6}
const PRONTO := "res://assets/rea/ssf2/sons/narrator_ready.ogg"

signal terminou

var estilo := ""
var t := 0.0
var _c: Node2D
var _som: AudioStreamPlayer


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_c = Node2D.new()
	_c.draw.connect(_desenhar)
	add_child(_c)


func tocar(nome: String) -> void:
	estilo = nome
	t = 0.0
	if nome == "crt":
		var s := Arquivos.audio(PRONTO)
		if s != null:
			_som = AudioStreamPlayer.new()
			_som.stream = s
			_som.volume_db = -4.0
			add_child(_som)
			_som.play()


func duracao() -> float:
	return float(DURACAO.get(estilo, 0.5))


func ativa() -> bool:
	return estilo != "" and t < duracao()


## A parte visível da tela no desligar do CRT: primeiro a altura se fecha até um risco, depois a largura até um ponto.
## `p` vai de 0 a 1. Devolve {area: Rect2, brilho: 0..1}.
static func area_crt(p: float, tela: Vector2) -> Dictionary:
	p = clampf(p, 0.0, 1.0)
	var centro := tela * 0.5
	var altura := 3.0
	var largura := tela.x
	if p < 0.55:
		var k := p / 0.55
		altura = lerpf(tela.y, 3.0, 1.0 - pow(1.0 - k, 3.0))
	else:
		altura = 3.0
		var k2 := (p - 0.55) / 0.45
		largura = lerpf(tela.x, 3.0, 1.0 - pow(1.0 - k2, 3.0))
	return {"area": Rect2(centro - Vector2(largura, altura) * 0.5, Vector2(largura, altura)), "brilho": clampf(1.0 - absf(p - 0.6) * 3.0, 0.0, 1.0) if p > 0.45 else 0.0}


func _process(delta: float) -> void:
	if estilo == "":
		return
	t += delta
	_c.queue_redraw()
	if t >= duracao():
		var antes := estilo
		estilo = ""
		_c.queue_redraw()
		if antes != "":
			terminou.emit()


func _desenhar() -> void:
	if estilo == "":
		return
	var tela := Vector2(1280, 720)
	var p := clampf(t / duracao(), 0.0, 1.0)
	match estilo:
		"crt":
			var d := area_crt(p, tela)
			var a: Rect2 = d["area"]
			var preto := Color(0, 0, 0, 1)
			_c.draw_rect(Rect2(0, 0, tela.x, a.position.y), preto)
			_c.draw_rect(Rect2(0, a.end.y, tela.x, tela.y - a.end.y), preto)
			_c.draw_rect(Rect2(0, a.position.y, a.position.x, a.size.y), preto)
			_c.draw_rect(Rect2(a.end.x, a.position.y, tela.x - a.end.x, a.size.y), preto)
			_c.draw_rect(a, Color(0.9, 0.97, 1.0, 0.85))
			if float(d["brilho"]) > 0.0:
				_c.draw_circle(tela * 0.5, 14.0 * float(d["brilho"]) + 3.0, Color(0.8, 0.95, 1.0, 0.5 * float(d["brilho"])))
		"ficha":
			var cai := 1.0 - pow(1.0 - clampf(p / 0.5, 0.0, 1.0), 3.0)
			var pos := Vector2(tela.x * 0.5, lerpf(-40.0, tela.y * 0.5, cai))
			var brilho := clampf(1.0 - absf(p - 0.6) * 4.0, 0.0, 1.0)
			_c.draw_rect(Rect2(0, 0, tela.x, tela.y), Color(0, 0, 0, 0.5 * (1.0 - p)))
			_c.draw_circle(pos, 34.0, Color(1.0, 0.85, 0.3, clampf(1.6 - p * 1.6, 0.0, 1.0)))
			_c.draw_circle(pos, 24.0, Color(0.75, 0.55, 0.1, clampf(1.6 - p * 1.6, 0.0, 1.0)))
			_c.draw_circle(pos, 12.0 + 90.0 * brilho, Color(1.0, 0.9, 0.5, 0.35 * brilho))
		"azul":
			var a2 := sin(PI * p)
			_c.draw_rect(Rect2(0, 0, tela.x, tela.y), Color(0.0, 0.32, 0.65, 0.85 * a2))
			for k in 8:
				var ang := float(k) / 8.0 * TAU + p * 9.0
				_c.draw_circle(tela * 0.5 + Vector2(cos(ang), sin(ang)) * 36.0, 5.0, Color(1, 1, 1, a2 * (0.25 + 0.75 * float(k) / 8.0)))
