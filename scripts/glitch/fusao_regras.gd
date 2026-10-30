extends RefCounted
## Regras puras da fusão de realidades (sem nós, sem estado): fáceis de testar.


## Transform que prende uma camada de tela ao cenário: o ponto desenhado quando o canvas era
## `canvas0` continua no mesmo lugar do mundo quando o canvas passa a ser `agora`.
static func ancora(canvas0: Transform2D, agora: Transform2D) -> Transform2D:
	return agora * canvas0.affine_inverse()


## Pulo "de 8 bits": trapézio de subida/descida quantizado em degraus de `passo` px.
## Devolve a altura acima do chão (>= 0).
static func pulo_quadrado(t: float, altura: float, tempo_ar: float, passo: float) -> float:
	if t <= 0.0 or t >= tempo_ar:
		return 0.0
	var k := t / tempo_ar
	var h := altura * minf(1.0, minf(k / 0.35, (1.0 - k) / 0.35))
	return floorf(h / passo) * passo


## Arco parabólico de `de` até `para` (k de 0 a 1) que sobe `altura` px no meio.
static func lancamento(k: float, de: Vector2, para: Vector2, altura: float) -> Vector2:
	var kk := clampf(k, 0.0, 1.0)
	var p := de.lerp(para, kk)
	p.y -= altura * 4.0 * kk * (1.0 - kk)
	return p


## Volume (0..1) por zona: 1 dentro de [x0, x1], cai linear até 0 a `borda` px fora.
static func volume_zona(x: float, x0: float, x1: float, borda: float) -> float:
	var fora := maxf(x0 - x, x - x1)
	if fora <= 0.0:
		return 1.0
	return clampf(1.0 - fora / maxf(borda, 0.001), 0.0, 1.0)


## Barra de 9 espaços {"tipo", "n"} (ou {}). Empilha até 64 no mesmo tipo, senão no primeiro
## vazio; cheia: devolve a barra igual.
static func empilha(barra: Array, tipo: String) -> Array:
	var b: Array = barra.duplicate(true)
	while b.size() < 9:
		b.append({})
	for e in b:
		if not e.is_empty() and String(e.tipo) == tipo and int(e.n) < 64:
			e.n = int(e.n) + 1
			return b
	for i in b.size():
		if b[i].is_empty():
			b[i] = {"tipo": tipo, "n": 1}
			return b
	return b
