extends SceneTree

# Sem janelas falsas, cursor, tela de erro, contador de FPS, conquista, debug nem telas de carregamento do GTA
# na distorção da realidade (o usuário não gosta: parecem interface de computador / tela do nada).

const Defs := preload("res://scripts/glitch/glitch_defs.gd")
const Rifts := preload("res://scripts/glitch/glitch_rifts.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for id in ["fake_error_window", "fake_bsod", "achievement_gag", "cursor_ghost", "fps_counter_bug", "debug_leak"]:
		expect(not Defs.DEFS.has(id), "%s saiu do catálogo" % id)
	for id in ["text_corrupt", "hud_shake_offset", "speaker_swap", "rgb_split", "wave_warp", "gravity_flip", "bitcrush"]:
		expect(Defs.DEFS.has(id), "%s continua no catálogo" % id)
	var por_kind := {}
	for id in Defs.DEFS:
		var k := String(Defs.DEFS[id]["kind"])
		por_kind[k] = int(por_kind.get(k, 0)) + 1
	expect(int(por_kind.get("ui", 0)) == 3, "só 3 efeitos de interface restam (%d)" % int(por_kind.get("ui", 0)))
	expect(Defs.validate(Defs.DEFS).is_empty(), "o catálogo continua válido")

	var lista := ["a/loadsc1.png", "b/fogo.png", "c/loadsc13_x.png"]
	expect(Rifts.sem_telas_de_carregamento(lista) == ["b/fogo.png"], "os rasgos não usam telas de carregamento")

	var ui := FileAccess.get_file_as_string("res://scripts/glitch/glitch_ui.gd")
	for ruim in ["cursor", "_bsod", "_windows", "_ach", "fake_"]:
		expect(not ui.contains(ruim), "glitch_ui.gd não tem mais '%s'" % ruim)
	var timeline := FileAccess.get_file_as_string("res://assets/glitch/timeline.json")
	expect(not timeline.contains("\"do\": \"gag\"") and not timeline.contains("\"do\":\"gag\""), "a linha do tempo não tem mais gags de janela/conquista")

	if falhas > 0:
		push_error("GLITCH_LIMPEZA falhou: %d" % falhas)
		quit(1)
		return
	print("GLITCH_LIMPEZA ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
