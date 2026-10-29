extends SceneTree

# Todo arquivo citado em assets/rea/catalogo.json abre no Godot: PNG, OGG, JSON e a fonte bitmap.

const CATALOGO := "res://assets/rea/catalogo.json"

var total := 0
var falhou := false


func _initialize() -> void:
	if not FileAccess.file_exists(CATALOGO):
		push_error("catalogo.json não encontrado")
		quit(1)
		return
	var dados = JSON.parse_string(FileAccess.get_file_as_string(CATALOGO))
	if typeof(dados) != TYPE_DICTIONARY:
		push_error("catalogo.json inválido")
		quit(1)
		return
	for grupo in dados.itens.values():
		for caminho in grupo:
			_png(caminho)
	for caminho in dados.pokemon:
		_png(caminho)
	for chave in ["partida", "efeitos"]:
		for entrada in dados[chave].values():
			_png(entrada.strip)
	for caminho in dados.sons.values():
		_ogg(caminho)
	_fonte(dados.fonte_hud)
	_png(dados.soco.tira)
	_png(dados.soco.efeito.strip)
	for caminho in dados.soco.sons.values():
		_ogg(caminho)
	for grupo in dados.mundos.values():
		for caminho in grupo:
			_png(caminho)
	if not dados.has("luta"):
		_erro("luta")
	else:
		for caminho in [dados.luta.motor, dados.luta.palco, dados.luta.comum]:
			_json(caminho)
		for caminho in dados.luta.lutadores.values():
			_json(caminho)
		for caminho in dados.luta.musica.values():
			_ogg(caminho)
	if falhou:
		quit(1)
		return
	print("REA_CATALOGO ok %d" % total)
	quit(0)


func _png(caminho: String) -> void:
	total += 1
	if Image.load_from_file(ProjectSettings.globalize_path(caminho)) == null:
		_erro(caminho)


func _ogg(caminho: String) -> void:
	total += 1
	if AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(caminho)) == null:
		_erro(caminho)


func _json(caminho: String) -> void:
	total += 1
	if typeof(JSON.parse_string(FileAccess.get_file_as_string(caminho))) != TYPE_DICTIONARY:
		_erro(caminho)


func _fonte(caminho: String) -> void:
	total += 1
	if FontFile.new().load_bitmap_font(caminho) != OK:
		_erro(caminho)


func _erro(caminho: String) -> void:
	push_error(caminho)
	falhou = true
