extends SceneTree

# O palco "janelas" (assets/ssf2_janelas/palco_janelas.json, gerado por tools/ssf2/luta_palco_janelas.py): carrega,
# plataformas e chão dentro da câmera, entradas e renascimentos sobre uma superfície, as PNGs existem; e o computador
# contra o computador termina a partida nele (como o test_ssf2_cpu faz no Desk).

const Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const Partida := preload("res://scripts/ssf2/ssf2_partida.gd")
const CPU := preload("res://scripts/ssf2/ssf2_cpu.gd")
const RAIZ := "res://assets/ssf2_janelas/"

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not FileAccess.file_exists(RAIZ + "palco_janelas.json"):
		push_error("FALHOU: palco_janelas.json não existe (rode tools/ssf2/luta_palco_janelas.py)")
		quit(1)
		return
	for secao in ["_carrega", "_geometria", "_entradas_e_renascer", "_arquivos", "_cpu_contra_cpu"]:
		if call(secao) != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	if falhas > 0:
		push_error("SSF2_PALCO_JANELAS falhou: %d" % falhas)
		quit(1)
		return
	print("SSF2_PALCO_JANELAS ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)


func _carrega() -> bool:
	var p = Dados.palco_por_nome("janelas")
	expect(p != null, "o palco carrega")
	expect(p == Dados.palco_por_nome("janelas"), "o palco fica em cache")
	expect(p.superficies.size() >= 4, "chão e 3 plataformas (%d)" % p.superficies.size())
	expect(p.camadas.size() == 2, "fundo e janelas como camadas (%d)" % p.camadas.size())
	for c in p.camadas:
		expect(String(c["png"]).begins_with("res://assets/ssf2_janelas/"), "camada com caminho res:// (%s)" % String(c["png"]))
	expect(Dados.palco_por_nome("desk") == Dados.palco(), "palco() continua sendo o desk")
	return true


func _geometria() -> bool:
	var p = Dados.palco_por_nome("janelas")
	var plataformas := 0
	var solidos := 0
	for s in p.superficies:
		for ponta in [s["a"], s["b"]]:
			expect(p.limite_camera.has_point(ponta), "superfície %s dentro da câmera (%s)" % [str(s.get("peca", "")), str(ponta)])
		if String(s["tipo"]) == "plataforma":
			plataformas += 1
		else:
			solidos += 1
	expect(plataformas == 3 and solidos >= 1, "3 plataformas e o chão (%d, %d)" % [plataformas, solidos])
	expect(p.solido_em(Vector2(500, 600)), "dentro da barra de tarefas é sólido")
	expect(not p.solido_em(Vector2(500, 500)), "acima da barra não é sólido")
	return true


func _entradas_e_renascer() -> bool:
	var p = Dados.palco_por_nome("janelas")
	for grupo in [p.entradas, p.renascer]:
		for k in grupo:
			var e: Vector2 = grupo[k]
			var c: Dictionary = p.chao_sob(e.x, e.y, p.limite_ko.end.y, false)
			expect(not c.is_empty(), "%s %s tem uma superfície embaixo" % [k, str(e)])
			expect(p.limite_camera.has_point(e), "%s dentro da câmera" % k)
	for k in p.entradas:
		var e: Vector2 = p.entradas[k]
		var c: Dictionary = p.chao_sob(e.x, e.y - 1.0, e.y + 30.0, false)
		expect(not c.is_empty(), "a entrada %s está sobre uma superfície (a menos de 30)" % k)
	return true


func _arquivos() -> bool:
	for f in ["fundo.png", "janelas.png", "solido.png", "previa.png"]:
		expect(FileAccess.file_exists(RAIZ + f), "existe %s" % f)
	return true


func _cpu_contra_cpu() -> bool:
	var p = Partida.new(Dados.palco_por_nome("janelas"), ["estagiario", "meta_knight"], 2)
	var a = CPU.new(5, 1)
	var b = CPU.new(5, 101)
	var n := 0
	while n < 9000 and p.fase != "fim":
		p.passo([a.decidir(p, 0), b.decidir(p, 1)])
		n += 1
	expect(p.fase == "fim", "CPU contra CPU no palco janelas termina (fase %s em %d passos)" % [p.fase, n])
	expect(p.vencedor in [0, 1], "tem vencedor (%d)" % p.vencedor)
	return true
