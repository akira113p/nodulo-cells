extends "res://scripts/andares/andares_tela.gd"
## O fliperama do Laboratório: "Colisão Arcade". Itens de vários universos (extraídos do SSF2 pelo REA) caem do alto; o estagiário
## corre de um lado para o outro (A/D ou setas) pegando os bons e fugindo dos maus, por 25 s. Esc sai. A lógica está em arcade_logica.gd.

const Arcade := preload("res://scripts/andares/arcade_logica.gd")
const ITENS := "res://assets/rea/subsolo_itens/"
const CABINE := Rect2(150, 30, 980, 660)
const CAMPO := Rect2(240, 140, 800, 440)

var e := {}
var recorde := 0
var fase := "jogando"  # jogando, fim
var novo_recorde := false

var _tex := {}
var _quadros := {}
var _cara := 1.0
var _tex_parado: Texture2D
var _tex_correr: Texture2D


func iniciar(semente: int, recorde_anterior: int) -> void:
	e = Arcade.novo(semente)
	recorde = recorde_anterior
	_tex_parado = carregar_png("res://assets/sprites/skins/estagiario/idle_strip.png")
	_tex_correr = carregar_png("res://assets/sprites/skins/estagiario/run_strip.png")
	var cat = JSON.parse_string(FileAccess.get_file_as_string(ITENS + "catalogo_itens.json"))
	for nome in Arcade.BONS + Arcade.MAUS:
		_tex[nome] = carregar_png(ITENS + String(nome) + ".png")
		_quadros[nome] = int((cat[nome] as Dictionary).get("frames", 1)) if cat is Dictionary and cat.has(nome) else 1


func resultado() -> Dictionary:
	var p := int(e["pontos"])
	return {"pontos": p, "recorde": maxi(recorde, p), "novo_recorde": p > recorde, "pegos": int(e["pegos"]), "batidas": int(e["batidas"])}


func concluir() -> void:
	terminou.emit(resultado())


func _atualizar(delta: float) -> void:
	if fase != "jogando":
		return
	var dir := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir += 1.0
	if dir != 0.0:
		_cara = dir
	_processar(Arcade.passo(e, delta, dir))
	if Arcade.fim(e):
		fase = "fim"
		novo_recorde = int(e["pontos"]) > recorde and int(e["pontos"]) > 0
		clarear(Color(1.0, 0.9, 0.5, 0.2))


func _processar(eventos: Array) -> void:
	for ev in eventos:
		var onde: Vector2 = CAMPO.position + (ev["pos"] as Vector2)
		if String(ev["tipo"]) == "bom":
			fx.tocar("poeira_estrelas", onde, 0.6)
		else:
			fx.tocar("expl_3", onde, 1.0)
			chacoalhar(0.5)
			clarear(Color(1.0, 0.25, 0.2, 0.18))


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if k == KEY_ESCAPE or (fase == "fim" and k in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
		concluir()


func _desenhar_tela(c: CanvasItem) -> void:
	caixa(c, "box_collector", CABINE, 10, Color(1, 1, 1, 0.98))
	txt(c, "berylium_48", Vector2(CABINE.position.x, CABINE.position.y + 80.0), "COLISÃO ARCADE", GOLD, HORIZONTAL_ALIGNMENT_CENTER, CABINE.size.x)
	c.draw_rect(CAMPO, Color(0.02, 0.03, 0.1))
	for k in range(0, int(CAMPO.size.y), 4):
		c.draw_rect(Rect2(CAMPO.position.x, CAMPO.position.y + float(k), CAMPO.size.x, 1.0), Color(0.3, 0.5, 0.9, 0.06))
	c.draw_rect(CAMPO, TEAL, false, 3.0)
	for it in e["itens"]:
		var pos: Vector2 = CAMPO.position + Vector2(float(it["x"]), float(it["y"]))
		if not bool(it["bom"]):
			c.draw_circle(pos, 22.0, Color(1.0, 0.2, 0.15, 0.22 + 0.1 * sin(t * 12.0)))
		quadro_de_tira(c, _tex[it["nome"]], int(_quadros[it["nome"]]), int(t * 15.0), pos, 2.0)
	_desenhar_estagiario(c)
	var y := CAMPO.end.y + 40.0
	txt(c, "adys_18", Vector2(CAMPO.position.x, y), "PONTOS  %d" % int(e["pontos"]), VERDE)
	txt(c, "adys_18", Vector2(CAMPO.position.x, y), "TEMPO  %d" % int(ceil(maxf(0.0, Arcade.TEMPO - float(e["t"])))), GOLD, HORIZONTAL_ALIGNMENT_CENTER, CAMPO.size.x)
	txt(c, "adys_18", Vector2(CAMPO.position.x, y), "COMBO  x%d" % int(e["combo"]), TEAL, HORIZONTAL_ALIGNMENT_RIGHT, CAMPO.size.x)
	txt(c, "adys_12", Vector2(CABINE.position.x, CABINE.end.y - 22.0), "A / D andam  •  pegue os bons, fuja dos que brilham em vermelho  •  Esc sai  •  recorde %d" % recorde, Color(0.75, 0.8, 0.82), HORIZONTAL_ALIGNMENT_CENTER, CABINE.size.x)
	if fase == "fim":
		_desenhar_fim(c)


func _desenhar_estagiario(c: CanvasItem) -> void:
	# o estagiário de verdade (skin social): corre quando anda, respira quando para
	var correndo := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT)
	var tex: Texture2D = _tex_correr if correndo else _tex_parado
	var quadros := 20 if correndo else 46
	var fps := 26.0 if correndo else 14.0
	if tex == null:
		c.draw_rect(Rect2(CAMPO.position + Vector2(float(e["x"]) - 18.0, Arcade.ALTURA - 64.0), Vector2(36, 60)), Color(0.9, 0.9, 0.95))
		return
	var lado := float(tex.get_width()) / float(quadros)
	var tam := Vector2(lado, float(tex.get_height())) * 2.0
	# os pés do estagiário ficam em 76 px do topo do quadro de 150 px: alinha com o chão do campo
	var pe := Vector2(CAMPO.position.x + float(e["x"]), CAMPO.position.y + Arcade.ALTURA - 6.0 - 76.0 * 2.0 + tam.y)
	var x0 := pe.x - tam.x * 0.5
	var regiao := Rect2(lado * float(int(t * fps) % quadros), 0.0, lado, float(tex.get_height()))
	if _cara < 0.0:
		c.draw_texture_rect_region(tex, Rect2(x0 + tam.x, pe.y - tam.y, -tam.x, tam.y), regiao)
	else:
		c.draw_texture_rect_region(tex, Rect2(x0, pe.y - tam.y, tam.x, tam.y), regiao)


func _desenhar_fim(c: CanvasItem) -> void:
	var r := Rect2(CAMPO.position.x + 150.0, CAMPO.position.y + 80.0, CAMPO.size.x - 300.0, 280.0)
	c.draw_rect(r, Color(0.03, 0.05, 0.08, 0.97))
	c.draw_rect(r, GOLD, false, 3.0)
	txt(c, "berylium_27", Vector2(r.position.x, r.position.y + 48.0), "FIM DE JOGO", GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(c, "berylium_48", Vector2(r.position.x, r.position.y + 116.0), "%d pontos" % int(e["pontos"]), VERDE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(c, "dosis_18", Vector2(r.position.x, r.position.y + 154.0), Arcade.nota(int(e["pontos"])), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(c, "dosis_18", Vector2(r.position.x, r.position.y + 186.0), "NOVO RECORDE!" if novo_recorde else "Recorde: %d" % maxi(recorde, int(e["pontos"])), TEAL, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var w := tecla(c, Vector2(r.get_center().x - 60.0, r.end.y - 46.0), "E")
	txt(c, "adys_12", Vector2(r.get_center().x - 60.0 + w + 8.0, r.end.y - 28.0), "sair", Color(0.8, 0.9, 0.9))
