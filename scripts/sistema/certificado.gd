extends RefCounted
## O certificado de efetivação em PNG, gerado quando o final termina ("FIM — obrigado por jogar"). Fica em user:// e, se a pasta Imagens
## do jogador existir, também lá. `conteudo` (lógica pura, testada) junta os números; `desenhar` pinta em qualquer canvas (800 × 566, com
## as fontes do jogo no tamanho original, que é onde o bitmap fica nítido); `gerar` renderiza num SubViewport (precisa de janela),
## amplia 2× sem suavizar (1600 × 1132, no estilo pixel do jogo) e grava o PNG.

const Assets := preload("res://scripts/world/dc_assets.gd")
const Celulas := preload("res://scripts/andares/celulas_logica.gd")
const BASE := Vector2i(800, 566)  # A4 deitado, no tamanho em que se desenha
const TAM := Vector2i(1600, 1132)  # o PNG: a base ampliada 2×
const ARQUIVO := "certificado_efetivacao.png"
const NA_PASTA_IMAGENS := "Nodulo_Cells_certificado.png"
const DESAFIOS := [["seguranca", "Triagem de phishing"], ["crise", "Quadro de riscos"], ["gabinete", "Duelo do Colecionador"]]

static var ultimo_caminho := ""


static func data_texto(d: Dictionary) -> String:
	return "%02d/%02d/%04d" % [int(d.get("day", 1)), int(d.get("month", 1)), int(d.get("year", 2026))]


## Tudo o que o certificado diz, a partir do estado do jogo.
static func conteudo(game: Node) -> Dictionary:
	var lista := Celulas.lista()
	var acesas := Celulas.acesas(lista, game.completed_missions)
	var emblema: Array = []
	var n := 0
	for i in lista.size():
		emblema.append({"cor": Color.html(String(lista[i]["cor"])), "acesa": bool(acesas[i])})
		if bool(acesas[i]):
			n += 1
	var and_ = game.get("andares")
	var feitos: Dictionary = and_.feitos if and_ != null else {}
	var desafios: Array = []
	var acertos := 0
	var total := 0
	for par in DESAFIOS:
		if feitos.has(par[0]):
			var f: Dictionary = feitos[par[0]]
			desafios.append({"nome": par[1], "acertos": int(f.get("acertos", 0)), "total": int(f.get("total", 0))})
			acertos += int(f.get("acertos", 0))
			total += int(f.get("total", 0))
	var el = game.get("dc_elevator")
	var andares := mini((el._visited as Dictionary).size(), lista.size()) if el != null else 0
	return {"data": data_texto(Time.get_date_dict_from_system()), "emblema": emblema, "celulas": n, "celulas_total": lista.size(),
		"andares": andares, "andares_total": lista.size(), "desafios": desafios, "acertos": acertos, "total": total}


## Texto centrado na largura `larg` (a página toda, se omitida), com a fonte do jogo no tamanho original.
static func _texto(c: CanvasItem, fonte: String, y: float, s: String, cor: Color, x := 0.0, larg := -1.0) -> void:
	var tam := Assets.font_size(fonte)
	c.draw_string(Assets.font(fonte), Vector2(x, y + float(tam)), s.replace("º", "°"), HORIZONTAL_ALIGNMENT_CENTER, float(BASE.x) if larg < 0.0 else larg, tam, cor)


## Pinta o certificado inteiro (800 × 566) em `c`.
static func desenhar(c: CanvasItem, d: Dictionary) -> void:
	var w := float(BASE.x)
	var h := float(BASE.y)
	var papel := Color(0.96, 0.93, 0.85)
	var tinta := Color(0.08, 0.2, 0.24)
	var ouro := Color(0.76, 0.55, 0.14)
	c.draw_rect(Rect2(0, 0, w, h), papel)
	for k in 7:  # trama: círculos enormes e fracos, como as células
		var ang := float(k) / 7.0 * TAU
		c.draw_arc(Vector2(w * 0.5, h * 0.52) + Vector2(cos(ang), sin(ang)) * 165.0, 115.0, 0.0, TAU, 96, Color(tinta, 0.05), 1.5)
	c.draw_rect(Rect2(18, 18, w - 36, h - 36), tinta, false, 7.0)
	c.draw_rect(Rect2(33, 33, w - 66, h - 66), ouro, false, 2.0)
	for cx in [33.0, w - 33.0]:
		for cy in [33.0, h - 33.0]:
			c.draw_circle(Vector2(cx, cy), 7.0, ouro)
	# o emblema: as sete células em volta de um núcleo
	var centro := Vector2(w * 0.5, 92.0)
	c.draw_circle(centro, 40.0, Color(tinta, 0.07))
	c.draw_arc(centro, 40.0, 0.0, TAU, 48, ouro, 2.0)
	var emblema: Array = d.get("emblema", [])
	for i in emblema.size():
		var a := -PI * 0.5 + float(i) / float(emblema.size()) * TAU
		var p := centro + Vector2(cos(a), sin(a)) * 25.0
		var e: Dictionary = emblema[i]
		if bool(e["acesa"]):
			c.draw_circle(p, 8.0, e["cor"])
		c.draw_arc(p, 8.0, 0.0, TAU, 24, tinta, 1.5)
	c.draw_circle(centro, 9.5, ouro)
	c.draw_circle(centro, 5.5, papel)
	_texto(c, "berylium_48", 142.0, "CERTIFICADO", tinta)
	_texto(c, "berylium_48", 196.0, "DE EFETIVAÇÃO", tinta)
	_texto(c, "dosis_18", 262.0, "Nódulo Cells • Onboarding de Estagiários", ouro)
	var y := 298.0
	for linha in ["Certificamos que o(a) estagiário(a) percorreu os sete andares do prédio,", "reuniu as células de cada universo, aprendeu a pedir ajuda cedo",
			"e foi efetivado(a) com a aprovação da Diretoria."]:
		_texto(c, "dosis_18", y, linha, tinta)
		y += 25.0
	# três números
	var colunas := [["%d / %d" % [int(d.get("andares", 0)), int(d.get("andares_total", 7))], "andares visitados"],
		["%d / %d" % [int(d.get("celulas", 0)), int(d.get("celulas_total", 7))], "células reunidas"],
		["%d / %d" % [int(d.get("acertos", 0)), int(d.get("total", 0))], "acertos nos desafios"]]
	for i in colunas.size():
		var x := 75.0 + float(i) * 220.0
		c.draw_rect(Rect2(x, 380.0, 200.0, 96.0), Color(tinta, 0.06))
		c.draw_rect(Rect2(x, 380.0, 200.0, 96.0), ouro, false, 1.0)
		_texto(c, "berylium_48", 386.0, String(colunas[i][0]), tinta, x, 200.0)
		_texto(c, "dosis_18", 447.0, String(colunas[i][1]), Color(tinta, 0.85), x, 200.0)
	# assinaturas e a data
	for par in [[150.0, "O Colecionador", "Diretoria"], [505.0, "O Veterano", "Onboarding"]]:
		c.draw_line(Vector2(par[0], 492.0), Vector2(par[0] + 145.0, 492.0), tinta, 1.0)
		_texto(c, "dosis_18", 493.0, String(par[1]), tinta, par[0], 145.0)
		_texto(c, "adys_12", 515.0, String(par[2]), Color(tinta, 0.75), par[0], 145.0)
	_texto(c, "dosis_18", 495.0, "Emitido em %s" % String(d.get("data", "")), ouro)


## Renderiza o certificado num SubViewport e devolve a imagem ampliada 2× sem suavizar (null sem janela).
static func renderizar(no: Node, d: Dictionary) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var vp := SubViewport.new()
	vp.size = BASE
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var tela := Node2D.new()
	tela.draw.connect(func(): desenhar(tela, d))
	vp.add_child(tela)
	no.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	img.resize(TAM.x, TAM.y, Image.INTERPOLATE_NEAREST)
	return img


## Renderiza o certificado do jogo e grava o PNG. Precisa de janela (sem ela, devolve false).
static func gerar(no: Node, game: Node) -> bool:
	var img: Image = await renderizar(no, conteudo(game))
	return img != null and salvar(img)


## Grava em user:// e, se a pasta Imagens existir, lá também. O caminho mais útil fica em `ultimo_caminho`.
static func salvar(img: Image) -> bool:
	var interno := "user://" + ARQUIVO
	if img.save_png(interno) != OK:
		ultimo_caminho = ""
		return false
	ultimo_caminho = interno
	var imagens := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if imagens != "" and DirAccess.dir_exists_absolute(imagens):
		var destino := imagens.path_join(NA_PASTA_IMAGENS)
		if img.save_png(destino) == OK:
			ultimo_caminho = destino
	return true


## Onde o certificado ficou, para o aviso na tela.
static func onde() -> String:
	if ultimo_caminho.begins_with("user://"):
		return ProjectSettings.globalize_path(ultimo_caminho)
	return ultimo_caminho.get_base_dir().get_file() + "/" + ultimo_caminho.get_file()
