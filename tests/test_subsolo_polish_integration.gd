extends SceneTree

var falhas := 0


func _initialize() -> void:
	var fonte := FileAccess.get_file_as_string("res://scripts/subsolo/subsolo.gd")
	expect(fonte.contains('preload("res://scripts/subsolo/subsolo_polish.gd")'), "Subsolo carrega o compositor original")
	expect(fonte.contains("polimento.configurar(id, a)"), "cada área configura o compositor")
	expect(fonte.contains("polimento.atualizar("), "o compositor acompanha jogador e tempo")
	expect(fonte.contains("polimento.explosao("), "explosões recebem fragmentos e resíduos")
	expect(fonte.contains("polimento.solicitar_tremor("), "impacto usa tremor por distância")
	expect(fonte.contains('if area_id == "final":'), "a área final atualiza o fade ambiental")
	expect(not fonte.contains("vfx.ambiente("), "atlases de sampler não são usados no ambiente")
	expect(not fonte.contains("vfx.falha_maquina("), "falha de máquina não usa derivados externos")
	expect(not fonte.contains('ambiencia.evento("alarme")'), "não adiciona sirene omitida")
	expect(not fonte.contains('ambiencia.evento("entrada"'), "não adiciona sons de interface omitidos")
	var fonte_vfx := FileAccess.get_file_as_string("res://scripts/subsolo/subsolo_vfx.gd")
	expect(not fonte_vfx.contains('var calor := _fx_arte.entry("fire_heat_haze")'), "parede usa a distorção original, não o atlas de referência")
	if falhas > 0:
		push_error("SUBSOLO_POLISH_INTEGRATION falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_POLISH_INTEGRATION ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
