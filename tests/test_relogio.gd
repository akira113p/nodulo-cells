extends SceneTree

# O relógio do Dia 1 (scripts/sistema/relogio.gd) e o voo das células até o HUD (celulas_logica.voo).

const Relogio := preload("res://scripts/sistema/relogio.gd")
const Celulas := preload("res://scripts/andares/celulas_logica.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	expect(Relogio.hora_da_fase(1) == "08:50", "a chegada é às 08:50")
	expect(Relogio.hora_da_fase(7) == "23:59", "o Núcleo é à meia-noite")
	var anterior := -1
	for fase in range(1, 8):
		var h: String = Relogio.hora_da_fase(fase)
		var minutos := int(h.get_slice(":", 0)) * 60 + int(h.get_slice(":", 1))
		expect(minutos > anterior, "a hora da fase %d vem depois da anterior (%s)" % [fase, h])
		anterior = minutos
	expect(Relogio.hora_da_fase(0) == "08:50" and Relogio.hora_da_fase(99) == "23:59", "fases fora da faixa não quebram")
	var o := Vector2(640, 300)
	var d := Vector2(100, 112)
	expect(Celulas.voo(o, d, 0.0) == o, "o voo começa na origem")
	expect(Celulas.voo(o, d, 1.0).is_equal_approx(d), "e termina no destino")
	var meio: Vector2 = Celulas.voo(o, d, 0.5)
	var reta: Vector2 = o.lerp(d, 0.5)
	expect(meio.y < reta.y, "no meio do voo a célula passa acima da reta (arco)")
	if falhas > 0:
		push_error("RELOGIO falhou: %d" % falhas)
		quit(1)
		return
	print("RELOGIO ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
