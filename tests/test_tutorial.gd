extends SceneTree

# O tutorial do primeiro dia (scripts/sistema/tutorial.gd + sistema.gd): o progresso de cada passo é pura lógica; os quatro passos vão em
# ordem (correr, pulo duplo, rolar, conversar) com um "muito bem" que ignora a entrada; Tab pula; ao acabar o jogo lembra que foi feito;
# só começa depois de a recepção ficar livre um instante e nunca com algo aberto.

const Tutorial := preload("res://scripts/sistema/tutorial.gd")
const Opcoes := preload("res://scripts/sistema/opcoes.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")
const OPC := "user://opcoes_tutorial_teste.cfg"

var falhas := 0
var game: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_puro()
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var s: Node = game.sistema
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OPC))
	s.caminho_opcoes = OPC
	s.grava_opcoes = true
	s.recarregar_opcoes()
	expect(not bool(s.opcoes["tutorial_visto"]), "no começo o tutorial ainda não foi feito")

	# os quatro passos, em ordem
	var t: Node = s.iniciar_tutorial()
	expect(t != null and s.iniciar_tutorial() == t and t.passo == 0, "um tutorial só, no primeiro passo")
	t.alimentar({"correr": true}, 0.5)
	expect(t.passo == 0, "correr 0,5 s não basta")
	t.alimentar({"correr": false}, 0.5)
	t.alimentar({"correr": true}, 0.4)
	expect(t.passo == 1, "0,9 s correndo (somados) conclui o passo 1")
	t.alimentar({"pular": true}, 0.1)
	expect(t.acum == 0.0, "durante o 'muito bem' a entrada é ignorada")
	t.alimentar({}, 0.8)
	t.alimentar({"pular": true}, 0.1)
	expect(t.passo == 1 and t.acum == 1.0, "um pulo é meio passo")
	t.alimentar({"pular": true}, 0.1)
	expect(t.passo == 2, "o pulo duplo conclui o passo 2")
	t.alimentar({}, 0.8)
	t.alimentar({"rolar": true}, 0.1)
	expect(t.passo == 3, "rolar conclui o passo 3")
	t.alimentar({}, 0.8)
	t.alimentar({"falar": true}, 0.1)
	expect(t.terminado() and t._fim >= 0.0, "conversar conclui o último passo e mostra o 'pronto'")
	t.alimentar({}, 1.0)
	expect(s.tutorial != null, "a mensagem final fica um instante")
	t.alimentar({}, 1.5)
	await process_frame
	expect(s.tutorial == null and bool(s.opcoes["tutorial_visto"]) and bool(Opcoes.ler(OPC)["tutorial_visto"]), "acabou: o jogo lembra e grava que o tutorial foi feito")

	# Tab pula
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OPC))
	s.recarregar_opcoes()
	t = s.iniciar_tutorial()
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	t._input(tab)
	await process_frame
	expect(s.tutorial == null and bool(Opcoes.ler(OPC)["tutorial_visto"]), "Tab pula o tutorial e ele não volta")

	# quando começa
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OPC))
	s.recarregar_opcoes()
	s.tutorial_ativo = true
	game.load_room(0, 140.0)
	game.dialogue_active = true
	for k in 5:
		s._checar_tutorial(0.5)
	expect(s.tutorial == null, "com diálogo aberto o tutorial não começa")
	game.dialogue_active = false
	s._checar_tutorial(0.5)
	s._checar_tutorial(0.5)
	expect(s.tutorial == null, "1 s de recepção livre ainda é pouco")
	s._checar_tutorial(0.6)
	expect(s.tutorial != null, "depois de 1,5 s livre o tutorial começa")
	s.tutorial.pular()
	await process_frame
	s._checar_tutorial(2.0)
	expect(s.tutorial == null, "feito uma vez, não volta")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OPC))
	s.recarregar_opcoes()
	s.tutorial_ativo = true
	game.load_room(1, 230.0)
	for k in 5:
		s._checar_tutorial(0.5)
	expect(s.tutorial == null, "fora da recepção o tutorial não começa")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(OPC))
	game.queue_free()
	await create_timer(0.4).timeout
	if falhas > 0:
		push_error("TUTORIAL falhou: %d" % falhas)
		quit(1)
		return
	print("TUTORIAL ok")
	quit(0)


func _puro() -> void:
	var correr: Dictionary = Tutorial.PASSOS[0]
	expect(Tutorial.somar(correr, 0.0, {"correr": true}, 0.5) == 0.5, "correr soma o tempo")
	expect(Tutorial.somar(correr, 0.3, {"correr": false}, 0.5) == 0.3, "parado, nada muda")
	expect(Tutorial.somar(correr, 0.3, {"pular": true}, 0.5) == 0.3, "pular não conta como correr")
	expect(not Tutorial.completo(correr, 0.79) and Tutorial.completo(correr, 0.8), "correr pede 0,8 s")
	var pular: Dictionary = Tutorial.PASSOS[1]
	expect(Tutorial.somar(pular, 0.0, {"pular": true}, 0.5) == 1.0, "cada toque no pulo soma um (não o tempo)")
	expect(not Tutorial.completo(pular, 1.0) and Tutorial.completo(pular, 2.0), "o pulo duplo pede dois toques")
	var ids: Array = []
	for p in Tutorial.PASSOS:
		ids.append(p["id"])
	expect(ids == ["correr", "pular", "rolar", "falar"], "os passos: correr, pular, rolar, falar")


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
