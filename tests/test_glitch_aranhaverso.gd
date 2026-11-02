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
	expect(int(d["flashes"]) == 1 and float(d["red"]) > 0.0 and float(d["caps"]["split"]) < float(d["p"]["split"][1]), "a rajada conta como um flash e a separação tem teto menor no modo Reduzir efeitos")
	expect(float(d["caps"]["burst"]) == 0.0 and d["p"].has("burst"), "no modo Reduzir efeitos não há rajada de pontilhado nem estrela")
	_camadas_novas()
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


## As camadas novas: cacos, planos, cópias coloridas, troca de cor, rajada de quadrinho e estrela.
func _camadas_novas() -> void:
	var tam := Vector2(150.0, 150.0)
	var limpas_fraca := 0
	var limpas_forte := 0
	for f in 300:
		var fraca := Aranha.camadas(f, 0.1)
		var forte := Aranha.camadas(f, 1.0)
		limpas_fraca += 1 if bool(fraca["limpa"]) else 0
		limpas_forte += 1 if bool(forte["limpa"]) else 0
		expect(Aranha.camadas(f, 0.5) == Aranha.camadas(f, 0.5), "as camadas da mesma fase são iguais")
		expect(int(forte["copias"]) <= 4 and int(forte["recortes"]) <= 5 and int(forte["planos"]) <= 3, "os limites de camadas (fase %d)" % f)
		expect(int(fraca["planos"]) == 0, "glitch fraco não pinta planos")
		if not bool(forte["limpa"]):
			expect(int(forte["copias"]) >= 2, "fase com glitch tem ao menos 2 cópias")
	expect(limpas_fraca > limpas_forte and limpas_forte < 60, "quanto mais forte, menos fases limpas (%d fraca, %d forte)" % [limpas_fraca, limpas_forte])
	for f in 40:
		var cores := Aranha.cores_copias(f, 4)
		var vistas := {}
		for c in cores:
			vistas[c] = true
			expect(Aranha.PALETA.slice(0, 4).has(c), "as cópias usam só ciano, magenta, violeta e verde")
		expect(cores.size() == 4 and vistas.size() == 4, "as 4 cópias têm cores diferentes")
		for k in 4:
			var d: Vector2 = Aranha.deslocamento_copia(f, k, 6.0)
			expect(d == d.round() and d.length() <= 6.0 * 1.6 + 1.0, "a cópia %d se afasta no máximo 1,6x a separação" % k)
		var boas := 0
		for r in Aranha.recortes(f, tam, 5, 6.0):
			var pts: PackedVector2Array = r["pts"]
			var dentro := true
			for q in pts:
				dentro = dentro and absf(q.x) <= tam.x * 0.5 and absf(q.y) <= tam.y * 0.5
			expect(pts.size() >= 3 and pts.size() <= 5 and dentro, "o recorte fica dentro do sprite")
			expect(absf((r["off"] as Vector2).x) <= 12.5, "o recorte desloca no máximo 2x a separação")
			boas += 1 if not Geometry2D.triangulate_polygon(pts).is_empty() else 0
		expect(boas >= 3, "a maior parte dos recortes é um polígono desenhável (fase %d: %d de 5)" % [f, boas])
		for pl in Aranha.planos(f, tam, 3):
			expect((pl["linhas"] as Array).size() >= 2 and (pl["linhas"] as Array).size() <= 3 and (pl["cor"] as Color).a <= 0.8, "cada plano tem 2 a 3 linhas finas e é translúcido")
		var tr := Aranha.troca(f)
		expect(float(tr["y0"]) >= 0.0 and float(tr["y1"]) <= 1.0 and float(tr["y0"]) < float(tr["y1"]), "a troca de cor cobre uma parte do corpo")
		var pts := Aranha.estrela(f, Vector2.ZERO, 300.0, 120.0, 9)
		expect(pts.size() == 18, "a estrela tem 2 vértices por ponta")
		for k in 9:
			expect(pts[2 * k].length() > pts[2 * k + 1].length(), "a ponta da estrela passa do vale (fase %d)" % f)
	expect(Aranha.rajada(0, 1.0) == 1.0 and Aranha.rajada(1, 1.0) < 1.0 and Aranha.rajada(2, 1.0) < Aranha.rajada(1, 1.0), "a rajada enfraquece a cada quadro")
	expect(Aranha.rajada(3, 1.0) == 0.0 and Aranha.rajada(-1, 1.0) == 0.0 and Aranha.rajada(0, 0.0) == 0.0 and Aranha.rajada(0, 0.49) == 0.0, "sem rajada depois dos 3 quadros nem com burst baixo")
	var anterior := -1.0
	for i in 11:
		var r := Aranha.raio_ponto(float(i) / 10.0, 1.0)
		expect(r >= anterior and r <= 0.95, "os pontos crescem do centro para a borda e cabem na grade")
		anterior = r
	expect(Aranha.raio_ponto(0.5, 0.0) == 0.0, "sem força, sem pontilhado")

