extends SceneTree

# Palco Desk (DAT66) no Godot: chão, plataformas atravessáveis e limites de KO vindos do próprio palco.

const Palco := preload("res://scripts/ssf2/ssf2_palco.gd")
const CAMINHO := "res://assets/rea/ssf2/luta/palco_desk.json"

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for secao in ["_chao", "_plataforma", "_ko"]:
		if call(secao) != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	if falhas > 0:
		push_error("SSF2_PALCO falhou: %d" % falhas)
		quit(1)
		return
	print("SSF2_PALCO ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)


func _chao() -> bool:
	var p = Palco.carregar(CAMINHO)
	expect(p != null, "o palco carrega")
	for chave in ["p1", "p2"]:
		var e: Vector2 = p.entradas[chave]
		var c: Dictionary = p.chao_sob(e.x, e.y, e.y + 200.0, false)
		# os marcadores pN_Start do Desk ficam ~23 px acima do chão; o lutador cai até ele
		expect(not c.is_empty() and float(c.y) - e.y >= 0.0 and float(c.y) - e.y <= 30.0,
			"cair de %s para no chão logo abaixo (%s)" % [chave, str(c)])
	expect(p.solido_em(Vector2(440, 530)), "dentro do tampo da mesa é sólido")
	expect(not p.solido_em(Vector2(440, 480)), "acima do tampo é livre")
	var trava: float = p.parede(560.0, 600.0, 480.0, 520.0)
	expect(not is_nan(trava) and trava < 575.0, "andando no tampo para a direita, o degrau das gavetas trava (%s)" % trava)
	expect(is_nan(p.parede(420.0, 460.0, 470.0, 520.0)), "no meio do tampo não há parede")
	return true


func _plataforma() -> bool:
	var p = Palco.carregar(CAMINHO)
	var achou := false
	for s in p.superficies:
		if String(s.tipo) != "plataforma":
			continue
		var a: Vector2 = s.a
		var b: Vector2 = s.b
		var meio := (a + b) * 0.5
		var firme: Dictionary = p.chao_sob(meio.x, meio.y - 30.0, meio.y + 30.0, false)
		expect(not firme.is_empty() and absf(float(firme.y) - meio.y) <= 1.5, "a plataforma segura quem cai em cima")
		var atravessa: Dictionary = p.chao_sob(meio.x, meio.y - 30.0, meio.y + 30.0, true)
		expect(atravessa.is_empty() or absf(float(atravessa.y) - meio.y) > 1.5, "atravessar ignora a plataforma")
		achou = true
		break
	expect(achou, "o palco tem plataforma")
	return true


func _ko() -> bool:
	var p = Palco.carregar(CAMINHO)
	var ko: Rect2 = p.limite_ko
	expect(p.fora_do_ko(ko.end + Vector2(10, 10)) == "baixo", "abaixo do limite: baixo")
	expect(p.fora_do_ko(Vector2(ko.position.x - 10.0, ko.get_center().y)) == "esquerda", "à esquerda")
	expect(p.fora_do_ko(Vector2(ko.end.x + 10.0, ko.get_center().y)) == "direita", "à direita")
	expect(p.fora_do_ko(Vector2(ko.get_center().x, ko.position.y - 10.0)) == "cima", "acima")
	expect(p.fora_do_ko(ko.get_center()) == "", "dentro")
	expect(p.limite_camera.size.x > 0 and ko.encloses(p.limite_camera), "câmera dentro do limite de KO")
	return true
