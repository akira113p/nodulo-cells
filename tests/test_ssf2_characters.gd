extends SceneTree
## Os 8 personagens do Super Smash Flash 2 (tools/ssf2/extract_ssf2.py): skins jogáveis no [T]
## com o figurino padrão, o pé de cada animação no chão, o pulo no ar no pulo duplo, sem a
## gravata do estagiário; NPCs nos andares com escala própria, os pés no chão, a animação de
## fala no mesmo quadro e a voz original nas conversas.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Assets := preload("res://scripts/world/dc_assets.gd")
const CHARS := ["link", "zelda", "ganondorf", "meta_knight", "pit", "gameandwatch", "pacman", "rayman"]
const SKIN_ANIMS := ["idle", "walk", "run", "jump", "jump2", "fall", "land", "roll", "look_self", "oh_yes"]
## andar -> personagens que trabalham nele
const FLOORS := {
	"saguao": ["pit", "pacman"],
	"salao": ["rayman", "gameandwatch"],
	"laboratorio": ["link", "zelda"],
	"seguranca": ["meta_knight"],
	"crise": ["ganondorf"],
}

var failures := 0


func _initialize() -> void:
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()
	var p = game.player

	# O protagonista agora tem identidade fixa; personagens SSF2 continuam somente como NPCs.
	expect(p.SKIN_ORDER == ["estagiario"], "o jogador expõe somente a skin do estagiário")
	expect(p.current_skin == "estagiario", "a skin fixa é a da imagem aprovada")
	var label: String = p.cycle_skin()
	expect(p.current_skin == "estagiario" and label.begins_with("Estagiário"), "cycle_skin não troca mais a roupa")

	# --- NPCs ----------------------------------------------------------------------------
	var salas: Array = game.config["salas"]
	for room_id in FLOORS:
		var room: Dictionary = {}
		for s in salas:
			if String(s.get("id", "")) == room_id:
				room = s
		var npcs: Array = room.get("npcs", [])
		for c in FLOORS[room_id]:
			var npc: Dictionary = {}
			for n in npcs:
				if String(n.get("id", "")) == "ssf2_" + c:
					npc = n
			expect(not npc.is_empty(), "%s must work on the %s floor" % [c, room_id])
			if npc.is_empty():
				continue
			expect((npc.get("dialogos", []) as Array).size() >= 2, "%s must have something to say" % c)
			var sprite := String(npc.get("sprite", ""))
			var a: Dictionary = Assets.anim(sprite)
			expect(not a.is_empty() and a.get("tex") != null, "%s sprite %s must load" % [c, sprite])
			expect(a.has("pe") and a.has("corpo") and float(a.get("escala", 0.0)) > 1.0, "%s must carry feet, body and scale" % c)
			expect(absf(float(a["pe"][0]) - float(a["w"]) * 0.5) < 0.6, "%s frame must be symmetric around the feet (to mirror in place)" % c)
			var talk: Dictionary = Assets.entry("anims", sprite + "_talk")
			if c != "meta_knight":
				expect(not talk.is_empty() and talk["w"] == a["w"] and talk["h"] == a["h"] and talk["pe"] == a["pe"],
					"%s talks with a taunt drawn in the same frame" % c)
			var v: Array = game.dc_sfx.VOICES.get(sprite, [])
			expect(v.size() == 2, "%s must have a voice" % c)
			for i in range(1, int(v[1]) + 1 if v.size() == 2 else 1):
				var path := "res://assets/audio/dc_sfx/voice/%s_%d.ogg" % [v[0], i]
				var st := AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))
				expect(st != null and st.get_length() > 0.05, "%s voice %d must play" % [c, i])
			for ev in ["jump", "jump2", "ola"]:
				var path := "res://assets/audio/dc_sfx/ssf2/%s_%s.ogg" % [c, ev]
				expect(FileAccess.file_exists(ProjectSettings.globalize_path(path)), "%s must have the %s sound" % [c, ev])
		# ninguém disputa o [E]: NPCs separados entre si e longe do elevador
		for i in range(npcs.size()):
			var xi := float(npcs[i].get("x", 0.0))
			if String(npcs[i].get("id", "")).begins_with("ssf2_"):
				expect(absf(xi - float(room.get("elevator_x", -1000.0))) > 166.0, "%s must stand away from the elevator" % npcs[i]["id"])
			for j in range(i + 1, npcs.size()):
				expect(absf(xi - float(npcs[j].get("x", 0.0))) >= 160.0, "%s and %s must not share the talk zone" % [npcs[i]["id"], npcs[j]["id"]])

	# no andar, os pés ficam no chão e a placa com o nome fica em cima da cabeça
	var lab := -1
	for i in range(salas.size()):
		if String(salas[i].get("id", "")) == "laboratorio":
			lab = i
	game.load_room(lab, 400.0)
	await process_frame
	for npc in game.active_npcs:
		if not String(npc.get("id", "")).begins_with("ssf2_"):
			continue
		var r: Rect2 = game.dc_world.npc_rect(npc)
		expect(absf(r.end.y - game.ground_y) <= 6.0, "%s feet must touch the floor (%.1f)" % [npc["id"], r.end.y - game.ground_y])
		expect(r.size.y > 90.0 and r.size.y < 160.0, "%s must be about the intern's height (%.0f px)" % [npc["id"], r.size.y])
	game._start_dialogue(game.active_npcs.filter(func(n): return n["id"] == "ssf2_zelda")[0])
	expect(game.dc_world.npc_anim_name(game.dialogue_npc) == "npc_ssf2_zelda_talk", "Zelda waves while talking")

	if failures == 0:
		print("SSF2_CHARACTERS ok")
		quit(0)
	else:
		push_error("SSF2_CHARACTERS failed: %d assertion(s)" % failures)
		quit(1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
