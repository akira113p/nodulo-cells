extends "res://scripts/andares/andares_tela.gd"
## O menu de pausa (P ou Esc quando nada está aberto): Continuar, Salvar agora, Opções, Reiniciar andar e Menu principal.
## Fica de pé com a árvore pausada (process_mode sempre); quem abre e trata a escolha é o scripts/sistema/sistema.gd.

const ITENS := ["Continuar", "Salvar agora", "Opções", "Reiniciar andar", "Menu principal"]
const PAINEL := Rect2(440, 160, 400, 396)

signal escolheu(item: String)

var sel := 0


func _ready() -> void:
	super._ready()
	layer = 75
	process_mode = Node.PROCESS_MODE_ALWAYS


## Pode pausar? Não durante diálogo, quiz, desafio, luta, notebook, elevador, banner de vitória, cena do CJ, abertura nem o final.
static func pode_abrir(e: Dictionary) -> bool:
	for k in ["dialogo", "quiz", "luta", "notebook", "elevador", "final", "abertura", "cena", "banner", "pausado"]:
		if bool(e.get(k, false)):
			return false
	return String(e.get("desafio", "fora")) == "fora"


func escolher(i: int) -> void:
	escolheu.emit(ITENS[i])


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if k in [KEY_P, KEY_ESCAPE]:
		escolher(0)
	elif k in [KEY_W, KEY_UP]:
		sel = posmod(sel - 1, ITENS.size())
	elif k in [KEY_S, KEY_DOWN]:
		sel = posmod(sel + 1, ITENS.size())
	elif k in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		escolher(sel)


func _desenhar_tela(c: CanvasItem) -> void:
	caixa(c, "box_collector", PAINEL, 10, Color(1, 1, 1, 0.98))
	txt(c, "berylium_27", Vector2(PAINEL.position.x, PAINEL.position.y + 56.0), "PAUSA", GOLD, HORIZONTAL_ALIGNMENT_CENTER, PAINEL.size.x)
	for i in ITENS.size():
		var r := Rect2(PAINEL.position.x + 40.0, PAINEL.position.y + 90.0 + float(i) * 54.0, PAINEL.size.x - 80.0, 44.0)
		if i == sel:
			caixa(c, "box_select", r.grow(2.0), 6)
		else:
			c.draw_rect(r, Color(0.05, 0.08, 0.1, 0.6))
		txt(c, "dosis_18", r.position + Vector2(0.0, 29.0), ITENS[i], Color.WHITE if i == sel else Color(0.8, 0.85, 0.88), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(c, "adys_12", Vector2(PAINEL.position.x, PAINEL.end.y - 18.0), "W / S escolhem  •  Enter confirma  •  P ou Esc continua", Color(0.7, 0.78, 0.8), HORIZONTAL_ALIGNMENT_CENTER, PAINEL.size.x)
