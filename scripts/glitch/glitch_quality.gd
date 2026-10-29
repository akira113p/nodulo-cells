extends RefCounted
## QualityScaler: mede o tempo médio de quadro a cada 1 s (uma travada conta no máximo 50 ms, para
## um carregamento isolado não derrubar a qualidade). Dois segundos seguidos acima de UP_MS sobem
## um tier; abaixo de DOWN_MS por 5 s seguidos desce (histerese). Na GPU de referência (UHD 620) o
## corredor do Data Center já roda a ~51 FPS sem glitch, então o piso é 45 FPS (22 ms), não 60. Tier 0 tudo ligado · 1 meia resolução nos caros,
## partículas ×0,6 · 2 sem datamosh/vhs/rastros, partículas ×0,3 · 3 emergência (só o básico).

signal tier_changed(level: int)

const UP_MS := 22.0
const DOWN_MS := 17.5

var level := 0
var _acc := 0.0
var _n := 0
var _ok_for := 0.0
var _bad := 0


func max_tier() -> int:
	return 2 if level == 0 else (1 if level <= 2 else 0)


func particle_scale() -> float:
	return [1.0, 0.6, 0.3, 0.15][level]


func sample(dt: float) -> void:
	_acc += minf(dt, 0.05)
	_n += 1
	if _acc < 1.0:
		return
	var avg_ms := _acc / _n * 1000.0
	if avg_ms > UP_MS:
		_bad += 1
		_ok_for = 0.0
		if _bad >= 2 and level < 3:
			level += 1
			_bad = 0
			tier_changed.emit(level)
	elif avg_ms < DOWN_MS:
		_bad = 0
		_ok_for += _acc
		if _ok_for >= 5.0 and level > 0:
			level -= 1
			_ok_for = 0.0
			tier_changed.emit(level)
	else:
		_ok_for = 0.0
		_bad = 0
	_acc = 0.0
	_n = 0
