extends RefCounted
## O glitch do personagem no estilo Aranhaverso (as contas puras; o desenho fica em glitch_sprites.gd e o quadrinho em
## scripts/sistema/quadrinho.gd). Tudo gira em "quadros presos" (12 por segundo no padrão, como animação feita nos dois): a cada quadro
## o estagiário aparece com um sorteio novo de camadas, e entre um quadro e outro o desenho não se mexe:
##  - cópias coloridas deslocadas (de 2 a 4: ciano, magenta, amarelo, verde), translúcidas;
##  - recortes: cacos de polígono do próprio sprite, deslocados e às vezes pintados de uma cor;
##  - planos: polígonos de cor chapada em volta do corpo, com linhas finas ligando os vértices;
##  - troca de cor: o corpo (ou a cabeça, ou as pernas) vira uma cor chapada por um quadro;
##  - fatias: faixas do corpo que escorregam de lado;
##  - rajada (nos picos): três quadros de pontilhado de quadrinho e uma estrela de contorno.
## Tudo ancorado na fase do relógio, então é determinístico: a mesma fase, o mesmo desenho.

const BANDA := 6.0  # altura de cada faixa fatiada (px do sprite)
const PALETA := [Color(0.1, 0.95, 1.0), Color(1.0, 0.1, 0.8), Color(1.0, 0.85, 0.1), Color(0.2, 0.95, 0.35), Color(1.0, 0.25, 0.2), Color(0.15, 0.3, 1.0), Color(1.0, 0.55, 0.1)]
const PRETO := Color(0.04, 0.04, 0.07)
const COPIAS := 4  # as quatro primeiras cores da paleta (ciano, magenta, amarelo, verde) são as das cópias


## Qual "quadro" do glitch: troca `fps` vezes por segundo.
static func fase(relogio: float, fps: float) -> int:
	return int(floor(relogio * maxf(fps, 1.0)))


static func _sorteio(f: int, sal: int) -> float:
	return fposmod(sin(float(f) * 12.9898 + float(sal) * 78.233) * 43758.5453, 1.0)


## O deslocamento das duas cópias nesta fase: de comprimento `separacao` (px inteiros), em ângulo sorteado, achatado na vertical.
static func deslocamento(f: int, separacao: float) -> Vector2:
	var ang := _sorteio(f, 1) * TAU
	return (Vector2(cos(ang), sin(ang) * 0.45) * separacao).round()


## Esta fase fatia o corpo em faixas? (cerca de 45% das fases, sempre que a separação é grande)
static func fatia(f: int, separacao: float) -> bool:
	return separacao >= 2.0 and _sorteio(f, 2) < 0.45


## As faixas da fatia: {y, h, dx}. Só uma parte das faixas escorrega, até ±2x a separação.
static func faixas(f: int, altura: float, separacao: float) -> Array:
	var saida: Array = []
	var n := int(ceil(altura / BANDA))
	for k in n:
		if _sorteio(f * 131 + k, 3) < 0.4:
			saida.append({"y": float(k) * BANDA, "h": minf(BANDA, altura - float(k) * BANDA), "dx": roundf((_sorteio(f * 131 + k, 4) - 0.5) * 4.0 * separacao)})
	return saida


## Quanto tempo esperar antes de pedir o próximo glitch do personagem: mais curto quanto maior a intensidade geral.
static func intervalo(intensidade: float) -> float:
	return lerpf(2.6, 0.5, clampf(intensidade, 0.0, 1.0))


## Chance de pedir o glitch agora, e duração dele (cresce com a intensidade).
static func chance(intensidade: float) -> float:
	return 0.35 + 0.65 * clampf(intensidade, 0.0, 1.0)


static func duracao(intensidade: float, sorteio: float) -> float:
	return lerpf(0.35, 1.8, clampf(intensidade, 0.0, 1.0)) * (0.6 + 0.8 * clampf(sorteio, 0.0, 1.0))


## Quais camadas aparecem nesta fase, dada a `forca` do glitch (0 a 1): {copias 0..4, recortes 0..5, planos 0..3, troca, limpa}. Parte das
## fases sai limpa (sem nada), menos quanto maior a força: o efeito vem em rajadas e volta ao normal, como nos vídeos.
static func camadas(f: int, forca: float) -> Dictionary:
	forca = clampf(forca, 0.0, 1.0)
	if _sorteio(f, 20) < lerpf(0.3, 0.08, forca):
		return {"limpa": true, "copias": 0, "recortes": 0, "planos": 0, "troca": false}
	return {
		"limpa": false,
		"copias": mini(2 + int(_sorteio(f, 21) * (1.0 + 2.0 * forca) * 1.0), COPIAS),
		"recortes": int(_sorteio(f, 22) * (2.0 + 4.0 * forca)),
		"planos": int(_sorteio(f, 23) * (1.0 + 3.0 * forca)) if forca > 0.3 else 0,
		"troca": _sorteio(f, 24) < 0.12 + 0.25 * forca,
	}


## As cores das `n` cópias desta fase (ciano, magenta, amarelo, verde), todas diferentes e em ordem sorteada.
static func cores_copias(f: int, n: int) -> Array:
	var ordem := range(COPIAS)
	for k in range(COPIAS - 1, 0, -1):
		var j := int(_sorteio(f, 30 + k) * float(k + 1))
		var t = ordem[k]
		ordem[k] = ordem[j]
		ordem[j] = t
	var saida: Array = []
	for k in mini(n, COPIAS):
		saida.append(PALETA[ordem[k]])
	return saida


## Quanto a cópia `k` se afasta do corpo nesta fase (em pixels inteiros, achatado na vertical), de comprimento até 1,6x a separação.
static func deslocamento_copia(f: int, k: int, separacao: float) -> Vector2:
	var ang := _sorteio(f, 40 + k) * TAU
	var raio := separacao * (0.5 + 1.1 * _sorteio(f, 50 + k))
	return (Vector2(cos(ang), sin(ang) * 0.45) * raio).round()


## Um polígono convexo de `n` vértices (3 a 5) ao redor de `centro`, de raio entre `rmin` e `rmax`, preso ao retângulo centrado `tam`.
static func _poligono(f: int, sal: int, centro: Vector2, rmin: float, rmax: float, n: int, tam: Vector2, preso: bool) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var base := _sorteio(f, sal) * TAU
	for v in n:
		var ang := base + TAU * float(v) / float(n) + (_sorteio(f, sal + 1 + v) - 0.5) * 0.5
		var r := lerpf(rmin, rmax, _sorteio(f * 7 + v, sal + 9))
		var q := centro + Vector2(cos(ang), sin(ang)) * r
		if preso:
			q = Vector2(clampf(q.x, -tam.x * 0.5, tam.x * 0.5), clampf(q.y, -tam.y * 0.5, tam.y * 0.5))
		pts.append(q.round())
	return pts


## Os `n` recortes da fase: {pts (dentro do sprite, em px a partir do centro), off (deslocamento), cor (Color; branco = como o sprite é)}.
## Deslocam até 2x a separação na horizontal e a metade disso na vertical.
static func recortes(f: int, tam: Vector2, n: int, separacao: float) -> Array:
	var saida: Array = []
	for k in n:
		var c := Vector2((_sorteio(f, 60 + k) - 0.5) * tam.x * 0.7, (_sorteio(f, 70 + k) - 0.5) * tam.y * 0.7)
		var pts := _poligono(f, 80 + k * 11, c, tam.y * 0.1, tam.y * 0.3, 3 + int(_sorteio(f, 90 + k) * 3.0), tam, true)
		var off := Vector2(roundf((_sorteio(f, 100 + k) - 0.5) * 4.0 * separacao), roundf((_sorteio(f, 110 + k) - 0.5) * 2.0 * separacao))
		var cor := Color(1, 1, 1, 0.95)
		if _sorteio(f, 120 + k) < 0.5:
			cor = Color(PALETA[int(_sorteio(f, 130 + k) * float(PALETA.size())) % PALETA.size()], 0.92)
		saida.append({"pts": pts, "off": off, "cor": cor})
	return saida


## Os `n` planos da fase: polígonos de cor chapada ao redor do corpo ({pts, cor, linhas: [[a, b], ...]}), com 2 a 3 linhas finas que
## saem dos vértices e se espalham para fora.
static func planos(f: int, tam: Vector2, n: int) -> Array:
	var saida: Array = []
	for k in n:
		var c := Vector2((_sorteio(f, 140 + k) - 0.5) * tam.x * 1.4, (_sorteio(f, 150 + k) - 0.5) * tam.y * 1.0)
		var pts := _poligono(f, 160 + k * 11, c, tam.y * 0.18, tam.y * 0.5, 3 + int(_sorteio(f, 170 + k) * 3.0), tam, false)
		var linhas: Array = []
		for j in 2 + int(_sorteio(f, 180 + k) * 2.0):
			var a: Vector2 = pts[j % pts.size()]
			var d := Vector2(_sorteio(f, 190 + k * 5 + j) - 0.5, _sorteio(f, 200 + k * 5 + j) - 0.5) * tam.y * 1.8
			linhas.append([a, (a + d).round()])
		saida.append({"pts": pts, "cor": Color(PALETA[int(_sorteio(f, 210 + k) * float(PALETA.size())) % PALETA.size()], lerpf(0.55, 0.8, _sorteio(f, 220 + k))), "linhas": linhas})
	return saida


## A troca de cor da fase: {cor, y0, y1} (fração da altura do sprite: o corpo todo, só a cabeça ou só as pernas). Preto de vez em quando.
static func troca(f: int) -> Dictionary:
	var cor: Color = PRETO if _sorteio(f, 230) < 0.18 else PALETA[int(_sorteio(f, 231) * float(PALETA.size())) % PALETA.size()]
	var parte := _sorteio(f, 232)
	if parte < 0.5:
		return {"cor": cor, "y0": 0.0, "y1": 1.0}
	return {"cor": cor, "y0": 0.0, "y1": 0.38} if parte < 0.8 else {"cor": cor, "y0": 0.55, "y1": 1.0}


## A força da rajada de quadrinho no quadro `f_rel` do efeito (contado desde que ele começou): três quadros que enfraquecem; zero depois
## deles ou quando `burst` (o parâmetro do efeito, zerado no modo Reduzir efeitos) é menor que 0,5.
static func rajada(f_rel: int, burst: float) -> float:
	if burst < 0.5 or f_rel < 0 or f_rel > 2:
		return 0.0
	return [1.0, 0.65, 0.3][f_rel] * clampf(burst, 0.0, 1.0)


## A estrela de contorno da rajada: 2*`pontas` vértices que alternam entre a ponta (raio `r_ext`) e o vale (`r_int`), com sorteio da fase.
static func estrela(f: int, centro: Vector2, r_ext: float, r_int: float, pontas: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var base := _sorteio(f, 240) * TAU
	for k in pontas * 2:
		var ponta := k % 2 == 0
		var r := (r_ext if ponta else r_int) * (0.8 + 0.4 * _sorteio(f, 250 + k))
		var ang := base + PI * float(k) / float(pontas)
		pts.append(centro + Vector2(cos(ang), sin(ang)) * r)
	return pts


## Raio do ponto do pontilhado (fração do meio passo da grade) a `d` (0 no centro, 1 na borda) do centro da rajada: pontos pequenos
## perto da estrela e grandes na borda, como em quadrinho antigo.
static func raio_ponto(d: float, forca: float) -> float:
	return clampf((0.1 + 0.85 * pow(clampf(d, 0.0, 1.0), 1.3)) * clampf(forca, 0.0, 1.0), 0.0, 0.95)
