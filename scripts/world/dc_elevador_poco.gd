extends RefCounted
## O poço do elevador (contas puras): a vibração da cabine, o deslocamento dos fios de aço, as luzes de passagem e o jingle
## de chegada de cada universo. O desenho fica no dc_world.gd (`_draw_shaft`) e o som no dc_sfx.gd (`_watch_elevator`).

const ESPACO := 420.0  # distância entre as portas de andar que passam pelo poço (px)

## Jingle de chegada por andar: o escritório (Dead Cells) não tem; o Open Space abre o Windows; os andares do Smash têm a
## voz do narrador do SSF2. {} = sem jingle.
const JINGLES := {
	1: {"arquivo": "res://assets/audio/win11/ding.mp3", "db": -9.0, "pitch": 1.0},
	3: {"arquivo": "res://assets/rea/ssf2/sons/narrator_ready.ogg", "db": -7.0, "pitch": 1.0},
	4: {"arquivo": "res://assets/rea/ssf2/sons/narrator_ready.ogg", "db": -7.0, "pitch": 0.82},
}


## Quanto a viagem se alonga conforme os andares que cruza: 1 andar = 1,5x, e +0,25x por andar a mais (no máximo 2,8x, uns 6 s).
static func escala_da_viagem(andares: int) -> float:
	return clampf(1.5 + 0.25 * float(maxi(andares, 1) - 1), 1.5, 2.8)


## Tremor da cabine e do poço: nada parado, no máximo ~2 px na velocidade máxima.
static func vibracao(velocidade: float, tempo: float) -> Vector2:
	return Vector2(sin(tempo * 53.0), cos(tempo * 47.0)) * 1.6 * clampf(velocidade, 0.0, 1.0)


## Quanto os fios de aço "andaram" (0..período): os trechos brilhantes sobem ou descem com o tempo e a velocidade.
static func fase_dos_fios(tempo: float, velocidade: float, periodo := 28.0) -> float:
	return fposmod(tempo * 600.0 * clampf(velocidade, 0.0, 1.0), periodo)


## Y (no mundo) das portas de andar que passam nos limites [topo, fim]: sempre múltiplos de ESPACO, em ordem crescente.
static func portas_entre(topo: float, fim: float) -> Array:
	var saida: Array = []
	var y := floorf(topo / ESPACO) * ESPACO
	while y <= fim:
		if y >= topo:
			saida.append(y)
		y += ESPACO
	return saida


## O jingle ao chegar no andar `andar` (número do andar, não o índice da sala), ou {}.
static func jingle(andar: int) -> Dictionary:
	return JINGLES.get(andar, {})
