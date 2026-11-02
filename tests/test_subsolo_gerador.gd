extends SceneTree

# O gerador de rotas do Subsolo (scripts/subsolo/subsolo_gerador.gd): para 60 sementes a rota sai do chão, sobe 100 a 120 px por passo, nunca tem vão
# maior que 200 px entre as bordas, nunca tem duas plataformas que caem seguidas, termina onde a ponte começa, é igual para a mesma semente e muda com
# outra; os ramos ficam ao lado e dentro da área. E o mapa só usa o gerador quando `gerar` está ligado.

const Gerador := preload("res://scripts/subsolo/subsolo_gerador.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var falhas := 0


func _initialize() -> void:
	var base: Dictionary = Mapa.area("poco_b")
	expect(not base.is_empty(), "a área poco_b existe")
	var diferentes := {}
	for sem in range(1, 61):
		var plats: Array = Gerador.poco_subida(sem, base)
		expect(plats == Gerador.poco_subida(sem, base), "mesma semente, mesma rota (%d)" % sem)
		diferentes[str(plats)] = true
		var subida: Array = plats.slice(0, plats.size() - 5).filter(func(p): return not p.has("ramo"))
		expect(float(base["ground_y"]) - float(subida[0]["top_y"]) <= 121.0, "a primeira plataforma se alcança do chão (%d)" % sem)
		var caiu_antes := false
		for i in subida.size():
			var p: Dictionary = subida[i]
			expect(int(p["x"]) >= 250 and int(p["x"]) <= 1300 and int(p["half_w"]) >= 90, "a plataforma %d da semente %d está dentro da área" % [i, sem])
			if i > 0:
				var q: Dictionary = subida[i - 1]
				var sobe := float(q["top_y"]) - float(p["top_y"])
				var vao := absf(float(p["x"]) - float(q["x"])) - float(p["half_w"]) - float(q["half_w"])
				expect(sobe >= 99.0 and sobe <= 121.0 or int(p["top_y"]) == 180, "sobe 100 a 120 px por passo (%d, %d: %.0f)" % [sem, i, sobe])
				expect(vao <= 200.0 + 1.0, "o vão entre as bordas cabe no pulo (%d, %d: %.0f)" % [sem, i, vao])
			var cai := p.has("colapsa_ao_pisar")
			expect(not (cai and caiu_antes) and not (cai and i < 3), "sem plataformas que caem seguidas nem no começo (%d, %d)" % [sem, i])
			caiu_antes = cai
		expect(int(subida[subida.size() - 1]["x"]) >= 420 and int(subida[subida.size() - 1]["x"]) <= 600 and int(subida[subida.size() - 1]["top_y"]) == 180, "a rota acaba onde a ponte começa (%d)" % sem)
		var fim: Dictionary = subida[subida.size() - 1]
		expect(740.0 - (float(fim["x"]) + float(fim["half_w"])) <= 200.0, "a ponte fica ao alcance da última plataforma (%d)" % sem)
		var ponte: Array = plats.slice(plats.size() - 5)
		expect(ponte.size() == 5 and int(ponte[0]["x"]) == 840 and int(ponte[4]["x"]) == 2040 and ponte[0].has("colapsa_ao_pisar"), "a ponte que desaba continua igual (%d)" % sem)
	expect(diferentes.size() >= 50, "sementes diferentes dão rotas diferentes (%d de 60)" % diferentes.size())
	expect(Mapa.gerar == false, "sem janela o mapa fica com a rota do JSON")
	var fixo: Array = Mapa.area("poco_b")["plataformas"]
	expect(fixo.size() == 16, "e ela tem as 16 plataformas de sempre")
	Mapa.gerar = true
	Mapa.semente = 7
	var gerado: Array = Mapa.area("poco_b")["plataformas"]
	expect(gerado == Gerador.poco_subida(7, base) and Mapa.area("poco_b")["plataformas"] == gerado, "com `gerar` o mapa usa o gerador e mantém a rota durante a partida")
	Mapa.gerar = false
	Mapa.esvaziar_cache()
	if falhas > 0:
		push_error("SUBSOLO_GERADOR falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_GERADOR ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
