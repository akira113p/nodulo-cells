extends Node2D
## Passe de VFX do Data Center: a grade procedural mantém a leitura pixel-art e
## uma seleção normalizada de PYRECAST/PLUME acrescenta volume em fogo, fumaça,
## faíscas e detritos sem interferir no gameplay.

const SubsoloFxAssets := preload("res://scripts/subsolo/subsolo_fx_assets.gd")
const Limpo := preload("res://scripts/subsolo/subsolo_limpo.gd")

signal impacto_camera(forca: float, importante: bool)
signal som_evento(id: String, forca: float)

const MARGEM_X := 920.0
const MARGEM_Y := 620.0
const LIMITE_EVENTOS := 48
const COR_CIANO := Color(0.2, 0.9, 1.0, 1.0)
const COR_MAGENTA := Color(1.0, 0.2, 0.82, 1.0)
const COR_AMBAR := Color(1.0, 0.67, 0.18, 1.0)

var reduzido := false
var _area_id := ""
var _area: Dictionary = {}
var _emissores := {"energia": [], "fumaca": [], "glitch": []}
var _amostra := {"energia": [], "fumaca": [], "glitch": [], "brasas": [], "queimado": [], "eventos": [], "vendor": [], "fogo_x": 0.0}
var _eventos: Array = []
var _jogador := Vector2.ZERO
var _tempo := 0.0
var _fogo_ativo := false
var _fogo_x := 0.0
var _normal: Node2D
var _aditiva: Node2D
var _vendor_normal: Node2D
var _vendor_aditiva: Node2D
var _calor: Node2D
var _hud: Node2D
var _hud_pulso := 0.0
var _vendor_assets := SubsoloFxAssets.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vendor_assets.carregar()
	_normal = Node2D.new()
	_normal.name = "PolimentoNormal"
	_normal.draw.connect(_desenhar_normal)
	add_child(_normal)
	_vendor_normal = Node2D.new()
	_vendor_normal.name = "PlumeNormal"
	_vendor_normal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_vendor_normal.draw.connect(_desenhar_vendor_normal)
	add_child(_vendor_normal)
	_aditiva = Node2D.new()
	_aditiva.name = "PolimentoAditivo"
	var aditivo := CanvasItemMaterial.new()
	aditivo.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_aditiva.material = aditivo
	_aditiva.draw.connect(_desenhar_aditivo)
	add_child(_aditiva)
	_vendor_aditiva = Node2D.new()
	_vendor_aditiva.name = "PyrecastPlumeAditivo"
	_vendor_aditiva.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var vendor_add := CanvasItemMaterial.new()
	vendor_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_vendor_aditiva.material = vendor_add
	_vendor_aditiva.draw.connect(_desenhar_vendor_aditivo)
	add_child(_vendor_aditiva)
	_criar_calor()
	var camada := CanvasLayer.new()
	camada.layer = 40
	add_child(camada)
	_hud = Node2D.new()
	_hud.name = "GlitchHudLeve"
	_hud.draw.connect(_desenhar_hud)
	camada.add_child(_hud)


func _criar_calor() -> void:
	_calor = Node2D.new()
	_calor.name = "DistorcaoCalorOriginal"
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float fase = 0.0;
uniform float forca = 0.0025;
void fragment() {
	float onda = sin(SCREEN_UV.y * 540.0 + fase * 5.0) * forca;
	float pulso = 0.65 + 0.35 * sin(fase * 2.1);
	vec2 uv = SCREEN_UV + vec2(onda * pulso, 0.0);
	COLOR = textureLod(screen_texture, uv, 0.0);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	_calor.material = material
	_calor.draw.connect(_desenhar_calor)
	add_child(_calor)


func configurar(id: String, area: Dictionary) -> void:
	_area_id = id
	_area = area.duplicate(true)
	_eventos.clear()
	_emissores = {"energia": [], "fumaca": [], "glitch": []}
	if area.is_empty():
		_atualizar_desenho()
		return
	var gy := float(area.get("ground_y", 570.0))
	var rack_i := 0
	for prop in area.get("props", []):
		if String(prop.get("o", "")) != "server_rack":
			continue
		var escala := float(prop.get("s", 1.0))
		var p := Vector2(float(prop["x"]), float(prop.get("y", gy)) - 86.0 * escala)
		_emissores["energia"].append(p)
		if rack_i % 3 == 1:
			_emissores["glitch"].append(p + Vector2(0.0, 16.0))
		if rack_i % 4 == 2:
			_emissores["fumaca"].append(p + Vector2(0.0, 38.0))
		rack_i += 1
	for cabo in area.get("cabos", []):
		var x := float(cabo[0])
		var y := float(cabo[1]) + 180.0
		while y < float(cabo[2]):
			_emissores["energia"].append(Vector2(x, y))
			if int(y / 180.0) % 3 == 0:
				_emissores["fumaca"].append(Vector2(x + 18.0, y + 42.0))
			y += 300.0
	# Áreas sem racks ainda recebem falhas puramente decorativas, longe de
	# plataformas interativas. O final fica limpo: só mantém o fade sonoro.
	if id == "fuga":
		for lamp in area.get("lamps", []):
			_emissores["energia"].append(Vector2(float(lamp[0]), float(lamp[1]) + 72.0))
	elif id == "poco_b":
		for x in range(360, int(area.get("largura", 2400.0)), 620):
			_emissores["glitch"].append(Vector2(float(x), 120.0))
	_aplicar_faxina(id)
	_atualizar_desenho()


## Faxina: só o efeito ambiente da área sobra. "arcos" = curtos em 1 de cada N racks e mais nada; "fogo" (a fuga) fica como está.
func _aplicar_faxina(id: String) -> void:
	var unico := Limpo.ambiente(id)
	if unico == "" or unico == "fogo":
		return
	var arcos: Array = []
	if unico == "arcos":
		var cada := maxi(1, int(Limpo.numero("arcos_cada", 4.0)))
		var i := 0
		for p in _emissores["energia"]:
			if i % cada == 0:
				arcos.append(p)
			i += 1
	_emissores = {"energia": arcos, "fumaca": [], "glitch": []}


func limpar() -> void:
	configurar("", {})
	_fogo_ativo = false
	_hud_pulso = 0.0


func definir_fogo(ativo: bool, x: float) -> void:
	_fogo_ativo = ativo
	_fogo_x = x


func textura_vendor(id: String) -> Texture2D:
	return _vendor_assets.texture(id)


func atualizar(jogador: Vector2, tempo: float, fogo_x := -1.0) -> void:
	_jogador = jogador
	_tempo = tempo
	if fogo_x >= 0.0:
		_fogo_ativo = true
		_fogo_x = fogo_x
	_amostra = amostra(jogador, tempo)
	var proximidade := 0.0
	if _fogo_ativo:
		proximidade = clampf(1.0 - (jogador.x - _fogo_x) / 700.0, 0.0, 1.0)
		_hud_pulso = maxf(_hud_pulso, proximidade * 0.18)
	if _calor.material is ShaderMaterial:
		(_calor.material as ShaderMaterial).set_shader_parameter("fase", tempo)
		(_calor.material as ShaderMaterial).set_shader_parameter("forca", 0.001 + proximidade * 0.003)
	_atualizar_desenho()


func amostra(jogador: Vector2, tempo: float) -> Dictionary:
	var saida := {"energia": [], "fumaca": [], "glitch": [], "brasas": [], "queimado": [], "eventos": [], "vendor": [], "fogo_x": _fogo_x}
	var indice := 0
	for p in _emissores["energia"]:
		if _visivel(p, jogador) and (not reduzido or indice % 2 == 0):
			saida["energia"].append({"pos": p, "fase": _hash01(indice * 13.0 + floor(tempo * 8.0)), "i": indice})
		indice += 1
	indice = 0
	for p in _emissores["fumaca"]:
		if _visivel(p, jogador) and (not reduzido or indice % 2 == 0):
			var fase_fumaca := fposmod(tempo * 0.19 + _hash01(indice * 7.0), 1.0)
			saida["fumaca"].append({"pos": p, "fase": fase_fumaca, "i": indice})
			saida["vendor"].append({
				"id": "smoke_wisp", "pos": p + Vector2(0.0, 14.0),
				"frame": posmod(int(tempo * 24.0) + indice * 7, 32),
				"escala": 1.05, "rot": 0.0, "layer": "normal", "alpha": 0.48,
			})
		indice += 1
	if not reduzido:
		indice = 0
		for p in _emissores["glitch"]:
			if _visivel(p, jogador):
				saida["glitch"].append({"pos": p, "fase": fposmod(tempo * 0.7 + _hash01(indice * 11.0), 1.0), "i": indice})
			indice += 1
	if _fogo_ativo and _area_id == "fuga":
		var altura := float(_area.get("altura", 720.0))
		var segmento := 0
		for y in range(70, int(altura) + 80, 116):
			var fogo_p := Vector2(_fogo_x + 30.0, float(y))
			if _visivel(fogo_p, jogador) and (not reduzido or segmento % 2 == 0):
				saida["vendor"].append({
					"id": "pyre_firestorm_wall", "pos": fogo_p,
					"frame": posmod(int(tempo * 24.0) + segmento * 5, 40),
					"escala": 1.08, "rot": PI * 0.5, "layer": "additive", "alpha": 0.52,
				})
			segmento += 1
		# A própria frente de perigo gera uma coluna escura e irregular. Ela usa o
		# mesmo X autoritativo da parede, então nunca se separa do fogo de gameplay.
		for i in (3 if reduzido else 6):
			var fuma_p := Vector2(
				_fogo_x + 12.0 + _hash01(i * 37.0 + floor(tempo * 2.0)) * 130.0,
				jogador.y - 250.0 + _hash01(i * 41.0) * 500.0
			)
			if _visivel(fuma_p, jogador):
				saida["fumaca"].append({"pos": fuma_p, "fase": fposmod(tempo * 0.13 + i * 0.19, 1.0), "i": 800 + i})
		for i in (5 if reduzido else 10):
			var p := Vector2(_fogo_x + 24.0 + _hash01(i * 17.0 + floor(tempo * 6.0)) * 190.0, jogador.y - 280.0 + _hash01(i * 29.0) * 560.0)
			if _visivel(p, jogador):
				saida["brasas"].append({"pos": p, "fase": fposmod(tempo * 1.8 + i * 0.17, 1.0), "i": i})
		for plataforma in _area.get("plataformas", []):
			var px := float(plataforma["x"])
			var half := float(plataforma["half_w"])
			if px - half < _fogo_x + 30.0:
				var marca := Vector2(minf(px + half - 12.0, _fogo_x - 16.0), float(plataforma["top_y"]) - 2.0)
				if _visivel(marca, jogador):
					saida["queimado"].append({"pos": marca, "largura": minf(half * 1.6, 180.0), "i": int(px)})
	for evento in _eventos:
		if _visivel(evento["pos"], jogador):
			saida["eventos"].append(evento.duplicate())
			var tipo := String(evento["tipo"])
			var t := float(evento["t"])
			if tipo in ["curto", "falha"]:
				saida["vendor"].append({
					"id": "grinder_sparks", "pos": evento["pos"],
					"frame": mini(int(t * 24.0), 23), "escala": 0.82,
					"rot": 0.0, "layer": "additive", "alpha": 0.78,
				})
			if tipo == "falha":
				saida["vendor"].append({
					"id": "plume_rock_shatter", "pos": evento["pos"] + Vector2(0.0, 22.0),
					"frame": mini(int(t * 24.0), 23), "escala": 0.72,
					"rot": 0.0, "layer": "normal", "alpha": 0.68,
				})
			elif tipo == "explosao":
				saida["vendor"].append({
					"id": "plume_wood_splinters", "pos": evento["pos"],
					"frame": mini(int(t * 24.0), 23), "escala": 1.0 if bool(evento["importante"]) else 0.72,
					"rot": 0.0, "layer": "normal", "alpha": 0.76,
				})
				if bool(evento["importante"]):
					saida["vendor"].append({
						"id": "pyre_siege_detonation", "pos": evento["pos"],
						"frame": mini(int(t * 26.0), 35), "escala": 1.18,
						"rot": 0.0, "layer": "additive", "alpha": 0.82,
					})
	return saida


func curto(pos: Vector2, importante := false) -> void:
	_adicionar_evento({"tipo": "curto", "pos": pos, "t": 0.0, "dur": 0.42, "importante": importante})
	som_evento.emit("eletricidade", 0.7 if importante else 0.35)


func falha_maquina(pos: Vector2) -> void:
	_adicionar_evento({"tipo": "falha", "pos": pos, "t": 0.0, "dur": 1.15, "importante": false})
	som_evento.emit("impacto_pequeno", 0.55)


func explosao(pos: Vector2, importante: bool) -> void:
	_adicionar_evento({"tipo": "explosao", "pos": pos, "t": 0.0, "dur": 1.35 if importante else 0.8, "importante": importante})
	_hud_pulso = maxf(_hud_pulso, 0.42 if importante else 0.12)
	som_evento.emit("explosao_grande" if importante else "explosao_pequena", 1.0 if importante else 0.55)


func contagem_eventos() -> int:
	return _eventos.size()


func forca_tremor(origem: Vector2, jogador: Vector2, importante: bool) -> float:
	var alcance := 1150.0 if importante else 620.0
	var base := 0.92 if importante else 0.36
	return base * clampf(1.0 - origem.distance_to(jogador) / alcance, 0.0, 1.0)


func solicitar_tremor(origem: Vector2, jogador: Vector2, importante: bool) -> float:
	var forca := forca_tremor(origem, jogador, importante)
	if forca > 0.01:
		impacto_camera.emit(forca, importante)
	return forca


func _adicionar_evento(evento: Dictionary) -> void:
	if _eventos.size() >= LIMITE_EVENTOS:
		_eventos.pop_front()
	_eventos.append(evento)


func _process(delta: float) -> void:
	_hud_pulso = maxf(0.0, _hud_pulso - delta * 1.9)
	for i in range(_eventos.size() - 1, -1, -1):
		_eventos[i]["t"] = float(_eventos[i]["t"]) + delta
		if float(_eventos[i]["t"]) >= float(_eventos[i]["dur"]):
			_eventos.remove_at(i)
	if _area_id != "" or not _eventos.is_empty() or _hud_pulso > 0.0:
		_atualizar_desenho()


func _atualizar_desenho() -> void:
	if _normal != null:
		_normal.queue_redraw()
	if _vendor_normal != null:
		_vendor_normal.queue_redraw()
	if _aditiva != null:
		_aditiva.queue_redraw()
	if _vendor_aditiva != null:
		_vendor_aditiva.queue_redraw()
	if _calor != null:
		_calor.queue_redraw()
	if _hud != null:
		_hud.queue_redraw()


func _visivel(p: Vector2, jogador: Vector2) -> bool:
	return absf(p.x - jogador.x) <= MARGEM_X and absf(p.y - jogador.y) <= MARGEM_Y


static func _hash01(n: float) -> float:
	return fposmod(sin(n * 12.9898 + 17.13) * 43758.5453, 1.0)


static func _snap(p: Vector2) -> Vector2:
	return Vector2(round(p.x / 2.0) * 2.0, round(p.y / 2.0) * 2.0)


## Cabos dos poços conduzem descargas verticais longas. Nos demais ambientes,
## a energia fica presa ao equipamento como um curto curto e ascendente — nunca
## atravessa a sala horizontalmente.
static func deslocamento_arco(id: String) -> Vector2:
	return Vector2(0.0, 82.0) if id in ["poco_a", "poco_b"] else Vector2(0.0, -28.0)


func _desenhar_normal() -> void:
	for marca in _amostra["queimado"]:
		var p: Vector2 = marca["pos"]
		var w := float(marca["largura"])
		_normal.draw_rect(Rect2(p.x - w * 0.5, p.y - 5.0, w, 8.0), Color(0.08, 0.035, 0.025, 0.82))
		_normal.draw_rect(Rect2(p.x - w * 0.45, p.y - 3.0, w * 0.9, 2.0), Color(0.72, 0.2, 0.035, 0.48))
	for fumaca in _amostra["fumaca"]:
		_desenhar_fumaca(_normal, fumaca)
	for glitch in _amostra["glitch"]:
		_desenhar_glitch(_normal, glitch)
	for evento in _amostra["eventos"]:
		_desenhar_evento(_normal, evento, false)


func _desenhar_aditivo() -> void:
	for energia in _amostra["energia"]:
		_desenhar_arco(_aditiva, energia)
	for brasa in _amostra["brasas"]:
		var p := _snap(brasa["pos"])
		var f := float(brasa["fase"])
		_aditiva.draw_rect(Rect2(p.x, p.y - f * 14.0, 4.0, 4.0), Color(1.0, 0.42 + f * 0.35, 0.08, 0.72))
	for evento in _amostra["eventos"]:
		_desenhar_evento(_aditiva, evento, true)


func _desenhar_vendor_normal() -> void:
	for efeito in _amostra["vendor"]:
		if String(efeito["layer"]) == "normal":
			_desenhar_vendor(_vendor_normal, efeito)


func _desenhar_vendor_aditivo() -> void:
	for efeito in _amostra["vendor"]:
		if String(efeito["layer"]) == "additive":
			_desenhar_vendor(_vendor_aditiva, efeito)


func _desenhar_vendor(c: Node2D, efeito: Dictionary) -> void:
	var id := String(efeito["id"])
	var meta: Dictionary = _vendor_assets.entry(id)
	var tex := _vendor_assets.texture(id)
	if meta.is_empty() or tex == null:
		return
	var colunas := int(meta.get("columns", 1))
	var quadros := int(meta.get("frames", 1))
	var frame := clampi(int(efeito.get("frame", 0)), 0, maxi(quadros - 1, 0))
	if bool(meta.get("loop", false)):
		frame = posmod(frame, maxi(quadros, 1))
	var w := float(meta.get("w", 64.0))
	var h := float(meta.get("h", 64.0))
	var escala := float(efeito.get("escala", 1.0))
	var tamanho := Vector2(w, h) * escala
	var anchor_data: Array = meta.get("anchor", [0.5, 0.5])
	var ancora := Vector2(float(anchor_data[0]), float(anchor_data[1]))
	var src := Rect2(float(frame % colunas) * w, float(frame / colunas) * h, w, h)
	var alpha := float(efeito.get("alpha", 1.0))
	var cor := Color(1.0, 1.0, 1.0, alpha)
	if id == "smoke_wisp":
		cor = Color(0.62, 0.68, 0.72, alpha)
	elif id == "pyre_firestorm_wall":
		cor = Color(1.0, 0.7, 0.5, alpha)
	c.draw_set_transform(efeito["pos"], float(efeito.get("rot", 0.0)), Vector2.ONE)
	c.draw_texture_rect_region(tex, Rect2(-tamanho * ancora, tamanho), src, cor)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _desenhar_fumaca(c: Node2D, dado: Dictionary) -> void:
	var p: Vector2 = dado["pos"]
	var fase := float(dado["fase"])
	for i in 6:
		var h := _hash01(float(dado["i"] * 31 + i))
		var q := _snap(p + Vector2((h - 0.5) * 58.0, -fase * 70.0 - i * 9.0))
		var tam := 10.0 + h * 18.0
		c.draw_rect(Rect2(q - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(0.08, 0.1, 0.13, 0.24 + 0.08 * (1.0 - fase)))
		c.draw_rect(Rect2(q.x - tam * 0.35, q.y - tam * 0.45, tam * 0.55, 4.0), Color(0.22, 0.29, 0.34, 0.18))


func _desenhar_glitch(c: Node2D, dado: Dictionary) -> void:
	var p: Vector2 = dado["pos"]
	var fase := float(dado["fase"])
	var desloc: float = roundf(sin(fase * TAU * 3.0) * 8.0)
	for i in 3:
		var cor := COR_CIANO if i == 0 else (COR_MAGENTA if i == 1 else Color.WHITE)
		cor.a = 0.14 + 0.05 * i
		var x: float = p.x + desloc * float(i - 1)
		c.draw_rect(Rect2(x - 18.0, p.y - 32.0 + i * 9.0, 36.0, 5.0), cor)
		c.draw_rect(Rect2(x - 12.0, p.y - 20.0, 24.0, 34.0), Color(cor, cor.a * 0.55), false, 2.0)


func _desenhar_arco(c: Node2D, dado: Dictionary) -> void:
	var p: Vector2 = dado["pos"]
	var fase := float(dado["fase"])
	var longo := _area_id in ["poco_a", "poco_b"]
	var fim := p + deslocamento_arco(_area_id)
	var pts := PackedVector2Array()
	for k in 7:
		var u := float(k) / 6.0
		var base := p.lerp(fim, u)
		var jitter := (_hash01(float(dado["i"] * 43 + k) + floor(_tempo * 15.0)) - 0.5) * (18.0 if longo else 8.0)
		base += Vector2(jitter, 0.0)
		pts.append(_snap(base))
	var cor := COR_CIANO.lerp(COR_MAGENTA, fase * 0.35)
	cor.a = 0.42 + fase * 0.45
	c.draw_polyline(pts, Color(cor, cor.a * 0.35), 6.0)
	c.draw_polyline(pts, cor, 2.0)


func _desenhar_evento(c: Node2D, evento: Dictionary, aditivo: bool) -> void:
	var tipo := String(evento["tipo"])
	var p: Vector2 = evento["pos"]
	var t := float(evento["t"])
	var dur := float(evento["dur"])
	var u := clampf(t / dur, 0.0, 1.0)
	if tipo == "explosao":
		if aditivo:
			var raio := (18.0 if not bool(evento["importante"]) else 36.0) + u * 44.0
			c.draw_circle(_snap(p), raio, Color(1.0, 0.32, 0.04, 0.32 * (1.0 - u)))
			c.draw_arc(_snap(p), raio * 1.3, 0.0, TAU, 24, Color(1.0, 0.82, 0.32, 0.7 * (1.0 - u)), 3.0)
		else:
			_desenhar_fragmentos(c, evento, 18 if bool(evento["importante"]) else 9)
	elif tipo == "falha":
		if aditivo:
			_desenhar_arco(c, {"pos": p, "fase": u, "i": int(p.x)})
		else:
			_desenhar_fragmentos(c, evento, 8)
	elif tipo == "curto" and aditivo:
		_desenhar_arco(c, {"pos": p, "fase": 1.0 - u, "i": int(p.y)})


func _desenhar_fragmentos(c: Node2D, evento: Dictionary, quantidade: int) -> void:
	var p: Vector2 = evento["pos"]
	var t := float(evento["t"])
	var cores := [Color(0.55, 0.62, 0.68), Color(0.55, 0.84, 0.94), Color(0.88, 0.83, 0.68), Color(0.18, 0.72, 0.58)]
	for i in quantidade:
		var ang := -PI + _hash01(i * 19.0 + p.x) * PI
		var vel := 70.0 + _hash01(i * 23.0 + p.y) * 190.0
		var q := p + Vector2(cos(ang), sin(ang)) * vel * t + Vector2(0.0, 210.0 * t * t)
		var tam := Vector2(3.0 + float(i % 3) * 2.0, 3.0 + float((i + 1) % 2) * 3.0)
		c.draw_rect(Rect2(_snap(q) - tam * 0.5, tam), cores[i % cores.size()])


func _desenhar_calor() -> void:
	if not _fogo_ativo or reduzido or _area_id != "fuga":
		return
	var altura := float(_area.get("altura", 720.0))
	_calor.draw_rect(Rect2(_fogo_x - 112.0, 0.0, 170.0, altura), Color.WHITE)


func _desenhar_hud() -> void:
	if _hud_pulso <= 0.01:
		return
	var vp := get_viewport_rect().size
	var desloc: float = roundf(sin(_tempo * 47.0) * 5.0 * _hud_pulso)
	_hud.draw_rect(Rect2(0.0 + desloc, 18.0, vp.x * 0.33, 2.0), Color(0.15, 0.9, 1.0, _hud_pulso * 0.45))
	_hud.draw_rect(Rect2(vp.x * 0.58 - desloc, 42.0, vp.x * 0.34, 2.0), Color(1.0, 0.18, 0.72, _hud_pulso * 0.32))
	_hud.draw_rect(Rect2(vp.x * 0.12, vp.y - 34.0 + desloc, vp.x * 0.18, 2.0), Color(1.0, 0.78, 0.22, _hud_pulso * 0.25))
