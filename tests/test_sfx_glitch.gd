extends SceneTree

# Sons de glitch (scripts/sistema/sfx_glitch.gd + data/glitch_sfx.json): os seis arquivos existem e a tabela de durações confere com eles,
# todo efeito da tabela está no catálogo de glitches, e `escolher` dá o som certo, mais alto com a intensidade, 6 dB mais baixo no modo
# Reduzir efeitos, e a subida do spider_verse só nos efeitos longos, atrasada para terminar junto com ele.

const Sfx := preload("res://scripts/sistema/sfx_glitch.gd")
const Defs := preload("res://scripts/glitch/glitch_defs.gd")
const Arquivos := preload("res://scripts/sistema/arquivos.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var t: Dictionary = Sfx.carregar()
	expect(not t.is_empty(), "a tabela carrega")
	for id in ["1", "2", "3", "4", "5", "6"]:
		var s := Arquivos.audio(String(t["arquivos"].get(id, "")))
		expect(s != null, "o som %s existe" % id)
		if s != null:
			expect(absf(s.get_length() - float(t["duracoes"][id])) < 0.05, "a duração do som %s confere (%.2f)" % [id, s.get_length()])
	for efeito in t["efeitos"]:
		expect(Defs.DEFS.has(efeito), "%s está no catálogo de glitches" % efeito)
		for c in t["efeitos"][efeito]["clips"]:
			expect(int(c) >= 1 and int(c) <= 6, "%s usa só os sons 1 a 6" % efeito)
	expect(Sfx.escolher(t, "nao_existe", 1.0, 0.5, 0.5, false).is_empty(), "efeito sem som devolve vazio")
	expect(Sfx.escolher(t, "static_burst", 1.0, 0.5, 0.5, false).is_empty(), "os efeitos que já têm som próprio ficam de fora")
	var a: Array = Sfx.escolher(t, "rgb_split", 0.4, 0.0, 0.5, false)
	expect(a.size() == 1 and int(a[0]["clip"]) == 1 and float(a[0]["atraso"]) == 0.0, "rgb_split toca o som 1 na hora")
	var baixo: Array = Sfx.escolher(t, "rgb_split", 0.4, 0.5, 0.0, false)
	var alto: Array = Sfx.escolher(t, "rgb_split", 0.4, 0.5, 1.0, false)
	var reduzido: Array = Sfx.escolher(t, "rgb_split", 0.4, 0.5, 1.0, true)
	expect(float(alto[0]["db"]) > float(baixo[0]["db"]), "mais intensidade, mais volume")
	expect(is_equal_approx(float(alto[0]["db"]) - float(reduzido[0]["db"]), 6.0), "Reduzir efeitos tira 6 dB")
	expect(float(alto[0]["db"]) <= 0.0, "nunca passa de 0 dB (o limitador do Master cuida do resto)")
	var visto := {}
	for s in [0.0, 0.3, 0.6, 0.99]:
		visto[int(Sfx.escolher(t, "block_corrupt", 0.4, s, 0.5, false)[0]["clip"])] = true
	expect(visto.has(1) and visto.has(2) and visto.size() == (t["efeitos"]["block_corrupt"]["clips"] as Array).size() and visto.size() >= 3, "o sorteio passa por todos os sons do efeito, e cada efeito tem 3 ou mais para variar")
	expect(Sfx.escolher(t, "spider_verse", 0.6, 0.5, 0.5, false).size() == 1, "spider_verse curto toca só a pancada")
	var longo: Array = Sfx.escolher(t, "spider_verse", 3.0, 0.5, 0.5, false)
	expect(longo.size() == 2 and (t["efeitos"]["spider_verse"]["clips"] as Array).map(func(c): return int(c)).has(int(longo[0]["clip"])) and int(longo[1]["clip"]) == 4, "spider_verse longo toca a pancada e a subida")
	expect(absf(float(longo[1]["atraso"]) - (3.0 - 1.55)) < 0.01, "a subida termina junto com o efeito")
	expect(float(Sfx.escolher(t, "spider_verse", 1.3, 0.5, 0.5, false)[1]["atraso"]) == 0.0, "efeito mais curto que a subida começa a subida na hora")
	if falhas > 0:
		push_error("SFX GLITCH falhou: %d" % falhas)
		quit(1)
		return
	print("SFX GLITCH ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
