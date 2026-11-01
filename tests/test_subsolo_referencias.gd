extends SceneTree

# As referências de outros universos espalhadas pelas áreas do Subsolo (SubsoloReferencias): 2 a 4 por área, mistura de
# universos, só assets extraídos pelo REA (Dark Souls: só texto), nada na câmara do Núcleo e o comportamento em jogo.

const Ref := preload("res://scripts/subsolo/subsolo_referencias.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dados: Dictionary = Ref.carregar()
	var lista: Array = dados["referencias"]
	var ids_elenco := []
	for p in Elenco.carregar():
		ids_elenco.append(String(p["id"]))
	var universos := {}
	var vistos := {}
	for r in lista:
		expect(not vistos.has(r["id"]), "id único: %s" % r["id"])
		vistos[r["id"]] = true
		universos[r["universo"]] = true
		expect(String(r["tipo"]) in ["prop", "texto", "aparicao", "som", "olhos", "herobrine", "corrida", "creeper", "portal_end", "bloco_some", "piramide", "enderman", "bumper", "armadilha", "alavanca", "fenda", "monstro"], "%s: tipo válido" % r["id"])
		var a: Dictionary = Mapa.area(String(r["area"]))
		expect(not a.is_empty(), "%s: a área existe" % r["id"])
		if a.is_empty():
			continue
		expect(float(r["x"]) >= 0.0 and float(r["x"]) <= float(a["largura"]), "%s: x dentro da área" % r["id"])
		if r.has("plataforma"):
			expect(int(r["plataforma"]) < (a["plataformas"] as Array).size(), "%s: plataforma existe" % r["id"])
		if String(r["area"]) == "final":
			expect(float(r["x"]) < Ref.DOOR_X - 60.0, "%s: nada passa da porta do Núcleo" % r["id"])
		if r.has("arquivo"):
			expect(load(String(r["arquivo"])) != null, "%s: o arquivo carrega" % r["id"])
			var pasta := String(r["arquivo"]).trim_prefix("res://assets/rea/").get_slice("/", 0)
			expect(String(r["arquivo"]).begins_with("res://assets/rea/") and FileAccess.file_exists("res://assets/rea/%s/REA_PROVENIENCIA.json" % pasta), "%s: vem do REA (%s)" % [r["id"], pasta])
		if String(r["tipo"]) == "aparicao":
			expect(String(r["personagem"]) in ids_elenco, "%s: personagem do elenco" % r["id"])
		if String(r["tipo"]) == "texto":
			expect(String(r["texto"]).length() > 3, "%s: tem texto" % r["id"])
		if String(r["universo"]) == "Dark Souls":
			expect(String(r["tipo"]) in ["texto", "som", "monstro"] and not r.has("arquivo"), "%s: Dark Souls é texto ou uma criatura extraída do jogo" % r["id"])
		if String(r["tipo"]) == "monstro":
			var catds = JSON.parse_string(FileAccess.get_file_as_string("res://assets/rea/subsolo_darksouls/catalogo_billboards.json"))
			expect(catds.has(String(r["criatura"])) and load("res://assets/rea/subsolo_darksouls/" + String(catds[String(r["criatura"])]["arquivo"])) is Texture2D, "%s: a criatura do Dark Souls existe" % r["id"])
	for id in Mapa.carregar()["ordem"]:
		var da_area := lista.filter(func(r): return String(r["area"]) == String(id))
		var us := {}
		for r in da_area:
			us[r["universo"]] = true
		expect(da_area.size() >= 2 and da_area.size() <= 10, "%s: 2 a 10 referências (%d)" % [id, da_area.size()])
		expect(us.size() >= 3, "%s: mistura de pelo menos 3 universos (%d)" % [id, us.size()])
	for u in ["Dark Souls", "ULTRAKILL", "Minecraft", "GTA San Andreas", "Super Smash Flash 2"]:
		expect(universos.has(u), "%s aparece" % u)
	expect(String(dados["morte"]["texto"]) == "VOCÊ MORREU", "a morte tem o texto")
	expect(not JSON.stringify(dados).contains("Dead Cells") and not JSON.stringify(dados).contains("TLauncher") and not JSON.stringify(dados).contains("Instalando"), "sem Dead Cells nem a mensagem de instalar o Minecraft")
	var tipos := {}
	for r in lista:
		tipos[r["tipo"]] = true
	for t in ["herobrine", "olhos", "creeper", "portal_end", "corrida"]:
		expect(tipos.has(t), "tem referência do tipo %s" % t)
	for arq in ["herobrine.png", "steve.png"]:
		expect(load("res://assets/rea/subsolo_minecraft/entity/player/wide/" + arq) is Texture2D, "%s carrega" % arq)
	var hero := Image.load_from_file(ProjectSettings.globalize_path("res://assets/rea/subsolo_minecraft/entity/player/wide/herobrine.png"))
	var st := Image.load_from_file(ProjectSettings.globalize_path("res://assets/rea/subsolo_minecraft/entity/player/wide/steve.png"))
	expect(hero.get_pixel(10, 12) == Color.WHITE and hero.get_pixel(13, 12) == Color.WHITE and st.get_pixel(10, 12) != Color.WHITE, "o Herobrine é o Steve com os olhos brancos")
	expect(hero.get_pixel(20, 20) == st.get_pixel(20, 20), "o resto da skin do Herobrine é igual à do Steve")

	await _jogo()
	Elenco.carregar()
	await create_timer(0.4).timeout
	if falhas > 0:
		push_error("SUBSOLO_REFERENCIAS falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_REFERENCIAS ok")
	quit(0)


func _jogo() -> void:
	var n: Node2D = Ref.new()
	root.add_child(n)
	var tocados := []
	n.som_tocado.connect(func(id): tocados.append(id))
	n.area("antecamara")
	n.avancar(0.1, Vector2(20.0, 570.0))
	expect(n.alfa_de("ante_ssf2_kirby") == 0.0, "longe, a aparição não existe")
	for i in 30:
		n.avancar(0.1, Vector2(900.0, 570.0))
	expect(n.alfa_de("ante_ssf2_kirby") > 0.5, "perto, a aparição surge (%.2f)" % n.alfa_de("ante_ssf2_kirby"))
	for i in 20:
		n.avancar(0.1, Vector2(1480.0, 570.0))
	expect(n.gestos_de("ante_ssf2_kirby") == 1, "ao chegar nela, faz o gesto uma vez (%d)" % n.gestos_de("ante_ssf2_kirby"))
	for i in 60:
		n.avancar(0.1, Vector2(1750.0, 570.0))
	expect(n.alfa_de("ante_ssf2_kirby") == 0.0 and n.gestos_de("ante_ssf2_kirby") == 1, "depois que ele passa, ela some e não volta")
	n.avancar(0.1, Vector2(900.0, 570.0))
	expect(n.alfa_de("ante_ssf2_kirby") == 0.0, "e não volta")
	# som: uma vez ao passar do x
	n.area("corredor_racks")
	tocados.clear()
	n.avancar(0.1, Vector2(2000.0, 570.0))
	expect(tocados.is_empty(), "o som espera o ponto")
	n.avancar(0.1, Vector2(2320.0, 570.0))
	n.avancar(0.1, Vector2(2400.0, 570.0))
	expect(tocados == ["racks_uk_surto"], "o som toca uma vez (%s)" % str(tocados))
	n.area("corredor_racks")
	n.avancar(0.1, Vector2(2400.0, 570.0))
	expect(tocados.size() == 2, "entrar de novo na área rearma o som")
	# texto: aparece perto
	n.area("antecamara")
	n.avancar(0.1, Vector2(20.0, 570.0))
	var longe: float = n.alfa_de("ante_ds_escuridao")
	for i in 10:
		n.avancar(0.1, Vector2(380.0, 570.0))
	expect(n.alfa_de("ante_ds_escuridao") > longe and n.alfa_de("ante_ds_escuridao") > 0.8, "a mensagem acende quando ele chega")
	# Herobrine: aparece de longe, parado, e some num quadro quando se chega perto; não volta
	var vfx: Node2D = preload("res://scripts/subsolo/subsolo_vfx.gd").new()
	root.add_child(vfx)
	n.vfx = vfx
	n.area("poco_a")
	for i in 10:
		n.avancar(0.1, Vector2(860.0, 900.0))
	expect(n.alfa_de("pa_mc_herobrine") > 0.9, "o Herobrine aparece ao longe")
	n.avancar(0.1, Vector2(860.0, 1300.0))
	expect(n.alfa_de("pa_mc_herobrine") == 0.0, "chegando perto ele some")
	for i in 10:
		n.avancar(0.1, Vector2(860.0, 900.0))
	expect(n.alfa_de("pa_mc_herobrine") == 0.0, "e não volta")
	# criatura do Dark Souls: só aparece quando ele chega perto, e não machuca
	n.area("poco_b")
	n.avancar(0.1, Vector2(100.0, 1500.0))
	expect(n.alfa_de("pb_ds_demonio") < 0.05, "o demônio do Dark Souls fica escondido na penumbra de longe")
	for i in 30:
		n.avancar(0.1, Vector2(1500.0, 1500.0))
	expect(n.alfa_de("pb_ds_demonio") > 0.9, "e aparece quando ele chega perto (%.2f)" % n.alfa_de("pb_ds_demonio"))
	# Smash Ball estoura ao toque
	n.area("poco_b")
	var bolas: int = vfx.contagem()
	n.avancar(0.1, Vector2(1140.0, 120.0))
	expect(n.alfa_de("pb_ssf2_smashball") == 0.0 and vfx.contagem() > bolas, "a Smash Ball estoura ao toque")
	# Sonic cruza a tela uma vez
	n.area("fuga")
	n.avancar(0.1, Vector2(1100.0, 470.0))
	for i in 30:
		n.avancar(0.1, Vector2(1100.0, 470.0))
	expect(bool(n._item("fuga_ssf2_sonic")["feito"]), "o Sonic cruza a tela e acaba")
	# Creeper: perto, incha e explode
	n.area("antecamara")
	for i in 10:
		n.avancar(0.1, Vector2(800.0, 570.0))
	expect(n.alfa_de("ante_mc_creeper") > 0.9, "o Creeper aparece")
	var antes_c: int = vfx.contagem()
	for i in 30:
		n.avancar(0.1, Vector2(1200.0, 570.0))
	expect(bool(n._item("ante_mc_creeper")["feito"]) and vfx.contagem() > antes_c, "o Creeper explode com o efeito do catálogo")
	# portal do End: os olhos entram, acende e o Steve sai
	n.area("hub")
	n.avancar(0.1, Vector2(100.0, 570.0))
	expect(float(n._item("hub_mc_portal_end")["seq"]) < 0.0, "o portal espera")
	for i in 20:
		n.avancar(0.1, Vector2(2300.0, 570.0))
	expect(float(n._item("hub_mc_portal_end")["seq"]) > 1.5, "o portal começa a se montar quando ele chega")
	for i in 120:
		n.avancar(0.1, Vector2(2300.0, 570.0))
	expect(float(n._item("hub_mc_portal_end")["seq"]) > 8.2, "o Steve já saiu do portal")
	vfx.queue_free()
	# Herobrine reaparece mais longe, com outra frase
	var ator := Node.new()
	ator.set_script(preload("res://tests/fixtures/ator_falso.gd"))
	root.add_child(ator)
	n.jogador_no = ator
	n.area("corredor_racks")
	for i in 10:
		n.avancar(0.1, Vector2(1900.0, 570.0))
	expect(n.alfa_de("racks_mc_herobrine2") > 0.9, "Herobrine nos racks aparece (%.2f)" % n.alfa_de("racks_mc_herobrine2"))
	var f1 := String(n._item("racks_mc_herobrine2")["frase"])
	n.avancar(0.1, Vector2(2500.0, 570.0))
	var it_h: Dictionary = n._item("racks_mc_herobrine2")
	expect(float(it_h["alfa"]) == 0.0 and int(it_h["aparicoes"]) == 1 and absf(float(it_h["x"]) - 2500.0) > 700.0, "some perto e reaparece bem mais longe (%.0f)" % float(it_h["x"]))
	for i in 60:
		n.avancar(0.1, Vector2(2500.0, 570.0))
	expect(int(n._item("racks_mc_herobrine2")["aparicoes"]) == 2 and String(n._item("racks_mc_herobrine2")["frase"]) != f1 and f1 != "", "a segunda aparição traz outra frase de terminal")
	# bloco que some depois que ele se afasta
	n.area("antecamara")
	n.avancar(0.1, Vector2(700.0, 570.0))
	expect(int(n._item("ante_mc_blocos")["falta"]) == 0, "o bloco está lá enquanto ele olha")
	n.avancar(0.1, Vector2(1700.0, 570.0))
	expect(int(n._item("ante_mc_blocos")["falta"]) == 1, "depois que ele se afasta, um bloco sumiu")
	n.avancar(0.1, Vector2(1700.0, 570.0))
	expect(int(n._item("ante_mc_blocos")["falta"]) == 1, "e só some um por visita")
	# Enderman: teletransporta quando olham para ele
	n.area("corredor_racks")
	ator.set("facing", 1.0)
	for i in 10:
		n.avancar(0.1, Vector2(900.0, 570.0))
	var ponto0: int = int(n._item("racks_mc_enderman")["ponto"])
	for i in 14:
		n.avancar(0.1, Vector2(900.0, 570.0))
	expect(int(n._item("racks_mc_enderman")["ponto"]) > ponto0, "o Enderman some quando olham para ele (%d)" % int(n._item("racks_mc_enderman")["ponto"]))
	# bumper empurra, sem dano
	n.area("hub")
	ator.set("velocity", Vector2.ZERO)
	n.avancar(0.1, Vector2(1160.0, 560.0))
	expect(absf(float(ator.get("velocity").x)) > 300.0 and float(ator.get("velocity").y) < 0.0, "o bumper empurra o estagiário")
	# Pit-fall: prende o estagiário por 1,2 s e machuca uma vez por passagem; pular por cima não ativa
	var sub_falso := Node.new()
	sub_falso.set_script(preload("res://tests/fixtures/sub_falso.gd"))
	root.add_child(sub_falso)
	n.sub = sub_falso
	n.area("corredor_racks")
	n.avancar(0.1, Vector2(1700.0, 570.0))
	expect(float(sub_falso.vida) == 100.0 and float(sub_falso.preso) == 0.0, "longe da armadilha nada acontece")
	n.avancar(0.1, Vector2(1800.0, 480.0))
	expect(float(sub_falso.vida) == 100.0, "pular por cima da armadilha não a ativa")
	n.avancar(0.1, Vector2(1800.0, 570.0))
	expect(float(sub_falso.vida) == 92.0 and is_equal_approx(float(sub_falso.preso), 1.2), "pisar na armadilha tira 8 e prende por 1,2 s")
	n.avancar(0.1, Vector2(1800.0, 570.0))
	expect(float(sub_falso.vida) == 92.0, "ela só pega uma vez por passagem")
	n.avancar(0.1, Vector2(2100.0, 570.0))
	n.avancar(0.1, Vector2(1800.0, 570.0))
	expect(float(sub_falso.vida) == 84.0, "depois de se afastar, ela se rearma")
	n.sub = null
	sub_falso.queue_free()
	n.area("hub")
	# alavanca inverte a gravidade da chuva
	var chuva: Node2D = preload("res://scripts/subsolo/subsolo_chuva.gd").new()
	root.add_child(chuva)
	chuva.area("hub")
	n.chuva = chuva
	expect(not n.interagir(Vector2(100.0, 570.0)), "longe da alavanca o [E] segue")
	expect(n.interagir(Vector2(1850.0, 570.0)) and chuva.inverso(), "a alavanca inverte a gravidade")
	chuva.queue_free()
	# fenda: abre quando ele passa e fecha sozinha
	n.area("fuga")
	n.avancar(0.1, Vector2(1000.0, 470.0))
	expect(float(n._item("fuga_mc_fenda")["seq"]) < 0.0, "a fenda espera")
	n.avancar(0.1, Vector2(1300.0, 470.0))
	expect(float(n._item("fuga_mc_fenda")["seq"]) >= 0.0, "a fenda abre")
	for i in 30:
		n.avancar(0.1, Vector2(1400.0, 470.0))
	expect(float(n._item("fuga_mc_fenda")["seq"]) < 0.0 and bool(n._item("fuga_mc_fenda")["feito"]), "e fecha depois de 2 s")
	# aceno do Steve: câmera lenta e letterbox, restaurados no fim
	n.area("hub")
	for i in 100:
		n.avancar(0.1, Vector2(2300.0, 570.0))
	expect(n.lenta_ativa() and Engine.time_scale < 1.0, "o aceno do Steve põe câmera lenta")
	n._lenta_ate = 0
	n.avancar(0.1, Vector2(2300.0, 570.0))
	expect(not n.lenta_ativa() and Engine.time_scale == 1.0, "a câmera lenta é restaurada")
	Engine.time_scale = 1.0
	# stingers por área
	var stingers = JSON.parse_string(FileAccess.get_file_as_string("res://data/subsolo_stingers.json"))
	for id in Mapa.carregar()["ordem"]:
		expect(stingers.has(id) and load(String(stingers[id]["arquivo"])) is AudioStream, "%s tem o stinger do seu universo" % id)
	ator.queue_free()
	# a morte
	expect(not n.morrendo(), "sem morte no começo")
	n.morreu()
	expect(n.morrendo(), "VOCÊ MORREU aparece")
	for i in 40:
		n.avancar(0.1, Vector2(380.0, 570.0))
	expect(not n.morrendo(), "e some depois de uns segundos")
	n.queue_free()
	await process_frame


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
