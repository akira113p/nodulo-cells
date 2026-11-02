extends SceneTree

# Glitch no Subsolo: o roteiro (assets/glitch/timeline.json) tem um ato para cada área do Subsolo, na ordem do jogo, com a intensidade
# crescendo até a fuga, janelas de efeitos sorteados e um pico (spider_verse) na chegada de cada área; e o diretor só vale o portão
# "area" enquanto o jogador está naquela área.

const Director := preload("res://scripts/glitch/glitch_director.gd")
const Manager := preload("res://scripts/glitch/glitch_manager.gd")
const AREAS_NA_ORDEM := ["antecamara", "corredor_racks", "poco_a", "hub", "fuga", "poco_b"]

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var tl: Dictionary = Director.load_file("res://assets/glitch/timeline.json")
	expect(not tl.has("error"), "o roteiro carrega sem erro (%s)" % tl.get("error", ""))
	var mapa = JSON.parse_string(FileAccess.get_file_as_string("res://data/subsolo_mapa.json"))
	var ids_mapa := []
	for a in mapa["areas"]:
		ids_mapa.append(String(a["id"]))
	var ids := []
	for a in tl.get("acts", []):
		ids.append(String(a["id"]))
	expect(ids.find("A3") + 1 == ids.find("S1") and ids.find("S7") + 1 == ids.find("A4"), "os atos S1..S7 ficam entre o A3 e o A4")
	var pico := 0.0
	var primeira := 0.0
	for k in AREAS_NA_ORDEM.size():
		var ato := _ato(tl, "S%d" % (k + 1))
		expect(not ato.is_empty(), "existe o ato S%d" % (k + 1))
		if ato.is_empty():
			continue
		expect(String(ato["at"].get("area", "")) == AREAS_NA_ORDEM[k] and ids_mapa.has(AREAS_NA_ORDEM[k]), "S%d é da área %s, que existe no mapa do Subsolo" % [k + 1, AREAS_NA_ORDEM[k]])
		expect(float(ato["i"][1]) >= float(ato["i"][0]) and float(ato["i"][1]) <= 0.95, "S%d sobe a intensidade e nunca passa do teto" % (k + 1))
		expect(_tem_janela(tl, "S%d" % (k + 1)), "S%d tem janela de efeitos sorteados" % (k + 1))
		expect(k == 0 or _evento(tl, "s_pico_" + AREAS_NA_ORDEM[k]), "há pico de spider_verse na chegada de %s" % AREAS_NA_ORDEM[k])
		if k == 0:
			primeira = float(ato["i"][0])
		pico = maxf(pico, float(ato["i"][1]))
	expect(pico == float(_ato(tl, "S5")["i"][1]) and pico > primeira + 0.3, "a intensidade cresce do apagão até o pico na fuga")
	expect(_tem_janela(tl, "S7") and String(_ato(tl, "S7")["at"].get("stage", "")) == "corredor", "o corredor também tem ato e janela")
	expect(_evento(tl, "s_apagao") and _evento(tl, "s_chiado"), "o apagão da chegada tem pico")
	_portao_da_area()
	if falhas > 0:
		push_error("GLITCH SUBSOLO falhou: %d" % falhas)
		quit(1)
		return
	print("GLITCH SUBSOLO ok")
	quit(0)


func _ato(tl: Dictionary, id: String) -> Dictionary:
	for a in tl.get("acts", []):
		if String(a["id"]) == id:
			return a
	return {}


func _tem_janela(tl: Dictionary, ato: String) -> bool:
	for w in tl.get("windows", []):
		if String(w["act"]) == ato and not (w["pick"] as Array).is_empty():
			return true
	return false


func _evento(tl: Dictionary, id: String) -> bool:
	for e in tl.get("events", []):
		if String(e.get("id", "")) == id:
			return true
	return false


## O portão "area" só abre com o jogador na área certa.
func _portao_da_area() -> void:
	var cena_script := GDScript.new()
	cena_script.source_code = "extends Node\nvar subsolo = null\nvar phase := \"subsolo\"\nvar t := 0.0\nvar line := \"\"\n"
	cena_script.reload()
	var sub_script := GDScript.new()
	sub_script.source_code = "extends Node\nvar area_id := \"antecamara\"\n"
	sub_script.reload()
	var cena := Node.new()
	cena.set_script(cena_script)
	var sub := Node.new()
	sub.set_script(sub_script)
	cena.set("subsolo", sub)
	var m: Node = Manager.new()
	m.setup_headless()
	m.scene = cena
	var d: Node = Director.new()
	d.manager = m
	d.timeline = Director.parse({"acts": [{"id": "S4", "at": {"stage": "subsolo", "area": "hub"}, "i": [0.5, 0.6], "len": 10.0}], "events": []})
	var estado := {"stage": "subsolo", "phase": "subsolo", "t": 0.0, "x": 300.0, "speaking": false}
	d.state_source = func() -> Dictionary: return estado
	for i in 10:
		d.step(0.1)
	expect(d.act_index == -1, "fora da área o ato do hub não começa")
	sub.set("area_id", "hub")
	d.step(0.1)
	expect(d.act_index == 0, "dentro da área o ato do hub começa")
	d.free()
	m.free()
	cena.free()
	sub.free()


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
