extends "res://scripts/andares/andares_tela.gd"
## O painel de opções (menu principal e pausa): volume geral, música e efeitos (A/D mudam de 10 em 10), tela cheia e reduzir efeitos
## (A/D ou Enter alternam). W/S escolhem a linha; Voltar, Enter em Voltar ou Esc fecham e gravam em user://opcoes.cfg.

const Opcoes := preload("res://scripts/sistema/opcoes.gd")
const LINHAS := [["geral", "Volume geral", "barra"], ["musica", "Música", "barra"], ["efeitos", "Efeitos", "barra"],
	["tela_cheia", "Tela cheia", "chave"], ["reduzir_efeitos", "Reduzir efeitos", "chave"],
	["pular_abertura", "Pular a abertura", "chave"], ["controle", "Controle (gamepad)", "chave"], ["voltar", "Voltar", "botao"]]
const PAINEL := Rect2(290, 100, 700, 520)

signal fechado

var opcoes := {}
var linha := 0
var game: Node = null
var caminho := Opcoes.CAMINHO


func _ready() -> void:
	super._ready()
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	opcoes = Opcoes.ler(caminho)


func mudar(passo: int) -> void:
	var chave := String(LINHAS[linha][0])
	match String(LINHAS[linha][2]):
		"barra":
			opcoes[chave] = clampf(snappedf(float(opcoes[chave]) + 0.1 * float(passo), 0.1), 0.0, 1.0)
		"chave":
			opcoes[chave] = not bool(opcoes[chave])
	Opcoes.aplicar(opcoes, game)


func fechar() -> void:
	Opcoes.gravar(opcoes, caminho)
	fechado.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if k == KEY_ESCAPE:
		fechar()
	elif k in [KEY_W, KEY_UP]:
		linha = posmod(linha - 1, LINHAS.size())
	elif k in [KEY_S, KEY_DOWN]:
		linha = posmod(linha + 1, LINHAS.size())
	elif k in [KEY_A, KEY_LEFT]:
		mudar(-1)
	elif k in [KEY_D, KEY_RIGHT]:
		mudar(1)
	elif k in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if String(LINHAS[linha][2]) == "botao":
			fechar()
		elif String(LINHAS[linha][2]) == "chave":
			mudar(1)


func _desenhar_tela(c: CanvasItem) -> void:
	caixa(c, "box_collector", PAINEL, 10, Color(1, 1, 1, 0.98))
	txt(c, "berylium_27", Vector2(PAINEL.position.x, PAINEL.position.y + 56.0), "OPÇÕES", GOLD, HORIZONTAL_ALIGNMENT_CENTER, PAINEL.size.x)
	for i in LINHAS.size():
		var y := PAINEL.position.y + 96.0 + float(i) * 47.0
		var sel := i == linha
		var r := Rect2(PAINEL.position.x + 40.0, y, PAINEL.size.x - 80.0, 40.0)
		if sel:
			caixa(c, "box_select", r.grow(2.0), 6)
		else:
			c.draw_rect(r, Color(0.05, 0.08, 0.1, 0.6))
		var chave := String(LINHAS[i][0])
		txt(c, "dosis_18", r.position + Vector2(18.0, 28.0), String(LINHAS[i][1]), Color.WHITE if sel else Color(0.8, 0.85, 0.88))
		match String(LINHAS[i][2]):
			"barra":
				var barra := Rect2(r.position.x + 250.0, r.position.y + 14.0, 260.0, 14.0)
				c.draw_rect(barra.grow(3.0), Color(0.02, 0.03, 0.03, 0.9))
				c.draw_rect(Rect2(barra.position, Vector2(barra.size.x * float(opcoes.get(chave, 0.0)), barra.size.y)), TEAL if sel else Color(0.3, 0.6, 0.65))
				txt(c, "adys_12", Vector2(r.position.x, r.position.y + 28.0), "%d%%" % int(round(float(opcoes.get(chave, 0.0)) * 100.0)), GOLD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14.0)
			"chave":
				var ligado := bool(opcoes.get(chave, false))
				txt(c, "adys_18", Vector2(r.position.x, r.position.y + 28.0), "LIGADO" if ligado else "DESLIGADO", VERDE if ligado else Color(0.7, 0.7, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14.0)
	txt(c, "adys_12", Vector2(PAINEL.position.x, PAINEL.end.y - 20.0), "W / S escolhem  •  A / D mudam  •  Esc volta   (controle: direcional, A e Start)", Color(0.7, 0.78, 0.8), HORIZONTAL_ALIGNMENT_CENTER, PAINEL.size.x)
