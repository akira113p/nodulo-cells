extends SceneTree

const MAIN_SCENE := preload("res://scenes/main.tscn")

const CLIPES := {
	"bass_drop_1": 2.12,
	"riser_2": 3.80,
	"riser_3": 5.83,
	"swoosh_3": 0.51,
	"downer_1": 4.40,
	"hit_1": 2.13,
}

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for nome in CLIPES:
		var caminho := "res://assets/audio/dc_sfx/cinematic/%s.ogg" % nome
		var stream := load(caminho) as AudioStream
		expect(stream != null, "%s precisa ser importado como áudio" % nome)
		if stream != null:
			expect(absf(stream.get_length() - float(CLIPES[nome])) < 0.08, "%s mantém o recorte aprovado" % nome)

	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()

	var sfx = game.dc_sfx
	expect(sfx.has_method("play_cinematic"), "DcSfx oferece uma voz dedicada aos acentos cinematográficos")
	expect(sfx.has_method("cinematic_cue"), "DcSfx expõe o acento ativo para diagnóstico")
	expect(sfx.has_method("elevator_cinematic_cue"), "a descida decide o acento sem depender de reprodução aleatória")
	if sfx.has_method("elevator_cinematic_cue"):
		expect(sfx.elevator_cinematic_cue("descer", -1) == "cinematic/riser_2", "primeira descida ao Subsolo usa Riser 2")
		expect(sfx.elevator_cinematic_cue("subsolo", -1) == "", "respawn no Subsolo não repete o riser")
		expect(sfx.elevator_cinematic_cue("descer", 2) == "", "elevadores comuns não usam o riser do Subsolo")

	if sfx.has_method("play_cinematic") and sfx.has_method("cinematic_cue"):
		sfx.play_cinematic("cinematic/swoosh_3")
		expect(sfx.cinematic_cue() == "cinematic/swoosh_3", "o player dedicado registra o swoosh em reprodução")
		var accent := sfx.get_node("AcentoCinematografico") as AudioStreamPlayer
		expect(accent.volume_db >= -6.0, "o swoosh fica próximo do jingle em vez de desaparecer no mix")
		sfx.play_cinematic("cinematic/riser_2")
		expect(accent.volume_db >= -8.0, "o riser do elevador supera o ruído contínuo da cabine")
		sfx.stop_cinematic()
		game.dc_fx.phase_burst()
		expect(sfx.cinematic_cue() == "cinematic/swoosh_3", "concluir uma fase dispara o Swoosh 3 uma única vez")

	game.queue_free()
	for _frame in 8:
		await process_frame
	if falhas == 0:
		print("CINEMATIC_SFX PASS")
		quit(0)
	else:
		push_error("CINEMATIC_SFX falhou: %d" % falhas)
		quit(1)


func expect(condicao: bool, mensagem: String) -> void:
	if not condicao:
		falhas += 1
		push_error("FALHOU: " + mensagem)
