extends SceneTree

# O elenco da homenagem (SubsoloElenco): os personagens 2D e 3D extraídos via REA carregam e têm gesto real.

const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")
const ESPERADOS_2D := ["mario", "luigi", "link", "samus", "kirby", "pikachu", "donkey_kong", "meta_knight", "ganondorf", "sonic", "fox",
		"falco", "bowser", "steve"]
const ESPERADOS_3D := ["gabriel", "v2", "minos_prime", "cj", "sweet", "smoke"]

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var todos: Array = Elenco.carregar()
	var ids := []
	for p in todos:
		ids.append(String(p["id"]))
	for id in ESPERADOS_2D + ESPERADOS_3D:
		expect(id in ids, "%s está no elenco" % id)
	expect(todos.size() == 20, "20 personagens (%d)" % todos.size())
	for p in todos:
		var id := String(p["id"])
		expect(String(p["gesto"].get("origem", "")) != "", "%s tem a origem do gesto" % id)
		expect(String(p.get("nome", "")) != "" and String(p.get("jogo", "")) != "", "%s tem nome e jogo" % id)
		expect(FileAccess.file_exists(String(p["evidencia"])) or FileAccess.file_exists("res://" + String(p["evidencia"])), "%s tem evidência do REA" % id)
		if String(p["formato"]) == "2d":
			for tipo in ["idle", "gesto"]:
				var a: Dictionary = p["arquivos"][tipo]
				var tex = load(String(a["arquivo"]))
				expect(tex is Texture2D, "%s %s carrega" % [id, tipo])
				if tex is Texture2D:
					expect(tex.get_width() == int(a["w"]) * int(a["frames"]) and tex.get_height() == int(a["h"]), "%s %s: tira com %d quadros de %dx%d" % [id, tipo, a["frames"], a["w"], a["h"]])
					expect(float(a["fps"]) > 0.0, "%s %s: fps" % [id, tipo])
		else:
			var cena = load(String(p["glb"]))
			expect(cena is PackedScene, "%s: o modelo carrega" % id)
			if cena is PackedScene:
				var no: Node = (cena as PackedScene).instantiate()
				expect(_tem_malha(no), "%s: tem malha" % id)
				no.free()
	expect(Elenco.por_jogo("Dead Cells").is_empty() and Elenco.por_jogo("Super Smash Flash 2").size() == 13, "Dead Cells saiu; Smash tem 13")
	expect(Elenco.por_jogo("Minecraft").size() == 1 and Elenco.por_jogo("ULTRAKILL").size() == 3 and Elenco.por_jogo("GTA San Andreas").size() == 3, "Minecraft, ULTRAKILL e GTA SA")
	for p in Elenco.por_jogo("Super Smash Flash 2"):
		expect((p["vozes"] as Array).size() >= 2 and load(String(p["nome_som"])) is AudioStream, "%s tem as vozes reais e o anúncio do nome" % p["id"])
	expect(Elenco.carregar(true).size() > todos.size(), "o elenco completo ainda existe nos arquivos")
	expect(Elenco.por_jogo("Dark Souls").is_empty(), "Dark Souls fora do elenco enquanto o arquivo estiver truncado")
	# ninguém usa a skin do estagiário
	for p in todos:
		expect(not JSON.stringify(p).contains("estagiario"), "%s não usa a skin do estagiário" % String(p["id"]))
	await create_timer(0.2).timeout
	if falhas > 0:
		push_error("SUBSOLO_ELENCO falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_ELENCO ok")
	quit(0)


func _tem_malha(n: Node) -> bool:
	if n is MeshInstance3D:
		return true
	for c in n.get_children():
		if _tem_malha(c):
			return true
	return false


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
