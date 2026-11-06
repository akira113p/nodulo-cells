extends SceneTree

const Assets := preload("res://scripts/subsolo/subsolo_fx_assets.gd")
const Ambience := preload("res://scripts/subsolo/subsolo_ambience.gd")
const Polish := preload("res://scripts/subsolo/subsolo_polish.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

const VISUAIS := [
	"smoke_wisp", "grinder_sparks", "plume_rock_shatter", "plume_wood_splinters",
	"pyre_firestorm_wall", "pyre_siege_detonation",
]
const SONS: Array[String] = []
const SHADERS: Array[String] = []

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var assets := Assets.new()
	expect(assets.carregar(), "manifesto selecionado de VFX carrega")
	for id in VISUAIS:
		expect(assets.texture(id) is Texture2D, "VFX %s carrega" % id)
	for id in SONS:
		expect(assets.audio(id) is AudioStream, "SFX %s carrega" % id)
	for id in SHADERS:
		expect(assets.shader(id) is Shader, "shader %s compila" % id)

	var v: Node2D = Polish.new()
	root.add_child(v)
	await process_frame
	v.configurar("corredor_racks", Mapa.area("corredor_racks"))
	var a: Dictionary = v.amostra(Vector2(1200.0, 570.0), 2.5)
	var b: Dictionary = v.amostra(Vector2(1200.0, 570.0), 2.5)
	expect(a == b, "amostragem ambiental é determinística")
	expect((a["vendor"] as Array).any(func(e): return String(e["id"]) == "smoke_wisp"), "PLUME participa da atmosfera dos racks")

	v.configurar("fuga", Mapa.area("fuga"))
	v.definir_fogo(true, 1500.0)
	var fuga: Dictionary = v.amostra(Vector2(1800.0, 570.0), 8.0)
	expect((fuga["vendor"] as Array).any(func(e): return String(e["id"]) == "pyre_firestorm_wall"), "PYRECAST participa da parede de fogo")
	var normal_count := (fuga["vendor"] as Array).size()
	v.reduzido = true
	var reduzida: Dictionary = v.amostra(Vector2(1800.0, 570.0), 8.0)
	expect((reduzida["vendor"] as Array).size() < normal_count, "modo reduzido remove camadas ambientais secundárias")
	v.reduzido = false
	v.falha_maquina(Vector2(500.0, 500.0))
	var falha: Dictionary = v.amostra(Vector2(500.0, 500.0), 8.1)
	expect((falha["vendor"] as Array).any(func(e): return String(e["id"]) == "grinder_sparks"), "falha de máquina usa faíscas PLUME")

	var amb := Ambience.new()
	root.add_child(amb)
	await process_frame
	amb.area("antecamara")
	expect(amb.area_atual() == "antecamara" and amb.evento("eletricidade", 0.25), "antecâmara usa energia já existente")
	amb.area("fuga")
	var alvos: Dictionary = amb.alvos()
	expect(float(alvos["fogo"]) > float(alvos["maquina"]), "na fuga o fogo domina a máquina")
	expect(float(alvos["eletricidade"]) > -40.0, "curtos da fuga permanecem audíveis")
	expect(amb.evento("explosao_grande", 1.0) and not amb.evento("alarme") and not amb.evento("inexistente"), "mix usa somente cues aprovados")
	amb.parar()
	expect(amb.area_atual() == "", "ambiente encerra ao sair do Data Center")

	var fonte := FileAccess.get_file_as_string("res://scripts/subsolo/subsolo.gd")
	expect(fonte.contains("estacoes.atualizar(delta, pl.position)") and not fonte.contains('area_id == "hub"'), "só as estações animam e a camada estática não redesenha por quadro")

	v.queue_free()
	amb.queue_free()
	assets = null
	await create_timer(0.4).timeout
	if falhas > 0:
		push_error("SUBSOLO_FX_RUNTIME falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_FX_RUNTIME ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
