extends RefCounted
## O fliperama do Laboratório ("Colisão Arcade", lógica pura): itens de vários universos caem do alto; o estagiário anda de um
## lado para o outro pegando os bons (tomate, coração, cogumelo) e fugindo dos maus (etiqueta explosiva, casco, mina). 25 s.
## Determinístico por semente: a mesma semente e os mesmos movimentos dão a mesma pontuação.

const TEMPO := 25.0
const LARGURA := 800.0
const ALTURA := 440.0
const VELOCIDADE := 520.0
const BONS := ["maximumtomato", "heartContainer", "supermushroom"]
const MAUS := ["explodingtag", "greenShell", "motionSensorBomb"]
const LADO := 30.0  # lado do quadrado de colisão de cada item


static func novo(semente: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	return {"t": 0.0, "x": LARGURA * 0.5, "pontos": 0, "combo": 0, "itens": [], "prox": 0.5, "rng": rng, "pegos": 0, "batidas": 0}


static func fim(e: Dictionary) -> bool:
	return float(e["t"]) >= TEMPO


static func corpo(e: Dictionary) -> Rect2:
	return Rect2(float(e["x"]) - 24.0, ALTURA - 112.0, 48.0, 106.0)


static func intervalo(t: float) -> float:
	return lerpf(0.65, 0.35, clampf(t / TEMPO, 0.0, 1.0))


## Avança `dt` segundos com o estagiário indo para `direcao` (-1, 0 ou 1). Devolve os eventos do quadro: {tipo, nome, pos}.
static func passo(e: Dictionary, dt: float, direcao: float) -> Array:
	var eventos: Array = []
	if fim(e):
		return eventos
	e["t"] = minf(TEMPO, float(e["t"]) + dt)
	e["x"] = clampf(float(e["x"]) + clampf(direcao, -1.0, 1.0) * VELOCIDADE * dt, 40.0, LARGURA - 40.0)
	var rng: RandomNumberGenerator = e["rng"]
	e["prox"] = float(e["prox"]) - dt
	while float(e["prox"]) <= 0.0:
		var bom := rng.randf() < 0.62
		var lista: Array = BONS if bom else MAUS
		(e["itens"] as Array).append({"nome": lista[rng.randi() % lista.size()], "bom": bom, "x": rng.randf_range(50.0, LARGURA - 50.0),
			"y": -30.0, "v": rng.randf_range(250.0, 420.0)})
		e["prox"] = float(e["prox"]) + intervalo(float(e["t"]))
	var jogador := corpo(e)
	for it in (e["itens"] as Array).duplicate():
		it["y"] = float(it["y"]) + float(it["v"]) * dt
		var r := Rect2(float(it["x"]) - LADO * 0.5, float(it["y"]) - LADO * 0.5, LADO, LADO)
		if jogador.intersects(r):
			(e["itens"] as Array).erase(it)
			var pos := Vector2(float(it["x"]), float(it["y"]))
			if bool(it["bom"]):
				e["combo"] = int(e["combo"]) + 1
				e["pegos"] = int(e["pegos"]) + 1
				e["pontos"] = int(e["pontos"]) + 10 + mini(int(e["combo"]) - 1, 5) * 2
				eventos.append({"tipo": "bom", "nome": it["nome"], "pos": pos})
			else:
				e["combo"] = 0
				e["batidas"] = int(e["batidas"]) + 1
				e["pontos"] = maxi(0, int(e["pontos"]) - 15)
				eventos.append({"tipo": "mau", "nome": it["nome"], "pos": pos})
		elif float(it["y"]) > ALTURA - 6.0:
			(e["itens"] as Array).erase(it)
	return eventos


static func nota(pontos: int) -> String:
	if pontos >= 200:
		return "Mestre do Fliperama"
	if pontos >= 100:
		return "Veterano"
	if pontos >= 40:
		return "Estagiário esforçado"
	return "Insira outra ficha"
