extends SceneTree

# A chuva de itens de outros universos (SubsoloChuva): assets do REA, mistura por área, teto de itens, pouso, explosões
# e a gravidade invertida.

const Chuva := preload("res://scripts/subsolo/subsolo_chuva.gd")
const Vfx := preload("res://scripts/subsolo/subsolo_vfx.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
## o táxi do GTA vem do pipeline do projeto (modelo do jogo convertido), fora de assets/rea
const FORA_DO_REA := ["res://assets/sprites/gta_fusao/taxi.png"]

var falhas := 0


class FakeSac extends Node:
	var letter := []

	func letterbox_para(v: float) -> void:
		letter.append(v)


class FakeSub extends Node:
	var vfx: Node2D
	var sons := []

	var danos := []
	var curas := []
	var estrelas := 0

	func tocar_som(nome: String, _db := -6.0) -> void:
		sons.append(nome)

	func dano(n: float, _origem := Vector2.ZERO) -> bool:
		danos.append(n)
		return true

	func curar(n: float) -> void:
		curas.append(n)

	func invulneravel(_s: float) -> void:
		estrelas += 1

	func plataformas_vivas() -> Array:
		return []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dados: Dictionary = Chuva.carregar()
	for k in dados["itens"]:
		var d: Dictionary = dados["itens"][k]
		expect(load(String(d["arquivo"])) is Texture2D, "%s: a textura carrega" % k)
		if not (String(d["arquivo"]) in FORA_DO_REA):
			var pasta := String(d["arquivo"]).trim_prefix("res://assets/rea/").get_slice("/", 0)
			expect(String(d["arquivo"]).begins_with("res://assets/rea/") and FileAccess.file_exists("res://assets/rea/%s/REA_PROVENIENCIA.json" % pasta), "%s: vem do REA (%s)" % [k, pasta])
	for id in Mapa.carregar()["ordem"]:
		var cfg: Dictionary = dados["areas"][id]
		var us := {}
		for k in cfg["itens"]:
			expect(dados["itens"].has(k), "%s: item %s existe" % [id, k])
			us[dados["itens"][k]["universo"]] = true
		expect(us.size() >= 2 and float(cfg["taxa"]) > 0.0, "%s: chuva de pelo menos 2 universos (%d)" % [id, us.size()])

	var fs := FakeSub.new()
	root.add_child(fs)
	var vfx: Node2D = Vfx.new()
	fs.add_child(vfx)
	fs.vfx = vfx
	var c: Node2D = Chuva.new()
	c.sub = fs
	root.add_child(c)
	await process_frame
	c.area("corredor_racks")
	var pico := 0
	for i in 400:
		c.avancar(0.05, Vector2(1500.0, 100.0))
		pico = maxi(pico, c.contagem())
	expect(pico > 0 and pico <= Chuva.LIMITE, "chove dentro do teto (%d)" % pico)
	expect(vfx.contagem() > 0 or fs.sons.size() > 0, "o que pousa solta faíscas e o que explode usa os efeitos do catálogo")
	for k in c._dados["areas"]:
		c._dados["areas"][k]["taxa"] = 0.0  # nos testes seguintes só cai o que o teste larga
	# pouso: um item largado do alto chega ao chão e fica
	c.area("antecamara")
	expect(c.criar("ssf2_caixa", Vector2(300.0, 100.0)), "criar um item")
	for i in 40:
		c.avancar(0.05, Vector2(1200.0, 570.0))
	var pousou := false
	for it in c._itens:
		if String(it["estado"]) == "pousado" and absf(float((it["p"] as Vector2).y) - 570.0) < 1.0:
			pousou = true
	expect(pousou, "o item pousa no chão da área")
	# bomba: explode depois do pavio
	c.area("antecamara")
	fs.sons.clear()
	c.criar("mc_tnt", Vector2(400.0, 480.0))
	fs.danos.clear()
	for i in 80:
		c.avancar(0.05, Vector2(1200.0, 570.0))
	expect(fs.sons.has("explosao") and fs.danos.is_empty(), "o TNT explode depois do pavio e não machuca quem está longe")
	# perto da explosão dói
	c.area("antecamara")
	c.criar("mc_tnt", Vector2(1200.0, 560.0))
	for i in 80:
		c.avancar(0.05, Vector2(1160.0, 570.0))
	expect(fs.danos.size() >= 1 and float(fs.danos[0]) > 10.0, "o TNT machuca quem está perto (%s)" % str(fs.danos))
	# uma bigorna que cai em cima dele machuca forte; o bloco comum, pouco
	fs.danos.clear()
	c.area("poco_b")
	c._dados["areas"]["poco_b"]["taxa"] = 0.0
	c.criar("mc_bigorna", Vector2(700.0, 1300.0))
	for i in 20:
		c.avancar(0.05, Vector2(700.0, 1400.0))
	expect(fs.danos.size() == 1 and float(fs.danos[0]) >= 25.0, "a bigorna machuca (%s)" % str(fs.danos))
	# cura e estrela ao tocar
	fs.curas.clear()
	c.area("antecamara")
	c._dados["areas"]["antecamara"]["taxa"] = 0.0
	c.criar("ssf2_tomate", Vector2(840.0, 565.0))
	c.criar("ssf2_estrela", Vector2(860.0, 565.0))
	for i in 40:
		c.avancar(0.05, Vector2(850.0, 570.0))
	expect(fs.curas.size() >= 1 and fs.estrelas >= 1, "o tomate cura e a estrela dá invulnerabilidade (%s, %d)" % [str(fs.curas), fs.estrelas])
	# o casco deslizando machuca e acaba
	fs.danos.clear()
	c.area("antecamara")
	c._dados["areas"]["antecamara"]["taxa"] = 0.0
	c.criar("ssf2_casco", Vector2(700.0, 560.0))
	for i in 12:
		c.avancar(0.05, Vector2(1500.0, 100.0))
	for i in 120:
		c.avancar(0.05, Vector2(1000.0, 570.0))
		if not fs.danos.is_empty():
			break
	expect(not fs.danos.is_empty(), "o casco que desliza machuca ao encostar")
	# a caixa quebra ao toque e solta outro item
	c.area("antecamara")
	c._dados["areas"]["antecamara"]["taxa"] = 0.0
	c.criar("ssf2_caixa", Vector2(600.0, 565.0))
	for i in 6:
		c.avancar(0.05, Vector2(600.0, 570.0))
	expect(c._fragmentos.size() > 0 and not c._itens.any(func(it): return it["k"] == "ssf2_caixa"), "a caixa quebra em pedaços")
	# a sombra de aviso existe para os itens perigosos
	c.area("antecamara")
	c.criar("mc_tnt", Vector2(900.0, 200.0))
	c.avancar(0.05, Vector2(100.0, 570.0))
	expect(c._itens.back().has("alvo") and absf(float(c._itens.back()["alvo"]) - 570.0) < 1.0, "o item perigoso mostra onde vai cair")
	# bloco: quebra
	c.area("antecamara")
	c.criar("mc_pedra", Vector2(500.0, 540.0))
	var antes: int = c._fragmentos.size()
	for i in 40:
		c.avancar(0.05, Vector2(1200.0, 570.0))
	expect(c.contagem() == 0 or c._fragmentos.size() >= antes, "o bloco rachado se quebra em fragmentos")
	# gravidade invertida
	c.area("hub")
	c._prox_inverso = 0.0
	c.avancar(0.05, Vector2(600.0, 570.0))
	expect(c.inverso(), "a gravidade vira por uns segundos")
	c.criar("ssf2_estrela", Vector2(600.0, 700.0), true)
	var y0 := float((c._itens.back()["p"] as Vector2).y)
	for i in 6:
		c.avancar(0.05, Vector2(600.0, 570.0))
	expect(float((c._itens.back()["p"] as Vector2).y) < y0, "no modo invertido o item sobe")
	# casco: desliza pelo chão e ricocheteia nas bordas
	c.area("antecamara")
	c.criar("ssf2_casco", Vector2(900.0, 500.0))
	for i in 20:
		c.avancar(0.05, Vector2(1500.0, 100.0))
	var desliza := false
	for it in c._itens:
		if String(it["estado"]) == "desliza":
			desliza = true
	expect(desliza, "o casco desliza depois de pousar")
	var x_ant := 0.0
	var inverteu := false
	for i in 200:
		c.avancar(0.05, Vector2(1700.0, 100.0))
		for it in c._itens:
			if String(it["estado"]) == "desliza":
				var vx := float(it["vx"])
				if x_ant != 0.0 and signf(vx) != signf(x_ant):
					inverteu = true
				x_ant = vx
	expect(inverteu, "o casco ricocheteia na borda da área")
	# Pokébola: abre e solta um Pokémon
	c.area("hub")
	c._dados["areas"]["hub"]["taxa"] = 0.0  # sem outras Pokébolas atrapalhando a conta
	c.criar("ssf2_pokebola", Vector2(700.0, 540.0))
	for i in 25:
		c.avancar(0.05, Vector2(700.0, 570.0))
	expect(c._criaturas.size() == 1, "a Pokébola solta um Pokémon (%d)" % c._criaturas.size())
	for i in 80:
		c.avancar(0.05, Vector2(700.0, 570.0))
	expect(c._criaturas.is_empty(), "e ele some depois")
	# mini-evento de mundo: o piso vira grama/pedra do End por uns 10 s
	c.area("hub")
	c._prox_mundo = 0.0
	c.avancar(0.05, Vector2(700.0, 570.0))
	expect(c.mundo_ativo() != "", "um mundo invade (%s)" % c.mundo_ativo())
	for i in 260:
		c.avancar(0.05, Vector2(700.0, 570.0))
	expect(c.mundo_ativo() == "", "o mundo vai embora depois de 10 s")
	# a invasão da antecâmara tem letterbox e despeja itens de vários universos
	var sac := FakeSac.new()
	root.add_child(sac)
	c.sacrificio = sac
	c.area("antecamara")
	c.invasao()
	expect(c.invadindo() and sac.letter.back() > 0.0, "a invasão abre o letterbox")
	var universos := {}
	for i in 120:
		c.avancar(0.05, Vector2(600.0, 570.0))
		for it in c._itens:
			universos[it["d"]["universo"]] = true
	expect(universos.size() >= 3, "a invasão despeja itens de pelo menos 3 universos (%d)" % universos.size())
	expect(not c.invadindo() and sac.letter.back() == 0.0, "a invasão acaba e o letterbox fecha")
	# o Núcleo cospe itens para a esquerda
	c.area("final")
	expect(c.cuspir(Vector2(2480.0, 400.0)), "o Núcleo cospe um item")
	expect(float((c._itens.back()["v"] as Vector2).x) < 0.0 and float((c._itens.back()["v"] as Vector2).y) < 0.0, "para fora da porta, para a esquerda e para cima")
	sac.queue_free()
	# desligada, não nasce nada
	c.area("hub")
	c.ativa = false
	for i in 100:
		c.avancar(0.1, Vector2(600.0, 570.0))
	expect(c.contagem() == 0, "desligada, a chuva para")
	c.queue_free()
	fs.queue_free()
	await create_timer(0.4).timeout
	if falhas > 0:
		push_error("SUBSOLO_CHUVA falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_CHUVA ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
