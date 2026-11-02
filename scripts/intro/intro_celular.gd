class_name IntroCelular
extends Node3D
## O celular do estagiário no fim da abertura: aparelho 3D com a tela desenhada num SubViewport
## (conversa com o RH da Nódulo). set_time(s) põe a tela no instante s desde que ele abre a
## conversa: "digitando…" e as mensagens chegando uma a uma, tudo função do tempo (seek).

const SIZE := Vector2(0.071, 0.150)
const SCREEN_PX := Vector2i(360, 760)
## [instante (s desde que ele abre a conversa), texto]
const MSGS := [
	[0.6, "Oi! Aqui é a Marta, do RH da Nódulo."],
	[2.0, "Parabéns: você passou para a vaga de estágio!"],
	[3.5, "Seu primeiro dia é amanhã. Esteja aqui às 8h em ponto."],
	[5.0, "E venha arrumado: camisa social e gravata."],
]
## palavras em destaque nas mensagens (negrito e cor)
const KEYWORDS := ["passou", "estágio!", "amanhã.", "8h", "arrumado:"]
const ACCENT := Color(1.0, 0.78, 0.3)
const FONT_MSG := 28
const HOUR := "23:47"
const LOGO := "res://assets/icon_nodulo.png"

var viewport: SubViewport
var ui: Control
var screen_mat: StandardMaterial3D
var glow := 0.0
var _t := -1.0
var _awake := 0.0
var _logo: Texture2D
var _bold: FontVariation


func _init() -> void:
	name = "Celular"


func _ready() -> void:
	viewport = SubViewport.new()
	viewport.size = SCREEN_PX
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	ui = Control.new()
	ui.size = Vector2(SCREEN_PX)
	ui.draw.connect(_draw_ui)
	viewport.add_child(ui)
	_bold = FontVariation.new()
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.9
	if ResourceLoader.exists(LOGO):
		_logo = load(LOGO)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(SIZE.x, SIZE.y, 0.0085)
	body.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.035, 0.035, 0.04)
	mat.roughness = 0.3
	mat.metallic = 0.6
	body.material_override = mat
	add_child(body)
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = SIZE - Vector2(0.004, 0.006)
	scr.mesh = qm
	scr.position = Vector3(0, 0, 0.0044)
	screen_mat = StandardMaterial3D.new()
	screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen_mat.albedo_texture = viewport.get_texture()
	screen_mat.albedo_color = Color(0, 0, 0)
	scr.material_override = screen_mat
	add_child(scr)


## s < 0: tela apagada; awake 0..1: a tela acende (notificação/vibração).
func set_time(s: float, awake: float) -> void:
	_t = s
	_awake = clampf(awake, 0.0, 1.0)
	glow = _awake
	if screen_mat != null:
		screen_mat.albedo_color = Color(1, 1, 1).lerp(Color(0, 0, 0), 1.0 - _awake)
	if ui != null:
		ui.queue_redraw()


func _draw_ui() -> void:
	var w := float(SCREEN_PX.x)
	var h := float(SCREEN_PX.y)
	var font := ThemeDB.fallback_font
	ui.draw_rect(Rect2(0, 0, w, h), Color(0.06, 0.07, 0.09))
	if _t >= 0.0:
		_draw_chat(font, w, h)
	# tela de bloqueio: no começo do inserto; quando ele abre, ela sobe e sai
	var lift := 0.0 if _t < 0.0 else clampf(_t / 0.3, 0.0, 1.0)
	if lift < 1.0:
		_draw_lock(font, w, h, -h * lift * lift)
	# barra de status
	ui.draw_string(font, Vector2(22, 34), HOUR, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.95, 0.95, 0.95))
	for i in 4:
		ui.draw_rect(Rect2(w - 92 + i * 9, 30 - i * 4, 6, 4 + i * 4), Color(0.95, 0.95, 0.95))
	ui.draw_rect(Rect2(w - 46, 18, 30, 14), Color(0.95, 0.95, 0.95), false, 2.0)
	ui.draw_rect(Rect2(w - 43, 21, 18, 8), Color(0.95, 0.95, 0.95))


func _draw_lock(font: Font, w: float, h: float, oy: float) -> void:
	ui.draw_rect(Rect2(0, oy, w, h), Color(0.09, 0.1, 0.14))
	ui.draw_string(font, Vector2(0, oy + 190), HOUR, HORIZONTAL_ALIGNMENT_CENTER, w, 92, Color(0.97, 0.97, 0.98))
	ui.draw_string(font, Vector2(0, oy + 236), "sexta-feira, 30 de outubro", HORIZONTAL_ALIGNMENT_CENTER, w, 22, Color(0.8, 0.82, 0.86))
	# a notificação entra de cima
	var k := clampf((_awake - 0.5) * 2.0, 0.0, 1.0)
	var card := Rect2(14, oy + 290 - (1.0 - k) * 30.0, w - 28, 150)
	_round_rect(card, 18.0, Color(0.2, 0.22, 0.27, 0.97 * k))
	_avatar(Vector2(50, card.position.y + 40), 22)
	ui.draw_string(_bold, Vector2(84, card.position.y + 36), "RH · Nódulo", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, k))
	ui.draw_string(font, Vector2(w - 86, card.position.y + 36), "agora", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.75, 0.77, 0.8, k))
	ui.draw_string(font, Vector2(84, card.position.y + 60), "2 novas mensagens", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.7, 0.72, 0.76, k))
	ui.draw_string(_bold, Vector2(30, card.position.y + 100), "Parabéns: você passou", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(1, 1, 1, k))
	ui.draw_string(_bold, Vector2(30, card.position.y + 132), "para a vaga de estágio!", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, ACCENT * Color(1, 1, 1, k))
	ui.draw_string(font, Vector2(0, oy + h - 40), "deslize para abrir", HORIZONTAL_ALIGNMENT_CENTER, w, 18, Color(0.7, 0.72, 0.76, 0.8))


func _draw_chat(font: Font, w: float, h: float) -> void:
	var typing := false
	for m in MSGS:
		var at: float = m[0]
		if _t >= at - 0.7 and _t < at:
			typing = true
	# bolhas: altura total para rolar quando passam da tela (a mais nova fica sempre visível)
	var top := 140.0
	var bottom := h - 86.0
	var items := []
	var total := 0.0
	for m in MSGS:
		var at: float = m[0]
		if _t < at:
			break
		var lines := _wrap_words(font, String(m[1]), FONT_MSG, w - 92)
		var bh := 26.0 + lines.size() * 36.0 + 16.0
		items.append([at, lines, bh])
		total += bh + 14.0
	if typing:
		total += 58.0
	var target_scroll := maxf(0.0, total - (bottom - top))
	var y := top - target_scroll
	for it in items:
		var at: float = it[0]
		var lines: Array = it[1]
		var bh: float = it[2]
		var k := clampf((_t - at) / 0.25, 0.0, 1.0)
		var e := 1.0 - (1.0 - k) * (1.0 - k)
		var r := Rect2(14, y + (1.0 - e) * 22.0, w - 46, bh)
		_round_rect(r, 18.0, Color(0.19, 0.21, 0.26, k))
		for i in lines.size():
			var xx := 30.0
			for word in lines[i]:
				var hot := KEYWORDS.has(word)
				var f: Font = _bold if hot else font
				var col := ACCENT if hot else Color(0.96, 0.97, 0.98)
				ui.draw_string(f, Vector2(xx, r.position.y + 40 + i * 36), word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_MSG, col * Color(1, 1, 1, k))
				xx += f.get_string_size(word + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_MSG).x
		ui.draw_string(font, Vector2(r.end.x - 60, r.end.y - 10), HOUR, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.7, 0.72, 0.76, k))
		y += bh + 14.0
	if typing:
		var r2 := Rect2(14, y, 96, 46)
		_round_rect(r2, 18.0, Color(0.19, 0.21, 0.26))
		for i in 3:
			var bob := 0.5 + 0.5 * sin(_t * 9.0 - i * 0.9)
			ui.draw_circle(Vector2(38 + i * 22, y + 25 - bob * 5.0), 6.0, Color(0.78, 0.8, 0.84))
	# cabeçalho por cima das bolhas que sobem
	ui.draw_rect(Rect2(0, 0, w, 128), Color(0.1, 0.12, 0.15))
	_avatar(Vector2(54, 88), 28)
	ui.draw_string(_bold, Vector2(96, 86), "RH · Nódulo", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color(1, 1, 1))
	ui.draw_string(font, Vector2(96, 112), "digitando…" if typing else "online", HORIZONTAL_ALIGNMENT_LEFT, -1, 19,
		Color(0.45, 0.85, 0.55) if typing else Color(0.7, 0.72, 0.76))
	# campo de resposta
	ui.draw_rect(Rect2(0, h - 80, w, 80), Color(0.06, 0.07, 0.09))
	_round_rect(Rect2(14, h - 68, w - 28, 50), 24.0, Color(0.14, 0.16, 0.19))
	ui.draw_string(font, Vector2(34, h - 36), "Mensagem", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.5, 0.52, 0.56))


func _round_rect(r: Rect2, rad: float, col: Color) -> void:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	ui.draw_rect(Rect2(r.position.x + rad, r.position.y, r.size.x - 2.0 * rad, r.size.y), col)
	ui.draw_rect(Rect2(r.position.x, r.position.y + rad, rad, r.size.y - 2.0 * rad), col)
	ui.draw_rect(Rect2(r.end.x - rad, r.position.y + rad, rad, r.size.y - 2.0 * rad), col)
	for c in [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad),
			Vector2(r.position.x + rad, r.end.y - rad), r.end - Vector2(rad, rad)]:
		ui.draw_circle(c, rad, col)


func _avatar(c: Vector2, r: float) -> void:
	ui.draw_circle(c, r, Color(0.95, 0.72, 0.3))
	if _logo != null:
		ui.draw_texture_rect(_logo, Rect2(c - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), false)


## Quebra em linhas de palavras (as palavras em destaque são mais largas, em negrito).
func _wrap_words(font: Font, text: String, fsize: int, width: float) -> Array:
	var out := []
	var line := []
	var lw := 0.0
	for word in text.split(" "):
		var f: Font = _bold if KEYWORDS.has(word) else font
		var ww := f.get_string_size(word + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		if lw + ww > width and not line.is_empty():
			out.append(line)
			line = []
			lw = 0.0
		line.append(word)
		lw += ww
	if not line.is_empty():
		out.append(line)
	return out

