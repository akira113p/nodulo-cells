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
