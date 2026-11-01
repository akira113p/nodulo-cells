extends "res://scripts/andares/andares_tela.gd"
## O tutorial jogável do primeiro dia: quatro pedidos curtos no pé da tela, um de cada vez (correr, pulo duplo, rolar, conversar), que
## passam sozinhos quando o estagiário faz o que foi pedido. Não trava nada, some enquanto algo importante está aberto (diálogo,
## desafio, cena) e Tab o pula. Aparece uma vez (opção tutorial_visto). O progresso é lógica pura (`somar`, `completo`).

const PASSOS := [
	{"id": "correr", "titulo": "Correr", "dica": "Segure", "teclas": ["A", "D"], "pad": ["Analógico"], "meta": 0.8},
	{"id": "pular", "titulo": "Pulo duplo", "dica": "Aperte duas vezes", "teclas": ["Espaço"], "pad": ["A"], "meta": 2.0},
	{"id": "rolar", "titulo": "Rolar", "dica": "Aperte", "teclas": ["Shift"], "pad": ["B"], "meta": 1.0},
	{"id": "falar", "titulo": "Conversar", "dica": "Chegue perto de alguém e aperte", "teclas": ["E"], "pad": ["X"], "meta": 1.0},
]
const FIM_SEGUNDOS := 2.2
const FLASH_SEGUNDOS := 0.7
const PAINEL := Rect2(300, 76, 680, 92)  # no alto da tela: o pé dela é dos avisos (toasts) e dos diálogos

var game: Node = null
var passo := 0
var acum := 0.0
var _flash := 0.0
var _fim := -1.0  # >= 0: a mensagem final está na tela
var _alfa := 0.0
var _antes := {}


func _ready() -> void:
	super._ready()
	layer = 35
	escurecer = false
	process_mode = Node.PROCESS_MODE_PAUSABLE  # o Sistema (que o cria) roda sempre; o tutorial para junto com a pausa


## O progresso do passo depois deste quadro. `entrada`: o que o jogador fez ("correr": segurando; "pular", "rolar", "falar": apertou agora).
static func somar(p: Dictionary, atual: float, entrada: Dictionary, dt: float) -> float:
	var id := String(p["id"])
	if not bool(entrada.get(id, false)):
		return atual
	return atual + (dt if id == "correr" else 1.0)


static func completo(p: Dictionary, atual: float) -> bool:
	return atual >= float(p["meta"])


func terminado() -> bool:
	return passo >= PASSOS.size()


## Avança com o que o jogador fez neste quadro. Durante o "muito bem" entre passos a entrada é ignorada.
func alimentar(entrada: Dictionary, dt: float) -> void:
	if _fim >= 0.0:
		_fim += dt
		if _fim >= FIM_SEGUNDOS:
			terminou.emit({"pulou": false})
			queue_free()
		return
	if _flash > 0.0:
		_flash -= dt
		return
	acum = somar(PASSOS[passo], acum, entrada, dt)
	if completo(PASSOS[passo], acum):
		passo += 1
		acum = 0.0
		_flash = FLASH_SEGUNDOS
		if terminado():
			_fim = 0.0
			_flash = 0.0


func pular() -> void:
	terminou.emit({"pulou": true})
	queue_free()


func _livre() -> bool:
	return game == null or not (game.is_player_control_frozen() or game.dialogue_active or game.quiz_active or game.title_screen != null)


func _borda(chave: String, agora: bool) -> bool:
	var subiu := agora and not bool(_antes.get(chave, false))
	_antes[chave] = agora
	return subiu


func _atualizar(delta: float) -> void:
	var livre := _livre()
	_alfa = move_toward(_alfa, 1.0 if livre else 0.0, delta * 4.0)
	if not livre:
		# abrir um diálogo é conversar: vale para o último passo
		if game != null and game.dialogue_active and not terminado() and String(PASSOS[passo]["id"]) == "falar":
			alimentar({"falar": true}, delta)
		return
	alimentar({
		"correr": Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT),
		"pular": Input.is_action_just_pressed("ui_accept"),
		"rolar": _borda("rolar", Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_K)),
		"falar": _borda("falar", Input.is_key_pressed(KEY_E)),
	}, delta)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		pular()


func _desenhar_tela(c: CanvasItem) -> void:
	if _alfa <= 0.01:
		return
	var a := _alfa
	var r := PAINEL
	caixa(c, "box_collector", r, 10, Color(1, 1, 1, 0.95 * a))
	if _fim >= 0.0:
		txt(c, "berylium_27", Vector2(r.position.x, r.position.y + 56.0), "Pronto! Boa sorte no primeiro dia.", Color(GOLD, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	var feito := _flash > 0.0
	var p: Dictionary = PASSOS[maxi(passo - 1, 0) if feito else passo]
	txt(c, "adys_12", Vector2(r.position.x + 22.0, r.position.y + 26.0), "%d / %d" % [(passo if feito else passo + 1), PASSOS.size()], Color(0.7, 0.78, 0.8, a))
	txt(c, "berylium_27", Vector2(r.position.x + 22.0, r.position.y + 58.0), String(p["titulo"]), Color(VERDE, a) if feito else Color(GOLD, a))
	if feito:
		txt(c, "dosis_18", Vector2(r.position.x + 260.0, r.position.y + 54.0), "Muito bem!", Color(VERDE, a))
	else:
		var x := r.position.x + 260.0
		txt(c, "dosis_18", Vector2(x, r.position.y + 50.0), String(p["dica"]), Color(0.9, 0.93, 0.95, a))
		x += largura("dosis_18", String(p["dica"])) + 14.0
		var com_controle := not Input.get_connected_joypads().is_empty()
		for k in (p["pad"] if com_controle else p["teclas"]):
			x += tecla(c, Vector2(x, r.position.y + 30.0), String(k), a) + 6.0
		var barra := Rect2(r.position.x + 260.0, r.end.y - 22.0, 330.0, 6.0)
		c.draw_rect(barra, Color(0.02, 0.03, 0.03, 0.8 * a))
		c.draw_rect(Rect2(barra.position, Vector2(barra.size.x * clampf(acum / float(p["meta"]), 0.0, 1.0), barra.size.y)), Color(TEAL, a))
	txt(c, "adys_12", Vector2(r.position.x, r.end.y - 8.0), "Tab pula o tutorial", Color(0.6, 0.66, 0.7, 0.8 * a), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 22.0)
