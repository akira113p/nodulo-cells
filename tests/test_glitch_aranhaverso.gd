extends SceneTree

# O glitch do personagem no estilo Aranhaverso (scripts/glitch/glitch_aranhaverso.gd + glitch_defs.gd): as contas são determinísticas, o
# deslocamento é em pixels inteiros, as faixas cabem no sprite, o glitch pede mais e dura mais com a intensidade e entra no catálogo
# (válido, com teto menor no modo Reduzir efeitos e sem flashes).

const Aranha := preload("res://scripts/glitch/glitch_aranhaverso.gd")
const Defs := preload("res://scripts/glitch/glitch_defs.gd")
const Manager := preload("res://scripts/glitch/glitch_manager.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	expect(Aranha.fase(0.0, 10.0) == 0 and Aranha.fase(0.35, 10.0) == 3 and Aranha.fase(1.0, 0.0) == 1, "a fase troca fps vezes por segundo")
	expect(Aranha.deslocamento(7, 6.0) == Aranha.deslocamento(7, 6.0), "mesma fase, mesmo deslocamento")
	var variou := false
	for f in 40:
		var d: Vector2 = Aranha.deslocamento(f, 6.0)
		expect(d == d.round() and d.length() <= 6.5, "deslocamento em pixels inteiros e no máximo a separação (fase %d)" % f)
		variou = variou or d != Aranha.deslocamento(0, 6.0)
	expect(variou, "as fases não repetem o mesmo deslocamento")
	expect(Aranha.deslocamento(3, 0.0) == Vector2.ZERO, "sem separação, sem deslocamento")
	var fatias := 0
	for f in 200:
		if Aranha.fatia(f, 6.0):
			fatias += 1
		expect(not Aranha.fatia(f, 1.0), "separação pequena nunca fatia")
	expect(fatias > 50 and fatias < 130, "cerca de 45%% das fases fatiam (%d de 200)" % fatias)
	var altura := 40.0
	for f in 30:
		var soma := 0.0
		for fx in Aranha.faixas(f, altura, 6.0):
			expect(float(fx["y"]) >= 0.0 and float(fx["y"]) + float(fx["h"]) <= altura + 0.01, "a faixa cabe no sprite")
			expect(absf(float(fx["dx"])) <= 12.0, "a faixa escorrega no máximo 2x a separação")
			soma += float(fx["h"])
		expect(soma < altura, "nem todo o corpo é fatiado")
	expect(Aranha.intervalo(1.0) < Aranha.intervalo(0.0) and Aranha.chance(1.0) > Aranha.chance(0.0) and Aranha.duracao(1.0, 0.5) > Aranha.duracao(0.0, 0.5), "quanto maior a intensidade, mais pede e mais dura")
	# catálogo
	expect(Defs.DEFS.has("spider_verse") and Defs.validate(Defs.DEFS).is_empty(), "o efeito está no catálogo e o catálogo é válido")
	var d: Dictionary = Defs.DEFS["spider_verse"]
	expect(int(d["flashes"]) == 0 and float(d["red"]) > 0.0 and float(d["caps"]["split"]) < float(d["p"]["split"][1]), "sem flashes e com teto menor no modo Reduzir efeitos")
	var m: Node = Manager.new()
	m.setup_headless()
	var fx: Dictionary = m.request("spider_verse", {"i": 0.6})
	expect(not fx.is_empty() and m.count_of("spider_verse") == 1, "o gerenciador aceita o efeito")
	m.free()
	var m2: Node = Manager.new()
	m2.setup_headless()
	expect(m2.request("spider_verse", {"i": 0.01}).is_empty(), "abaixo da intensidade mínima ele não entra sem ser forçado")
	m2.free()
	if falhas > 0:
		push_error("ARANHAVERSO falhou: %d" % falhas)
		quit(1)
		return
	print("ARANHAVERSO ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
