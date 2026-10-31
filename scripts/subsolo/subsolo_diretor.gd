extends RefCounted
## O diretor de câmera do Subsolo: cada cena curta é uma lista de chaves (foco relativo à âncora, zoom, inclinação,
## letterbox, câmera lenta) interpoladas com suavização. `amostra` não sabe de nó nenhum: o DcSubsolo aplica o resultado.

const CAMINHO := "res://data/subsolo_planos.json"

var _cenas := {}


func carregar(caminho := CAMINHO) -> void:
	_cenas.clear()
	var d = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if d is Dictionary:
		_cenas = d.get("cenas", {})


func ids() -> Array:
	return _cenas.keys()


func duracao(id: String) -> float:
	return float(_cenas.get(id, {}).get("dur", 0.0))


## O estado da câmera da cena `id` no instante `t`; `ancora` é o ponto de onde os focos são medidos.
func amostra(id: String, t: float, ancora := Vector2.ZERO) -> Dictionary:
	var chaves: Array = _cenas.get(id, {}).get("chaves", [])
	if chaves.is_empty():
		return {"foco": ancora, "zoom": 1.0, "roll": 0.0, "letterbox": 0.0, "lenta": 1.0}
	var k: Dictionary = chaves[0]
	var prox: Dictionary = chaves[0]
	var w := 0.0
	if t >= float(chaves[chaves.size() - 1]["t"]):
		k = chaves[chaves.size() - 1]
		prox = k
	elif t > float(chaves[0]["t"]):
		for i in chaves.size() - 1:
			if t >= float(chaves[i]["t"]) and t <= float(chaves[i + 1]["t"]):
				k = chaves[i]
				prox = chaves[i + 1]
				w = smoothstep(float(k["t"]), float(prox["t"]), t)
				break
	var f0 := Vector2(float(k["foco"][0]), float(k["foco"][1]))
	var f1 := Vector2(float(prox["foco"][0]), float(prox["foco"][1]))
	return {
		"foco": ancora + f0.lerp(f1, w),
		"zoom": lerpf(float(k["zoom"]), float(prox["zoom"]), w),
		"roll": lerpf(float(k["roll"]), float(prox["roll"]), w),
		"letterbox": lerpf(float(k["letterbox"]), float(prox["letterbox"]), w),
		"lenta": lerpf(float(k["lenta"]), float(prox["lenta"]), w),
	}
