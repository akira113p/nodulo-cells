extends SceneTree

const Vfx := preload("res://scripts/subsolo/subsolo_vfx.gd")
const Fuga := preload("res://scripts/subsolo/subsolo_fuga.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var v := Vfx.new()
	root.add_child(v)
	await process_frame
	var fuga := Fuga.new(Mapa.area("fuga"), 320.0, 7)
	var tempo := 2.75
	var perigo := fuga.fogo_x(tempo)
	v.definir_parede_fogo(true, perigo, 900.0)
	v.parede_fogo(perigo, 900.0, tempo)
	expect(is_equal_approx(v.parede_fogo_x(), perigo), "VFX usa exatamente o x da autoridade Fuga")

	var a: Dictionary = v.amostra_parede(900.0, tempo)
	var b: Dictionary = v.amostra_parede(900.0, tempo)
	expect(a == b, "fases e posições são determinísticas")
	var primarias: Array = a.get("primarias", [])
	expect(primarias.size() >= 20, "a coluna alta tem chamas suficientes (%d)" % primarias.size())
	var maior_gap := 0.0
	for i in range(1, primarias.size()):
		maior_gap = maxf(maior_gap, float(primarias[i]["y"]) - float(primarias[i - 1]["y"]))
	expect(float(primarias.front()["y"]) <= 0.0, "parede começa antes do topo")
	expect(float(primarias.back()["y"]) >= 900.0, "parede passa do rodapé")
	expect(maior_gap <= 46.0, "não há buraco vertical entre chamas (%.1f)" % maior_gap)

	v.reduzido = true
	var reduzida: Dictionary = v.amostra_parede(900.0, tempo)
	expect((reduzida["primarias"] as Array).size() == primarias.size(), "reduzido preserva a frente de perigo")
	expect((reduzida["secundarias"] as Array).size() < (a["secundarias"] as Array).size(), "reduzido corta chamas secundárias")
	expect((reduzida["brasas"] as Array).is_empty(), "reduzido remove brasas decorativas")

	v.definir_parede_fogo(false, perigo, 900.0)
	expect(not v.parede_fogo_ativa(), "parede pode ser desligada fora da fuga")
	var subsolo := FileAccess.get_file_as_string("res://scripts/subsolo/subsolo.gd")
	expect(not subsolo.contains("_t_chama"), "spawn aleatório antigo foi removido")
	expect(not subsolo.contains("for k in 14"), "retângulos laranja antigos foram removidos")

	v.queue_free()
	await process_frame
	if falhas > 0:
		push_error("SUBSOLO_FIRE_WALL falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_FIRE_WALL ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
