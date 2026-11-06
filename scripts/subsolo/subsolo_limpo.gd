extends RefCounted
## A faxina visual do Subsolo (data/subsolo_limpo.json): um só efeito ambiente por área, chuva e faíscas raras, cenário mais limpo.
## `ativo` liga tudo; sem janela (testes) fica desligado e cada consumidor usa o valor original que passa como `padrao`.

const CAMINHO := "res://data/subsolo_limpo.json"

static var ativo := DisplayServer.get_name() != "headless"
static var _d := {}


static func dado() -> Dictionary:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO))
		_d = j if j is Dictionary else {}
	return _d


## `dado()[grupo][chave]` quando a faxina está ativa; senão `padrao`.
static func v(grupo: String, chave: String, padrao = null):
	if not ativo:
		return padrao
	return (dado().get(grupo, {}) as Dictionary).get(chave, padrao)


## O efeito ambiente único da área ("luz", "arcos", "vapor", "fogo" ou "nenhum"); "" com a faxina desligada.
static func ambiente(area_id: String) -> String:
	if not ativo:
		return ""
	return String((dado().get("ambiente", {}) as Dictionary).get(area_id, ""))


## Tipos de referência barrados na área (os que prendem, empurram ou ferem).
static func tipos_barrados(area_id: String) -> Array:
	if not ativo:
		return []
	return (dado().get("referencias", {}) as Dictionary).get(area_id, [])


## Um número solto do JSON (ex.: "vinheta", "arcos_cada").
static func numero(chave: String, padrao: float) -> float:
	if not ativo:
		return padrao
	return float(dado().get(chave, padrao))
