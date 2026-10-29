extends SceneTree

# Computador das lutas do SSF2: CPU contra CPU termina a partida, volta ao palco depois de lançado e o nível
# muda o quanto ele ataca.

const Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const Motor := preload("res://scripts/ssf2/ssf2_motor.gd")
const Partida := preload("res://scripts/ssf2/ssf2_partida.gd")
const CPU := preload("res://scripts/ssf2/ssf2_cpu.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for secao in ["_cpu_contra_cpu", "_volta_ao_palco", "_nivel_importa"]:
		if call(secao) != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	if falhas > 0:
		push_error("SSF2_CPU falhou: %d" % falhas)
		quit(1)
		return
	print("SSF2_CPU ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)


func _luta(chefe: String, nivel: int, semente: int, maximo: int) -> Dictionary:
	var p = Partida.new(Dados.palco(), ["estagiario", chefe], 2)
	var a = CPU.new(5, semente)
	var b = CPU.new(nivel, semente + 100)
	var n := 0
	while n < maximo and p.fase != "fim":
		p.passo([a.decidir(p, 0), b.decidir(p, 1)])
		n += 1
	return {"partida": p, "passos": n}


func _cpu_contra_cpu() -> bool:
	for caso in [["meta_knight", 5], ["ganondorf", 6]]:
		var r := _luta(String(caso[0]), int(caso[1]), 1, 9000)
		var p = r["partida"]
		expect(p.fase == "fim", "%s nível %d × estagiário nível 5 termina em 5 min (fase %s em %d passos, vidas %d × %d)"
			% [caso[0], caso[1], p.fase, int(r["passos"]), p.lutadores[0].vidas, p.lutadores[1].vidas])
	return true


func _volta_ao_palco() -> bool:
	var voltou := 0
	for semente in 10:
		var p = Partida.new(Dados.palco(), ["estagiario", "ganondorf"], 2)
		p.fase = "luta"
		var g = p.lutadores[1]
		var borda: Vector2 = Dados.palco().bordas[0].pos
		g.posicionar(Vector2(borda.x + 40.0, borda.y))
		g.dano = 60.0
		var golpe := Motor.ataque_completo({"damage": 8, "direction": 35, "power": 60, "kbConstant": 70})
		golpe["isForward"] = false
		golpe["xloc"] = g.pos.x + 20.0
		golpe["yloc"] = g.pos.y
		g.receber_golpe(golpe, null)
		var cpu = CPU.new(5, semente)
		var saiu := false
		var ok := false
		for i in 600:
			p.passo([Dados.entrada_vazia(), cpu.decidir(p, 1)])
			if g.pos.x < borda.x - 10.0:
				saiu = true
			if saiu and g.no_chao and g.pos.x > borda.x and g.vidas == 2:
				ok = true
				break
			if g.vidas < 2:
				break
		if ok:
			voltou += 1
	expect(voltou >= 8, "o CPU volta ao palco em 8 de 10 sementes (voltou em %d)" % voltou)
	return true


func _golpes(nivel: int) -> int:
	var p = Partida.new(Dados.palco(), ["estagiario", "meta_knight"], 2)
	p.fase = "luta"
	var cpu = CPU.new(nivel, 7)
	var conta := 0
	var antes := ""
	for i in 1800:
		p.passo([Dados.entrada_vazia(), cpu.decidir(p, 1)])
		var g: String = p.lutadores[1].golpe_atual
		if g != "" and g != antes:
			conta += 1
		antes = g
		if p.fase != "luta":
			break
	return conta


func _nivel_importa() -> bool:
	var um := _golpes(1)
	var nove := _golpes(9)
	expect(um < nove, "o nível 1 golpeia menos que o 9 (%d × %d)" % [um, nove])
	return true
