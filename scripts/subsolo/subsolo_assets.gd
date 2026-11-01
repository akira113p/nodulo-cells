extends RefCounted
## Loader do kit industrial normalizado. Os pacotes de origem nunca são carregados em runtime.

const MANIFESTO := "res://assets/sprites/subsolo/vendor/manifest.json"
const BASE := "res://assets/sprites/subsolo/vendor/"

var _entradas: Dictionary = {}
var _texturas: Dictionary = {}


func carregar() -> bool:
	if not _entradas.is_empty():
		return true
	var dados = JSON.parse_string(FileAccess.get_file_as_string(MANIFESTO))
	if not dados is Dictionary:
		return false
	var assets = dados.get("assets", {})
	if not assets is Dictionary or assets.is_empty():
		return false
	_entradas = assets
	return true


func entry(id: String) -> Dictionary:
	carregar()
	return _entradas.get(id, {})


func texture(id: String) -> Texture2D:
	if _texturas.has(id):
		return _texturas[id]
	var e := entry(id)
	if e.is_empty():
		return null
	var textura = load(BASE + String(e["path"]))
	_texturas[id] = textura
	return textura


func perfil(area: Dictionary) -> Dictionary:
	var visual = area.get("visual", {})
	return visual if visual is Dictionary else {}
