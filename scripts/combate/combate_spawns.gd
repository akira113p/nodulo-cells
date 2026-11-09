extends RefCounted
## Onde nascem os monstros nas áreas que o Subsolo SORTEIA a cada partida (o labirinto dos racks e o poço B). As outras áreas têm a lista
## fixa em data/combate.json. Determinístico pela semente: morrer e recomeçar o trecho traz os mesmos monstros nos mesmos lugares.
## Cada item devolvido: {t, x, y, plat?, min?, max?}; `plat` é o x da plataforma onde o monstro fica, `y` o chão (ou topo da plataforma),
## `min`/`max` os limites em x dele (as paredes da sala).

const FOLGA_ESTACAO := 150.0


static func gerar(area: Dictionary, cfg: Dictionary, semente: int) -> Array:
	match String(cfg.get("modo", "")):
		"salas":
			return _salas(area, cfg, semente)
		"plataformas":
			return _plataformas(area, cfg, semente)
	return []


static func _perto_de_estacao(area: Dictionary, x: float, y: float) -> bool:
	for e in area.get("estacoes", []):
		if absf(float(e["y"]) - y) < 60.0 and absf(float(e["x"]) - x) < FOLGA_ESTACAO:
			return true
	return false


## Labirinto de salas (área com `grade`): de 0 a 2 monstros por sala, nenhum na sala onde o estagiário começa.
static func _salas(area: Dictionary, cfg: Dictionary, semente: int) -> Array:
	var g: Dictionary = area.get("grade", {})
	if g.is_empty():
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = semente + 104729
	var cols := int(g["colunas"])
	var fileiras := int(g["fileiras"])
	var larg := float(g["largura"])
	var alt := float(g["altura"])
	var chao := float(area["ground_y"])
	var ini: Array = cfg.get("sala_inicial", [0, fileiras - 1])
	var por_sala: Array = cfg.get("por_sala", [0, 2])
	var tipos: Array = cfg.get("tipos", ["zumbi"])
	var r_out := []
	for r in fileiras:
		var fy := chao - float(fileiras - 1 - r) * alt
		for c in cols:
			if c == int(ini[0]) and r == int(ini[1]):
				continue
			var x0 := float(c) * larg
			var trechos := []
			if r == fileiras - 1:
				trechos.append({"min": x0 + 160.0, "max": x0 + larg - 160.0, "plat": null})
			else:
				for p in area["plataformas"]:
					if absf(float(p["top_y"]) - fy) < 0.5 and float(p["x"]) >= x0 and float(p["x"]) < x0 + larg and float(p["half_w"]) >= 110.0:
						trechos.append({"min": float(p["x"]) - float(p["half_w"]) + 90.0, "max": float(p["x"]) + float(p["half_w"]) - 90.0, "plat": p})
			if trechos.is_empty():
				continue
			var n := rng.randi_range(int(por_sala[0]), int(por_sala[1]))
			for k in n:
				var tr: Dictionary = trechos[rng.randi() % trechos.size()]
				var x := rng.randf_range(float(tr["min"]), maxf(float(tr["min"]), float(tr["max"])))
				for tentativa in 6:
					if not _perto_de_estacao(area, x, fy):
						break
					x = rng.randf_range(float(tr["min"]), maxf(float(tr["min"]), float(tr["max"])))
				var spec := {"t": String(tipos[rng.randi() % tipos.size()]), "x": roundi(x), "y": roundi(fy)}
				if tr["plat"] != null:
					spec["plat"] = int(tr["plat"]["x"])
				else:
					spec["min"] = roundi(x0 + 40.0)
					spec["max"] = roundi(x0 + larg - 40.0)
				r_out.append(spec)
	return r_out


## Poço de subida: um monstro a cada `a_cada` plataformas firmes (que não caem, fora da ponte do topo), nos tipos da lista em rodízio.
static func _plataformas(area: Dictionary, cfg: Dictionary, semente: int) -> Array:
	var tipos: Array = cfg.get("tipos", ["zumbi"])
	var a_cada := maxi(1, int(cfg.get("a_cada", 3)))
	var topo_min := float(cfg.get("topo_min", 260.0))
	var r_out := []
	var elegivel := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = semente + 7
	var inicio := rng.randi() % tipos.size()
	for p in area["plataformas"]:
		if p.has("colapsa_ao_pisar") or p.has("colapsa_em") or p.has("ramo") or float(p["top_y"]) < topo_min or float(p["half_w"]) < 100.0:
			continue
		elegivel += 1
		if elegivel < 2 or (elegivel - 2) % a_cada != 0:
			continue
		r_out.append({"t": String(tipos[(inicio + r_out.size()) % tipos.size()]), "x": int(p["x"]), "y": int(p["top_y"]), "plat": int(p["x"])})
	return r_out
