extends RefCounted
## As sete células, uma por andar (data/andares_desafios.json, "celulas"): acendem no HUD quando a missão do andar termina e,
## na despedida, giram em volta do estagiário antes de ele entrar no Núcleo (lógica pura).

const Dados := preload("res://scripts/andares/desafio_dados.gd")


static func lista() -> Array:
	return Dados.carregar().get("celulas", [])


## Uma entrada por célula: true se a missão dela está concluída.
static func acesas(celulas: Array, concluidas: Dictionary) -> Array:
	var saida: Array = []
	for c in celulas:
		saida.append(bool(concluidas.get(String(c["missao"]), false)))
	return saida


## As cores das células acesas, na ordem dos andares.
static func cores_acesas(celulas: Array, concluidas: Dictionary) -> Array:
	var saida: Array = []
	var ligadas := acesas(celulas, concluidas)
	for i in celulas.size():
		if ligadas[i]:
			saida.append(Color.html(String(celulas[i]["cor"])))
	return saida


## Posições de `n` células em órbita (elipse achatada) em volta de `centro` no instante `tempo`, igualmente espaçadas.
static func orbita(centro: Vector2, tempo: float, n: int, raio := 62.0) -> Array:
	var saida: Array = []
	for k in n:
		var a := tempo * 0.9 + float(k) * TAU / float(maxi(n, 1))
		saida.append(centro + Vector2(cos(a) * raio, sin(a) * raio * 0.36))
	return saida


## Posição de uma célula voando do meio da tela até o HUD: sai de `origem`, faz um arco para cima e chega em `destino` (p de 0 a 1).
static func voo(origem: Vector2, destino: Vector2, p: float) -> Vector2:
	p = clampf(p, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - p, 3.0)
	return origem.lerp(destino, e) + Vector2(0.0, -90.0 * sin(PI * p))
