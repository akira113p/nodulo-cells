extends RefCounted
## Assets do Dead Cells extraídos por tools/extract_dc_office.py (Motion Twin / Evil
## Empire, uso acadêmico). Lidos direto do disco, como o resto do jogo, para não
## depender da importação do editor.

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const ROOT := "res://assets/sprites/dc_office/"
const FONT_ROOT := "res://assets/fonts/dc/"
## Manifestos extras somados ao do Dead Cells: os NPCs do Super Smash Flash 2
## (tools/ssf2/extract_ssf2.py). Neles "file" é um caminho res:// completo.
const EXTRA_MANIFESTS := ["res://assets/sprites/ssf2/manifest.json"]
## Tamanho de um pixel do Dead Cells na tela.
const S := 2.0

static var _manifest: Dictionary = {}
static var _cache: Dictionary = {}
static var _fonts: Dictionary = {}


static func manifest() -> Dictionary:
	if _manifest.is_empty():
		var f := FileAccess.open(ROOT + "manifest.json", FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				_manifest = parsed
		for extra_path in EXTRA_MANIFESTS:
			var fe := FileAccess.open(extra_path, FileAccess.READ)
			if fe == null:
				continue
			var extra = JSON.parse_string(fe.get_as_text())
			if typeof(extra) != TYPE_DICTIONARY:
				continue
			for kind in extra:
				if not _manifest.has(kind):
					_manifest[kind] = {}
				_manifest[kind].merge(extra[kind], true)
	return _manifest


static func entry(kind: String, asset_name: String) -> Dictionary:
	return manifest().get(kind, {}).get(asset_name, {})


## Textura do asset. Com lit = true e mapa de normais disponível, devolve uma
## CanvasTexture para a luz 2D revelar o relevo.
static func tex(kind: String, asset_name: String, lit := false) -> Texture2D:
	var key := "%s/%s/%s" % [kind, asset_name, lit]
	if _cache.has(key):
		return _cache[key]
	var e := entry(kind, asset_name)
	var t: Texture2D = null
	if not e.is_empty():
		var file := String(e["file"])
		var diffuse := _load(file if file.begins_with("res://") else ROOT + file)
		if lit and e.has("normal") and diffuse != null:
			var ct := CanvasTexture.new()
			ct.diffuse_texture = diffuse
			ct.normal_texture = _load(ROOT + String(e["normal"]))
			ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			t = ct
		else:
			t = diffuse
	_cache[key] = t
	return t


static func prop(asset_name: String, lit := true) -> Texture2D:
	return tex("props", asset_name, lit)


static func _load(path: String) -> Texture2D:
	return Arquivos.textura(path)


## Fonte bitmap do Dead Cells (adys_27, berylium_48, dosis_18...).
static func font(font_name: String) -> Font:
	if _fonts.has(font_name):
		return _fonts[font_name]
	var f: Font = ThemeDB.fallback_font
	var path := String(FONT_ROOT + font_name + ".fnt")
	if ResourceLoader.exists(path) and load(path) is FontFile:
		var ff := (load(path) as FontFile).duplicate() as FontFile
		ff.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
		f = ff
	elif FileAccess.file_exists(path):
		var ff := FontFile.new()
		if ff.load_bitmap_font(path) == OK:
			ff.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
			f = ff
	_fonts[font_name] = f
	return f


static func font_size(font_name: String) -> int:
	return int(manifest().get("fonts", {}).get(font_name, {}).get("size", 16))


## Uma animação em tira: devolve {tex, frames, w, h, fps, ...} ou {}.
static func anim(asset_name: String, kind := "anims", lit := false) -> Dictionary:
	var e := entry(kind, asset_name)
	if e.is_empty():
		return {}
	var d := e.duplicate()
	d["tex"] = tex(kind, asset_name, lit)
	return d


## Desenha o quadro de uma animação em tira com o canto superior esquerdo em pos.
static func draw_anim_frame(c: CanvasItem, a: Dictionary, frame: int, pos: Vector2, scale := S, flip := false, mod := Color.WHITE) -> void:
	if a.is_empty() or a.get("tex") == null:
		return
	var fw := float(a["w"])
	var fh := float(a["h"])
	var n := int(a["frames"])
	var src := Rect2(fw * (posmod(frame, n)), 0, fw, fh)
	var size := Vector2(fw, fh) * scale
	var dst := Rect2(pos, size)
	if flip:
		# largura negativa espelha a textura no mesmo lugar
		dst = Rect2(pos, Vector2(-size.x, size.y))
	c.draw_texture_rect_region(a["tex"], dst, src, mod)
