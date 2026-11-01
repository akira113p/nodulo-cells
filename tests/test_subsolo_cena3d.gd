extends SceneTree

# O elenco na cena 3D (SubsoloCena3D): um nó por personagem, todos do lado de fora da porta do Núcleo.

const Cena3D := preload("res://scripts/subsolo/subsolo_cena3d.gd")
const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")
const Antessala := preload("res://scripts/efetivado/efetivado_set_antessala.gd")
const Sacrificio := preload("res://scripts/world/dc_sacrificio.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	expect(Cena3D.WALL_Z == Antessala.WALL_Z, "WALL_Z igual ao da antessala")
	expect(Cena3D.DOOR_X == Sacrificio.DOOR_X and Cena3D.PX_PER_M == Sacrificio.PX_PER_M, "DOOR_X e PX_PER_M iguais aos do dc_sacrificio")
	var elenco: Array = Elenco.carregar()
	var palco := Node3D.new()
	root.add_child(palco)
	var nos: Array[Node3D] = Cena3D.montar(palco, elenco)
	expect(nos.size() == elenco.size(), "um nó por personagem (%d de %d)" % [nos.size(), elenco.size()])
	var pos: Array = Cena3D.posicoes_mundo(elenco)
	expect(pos.size() == elenco.size(), "posicoes_mundo cobre o elenco")
	var vistos := {}
	for n in nos:
		var p: Vector3 = n.global_position
		expect(p.z > Antessala.WALL_Z + 0.5, "%s fica do lado de fora da porta (z=%.2f)" % [n.name, p.z])
		expect(p.x < -0.5, "%s fica à esquerda da porta, longe da câmara do Núcleo (x=%.2f)" % [n.name, p.x])
		expect(absf(p.x) < 11.0, "%s não sai da antessala (x=%.2f)" % [n.name, p.x])
		expect(n.get_child_count() >= 1, "%s tem corpo (modelo ou sprite)" % n.name)
		vistos[n.name] = true
	for p in pos:
		expect(vistos.has("Elenco_%s" % p["id"]), "%s montado" % p["id"])
		expect(float(p["altura_m"]) > 0.5 and float(p["altura_m"]) < 4.0, "%s: altura em metros razoável (%.2f)" % [p["id"], p["altura_m"]])
	# o elenco só existe na camada 2 (o fundo vivo do 2D não o vê)
	var visuais := 0
	for n in nos:
		for c in n.find_children("*", "VisualInstance3D", true, false):
			visuais += 1
			expect((c as VisualInstance3D).layers == 2, "%s está só na camada do elenco" % c.name)
	expect(visuais >= nos.size(), "cada personagem tem corpo visual (%d)" % visuais)
	# o nó fica visível e anima: um quadro depois o gesto começou
	await process_frame
	await create_timer(0.6).timeout
	var gestando := 0
	for n in nos:
		if bool(n.get("_gestando")):
			gestando += 1
	expect(gestando >= 1, "o gesto começa quando a cena aparece (%d)" % gestando)
	palco.queue_free()
	Elenco.carregar()
	await create_timer(0.4).timeout
	if falhas > 0:
		push_error("SUBSOLO_CENA3D falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_CENA3D ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
