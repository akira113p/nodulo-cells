extends RefCounted
## O relógio do Dia 1: a história acontece num dia só, e cada andar tem a sua hora (do 08:50 da chegada à meia-noite do Núcleo).

const HORAS := [[8, 50], [10, 30], [12, 15], [15, 0], [18, 30], [21, 0], [23, 59]]


## A hora do andar da fase `fase` (1 a 7), no formato "08:50".
static func hora_da_fase(fase: int) -> String:
	var h: Array = HORAS[clampi(fase - 1, 0, HORAS.size() - 1)]
	return "%02d:%02d" % [int(h[0]), int(h[1])]
