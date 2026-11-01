extends Node
## O controle (gamepad) no lugar do teclado. O jogo lê teclas (A/D correm, Espaço pula, E interage, 1/2/3 respondem...), então o
## controle vira teclas, sem mexer em quem as lê:
##   analógico esquerdo e direcional = A D W S  •  A = Espaço  •  X = E  •  B = Shift (rolar)  •  LB / Y / RB = 1 / 2 / 3  •  Start = Esc.
## `traduzir` é pura (testada); o nó só injeta as teclas com Input.parse_input_event. Desligável nas opções ("Controle").

const LIMITE := 0.5  # o analógico liga a tecla acima disso...
const SOLTAR := 0.3  # ...e só solta abaixo disso (sem tremer na borda)
const BOTOES := {
	JOY_BUTTON_A: KEY_SPACE, JOY_BUTTON_X: KEY_E, JOY_BUTTON_B: KEY_SHIFT,
	JOY_BUTTON_LEFT_SHOULDER: KEY_1, JOY_BUTTON_Y: KEY_2, JOY_BUTTON_RIGHT_SHOULDER: KEY_3,
	JOY_BUTTON_START: KEY_ESCAPE,
	JOY_BUTTON_DPAD_UP: KEY_W, JOY_BUTTON_DPAD_DOWN: KEY_S, JOY_BUTTON_DPAD_LEFT: KEY_A, JOY_BUTTON_DPAD_RIGHT: KEY_D,
}

var ligado := true:
	set(v):
		if ligado and not v:
			_injetar_todas(soltar_tudo())
		ligado = v

var _donos := {}  # tecla → {fonte: true}: a tecla fica apertada enquanto houver uma fonte (botão ou eixo) segurando


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_ao_conectar)


## As mudanças de tecla que o evento causa: [{keycode, pressed}]. Só devolve a mudança (apertar/soltar uma vez por tecla).
func traduzir(ev: InputEvent) -> Array:
	var mudancas: Array = []
	if ev is InputEventJoypadButton:
		if BOTOES.has(ev.button_index):
			_fonte(mudancas, int(BOTOES[ev.button_index]), "b%d" % ev.button_index, ev.pressed)
	elif ev is InputEventJoypadMotion:
		if ev.axis == JOY_AXIS_LEFT_X:
			_eixo(mudancas, ev, KEY_A, KEY_D)
		elif ev.axis == JOY_AXIS_LEFT_Y:
			_eixo(mudancas, ev, KEY_W, KEY_S)
	return mudancas


## Solta tudo o que o controle está segurando (controle desligado ou desconectado).
func soltar_tudo() -> Array:
	var mudancas: Array = []
	for tecla in _donos:
		if not (_donos[tecla] as Dictionary).is_empty():
			mudancas.append({"keycode": int(tecla), "pressed": false})
	_donos.clear()
	return mudancas


func segurando(tecla: int) -> bool:
	return not (_donos.get(tecla, {}) as Dictionary).is_empty()


func _eixo(mudancas: Array, ev: InputEventJoypadMotion, neg: int, pos: int) -> void:
	var id := "a%d" % ev.axis
	var v := ev.axis_value
	_fonte(mudancas, neg, id, v <= -(SOLTAR if segurando(neg) else LIMITE))
	_fonte(mudancas, pos, id, v >= (SOLTAR if segurando(pos) else LIMITE))


func _fonte(mudancas: Array, tecla: int, fonte: String, ligada: bool) -> void:
	var donos: Dictionary = _donos.get(tecla, {})
	var antes := not donos.is_empty()
	if ligada:
		donos[fonte] = true
	else:
		donos.erase(fonte)
	_donos[tecla] = donos
	var depois := not donos.is_empty()
	if antes != depois:
		mudancas.append({"keycode": tecla, "pressed": depois})


func _input(event: InputEvent) -> void:
	if not ligado or event is InputEventKey:
		return
	_injetar_todas(traduzir(event))


func _injetar_todas(mudancas: Array) -> void:
	for m in mudancas:
		var e := InputEventKey.new()
		e.keycode = int(m["keycode"]) as Key
		e.physical_keycode = int(m["keycode"]) as Key
		e.pressed = bool(m["pressed"])
		Input.parse_input_event(e)


func _ao_conectar(_id: int, conectado: bool) -> void:
	if not conectado:
		_injetar_todas(soltar_tudo())
