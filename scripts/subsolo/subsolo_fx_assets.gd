extends RefCounted
## Carregador do pequeno conjunto normalizado de VFX/SFX do Data Center.

const MANIFESTO := "res://assets/sprites/subsolo/fx/manifest.json"
const SPRITES := "res://assets/sprites/subsolo/fx/"
const AUDIO := "res://assets/audio/subsolo_fx/"
const SHADERS := "res://assets/shaders/subsolo_fx/"

var _dados: Dictionary = {}
var _texturas: Dictionary = {}
var _audios: Dictionary = {}
var _shaders: Dictionary = {}


func carregar() -> bool:
	if not _dados.is_empty():
		return true
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFESTO))
	if not parsed is Dictionary:
		return false
	if not parsed.has("assets") or not parsed.has("audio") or not parsed.has("shaders"):
		return false
	_dados = parsed
	return true


func entry(id: String) -> Dictionary:
	carregar()
	return (_dados.get("assets", {}) as Dictionary).get(id, {})


func texture(id: String) -> Texture2D:
	if _texturas.has(id):
		return _texturas[id]
	var e := entry(id)
	if e.is_empty():
		return null
	var recurso = load(SPRITES + String(e["path"]))
	_texturas[id] = recurso
	return recurso


func audio(id: String) -> AudioStream:
	if _audios.has(id):
		return _audios[id]
	carregar()
	var e: Dictionary = (_dados.get("audio", {}) as Dictionary).get(id, {})
	if e.is_empty():
		return null
	var recurso = load(AUDIO + String(e["path"]))
	_audios[id] = recurso
	return recurso


func shader(id: String) -> Shader:
	if _shaders.has(id):
		return _shaders[id]
	carregar()
	var e: Dictionary = (_dados.get("shaders", {}) as Dictionary).get(id, {})
	if e.is_empty():
		return null
	var recurso = load(SHADERS + String(e["path"]))
	_shaders[id] = recurso
	return recurso

