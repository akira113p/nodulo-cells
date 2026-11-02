extends "res://scripts/andares/andares_tela.gd"
## O elevador por cima do jogo (criado pelo sistema.gd; nenhum gancho no resto):
##  - viagem em três fases (arrancada, cruzeiro e freada): no meio dela o poço do elevador cobre a tela e passa em paralaxe (vigas, painéis,
##    cabos, trilhos com brilho, e a porta de cada andar com a plaquinha dele, uma por andar que o estagiário cruza), com a cabine
##    tremendo e o estagiário dentro; por cima, linhas de velocidade na cor do universo de destino, faíscas nos trilhos (mais na freada),
##    clarão a cada andar (no máximo 2 por segundo), vinheta, visor neon com o andar e uma onda de luz na chegada. A troca de sala
##    acontece escondida pelo poço. A câmera do jogo treme na arrancada, a cada andar, na freada e na chegada (`dc_fx.shake`), e o som
##    (elevador_som.gd) acompanha;
##  - planta: com o painel aberto, em vez da lista, um corte do prédio com os andares empilhados, a cabine que desliza até o andar
##    escolhido, a célula de cada universo e o que falta para liberar. As teclas continuam sendo as do dc_elevator (W/S/E/Esc).
## As contas (`linhas`, `pode_piscar`, `pode_batida`, `y_do_andar`, `fase_da_viagem`, `velocidade`, `opacidade_poco`, `andares_na_tela`) são
## puras e testadas. "Reduzir efeitos" corta os clarões, as faíscas e o brownout e deixa o tremor em 30%.

const Celulas := preload("res://scripts/andares/celulas_logica.gd")
const Som := preload("res://scripts/sistema/elevador_som.gd")
const DcAssets := preload("res://scripts/world/dc_assets.gd")
const Grade := preload("res://assets/shaders/grade_tritone.gdshader")
const FORCA_GRADE := 0.6  # quanto a viagem é repintada pela paleta violeta, magenta e ciano (a planta do menu não)
const INTERVALO_CLARAO := 0.5
const INTERVALO_BATIDA := 0.25
const ESPACO := 520.0  # px entre as portas de andar que passam no poço
const CABINE := Rect2(530, 250, 220, 320)
const ESCALA_ARTE := 2.1  # a arte do elevador do jogo (a mesma do dc_world) ampliada
const EL_DISPLAY := Rect2(42, 5, 42, 15)  # o visor dentro da arte do elevador

var game: Node = null
var _cab_y := -1.0
var _elevador_clarao := 0.0
var _ultimo_clarao := -9.0
var _andar_antes := 99
var _tempo := 0.0
var _faiscas: Array = []
var _brasas: Array = []
var som: Node = null
var _grade: ShaderMaterial = null
var _estado_antes := ""
var _ding_antes := 0.0
var _viagem_t := 0.0
var _ultima_batida := -9.0
var _freou := false


func _ready() -> void:
	super._ready()
	layer = 26
	escurecer = false
	som = Som.new()
	add_child(som)
	_grade = ShaderMaterial.new()
	_grade.shader = Grade
	_c.material = _grade


## Linhas de velocidade: `n` riscos que correm na vertical (`direcao` +1 desce na tela, -1 sobe). Os do meio da tela ficam mais fracos.
static func linhas(tempo: float, velocidade: float, direcao: float, n: int, vp: Vector2) -> Array:
	var saida: Array = []
	velocidade = clampf(velocidade, 0.0, 1.0)
	for i in n:
		var h := fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)
		var h2 := fposmod(sin(float(i) * 78.233) * 24634.6345, 1.0)
		var x := h * vp.x
		var comprimento := (30.0 + 240.0 * h2) * velocidade
		var y := fposmod(h2 * vp.y + direcao * tempo * (700.0 + 1900.0 * velocidade) * (0.6 + 0.8 * h), vp.y + comprimento) - comprimento
		var borda := clampf(absf(x - vp.x * 0.5) / (vp.x * 0.5), 0.0, 1.0)
		saida.append({"x": x, "y": y, "comprimento": comprimento, "alfa": (0.08 + 0.3 * velocidade) * (0.35 + 0.65 * borda)})
	return saida


## Um clarão novo só quando o andar do visor mudou e passou ao menos INTERVALO_CLARAO desde o último (limite de flashes).
static func pode_piscar(andar_antes: int, andar_agora: int, desde_o_ultimo: float) -> bool:
	return andar_antes != andar_agora and desde_o_ultimo >= INTERVALO_CLARAO


## Y do centro da linha `i` (0 = topo) de `n` linhas empilhadas na área `area`.
static func y_do_andar(i: int, n: int, area: Rect2) -> float:
	return area.position.y + (float(i) + 0.5) * area.size.y / float(maxi(n, 1))


## Uma batida de metal nova só quando o andar do visor mudou e passou ao menos INTERVALO_BATIDA desde a última.
static func pode_batida(andar_antes: int, andar_agora: int, desde_a_ultima: float) -> bool:
	return andar_antes != andar_agora and desde_a_ultima >= INTERVALO_BATIDA


## A fase da viagem em `p` (0 a 1, o travel_progress do elevador): arrancada, cruzeiro ou freada.
static func fase_da_viagem(p: float) -> String:
	if p < 0.14:
		return "arrancada"
	return "freada" if p > 0.82 else "cruzeiro"


## A velocidade normalizada em `p`: 0 parado nas pontas, 1 no meio da viagem (a derivada da curva que o visor usa para contar os andares).
static func velocidade(p: float) -> float:
	var x := clampf((p - 0.1) / 0.8, 0.0, 1.0)
	return 4.0 * x * (1.0 - x)


## Quanto o poço cobre a tela em `p`: aparece entre 6% e 16% da viagem e some entre 84% e 94%, então a troca de sala (em 50%) fica escondida.
static func opacidade_poco(p: float) -> float:
	return smoothstep(0.06, 0.16, p) * (1.0 - smoothstep(0.84, 0.94, p))


## O andar (fracionário) em que a cabine está em `p`, indo de `de` até `ate` (a mesma curva do visor).
static func posicao_andar(de: int, ate: int, p: float) -> float:
	return lerpf(float(de), float(ate), smoothstep(0.1, 0.9, p))


## As portas de andar visíveis agora: {andar, y, no_trajeto}. Subir faz as portas descerem na tela (o andar de cima aparece no alto).
static func andares_na_tela(de: int, ate: int, p: float, altura: float) -> Array:
	var pos := posicao_andar(de, ate, p)
	var saida: Array = []
	for a in range(mini(de, ate) - 2, maxi(de, ate) + 3):
		var y := altura * 0.5 + (pos - float(a)) * ESPACO
		if y > -ESPACO * 0.5 and y < altura + ESPACO * 0.5:
			saida.append({"andar": a, "y": y, "no_trajeto": a >= mini(de, ate) and a <= maxi(de, ate)})
	return saida


static func rotulo(andar: int) -> String:
	return "T" if andar == 0 else ("S" if andar < 0 else "%d" % andar)


func _reduzido() -> bool:
	var s = game.get("sistema") if game != null else null
	return s != null and bool(s.opcoes.get("reduzir_efeitos", false))


func _cor_do_destino() -> Color:
	var el = game.dc_elevator
	var lista := Celulas.lista()
	var idx := int(el.get("_target")) if el.get("_target") != null else -1
	if idx >= 0 and idx < lista.size():
		return Color.html(String(lista[idx]["cor"]))
	return GOLD


func _atualizar(delta: float) -> void:
	_tempo += delta
	_elevador_clarao = maxf(0.0, _elevador_clarao - delta * 4.0)
	var el = game.dc_elevator if game != null else null
	if el == null:
		return
	var reduzido := _reduzido()
	var forca_cam := 0.3 if reduzido else 1.0
	var viajando: bool = el.is_traveling()
	var p: float = el.travel_progress() if viajando else 0.0
	if viajando:
		_viagem_t += delta
		var f: int = el.display_floor()
		if pode_piscar(_andar_antes, f, _tempo - _ultimo_clarao) and not reduzido:
			_elevador_clarao = 1.0
			_ultimo_clarao = _tempo
		if pode_batida(_andar_antes, f, _tempo - _ultima_batida) and _andar_antes != 99:
			_ultima_batida = _tempo
			som.tocar("clank", -6.0 - (3.0 if reduzido else 0.0))
			som.tocar("whoosh", -7.0 - (3.0 if reduzido else 0.0))
			_tremer(1.2 * forca_cam, 0.12)
		_andar_antes = f
		var v := velocidade(p)
		var freada := smoothstep(0.82, 1.0, p)
		for k in range(int((8.0 * v + 14.0 * freada) * delta * 60.0 / 6.0)):
			if _faiscas.size() < 60 and not reduzido:
				var lado := -1.0 if randf() < 0.5 else 1.0
				_faiscas.append({"p": Vector2(CABINE.get_center().x + lado * (CABINE.size.x * 0.5 + 14.0), randf() * 720.0), "v": Vector2(lado * randf_range(40.0, 260.0), randf_range(-200.0, 120.0)), "t": randf_range(0.25, 0.6)})
		if p > 0.82 and not _freou:
			_freou = true
			som.tocar("freio", -6.0 - (3.0 if reduzido else 0.0))
		som.zumbido(v, reduzido)
	else:
		_andar_antes = 99
		_viagem_t = 0.0
		_freou = false
		som.zumbido(0.0, reduzido)
	# a arrancada (sai da porta fechando e entra na subida) e a chegada (o sino) sacodem a câmera e tocam o seu som
	if String(el.state) == "rise_out" and _estado_antes != "rise_out":
		som.tocar("tranco", 0.0 - (3.0 if reduzido else 0.0))
		_tremer(9.0 * forca_cam, 0.45)
	_estado_antes = String(el.state)
	if float(el.ding) > 0.95 and _ding_antes <= 0.95:
		som.tocar("acorde", -3.0 - (3.0 if reduzido else 0.0))
		som.tocar("clunk", -2.0 - (3.0 if reduzido else 0.0))
		_tremer(7.0 * forca_cam, 0.35)
	_ding_antes = float(el.ding)
	if viajando and not reduzido and opacidade_poco(p) > 0.05:
		for k in range(int(24.0 * delta + randf())):
			if _brasas.size() < 50:
				_brasas.append({"p": Vector2(randf_range(80.0, 1200.0), VP.y + 10.0), "v": Vector2(randf_range(-20.0, 20.0), -randf_range(60.0, 200.0)), "t": randf_range(1.5, 3.0), "vida": 3.0})
	for b in _brasas:
		b["p"] += b["v"] * delta
		b["t"] -= delta
	_brasas = _brasas.filter(func(b): return float(b["t"]) > 0.0)
	for s in _faiscas:
		s["v"] += Vector2(0.0, 900.0) * delta
		s["p"] += s["v"] * delta
		s["t"] -= delta
	_faiscas = _faiscas.filter(func(s): return float(s["t"]) > 0.0)
	if el.menu_open:
		var lista: Array = el.floors()
		var alvo := y_do_andar(int(el.selected), lista.size(), PLANTA)
		_cab_y = alvo if _cab_y < 0.0 else lerpf(_cab_y, alvo, clampf(delta * 12.0, 0.0, 1.0))
	else:
		_cab_y = -1.0


## Sacode a câmera do jogo (o mesmo tremor que o resto do jogo usa).
func _tremer(quanto: float, duracao: float) -> void:
	var fx = game.get("dc_fx")
	if fx != null and fx.has_method("shake"):
		fx.shake(quanto, duracao)


const PLANTA := Rect2(190, 96, 520, 476)


func _desenhar_tela(c: CanvasItem) -> void:
	var el = game.dc_elevator if game != null else null
	if el == null:
		return
	if _grade != null:
		_grade.set_shader_parameter("forca", 0.0 if el.menu_open else FORCA_GRADE)
	if el.menu_open:
		_planta(c, el)
	elif el.is_traveling():
		_viagem(c, el)
	elif float(el.ding) > 0.0:
		_chegada(c, float(el.ding))


# --- viagem -------------------------------------------------------------------------------------------

func _viagem(c: CanvasItem, el: Node) -> void:
	var p: float = el.travel_progress()
	var v := velocidade(p)
	var forca := 0.5 if _reduzido() else 1.0
	var cor := _cor_do_destino()
	var desce := 1.0 if el.to_floor > el.from_floor else -1.0  # subir faz o poço descer na tela
	var op := opacidade_poco(p)
	if op > 0.0:
		_poco(c, el, p, v, cor, op)
	for l in linhas(_tempo, v, desce, 46, VP):
		var a := float(l["alfa"]) * forca
		c.draw_line(Vector2(l["x"], l["y"]), Vector2(l["x"], float(l["y"]) + float(l["comprimento"])), Color(cor.lerp(Color.WHITE, 0.5), a), 3.0)
	# vinheta que aperta com a velocidade
	var barra := 70.0 * v * forca
	c.draw_rect(Rect2(0, 0, VP.x, barra), Color(0, 0, 0, 0.35))
	c.draw_rect(Rect2(0, VP.y - barra, VP.x, barra), Color(0, 0, 0, 0.35))
	c.draw_rect(Rect2(0, 0, VP.x, VP.y), Color(cor, 0.05 * v * forca))
	if not _reduzido():
		for s in _faiscas:
			var q := clampf(float(s["t"]) / 0.4, 0.0, 1.0)
			c.draw_line(s["p"], s["p"] - (s["v"] as Vector2) * 0.03, Color(1.0, 0.8, 0.4, q), 2.0)
		if _elevador_clarao > 0.0:
			var y := VP.y * 0.5 + desce * (1.0 - _elevador_clarao) * 160.0
			c.draw_rect(Rect2(0, y - 40.0, VP.x, 80.0), Color(1.0, 0.95, 0.8, 0.16 * _elevador_clarao))
	# visor neon: seta e andar, em brilho
	var f: int = el.display_floor()
	var seta := "▲" if el.to_floor > el.from_floor else "▼"
	var pos := Vector2(VP.x - 300.0, 104.0)
	for k in 3:
		txt(c, "berylium_48", pos, "%s %s" % [seta, rotulo(f)], Color(cor, 0.08 * float(3 - k)), HORIZONTAL_ALIGNMENT_RIGHT, 220.0 + float(k) * 4.0)
	txt(c, "berylium_48", pos, "%s %s" % [seta, rotulo(f)], cor.lerp(Color.WHITE, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, 220.0)


## O poço: fundo escuro com painéis, vigas e treliças em paralaxe, tiras de luz correndo, cabos, o contrapeso descendo ao contrário, a porta de
## cada andar que passa (com um halo na cor do universo de destino), brasas subindo e a cabine no meio, com a arte do elevador do jogo.
func _poco(c: CanvasItem, el: Node, p: float, v: float, cor: Color, op: float) -> void:
	var pos := posicao_andar(el.from_floor, el.to_floor, p)
	var rolagem := pos * ESPACO
	var reduzido := _reduzido()
	var brilho := cor.lerp(Color.WHITE, 0.5)
	c.draw_rect(Rect2(Vector2.ZERO, VP), Color(0.025, 0.035, 0.05, op))
	c.draw_rect(Rect2(Vector2(CABINE.get_center().x - 260.0, 0.0), Vector2(520.0, VP.y)), Color(cor, 0.05 * op))
	for gx in range(0, 1280, 160):  # costuras verticais da parede
		c.draw_line(Vector2(gx, 0), Vector2(gx, VP.y), Color(TEAL, 0.05 * op), 1.0)
	for k in 6:  # costuras horizontais (camada de trás, anda a metade)
		var y := fposmod(rolagem * 0.5 + float(k) * 240.0, VP.y + 240.0) - 120.0
		c.draw_line(Vector2(0, y), Vector2(VP.x, y), Color(0.4, 0.5, 0.6, 0.08 * op), 2.0)
	for k in 5:  # vigas (camada do meio, anda 80%)
		var y := fposmod(rolagem * 0.8 + float(k) * 360.0, VP.y + 360.0) - 180.0
		c.draw_rect(Rect2(0, y, VP.x, 16.0), Color(0.07, 0.08, 0.11, op))
		c.draw_line(Vector2(0, y), Vector2(VP.x, y), Color(0.35, 0.45, 0.55, 0.35 * op), 2.0)
	for x0 in [20.0, VP.x - 120.0]:  # treliças com contraventamento em X nas duas paredes (anda 80%)
		for k in 5:
			var y := fposmod(rolagem * 0.8 + float(k) * 260.0, VP.y + 260.0) - 260.0
			var r := Rect2(x0, y, 100.0, 240.0)
			var aco := Color(0.38, 0.48, 0.58, 0.22 * op)
			c.draw_rect(r, aco, false, 4.0)
			c.draw_line(r.position, r.end, aco, 3.0)
			c.draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), aco, 3.0)
	for k in 9:  # tiras de luz que correm na parede da esquerda (anda 140%), mais fortes com a velocidade
		var y := fposmod(rolagem * 1.4 + float(k) * 100.0, VP.y + 100.0) - 100.0
		c.draw_rect(Rect2(130.0, y - 5.0, 50.0, 10.0), Color(cor, (0.05 + 0.1 * v) * op))
		c.draw_rect(Rect2(130.0, y - 1.5, 50.0, 3.0), Color(brilho, (0.25 + 0.55 * v) * op))
	var cw := fposmod(rolagem * 2.0 + 100.0, VP.y + 500.0) - 250.0  # o contrapeso desce quando a cabine sobe (anda o dobro)
	c.draw_line(Vector2(1130.0, 0.0), Vector2(1130.0, VP.y), Color(0.22, 0.24, 0.3, op), 2.0)
	c.draw_rect(Rect2(1105.0, cw, 50.0, 230.0), Color(0.12, 0.13, 0.16, op))
	for k in 10:
		c.draw_line(Vector2(1105.0, cw + 8.0 + float(k) * 22.0), Vector2(1155.0, cw + 8.0 + float(k) * 22.0), Color(0.3, 0.34, 0.4, 0.6 * op), 2.0)
	c.draw_rect(Rect2(1105.0, cw, 50.0, 230.0), Color(0.45, 0.5, 0.58, 0.5 * op), false, 2.0)
	for a in andares_na_tela(el.from_floor, el.to_floor, p, VP.y):  # as portas dos andares, na velocidade real
		var y: float = a["y"]
		var no: bool = a["no_trajeto"]
		for lado in [-1.0, 1.0]:
			var r := Rect2(CABINE.get_center().x + lado * 380.0 - 75.0, y - 130.0, 150.0, 260.0)
			if no:  # halo na cor do universo, mais forte quando a porta passa pelo meio da tela
				c.draw_rect(r.grow(14.0), Color(cor, 0.14 * op * clampf(1.2 - absf(y - VP.y * 0.5) / 400.0, 0.0, 1.0)))
			c.draw_rect(r, Color(0.08, 0.09, 0.12, op))
			c.draw_rect(r, Color(0.3, 0.35, 0.42, op), false, 4.0)
			c.draw_line(Vector2(r.get_center().x, r.position.y + 6.0), Vector2(r.get_center().x, r.end.y - 4.0), Color(0, 0, 0, 0.6 * op), 3.0)
			var placa := Rect2(r.get_center().x - 26.0, r.position.y - 38.0, 52.0, 30.0)
			c.draw_rect(placa, Color(0.05, 0.06, 0.08, op))
			c.draw_rect(placa, Color(cor if no else Color(0.4, 0.4, 0.45), (0.9 if no else 0.4) * op), false, 2.0)
			if no:
				txt(c, "adys_18", Vector2(placa.position.x, placa.end.y - 8.0), rotulo(int(a["andar"])), Color(brilho, op), HORIZONTAL_ALIGNMENT_CENTER, placa.size.x)
	if not reduzido:  # brasas subindo
		for b in _brasas:
			var q := clampf(float(b["t"]) / 1.2, 0.0, 1.0) * op
			c.draw_rect(Rect2((b["p"] as Vector2).round(), Vector2(3, 3)), Color(1.0, 0.62, 0.2, 0.8 * q))
	var amp := 2.2 * (0.3 if reduzido else 1.0) * ((1.0 - smoothstep(0.0, 0.14, p)) + 0.3 + smoothstep(0.8, 0.92, p) * (1.0 - smoothstep(0.94, 1.0, p)))
	var sh := Vector2(roundf(sin(_tempo * 61.0) * amp), roundf(sin(_tempo * 47.0 + 1.3) * amp))
	_cabine(c, el, v, cor, op, sh)


## A cabine: a arte do elevador do jogo (a mesma do dc_world, ampliada) com a luz que cai um instante na arrancada, o visor com a seta e o
## andar, cabos em cima e trilhos com brilho nos lados. Sem a textura (modo sem janela) desenha só um retângulo.
func _cabine(c: CanvasItem, el: Node, v: float, cor: Color, op: float, sh: Vector2) -> void:
	var tex: Texture2D = DcAssets.tex("catalog", "elevator", true)
	var e: Dictionary = DcAssets.entry("catalog", "elevator")
	var tam := Vector2(float(e.get("w", 122)), float(e.get("h", 160))) * ESCALA_ARTE
	var r := Rect2(CABINE.get_center() - Vector2(tam.x * 0.5, tam.y * 0.5 - 20.0) + sh, tam)
	var lum := 1.0 - (0.0 if _reduzido() else 0.5 * exp(-_viagem_t * 7.0))  # a luz cai um instante na arrancada
	for k in 3:
		var x := r.get_center().x + (float(k) - 1.0) * 36.0
		c.draw_line(Vector2(x, 0), Vector2(x, r.position.y), Color(0.22, 0.24, 0.3, op), 3.0)
	for lado in [-1.0, 1.0]:  # trilhos com o brilho que corre
		var x: float = r.get_center().x + float(lado) * (r.size.x * 0.5 + 14.0)
		c.draw_line(Vector2(x, 0), Vector2(x, VP.y), Color(0.35, 0.4, 0.48, op), 3.0)
		for k in 14:
			var y := fposmod(_tempo * (300.0 + 900.0 * v) + float(k) * 60.0, 840.0) - 60.0
			c.draw_line(Vector2(x, y), Vector2(x, y + 22.0), Color(cor.lerp(Color.WHITE, 0.5), (0.15 + 0.55 * v) * op), 3.0)
	for k in 4:  # brilho morno em volta da cabine
		c.draw_rect(r.grow(8.0 + float(k) * 10.0), Color(1.0, 0.8, 0.5, 0.04 * op * lum))
	c.draw_rect(r.grow(6.0), Color(0.05, 0.05, 0.07, op))
	if tex != null:
		c.draw_texture_rect(tex, r, false, Color(lum, lum, lum, op))
	else:
		c.draw_rect(r, Color(0.42, 0.33, 0.22, op * lum))
	var sr := Rect2(r.position + EL_DISPLAY.position * ESCALA_ARTE, EL_DISPLAY.size * ESCALA_ARTE)
	c.draw_rect(sr, Color(0.07, 0.02, 0.02, op))
	var seta := "▲" if el.to_floor > el.from_floor else "▼"
	txt(c, "adys_18", Vector2(sr.position.x, sr.end.y - 6.0), "%s %s" % [seta, rotulo(el.display_floor())], Color(1.0, 0.5, 0.2, op), HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)


func _chegada(c: CanvasItem, ding: float) -> void:
	var cor := _cor_do_destino()
	var f := 1.0 - ding
	for k in 3:
		c.draw_arc(VP * 0.5, 80.0 + 520.0 * f + float(k) * 24.0, 0.0, TAU, 64, Color(cor, 0.3 * ding), 4.0)
	if not _reduzido():
		c.draw_rect(Rect2(VP.x * 0.5 - 150.0, 0, 300.0, VP.y), Color(1.0, 0.95, 0.8, 0.07 * ding))


# --- planta -------------------------------------------------------------------------------------------

func _planta(c: CanvasItem, el: Node) -> void:
	var lista: Array = el.floors()
	var salas: Array = game.config.get("salas", [])
	var celulas := Celulas.lista()
	c.draw_rect(Rect2(Vector2.ZERO, VP), Color(0.02, 0.05, 0.09, 1.0))
	for gx in range(0, 1280, 40):
		c.draw_line(Vector2(gx, 0), Vector2(gx, 720), Color(TEAL, 0.05), 1.0)
	for gy in range(0, 720, 40):
		c.draw_line(Vector2(0, gy), Vector2(1280, gy), Color(TEAL, 0.05), 1.0)
	txt(c, "berylium_27", Vector2(0, 62.0), "PLANTA DO PRÉDIO", GOLD, HORIZONTAL_ALIGNMENT_CENTER, VP.x)
	var n := lista.size()
	var rh := PLANTA.size.y / float(n)
	# poço e cabine
	var poco := Rect2(PLANTA.position.x - 64.0, PLANTA.position.y, 44.0, PLANTA.size.y)
	c.draw_rect(poco, Color(0.04, 0.07, 0.11))
	c.draw_rect(poco, Color(TEAL, 0.5), false, 2.0)
	for dx in [14.0, 30.0]:
		c.draw_line(Vector2(poco.position.x + dx, poco.position.y), Vector2(poco.position.x + dx, poco.end.y), Color(0.4, 0.45, 0.55), 1.0)
	for i in n:
		var idx: int = lista[i]
		var room: Dictionary = salas[idx]
		var r := Rect2(PLANTA.position.x, PLANTA.position.y + float(i) * rh + 3.0, PLANTA.size.x, rh - 6.0)
		var aqui: bool = idx == game.current_room_idx
		var falta: String = el.blocking_mission(idx)
		var cor := Color.html(String(celulas[mini(idx, celulas.size() - 1)]["cor"])) if not celulas.is_empty() else GOLD
		var fundo := Color(0.05, 0.1, 0.16, 0.95) if falta == "" else Color(0.07, 0.07, 0.09, 0.95)
		c.draw_rect(r, fundo)
		if falta != "":  # andar bloqueado: listras finas
			var yy := r.position.y + 4.0
			while yy < r.end.y:
				c.draw_line(Vector2(r.position.x, yy), Vector2(r.end.x, yy), Color(1, 1, 1, 0.04), 1.0)
				yy += 6.0
		c.draw_rect(Rect2(r.position, Vector2(6.0, r.size.y)), cor if falta == "" else Color(cor, 0.25))
		var f := int(room.get("andar", idx))
		var etiqueta := "T" if f == 0 else ("S" if f < 0 else "%d" % f)
		txt(c, "berylium_27", Vector2(r.position.x + 20.0, r.position.y + r.size.y * 0.5 + 10.0), etiqueta, GOLD if falta == "" else Color(0.5, 0.5, 0.55))
		txt(c, "adys_18", Vector2(r.position.x + 70.0, r.position.y + r.size.y * 0.5 - 2.0), String(room.get("nome", "")), Color.WHITE if falta == "" else Color(0.55, 0.55, 0.6))
		txt(c, "adys_12", Vector2(r.position.x + 70.0, r.position.y + r.size.y * 0.5 + 16.0), String(room.get("andar_nome", "")).to_upper(), Color(TEAL, 0.8) if falta == "" else Color(0.45, 0.45, 0.5))
		var concluida: bool = el.mission_done(String(celulas[mini(idx, celulas.size() - 1)]["missao"])) if not celulas.is_empty() else false
		var cc := Vector2(r.end.x - 34.0, r.position.y + r.size.y * 0.5)
		if concluida:
			c.draw_circle(cc, 11.0, cor)
		c.draw_arc(cc, 11.0, 0.0, TAU, 24, Color(cor, 0.9 if falta == "" else 0.3), 2.0)
		if aqui:
			txt(c, "adys_12", Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5.0), "VOCÊ ESTÁ AQUI", TEAL, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 66.0)
		elif falta != "":
			txt(c, "adys_12", Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5.0), "BLOQUEADO", Color(1.0, 0.45, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 66.0)
		if i == int(el.selected):
			var pulso := 0.6 + 0.4 * sin(_tempo * 6.0)
			c.draw_rect(r.grow(3.0), Color(GOLD, 0.25 * pulso), false, 6.0)
			c.draw_rect(r.grow(1.0), GOLD, false, 2.0)
	# a cabine desliza até o andar escolhido
	if _cab_y >= 0.0:
		var cab := Rect2(poco.position.x + 5.0, _cab_y - (rh - 14.0) * 0.5, poco.size.x - 10.0, rh - 14.0)
		c.draw_rect(cab, Color(0.85, 0.75, 0.45))
		c.draw_rect(cab, Color(1.0, 0.95, 0.75), false, 2.0)
		c.draw_rect(Rect2(cab.position.x + 4.0, cab.position.y + 6.0, cab.size.x - 8.0, cab.size.y - 12.0), Color(0.1, 0.12, 0.16))
	# detalhe do andar escolhido
	var sel: int = lista[clampi(int(el.selected), 0, n - 1)]
	var sr: Dictionary = salas[sel]
	var falta2: String = el.blocking_mission(sel)
	var d := Rect2(760, 120, 360, 380)
	caixa(c, "box_collector", d, 10, Color(1, 1, 1, 0.97))
	txt(c, "berylium_27", Vector2(d.position.x, d.position.y + 56.0), String(sr.get("nome", "")), GOLD, HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
	if not celulas.is_empty():
		var u: Dictionary = celulas[mini(sel, celulas.size() - 1)]
		txt(c, "adys_18", Vector2(d.position.x, d.position.y + 100.0), "Universo: %s" % String(u["nome"]), Color.html(String(u["cor"])), HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
	txt(c, "adys_12", Vector2(d.position.x, d.position.y + 128.0), "FASE %d  •  %s" % [int(sr.get("fase", 1)), String(sr.get("andar_nome", "")).to_upper()], TEAL, HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
	if sel == game.current_room_idx:
		txt(c, "dosis_18", Vector2(d.position.x, d.position.y + 220.0), "Você está neste andar.", Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
	elif falta2 != "":
		txt(c, "dosis_18", Vector2(d.position.x, d.position.y + 200.0), "Bloqueado. Falta concluir:", Color(1.0, 0.55, 0.5), HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
		paragrafo(c, "adys_18", Vector2(d.position.x + 30.0, d.position.y + 232.0), el.mission_title(falta2), d.size.x - 60.0, Color(1.0, 0.8, 0.7))
	else:
		txt(c, "dosis_18", Vector2(d.position.x, d.position.y + 220.0), "Liberado. Aperte E para ir.", VERDE, HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
	var fy := PLANTA.end.y + 50.0
	var x2 := PLANTA.position.x + 120.0
	for par in [["W", "subir"], ["S", "descer"], ["E", "ir"], ["Esc", "sair"]]:
		x2 += tecla(c, Vector2(x2, fy), par[0]) + 6.0
		txt(c, "adys_12", Vector2(x2, fy + 17.0), par[1], Color(0.85, 0.9, 0.9))
		x2 += largura("adys_12", par[1]) + 26.0
