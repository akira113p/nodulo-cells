extends RefCounted
## O gerador do Subsolo: monta a rota de plataformas de um poço de subida a cada partida, em vez de repetir sempre o mesmo zigue-zague. Cada
## passo sobe de 100 a 120 px (o que o pulo duplo do estagiário alcança com folga), muda de lado com largura de plataforma e distância
## sorteadas (nunca mais de 200 px de vão entre as bordas), algumas plataformas caem ao pisar (nunca duas seguidas) e de vez em quando sai
## uma plataforma de ramo ao lado da rota, um desvio opcional com vista melhor, como as salas laterais do Dead Cells. A rota termina em y 180 com x entre 420 e 600
## (a ponte que vem depois fica a menos de 200 px) para a ponte da área original continuar ligada. Determinístico por semente.

const SOBE_MIN := 100.0
const SOBE_MAX := 120.0
const VAO_MAX := 200.0
const TOPO_FINAL := 180.0
const X_FINAL := 480.0  ## centro da faixa (420 a 600) onde a última plataforma da subida pode ficar


## A área poco_b com as plataformas geradas.
static func poco_subida_area(semente: int, base: Dictionary) -> Dictionary:
	var g: Dictionary = base.duplicate(true)
	g["plataformas"] = poco_subida(semente, base)
	return g


## As plataformas do poço `base` (o dicionário da área em data/subsolo_mapa.json), subindo do chão até a ponte.
static func poco_subida(semente: int, base: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var chao := float(base["ground_y"])
	var plats: Array = []
	var y := chao - rng.randf_range(SOBE_MIN, SOBE_MAX)
	var x := 480.0 + rng.randf_range(-80.0, 120.0)
	var ultimo_caiu := true  # as três primeiras nunca caem
	var n := 0
	var anterior := Vector2(x, 0.0)
	var meia_antes := 110
	while true:
		var ultima := y - SOBE_MIN <= TOPO_FINAL
		var meia := rng.randi_range(90, 130)
		if ultima:
			y = TOPO_FINAL
			meia = 120
		var lado := -1.0 if anterior.x > 600.0 else 1.0
		if n > 0 and rng.randf() < 0.25:
			lado = -lado
		var dx := minf(rng.randf_range(260.0, 440.0), float(meia + meia_antes) + VAO_MAX - 10.0)
		x = clampf(x + lado * dx, X_FINAL - 60.0 if ultima else 300.0, X_FINAL + 120.0 if ultima else 900.0)
		var p := {"x": roundi(x), "top_y": roundi(y), "half_w": meia}
		if not ultima and n >= 3 and not ultimo_caiu and rng.randf() < 0.2:
			p["colapsa_ao_pisar"] = 1.0
			ultimo_caiu = true
		else:
			ultimo_caiu = false
		plats.append(p)
		if n >= 2 and not ultima and rng.randf() < 0.3:  # ramo: um desvio ao lado da rota, no mesmo nível
			var rx := x + (560.0 if x < 700.0 else -560.0) * rng.randf_range(0.9, 1.2)
			plats.append({"x": roundi(clampf(rx, 250.0, 1300.0)), "top_y": roundi(y), "half_w": 140, "ramo": true})
		anterior = Vector2(x, y)
		meia_antes = meia
		n += 1
		if ultima:
			break
		y -= rng.randf_range(SOBE_MIN, SOBE_MAX)
	for i in 5:  # a ponte que desaba, igual à da área original
		plats.append({"x": 840 + 300 * i, "top_y": 180, "half_w": 100, "colapsa_ao_pisar": 1.0})
	return plats


# --- o labirinto dos racks ----------------------------------------------------------------------------------
# O corredor reto vira uma grade de 5 x 3 salas ligadas como num mapa do Dead Cells: um labirinto sorteado a cada partida (percurso em
# profundidade, mais alguns laços), em que cada ligação é uma porta na parede (horizontal) ou um poço com degraus (vertical). Do começo (embaixo, à
# esquerda) à saída (embaixo, à direita) não há como seguir reto: as duas passagens do meio da fileira de baixo são sempre paredes, então o
# caminho sobe e desce por outras salas, e sobram becos sem saída e rotas alternativas. Tudo é uma área só, sem recarregar entre as salas.

const COLUNAS := 5
const FILEIRAS := 3
const LARGURA_SALA := 1200.0
const ALTURA_SALA := 720.0
const CHAO := 2070.0  ## y do chão da fileira de baixo (o `ground_y` da área)
const INTERIOR := 630.0  ## altura livre de cada sala
const PORTA := 230.0  ## altura das portas nas paredes
const DEGRAUS := 5
const SOBE_DEGRAU := 120.0
const ESTACOES_MIN := 6
const ESTACOES_MAX := 8
const ESTACAO_X := [270.0, 930.0]  ## x da estação dentro da sala: as duas faixas livres de poço, degraus e parede
const ESTACAO_LIVRE := 120.0       ## props a menos disto da estação saem


static func _chave(a: Vector2i, b: Vector2i) -> String:
	return "%d,%d|%d,%d" % [a.x, a.y, b.x, b.y] if (a.y < b.y or (a.y == b.y and a.x < b.x)) else "%d,%d|%d,%d" % [b.x, b.y, a.x, a.y]


static func _proibida(a: Vector2i, b: Vector2i) -> bool:
	return a.y == FILEIRAS - 1 and b.y == FILEIRAS - 1 and maxi(a.x, b.x) in [2, 3]  # as passagens 1|2 e 2|3 da fileira de baixo são paredes


static func y_chao(fileira: int) -> float:
	return CHAO - float(FILEIRAS - 1 - fileira) * ALTURA_SALA


## As ligações entre salas ({"c,r|c,r": true}) de um labirinto da `semente`.
static func ligacoes(semente: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var liga := {}
	var visto := {Vector2i(0, FILEIRAS - 1): true}
	var pilha: Array = [Vector2i(0, FILEIRAS - 1)]
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not pilha.is_empty():
		var atual: Vector2i = pilha.back()
		var cand: Array = []
		for d in dirs:
			var n: Vector2i = atual + d
			if n.x >= 0 and n.x < COLUNAS and n.y >= 0 and n.y < FILEIRAS and not visto.has(n) and not _proibida(atual, n):
				cand.append(n)
		if cand.is_empty():
			pilha.pop_back()
			continue
		var prox: Vector2i = cand[rng.randi() % cand.size()]
		liga[_chave(atual, prox)] = true
		visto[prox] = true
		pilha.append(prox)
	for r in FILEIRAS:  # laços: algumas paredes que sobravam viram passagem, para haver mais de um caminho
		for c in COLUNAS:
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var a := Vector2i(c, r)
				var b: Vector2i = a + d
				if b.x < COLUNAS and b.y < FILEIRAS and not liga.has(_chave(a, b)) and not _proibida(a, b) and rng.randf() < 0.18:
					liga[_chave(a, b)] = true
	return liga


## Distância em portas e poços de `de` a cada sala alcançável (busca em largura nas ligações).
static func distancias(liga: Dictionary, de: Vector2i) -> Dictionary:
	var dist := {de: 0}
	var fila: Array = [de]
	while not fila.is_empty():
		var a: Vector2i = fila.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var b: Vector2i = a + d
			if b.x >= 0 and b.x < COLUNAS and b.y >= 0 and b.y < FILEIRAS and not dist.has(b) and liga.has(_chave(a, b)):
				dist[b] = int(dist[a]) + 1
				fila.append(b)
	return dist


## As estações das tarefas ({x, y, sala: [coluna, fileira]}): de 6 a 8, uma por sala, nunca na sala do começo nem na da saída e nunca em salas
## ligadas por uma porta ou poço (ao menos uma sala entre duas estações). Sorteio guloso com 60 tentativas; se o alvo não cabe, cai para n-1 (piso 6).
static func estacoes(semente: int, liga: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente + 104729
	var alvo := rng.randi_range(ESTACOES_MIN, ESTACOES_MAX)
	var cands: Array = []
	var dist := {}
	for r in FILEIRAS:
		for c in COLUNAS:
			var cel := Vector2i(c, r)
			if cel == Vector2i(0, FILEIRAS - 1) or cel == Vector2i(COLUNAS - 1, FILEIRAS - 1):
				continue
			cands.append(cel)
			dist[cel] = distancias(liga, cel)
	var escolhidas: Array = []
	var melhor: Array = []
	for n in range(alvo, ESTACOES_MIN - 1, -1):
		for _t in 60:
			var ordem := cands.duplicate()
			for i in range(ordem.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var tmp = ordem[i]
				ordem[i] = ordem[j]
				ordem[j] = tmp
			var sel: Array = []
			for cel in ordem:
				var ok := true
				for o in sel:
					if int((dist[cel] as Dictionary).get(o, 99)) < 2:
						ok = false
						break
				if ok:
					sel.append(cel)
				if sel.size() == n:
					break
			if sel.size() > melhor.size():
				melhor = sel
			if sel.size() == n:
				escolhidas = sel
				break
		if not escolhidas.is_empty():
			break
	if escolhidas.is_empty():
		escolhidas = melhor
	escolhidas.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	var r: Array = []
	for cel in escolhidas:
		var lado: int = rng.randi() % 2
		r.append({"x": roundi(float(cel.x) * LARGURA_SALA + float(ESTACAO_X[lado])), "y": roundi(y_chao(cel.y)), "sala": [cel.x, cel.y]})
	return r


## A área "corredor_racks" gerada: o mesmo formato do data/subsolo_mapa.json mais `solidos` (paredes: retângulos {x, y, w, h}) e `grade`.
static func labirinto(semente: int, base: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente + 7919
	var liga := ligacoes(semente)
	var plats: Array = []
	var solidos: Array = []
	var props: Array = []
	var lamps: Array = []
	for r in FILEIRAS:
		var fy := y_chao(r)
		for c in COLUNAS:
			var x0 := float(c) * LARGURA_SALA
			var cx := x0 + LARGURA_SALA * 0.5
			var desce := r < FILEIRAS - 1 and liga.has(_chave(Vector2i(c, r), Vector2i(c, r + 1)))
			var sobe := r > 0 and liga.has(_chave(Vector2i(c, r), Vector2i(c, r - 1)))
			if r < FILEIRAS - 1:  # o piso da sala (a fileira de baixo usa o chão da área), com o buraco do poço se desce
				var trechos := [[x0, cx - 150.0], [cx + 150.0, x0 + LARGURA_SALA]] if desce else [[x0, x0 + LARGURA_SALA]]
				for t in trechos:
					plats.append({"x": roundi((float(t[0]) + float(t[1])) * 0.5), "top_y": roundi(fy), "half_w": roundi((float(t[1]) - float(t[0])) * 0.5)})
			if sobe:  # degraus em zigue-zague do chão desta sala até o piso da de cima
				for k in DEGRAUS:
					plats.append({"x": roundi(cx + (-110.0 if k % 2 == 0 else 110.0)), "top_y": roundi(fy - SOBE_DEGRAU * float(k + 1)), "half_w": 100})
			if c < COLUNAS - 1:  # parede à direita: inteira, ou só acima da porta
				var porta := liga.has(_chave(Vector2i(c, r), Vector2i(c + 1, r)))
				var alt := INTERIOR - PORTA if porta else INTERIOR
				solidos.append({"x": x0 + LARGURA_SALA - 20.0, "y": fy - INTERIOR, "w": 40.0, "h": alt})
			var faixas := [[x0 + 170.0, cx - 230.0], [cx + 230.0, x0 + LARGURA_SALA - 170.0]]
			for k in rng.randi_range(1, 3):
				var f: Array = faixas[rng.randi() % 2]
				props.append({"o": "server_rack" if rng.randf() < 0.65 else "cabinet", "x": roundi(rng.randf_range(float(f[0]), float(f[1]))), "y": roundi(fy), "s": 1.25})
			for lx in [250.0, 600.0, 950.0]:
				lamps.append([roundi(x0 + lx), roundi(fy - INTERIOR + 104.0)])
	var estacoes_lista := estacoes(semente, liga)
	props = props.filter(func(p): return not estacoes_lista.any(func(e): return int(e["y"]) == int(p["y"]) and absf(float(e["x"]) - float(p["x"])) < ESTACAO_LIVRE))
	return {"id": "corredor_racks", "estacoes": estacoes_lista, "visual": base.get("visual", {}), "largura": roundi(float(COLUNAS) * LARGURA_SALA), "altura": roundi(float(FILEIRAS) * ALTURA_SALA),
		"ground_y": roundi(CHAO), "spawn": [150, roundi(CHAO)], "plataformas": plats, "solidos": solidos,
		"saida": {"tipo": "porta", "x": roundi(float(COLUNAS) * LARGURA_SALA - 150.0), "y_min": roundi(CHAO - 520.0), "para": String(base.get("saida", {}).get("para", "poco_a")), "requer": "tarefas_completas"},
		"checkpoints": [150], "objetivo": "Ache o caminho pelas salas dos racks até a porta de serviço", "props": props, "lamps": lamps, "pilares": [],
		"grade": {"colunas": COLUNAS, "fileiras": FILEIRAS, "largura": LARGURA_SALA, "altura": ALTURA_SALA, "interior": INTERIOR, "ligacoes": liga.keys()}}


## Empurra o corpo do estagiário (largura 2 x `meia`, altura `alto`, pés em `pos`) para fora das paredes: devolve a posição corrigida, só em x.
static func empurrar(pos: Vector2, solidos: Array, meia := 16.0, alto := 92.0) -> Vector2:
	var x := pos.x
	for s in solidos:
		var sx := float(s["x"])
		var sw := float(s["w"])
		var sy := float(s["y"])
		var sh := float(s["h"])
		if pos.y <= sy or pos.y - alto >= sy + sh or x + meia <= sx or x - meia >= sx + sw:
			continue
		x = sx - meia - 0.5 if x < sx + sw * 0.5 else sx + sw + meia + 0.5
	return Vector2(x, pos.y)
