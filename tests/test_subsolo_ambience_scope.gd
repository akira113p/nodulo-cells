extends SceneTree

const Ambience := preload("res://scripts/subsolo/subsolo_ambience.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var amb: Node = Ambience.new()
	root.add_child(amb)
	await process_frame

	amb.area("corredor_racks")
	var racks: Dictionary = amb.alvos()
	expect(float(racks["maquina"]) > -60.0, "racks mantêm cama mecânica")
	expect(float(racks["eletricidade"]) > -60.0, "racks têm energia reativa")
	amb.area("fuga")
	var fuga: Dictionary = amb.alvos()
	expect(float(fuga["fogo"]) > float(fuga["maquina"]), "fogo domina o mix da fuga")
	expect(amb.evento("eletricidade", 0.5), "curto usa som existente")
	expect(amb.evento("impacto_pequeno", 0.5), "fragmento usa som existente")
	expect(amb.evento("explosao_grande", 1.0), "explosão importante usa som existente")
	expect(amb.camadas_evento("explosao_grande") == 3 and amb.camadas_evento("explosao_pequena") == 1, "explosão grande combina impacto, detritos e Hit 1")
	var hit_db := -80.0
	for player in amb.get("_pool"):
		if player.stream != null and absf(player.stream.get_length() - 2.13) < 0.08:
			hit_db = player.volume_db
	expect(hit_db >= -8.0, "Hit 1 permanece audível sob a explosão principal")
	expect(not amb.evento("alarme", 1.0), "não adiciona sirene omitida")
	expect(not amb.evento("terminal", 1.0), "não adiciona terminal omitido")
	amb.area("final")
	amb.atualizar(0.2, 0.0)
	expect(amb.area_atual() == "final", "final recebe fade ambiental próprio")

	var fonte := FileAccess.get_file_as_string("res://scripts/subsolo/subsolo_ambience.gd")
	expect(not fonte.contains("assets/audio/subsolo_fx"), "mix não carrega áudio dos samplers")
	expect(not fonte.contains('"agua"') and not fonte.contains('"klaxon"') and not fonte.contains('"post"'), "itens omitidos ficam fora do mix")

	amb.parar()
	expect(amb.area_atual() == "", "mix encerra ao sair do Data Center")
	amb.queue_free()
	await create_timer(0.4).timeout
	if falhas > 0:
		push_error("SUBSOLO_AMBIENCE_SCOPE falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_AMBIENCE_SCOPE ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
