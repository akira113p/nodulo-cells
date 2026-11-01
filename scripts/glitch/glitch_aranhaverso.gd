extends RefCounted
## O glitch do personagem no estilo Aranhaverso (as contas puras; o desenho fica em glitch_sprites.gd): o estagiário se parte em duas
## cópias, magenta e ciano, que saltam de lugar em poucos quadros por segundo (como animação "nos dois", não suave), e às vezes o corpo
## é fatiado em faixas que escorregam de lado. Tudo ancorado na fase do relógio, então é determinístico: a mesma fase, o mesmo desenho.

const BANDA := 6.0  # altura de cada faixa fatiada (px do sprite)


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
