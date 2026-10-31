extends RefCounted
## Cores, medidas e ícones pixel (32x32, desenhados por código) do Windows 11 do Open Space.

const COR_FUNDO := Color("1b2230")
const COR_JANELA := Color("f3f3f3")
const COR_BARRA_JANELA := Color("e6ebf2")
const COR_TEXTO := Color("1c1c1c")
const COR_TEXTO_CLARO := Color("f2f4f8")
const COR_BARRA_TAREFAS := Color(0.12, 0.14, 0.2, 0.92)
const COR_DESTAQUE := Color("4c9be8")
const COR_ERRO := Color("e5534b")
const COR_OK := Color("4caf6a")
const RAIO := 8
const ALTURA_BARRA_TAREFAS := 44
const ALTURA_TITULO := 28

const _CORES := {
	"email": [Color("2b6cb0"), Color("ffffff")],
	"explorador": [Color("f2c04b"), Color("c98f1a")],
	"navegador": [Color("2fa3e6"), Color("e8f6ff")],
	"bloco": [Color("e9edf2"), Color("4c9be8")],
	"terminal": [Color("12161d"), Color("5de08a")],
	"pasta": [Color("f2c04b"), Color("c98f1a")],
	"arquivo": [Color("f5f5f5"), Color("9aa5b4")],
	"lixeira": [Color("aeb8c6"), Color("6f7b8c")],
	"iniciar": [Color("4c9be8"), Color("8cc4ff")],
}
static var _cache := {}


static func caixa(cor: Color, raio := RAIO) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = cor
	sb.set_corner_radius_all(raio)
	return sb


static func icone(nome: String) -> ImageTexture:
	if _cache.has(nome):
		return _cache[nome]
	var par: Array = _CORES.get(nome, [Color("888888"), Color("dddddd")])
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var a: Color = par[0]
	var b: Color = par[1]
	match nome:
		"iniciar":
			for q in [Vector2i(5, 5), Vector2i(17, 5), Vector2i(5, 17), Vector2i(17, 17)]:
				img.fill_rect(Rect2i(q.x, q.y, 10, 10), a)
			img.fill_rect(Rect2i(15, 5, 2, 22), Color(0, 0, 0, 0))
			img.fill_rect(Rect2i(5, 15, 22, 2), Color(0, 0, 0, 0))
		"pasta":
			img.fill_rect(Rect2i(3, 8, 12, 5), b)
			img.fill_rect(Rect2i(3, 11, 26, 17), a)
		"arquivo":
			img.fill_rect(Rect2i(7, 3, 18, 26), a)
			img.fill_rect(Rect2i(7, 3, 18, 2), b)
			for y in [10, 15, 20]:
				img.fill_rect(Rect2i(10, y, 12, 2), b)
		"terminal":
			img.fill_rect(Rect2i(3, 5, 26, 22), a)
			img.fill_rect(Rect2i(7, 11, 5, 2), b)
			img.fill_rect(Rect2i(9, 13, 3, 2), b)
			img.fill_rect(Rect2i(15, 17, 9, 2), b)
		"lixeira":
			img.fill_rect(Rect2i(8, 9, 16, 19), a)
			img.fill_rect(Rect2i(6, 6, 20, 3), b)
			for x in [11, 15, 19]:
				img.fill_rect(Rect2i(x, 12, 2, 13), b)
		_:
			img.fill_rect(Rect2i(3, 5, 26, 22), a)
			img.fill_rect(Rect2i(7, 10, 18, 3), b)
			img.fill_rect(Rect2i(7, 16, 14, 3), b)
	var tex := ImageTexture.create_from_image(img)
	_cache[nome] = tex
	return tex


static func esvaziar_cache() -> void:
	_cache.clear()


static func criar_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 14
	var estados := {"normal": Color("e3e8f0"), "hover": Color("d3ddee"), "pressed": Color("bccbe6"), "focus": Color("e3e8f0"), "disabled": Color("eceff4")}
	for k in estados:
		var sb := caixa(estados[k], 6)
		sb.set_content_margin_all(6)
		if k == "focus":
			sb.set_border_width_all(2)
			sb.border_color = COR_DESTAQUE
		t.set_stylebox(k, "Button", sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", COR_TEXTO)
	var campo := caixa(Color.WHITE, 4)
	campo.set_content_margin_all(5)
	campo.set_border_width_all(1)
	campo.border_color = Color("b7c0cf")
	for tipo in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", tipo, campo)
		t.set_stylebox("focus", tipo, campo)
		t.set_stylebox("read_only", tipo, campo)
		t.set_color("font_color", tipo, COR_TEXTO)
		t.set_color("font_placeholder_color", tipo, Color("8a93a3"))
		t.set_color("caret_color", tipo, COR_TEXTO)
		t.set_color("font_readonly_color", tipo, COR_TEXTO)
	var lista := caixa(Color("eef1f6"), 4)
	t.set_stylebox("panel", "ItemList", lista)
	t.set_stylebox("focus", "ItemList", lista)
	t.set_color("font_color", "ItemList", COR_TEXTO)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_stylebox("selected", "ItemList", caixa(COR_DESTAQUE, 4))
	t.set_stylebox("selected_focus", "ItemList", caixa(COR_DESTAQUE, 4))
	t.set_color("font_color", "Label", COR_TEXTO)
	return t
