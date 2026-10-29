extends RefCounted
## SafetyGovernor: limites duros num lugar só, antes de qualquer coisa chegar à tela.
## Flash: no máximo 3 por segundo (WCAG 2.3.1). Tremor ≤ 24 px a 1080p (6 no modo reduzido),
## rotação ≤ 4° (1°), flash ≤ 0,5 de opacidade (pulso de contraste ≤ 10% no reduzido), piscas
## de tela inteira governados a ≤ 3 Hz.

const MAX_FLASHES := 3
const MAX_FLICKER_HZ := 3.0

var reduced := false
var _stamps := PackedFloat64Array()
var _head := 0


func _init() -> void:
	_stamps.resize(8)
	_stamps.fill(-1e9)


func allow_flashes(count: int, now: float) -> bool:
	if count <= 0:
		return true
	if flashes_last_second(now) + count > MAX_FLASHES:
		return false
	for k in count:
		_stamps[_head] = now + k * 0.12
		_head = (_head + 1) & 7
	return true


func flashes_last_second(now: float) -> int:
	var n := 0
	for s in _stamps:
		if now - s < 1.0 and now >= s:
			n += 1
	return n


func max_shake_px(viewport_h: float) -> float:
	return (6.0 if reduced else 24.0) * viewport_h / 1080.0


func clamp_rotation(rad: float) -> float:
	var lim := deg_to_rad(1.0 if reduced else 4.0)
	return clampf(rad, -lim, lim)


func flash_alpha(a: float) -> float:
	return minf(a, 0.1 if reduced else 0.5)


## Frequência permitida para um pisca que pediu `hz`.
func flicker_hz(hz: float) -> float:
	return minf(hz, 1.0 if reduced else MAX_FLICKER_HZ)


## Onda quadrada governada: liga/desliga em no máximo `hz` alternâncias completas por segundo.
func flicker_on(t: float, hz: float) -> bool:
	return fmod(t * flicker_hz(hz), 1.0) < 0.5
