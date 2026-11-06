extends Node2D
## VFX do Subsolo com os efeitos extraídos do res.pak do Dead Cells via REA (assets/rea/catalogo.json → "subsolo"):
## faísca, curto, fogo, fumaça, explosão, luz de emergência e o Núcleo. Tem teto de partículas, no máximo 3 flashes por
## segundo e respeita o "Reduzir efeitos" (`reduzido`).

const CATALOGO := "res://assets/rea/catalogo.json"
const SubsoloAssets := preload("res://scripts/subsolo/subsolo_assets.gd")
const Limpo := preload("res://scripts/subsolo/subsolo_limpo.gd")
const SubsoloFxAssets := preload("res://scripts/subsolo/subsolo_fx_assets.gd")
const GTA_FIREBALL := preload("res://assets/sprites/gta_fx/fireball6.png")
const FLASHES_POR_SEGUNDO := 3
## efeitos desenhados com a base no ponto (o resto, com o centro)
const BASE := ["fogo", "explosao_a", "fumaca"]

signal flash(intensidade)

var limite_particulas := 600
var reduzido := false

var _meta := {}
var _tex := {}
var _ativos: Array = []
var _flashes: Array = []
var _relogio := 0.0
var _par := 0
var _luzes: Array = []
var _luz_ligada := false
var _nucleo_pos := Vector2.ZERO
var _nucleo_carga := 0.0
var _nucleo_acc := 0.0
var _aditiva: Node2D
var _normal: Node2D
var _digital: Node2D
var _arte := SubsoloAssets.new()
var _fx_arte := SubsoloFxAssets.new()
var _parede_ativa := false
var _parede_x := 0.0
var _parede_altura := 720.0
var _parede_tempo := 0.0
var _parede_amostra: Dictionary = {}
var _parede_reduzida := false
var _avisos_explosao: Array = []
var _ambiente_id := ""
var _ambiente_emissores := {"digital": [], "vapor": [], "atmosfera": [], "sprinkler": [], "fogo": [], "glitch": []}
var _ambiente_amostra := {"digital": [], "vapor": [], "atmosfera": [], "sprinkler": [], "fogo": [], "glitch": []}
var _vendor_ativos: Array = []


func _ready() -> void:
	var cat = JSON.parse_string(FileAccess.get_file_as_string(CATALOGO))
	if cat is Dictionary:
		_meta = (cat.get("subsolo", {}) as Dictionary).get("vfx", {})
	_normal = Node2D.new()
	_normal.draw.connect(func(): _desenhar(_normal, false))
	add_child(_normal)
	_fx_arte.carregar()
	_digital = Node2D.new()
	_digital.name = "FalhasDigitais"
	# O sampler chromatic_glitch usa uma função com sampler2D que o compilador
	# do Godot 4.7.2 rejeita ao receber TEXTURE. O blend nativo mantém a arte
	# nítida e o OVERCAST do mesmo pacote continua usado no sprinkler.
	var digital_material := CanvasItemMaterial.new()
	digital_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_digital.material = digital_material
	_digital.draw.connect(_desenhar_digital)
	add_child(_digital)
	_aditiva = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_aditiva.material = m
	_aditiva.draw.connect(func(): _desenhar(_aditiva, true))
	add_child(_aditiva)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_arte.carregar()


func configurar_ambiente(id: String, area: Dictionary) -> void:
	_ambiente_id = id
	_ambiente_emissores = {"digital": [], "vapor": [], "atmosfera": [], "sprinkler": [], "fogo": [], "glitch": []}
	_ambiente_amostra = {"digital": [], "vapor": [], "atmosfera": [], "sprinkler": [], "fogo": [], "glitch": []}
	var gy := float(area.get("ground_y", 570.0))
	var w := float(area.get("largura", 1280.0))
	var h := float(area.get("altura", 720.0))
	var rack_i := 0
	for prop in area.get("props", []):
		if String(prop.get("o", "")) != "server_rack":
			continue
		var escala := float(prop.get("s", 1.0))
		var pos := Vector2(float(prop["x"]), float(prop.get("y", gy)) - 88.0 * escala)
		if rack_i % 2 == 0:
			_ambiente_emissores["digital"].append(pos)
		if rack_i % 7 == 3:
			_ambiente_emissores["vapor"].append(pos + Vector2(0.0, 42.0))
		rack_i += 1
	if id in ["poco_a", "poco_b"]:
		var y := 260.0
		var lado := 0
		while y < h - 100.0:
			_ambiente_emissores["vapor"].append(Vector2(130.0 if lado % 2 == 0 else w - 130.0, y))
			if lado % 2 == 0:
				_ambiente_emissores["atmosfera"].append(Vector2(w * 0.5, y + 120.0))
			y += 420.0
			lado += 1
	if id in ["antecamara", "hub", "poco_b"]:
		var x := 420.0
		while x < w:
			_ambiente_emissores["vapor"].append(Vector2(x, minf(gy - 120.0, h - 150.0)))
			x += 760.0
	if id == "fuga":
		var lamp_i := 0
		for lamp in area.get("lamps", []):
			if lamp_i % 2 == 0:
				_ambiente_emissores["sprinkler"].append(Vector2(float(lamp[0]), float(lamp[1]) + 115.0))
			lamp_i += 1
		var x := 360.0
		while x < w:
			_ambiente_emissores["fogo"].append(Vector2(x, gy - 20.0))
			if int(x) % 720 == 0:
				_ambiente_emissores["glitch"].append(Vector2(x + 90.0, gy - 120.0))
			if int(x) % 840 == 360:
				_ambiente_emissores["atmosfera"].append(Vector2(x + 160.0, gy - 46.0))
			x += 420.0
	if id == "corredor_racks":
		for x in range(700, int(w), 920):
			_ambiente_emissores["glitch"].append(Vector2(float(x), gy - 135.0))
	# faxina: um só efeito ambiente por área (o vapor é o único que o VFX ainda desenha fora da fuga)
	var unico := Limpo.ambiente(id)
	if unico != "" and unico != "fogo":
		for tipo in _ambiente_emissores:
			if tipo != "vapor" or unico != "vapor":
				_ambiente_emissores[tipo] = []


func limpar_ambiente() -> void:
	configurar_ambiente("", {})


func ambiente(jogador: Vector2, tempo: float) -> void:
	_ambiente_amostra = amostra_ambiente(jogador, tempo)
	if _ambiente_id != "":
		_normal.queue_redraw()
		_aditiva.queue_redraw()
		_digital.queue_redraw()


func amostra_ambiente(jogador: Vector2, tempo: float) -> Dictionary:
	var saida := {"digital": [], "vapor": [], "atmosfera": [], "sprinkler": [], "fogo": [], "glitch": []}
	var limite := 900.0
	for tipo in _ambiente_emissores:
		var indice := 0
		for pos in _ambiente_emissores[tipo]:
			var p: Vector2 = pos
			if absf(p.x - jogador.x) > limite:
				indice += 1
				continue
			if reduzido and (tipo in ["atmosfera", "glitch"] or indice % 2 == 1):
				indice += 1
				continue
			var id := ""
			var escala := 1.0
			match String(tipo):
				"digital":
					id = "terminal_data_stream"
					escala = 1.35
				"vapor":
					id = "steam_loop"
					escala = 2.3
				"atmosfera":
					id = "ground_fog" if indice % 2 == 0 else "smoke_wisp"
					escala = 2.0
				"sprinkler":
					id = "sprinkler_rain"
					escala = 2.0
				"fogo":
					id = "fire_surface" if indice % 2 == 0 else "fire_cinders"
					escala = 1.45
				"glitch":
					id = "glitch_stutter"
					escala = 3.0
			var e := _fx_arte.entry(id)
			var frame := posmod(int(floor(tempo * float(e.get("fps", 1.0)))) + indice * 5, maxi(1, int(e.get("frames", 1))))
			saida[tipo].append({"id": id, "pos": p, "frame": frame, "escala": escala, "alpha": 0.82})
			indice += 1
	return saida


func falha_maquina(pos: Vector2) -> void:
	_vendor_ativos.append({"id": "steam_burst", "pos": pos, "t": 0.0, "dur": 10.0 / 12.0, "escala": 3.0, "camada": "normal"})
	_vendor_ativos.append({"id": "grinder_sparks", "pos": pos, "t": 0.0, "dur": 1.0, "escala": 1.45, "camada": "aditiva"})
	if not reduzido:
		_vendor_ativos.append({"id": "terminal_signal_tear", "pos": pos - Vector2(0.0, 30.0), "t": 0.0, "dur": 1.0, "escala": 1.25, "camada": "digital"})


func contagem_vendor() -> int:
	return _vendor_ativos.size()


func definir_parede_fogo(ativa: bool, x: float, altura: float) -> void:
	_parede_ativa = ativa
	_parede_x = x
	_parede_altura = maxf(altura, 1.0)
	_parede_amostra = amostra_parede(_parede_altura, _parede_tempo) if ativa else {}
	_parede_reduzida = reduzido
	_normal.queue_redraw()
	_aditiva.queue_redraw()


func parede_fogo(x: float, altura: float, tempo: float) -> void:
	_parede_x = x
	_parede_altura = maxf(altura, 1.0)
	_parede_tempo = tempo
	if _parede_ativa:
		_parede_amostra = amostra_parede(_parede_altura, _parede_tempo)
		_parede_reduzida = reduzido
		_normal.queue_redraw()
		_aditiva.queue_redraw()


func definir_avisos_explosao(avisos: Array) -> void:
	_avisos_explosao = avisos.duplicate(true)
	if not _avisos_explosao.is_empty():
		_normal.queue_redraw()


func parede_fogo_x() -> float:
	return _parede_x


func parede_fogo_ativa() -> bool:
	return _parede_ativa


## Descrição pura da composição: usada pelo desenho e pelos testes de continuidade.
func amostra_parede(altura: float, tempo: float) -> Dictionary:
	var primarias := []
	var secundarias := []
	var brasas := []
	var passo := 38.0
	var quantidade := int(ceil((altura + 36.0) / passo)) + 1
	var tick := int(floor(tempo * 12.0))
	for i in quantidade:
		var y := -18.0 + i * passo
		primarias.append({
			"y": y,
			"dx": -9.0 + 11.0 * sin(i * 1.71 + tempo * 2.3),
			"frame": posmod(tick + i * 7, 16),
			"escala": 1.15 + 0.18 * sin(i * 2.17 + tempo * 1.7),
		})
		if i % (4 if reduzido else 2) == 0:
			secundarias.append({
				"y": y + 17.0,
				"dx": -30.0 + 9.0 * cos(i * 1.31 + tempo),
				"frame": posmod(int(floor(tempo * 15.0)) + i * 11, 60),
				"escala": 2.3,
			})
		if not reduzido and i % 3 == 0:
			brasas.append({
				"y": y + 10.0,
				"dx": 22.0 + float(posmod(i * 19 + tick, 54)),
				"frame": posmod(int(floor(tempo * 18.0)) + i * 13, 60),
			})
	return {"primarias": primarias, "secundarias": secundarias, "brasas": brasas}


func textura(nome: String) -> Texture2D:
	if not _tex.has(nome):
		var m: Dictionary = _meta.get(nome, {})
		_tex[nome] = load(String(m["strip"])) if not m.is_empty() else null
	return _tex[nome]


func contagem() -> int:
	return _ativos.size()


func flashes_no_ultimo_segundo() -> int:
	var n := 0
	for t in _flashes:
		if _relogio - float(t) <= 1.0:
			n += 1
	return n


func _flash(intensidade: float) -> void:
	if reduzido or flashes_no_ultimo_segundo() >= FLASHES_POR_SEGUNDO:
		return
	_flashes.append(_relogio)
	flash.emit(intensidade)


## Cria um efeito. `essencial` ignora o corte do "Reduzir efeitos" (a explosão aparece sempre).
func _novo(nome: String, pos: Vector2, escala: float, cor: Color, vida := -1.0, vel := Vector2.ZERO, laco := false, essencial := false) -> bool:
	if _ativos.size() >= limite_particulas:
		return false
	if reduzido and not essencial:
		_par += 1
		if _par % 2 == 1:
			return false
	var m: Dictionary = _meta.get(nome, {})
	if m.is_empty():
		return false
	var dur: float = float(m["frames"]) / maxf(float(m["fps"]), 1.0)
	_ativos.append({"n": nome, "p": pos, "t": 0.0, "dur": dur if vida < 0.0 else vida, "e": escala, "c": cor, "v": vel, "laco": laco,
		"f": float(m["fps"]), "q": int(m["frames"])})
	return true


func faisca(pos: Vector2, forca: float) -> void:
	for i in int(ceil(forca * 3.0)):
		var a := randf_range(-PI, 0.0)
		var v := Vector2(cos(a), sin(a)) * randf_range(60.0, 220.0)
		_novo("faisca_a" if i % 2 == 0 else "faisca_b", pos + Vector2(randf_range(-12.0, 12.0), randf_range(-8.0, 8.0)),
			randf_range(0.7, 1.2), Color(1.0, 0.85, 0.5, 1.0), -1.0, v)


func curto(pos: Vector2) -> void:
	_novo("curto_eletrico", pos, 1.7, Color(0.7, 0.95, 1.0, 1.0))
	faisca(pos, 1.0)


func fogo(pos: Vector2, escala: float) -> void:
	_novo("fogo", pos, escala, Color(1.0, 0.5, 0.12, 0.85), 1.6, Vector2(0.0, -20.0), true)


func fumaca(pos: Vector2) -> void:
	_novo("fumaca", pos, 1.6, Color(0.55, 0.55, 0.6, 0.55), -1.0, Vector2(0.0, -55.0))


func explosao(pos: Vector2, escala: float, permite_flash := true) -> void:
	_novo("explosao_a", pos, escala * 2.0, Color(1.0, 0.85, 0.7, 1.0), -1.0, Vector2.ZERO, false, true)
	faisca(pos + Vector2(0.0, -60.0 * escala), 2.0)
	fumaca(pos + Vector2(randf_range(-30.0, 30.0), -40.0))
	fumaca(pos + Vector2(randf_range(-60.0, 60.0), -70.0))
	if permite_flash:
		_flash(0.55)


func luz_emergencia(ligada: bool) -> void:
	_luz_ligada = ligada


func definir_luzes(pontos: Array) -> void:
	_luzes = pontos


## Cor pura para as luminárias existentes: pares vermelhos e ímpares âmbar,
## alternando lentamente sem mudar posição, alcance ou qualquer regra de fase.
static func cor_alarme(tempo: float, indice: int) -> Color:
	var alterna := posmod(int(floor(tempo * 1.35)) + indice, 2)
	return Color(1.0, 0.58, 0.08, 1.0) if alterna == 1 else Color(1.0, 0.16, 0.12, 1.0)


## O Núcleo corrompido: quanto maior a carga (0 a 1,3), mais arcos e faíscas saem dele.
func nucleo(carga: float) -> void:
	_nucleo_carga = carga


func definir_nucleo(pos: Vector2) -> void:
	_nucleo_pos = pos


## As rachaduras do Núcleo corrompido: linhas quebradas (relativas ao centro) que saem dele e crescem com a carga (0 a 1,3).
static func rachaduras(carga: float) -> Array:
	var r := []
	for i in int(carga * 10.0):
		var h := fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)
		var ang := TAU * (float(i) + h * 0.6) / maxf(carga * 10.0, 1.0)
		var dir := Vector2.from_angle(ang)
		var normal := dir.orthogonal()
		var comp := (70.0 + 250.0 * minf(carga, 1.3) * (0.6 + 0.4 * h))
		var linha := PackedVector2Array()
		for k in 6:
			var u := float(k) / 5.0
			var jitter := fposmod(sin(float(i * 7 + k) * 78.233) * 12543.123, 1.0) - 0.5
			linha.append(dir * (60.0 + comp * u) + normal * jitter * 26.0 * u)
		r.append(linha)
	return r


func _process(delta: float) -> void:
	_relogio += delta
	for i in range(_ativos.size() - 1, -1, -1):
		var a: Dictionary = _ativos[i]
		a["t"] = float(a["t"]) + delta
		a["p"] = (a["p"] as Vector2) + (a["v"] as Vector2) * delta
		if float(a["t"]) >= float(a["dur"]):
			_ativos.remove_at(i)
	for i in range(_vendor_ativos.size() - 1, -1, -1):
		var a: Dictionary = _vendor_ativos[i]
		a["t"] = float(a["t"]) + delta
		if float(a["t"]) >= float(a["dur"]):
			_vendor_ativos.remove_at(i)
	if _nucleo_carga > 0.02:
		_nucleo_acc += _nucleo_carga * 48.0 * delta
		while _nucleo_acc >= 1.0:
			_nucleo_acc -= 1.0
			var d := Vector2.from_angle(randf_range(0.0, TAU)) * randf_range(40.0, 150.0) * (0.6 + _nucleo_carga)
			_novo("faisca_b" if randf() < 0.5 else "curto_eletrico", _nucleo_pos + d, randf_range(0.8, 1.6), Color(1.0, 0.9, 0.6, 1.0), -1.0, d * 0.4)
	if not _ativos.is_empty() or not _vendor_ativos.is_empty() or _luz_ligada or _parede_ativa or not _avisos_explosao.is_empty() or _nucleo_carga > 0.02 or _ambiente_id != "":
		_aditiva.queue_redraw()
		_normal.queue_redraw()
		_digital.queue_redraw()


func _desenhar(c: Node2D, aditivo: bool) -> void:
	if not aditivo:
		for aviso in _avisos_explosao:
			c.draw_circle(aviso["pos"], float(aviso["raio"]), Color(0.95, 0.2, 0.1, float(aviso["alpha"])))
	if _parede_ativa:
		_desenhar_parede(c, aditivo)
	_desenhar_ambiente(c, aditivo)
	for a in _ativos:
		var nome := String(a["n"])
		if (nome == "fumaca") == aditivo:
			continue
		var m: Dictionary = _meta[nome]
		var tex := textura(nome)
		if tex == null:
			continue
		var q: int = int(m["frames"])
		var f: int = int(float(a["t"]) * float(a["f"]))
		f = f % q if bool(a["laco"]) else mini(f, q - 1)
		var w: float = float(m["w"])
		var h: float = float(m["h"])
		var tam := Vector2(w, h) * float(a["e"])
		var p: Vector2 = a["p"]
		var topo := p - Vector2(tam.x * 0.5, tam.y if nome in BASE else tam.y * 0.5)
		var cor: Color = a["c"]
		var resta: float = float(a["dur"]) - float(a["t"])
		cor.a *= clampf(resta / 0.3, 0.0, 1.0)
		c.draw_texture_rect_region(tex, Rect2(topo, tam), Rect2(f * w, 0.0, w, h), cor)
	if aditivo and _nucleo_carga > 0.15:
		# o Núcleo rachando: veios de luz e um anel que pulsa (devagar: menos de um por segundo, nada de flash de tela)
		var forca := minf(_nucleo_carga, 1.0)
		var brilho := 0.5 + 0.5 * sin(_relogio * 7.0)
		for linha in rachaduras(_nucleo_carga):
			var pts := PackedVector2Array()
			for p in (linha as PackedVector2Array):
				pts.append(_nucleo_pos + p)
			c.draw_polyline(pts, Color(1.0, 0.82, 0.42, 0.5 * forca * (0.6 + 0.4 * brilho)), 2.0)
		var fase := fposmod(_relogio * 0.8, 1.0)
		c.draw_arc(_nucleo_pos, 90.0 + fase * 360.0 * forca, 0.0, TAU, 56, Color(1.0, 0.85, 0.5, 0.4 * forca * (1.0 - fase)), 3.0)
	if aditivo and _luz_ligada:
		var halo := textura("luz_emergencia")
		var pulso := 0.55 + 0.45 * sin(_relogio * Limpo.v("halo", "velocidade", 4.0))
		if halo != null:
			for i in _luzes.size():
				var cor := cor_alarme(_relogio, i)
				cor.a = float(Limpo.v("halo", "alfa", 0.5)) * pulso
				c.draw_texture_rect(halo, Rect2((_luzes[i] as Vector2) - Vector2(160.0, 160.0), Vector2(320.0, 320.0)), false, cor)


func _desenhar_digital() -> void:
	for efeito in _ambiente_amostra.get("digital", []):
		_desenhar_fx(_digital, efeito)
	for efeito in _ambiente_amostra.get("glitch", []):
		_desenhar_fx(_digital, efeito, Color(0.8, 0.65, 1.0, float(efeito.get("alpha", 1.0))))
	for ativo in _vendor_ativos:
		if String(ativo.get("camada", "")) == "digital":
			_desenhar_vendor(_digital, ativo)


func _desenhar_ambiente(c: Node2D, aditivo: bool) -> void:
	if aditivo:
		for efeito in _ambiente_amostra.get("fogo", []):
			if String(efeito["id"]) == "fire_cinders":
				_desenhar_fx(c, efeito, Color(1.0, 0.68, 0.28, 0.66))
	else:
		for tipo in ["vapor", "atmosfera", "sprinkler", "fogo"]:
			for efeito in _ambiente_amostra.get(tipo, []):
				if tipo == "fogo" and String(efeito["id"]) == "fire_cinders":
					continue
				var cor := Color.WHITE
				if tipo == "vapor":
					cor = Color(0.72, 0.86, 0.94, 0.72)
				elif tipo == "atmosfera":
					cor = Color(0.34, 0.43, 0.52, 0.32)
				elif tipo == "sprinkler":
					cor = Color(0.5, 0.82, 1.0, 0.38)
				elif tipo == "fogo":
					cor = Color(1.0, 0.68, 0.34, 0.76)
				_desenhar_fx(c, efeito, cor)
	for ativo in _vendor_ativos:
		if (String(ativo.get("camada", "")) == "aditiva") == aditivo:
			_desenhar_vendor(c, ativo)


func _desenhar_vendor(c: Node2D, ativo: Dictionary) -> void:
	var id := String(ativo["id"])
	var e := _fx_arte.entry(id)
	if e.is_empty():
		return
	var frame := mini(int(float(ativo["t"]) * float(e["fps"])), int(e["frames"]) - 1)
	var alpha := clampf((float(ativo["dur"]) - float(ativo["t"])) / 0.22, 0.0, 1.0)
	_desenhar_fx(c, {"id": id, "pos": ativo["pos"], "frame": frame, "escala": ativo["escala"]}, Color(1.0, 1.0, 1.0, alpha))


func _desenhar_fx(c: Node2D, efeito: Dictionary, cor := Color.WHITE) -> void:
	var id := String(efeito["id"])
	var e := _fx_arte.entry(id)
	var tex := _fx_arte.texture(id)
	if e.is_empty() or tex == null:
		return
	var escala := float(efeito.get("escala", 1.0))
	var tam := Vector2(float(e["w"]), float(e["h"])) * escala
	var pos: Vector2 = efeito["pos"]
	var topo := pos - tam * 0.5
	if id in ["steam_loop", "steam_burst", "fire_surface", "ground_fog"]:
		topo.y = pos.y - tam.y * 0.78
	c.draw_texture_rect_region(tex, Rect2(topo, tam), _regiao_quadro(e, int(efeito.get("frame", 0))), cor)


func _regiao_quadro(e: Dictionary, frame: int) -> Rect2:
	var colunas := int(e.get("columns", 1))
	var w := float(e["w"])
	var h := float(e["h"])
	return Rect2(float(frame % colunas) * w, float(frame / colunas) * h, w, h)


func _desenhar_parede(c: Node2D, aditivo: bool) -> void:
	if _parede_amostra.is_empty() or _parede_reduzida != reduzido:
		_parede_amostra = amostra_parede(_parede_altura, _parede_tempo)
		_parede_reduzida = reduzido
	var amostra := _parede_amostra
	var halo := textura("luz_emergencia")
	var fogo_dc := textura("fogo")
	var fm_fogo: Dictionary = _meta.get("fogo", {})
	if not aditivo:
		if halo != null:
			for i in range(0, (amostra["primarias"] as Array).size(), 2):
				var cy := float(amostra["primarias"][i]["y"])
				c.draw_texture_rect(halo, Rect2(_parede_x - 300.0, cy - 120.0, 320.0, 240.0), false, Color(0.22, 0.04, 0.02, 0.28))
		if GTA_FIREBALL != null:
			for i in range(0, (amostra["primarias"] as Array).size(), 2 if reduzido else 1):
				var ch: Dictionary = amostra["primarias"][i]
				var esc := float(ch["escala"]) * 3.1
				var tam_gta := Vector2(32.0, 32.0) * esc
				var pos_gta := Vector2(_parede_x + float(ch["dx"]) - 58.0, float(ch["y"]))
				c.draw_texture_rect(GTA_FIREBALL, Rect2(pos_gta - tam_gta * 0.5, tam_gta), false, Color(0.92, 0.32, 0.08, 0.52))
		var e := _arte.entry("fire_wall_primary")
		var tex := _arte.texture("fire_wall_primary")
		if tex != null:
			for chama in amostra["primarias"]:
				# Três profundidades compartilham o mesmo quadro: volume sem criar nós.
				for camada in 3:
					var escala := float(chama["escala"]) * (1.42 - camada * 0.14)
					var tam := Vector2(float(e["w"]), float(e["h"])) * escala
					var deslocamento := -42.0 + camada * 32.0
					var p := Vector2(_parede_x + float(chama["dx"]) + deslocamento, float(chama["y"]) + camada * 4.0)
					var quadro := posmod(int(chama["frame"]) + camada * 5, int(e["frames"]))
					var alpha := 0.58 + camada * 0.18
					c.draw_texture_rect_region(tex, Rect2(p - Vector2(tam.x * 0.5, tam.y * 0.72), tam), _regiao_quadro(e, quadro), Color(1.0, 0.9, 0.8, alpha))
		if not reduzido:
			var fuma := textura("fumaca")
			var fm: Dictionary = _meta.get("fumaca", {})
			if fuma != null and not fm.is_empty():
				var fw := float(fm["w"])
				var fh := float(fm["h"])
				for i in range(0, (amostra["primarias"] as Array).size(), 4):
					var quadro := posmod(int(_parede_tempo * float(fm["fps"])) + i, int(fm["frames"]))
					var y := float(amostra["primarias"][i]["y"])
					c.draw_texture_rect_region(fuma, Rect2(_parede_x - 86.0, y - 82.0, fw * 1.45, fh * 1.45), Rect2(quadro * fw, 0.0, fw, fh), Color(0.32, 0.3, 0.34, 0.34))
		return

	# Camada aditiva: chamas volumétricas do Dead Cells (fogo_strip.png) + bolas de fogo do GTA SA (fireball6.png) + chamas secundárias e brasas.
	if fogo_dc != null and not fm_fogo.is_empty():
		var dw := float(fm_fogo["w"])
		var dh := float(fm_fogo["h"])
		var dframes := int(fm_fogo["frames"])
		var dfps := float(fm_fogo["fps"])
		for i in range(0, (amostra["primarias"] as Array).size(), 2 if reduzido else 1):
			var ch: Dictionary = amostra["primarias"][i]
			var qd := posmod(int(_parede_tempo * dfps) + i * 5, dframes)
			var esc := float(ch["escala"]) * 0.92
			var dtam := Vector2(dw, dh) * esc
			var dp := Vector2(_parede_x + float(ch["dx"]) - 18.0, float(ch["y"]) + 18.0)
			c.draw_texture_rect_region(fogo_dc, Rect2(dp - Vector2(dtam.x * 0.5, dtam.y * 0.78), dtam), Rect2(qd * dw, 0.0, dw, dh), Color(1.0, 0.48, 0.12, 0.68))
	if GTA_FIREBALL != null:
		for i in range(0, (amostra["primarias"] as Array).size(), 3 if reduzido else 2):
			var ch: Dictionary = amostra["primarias"][i]
			var tam_g := Vector2(88.0, 88.0) * float(ch["escala"])
			var pg := Vector2(_parede_x + float(ch["dx"]) - 10.0, float(ch["y"]))
			c.draw_texture_rect(GTA_FIREBALL, Rect2(pg - tam_g * 0.5, tam_g), false, Color(1.0, 0.62, 0.18, 0.55))
	var se := _arte.entry("fire_wall_secondary")
	var stex := _arte.texture("fire_wall_secondary")
	if stex != null:
		for chama in amostra["secundarias"]:
			var escala := float(chama["escala"])
			var tam := Vector2(float(se["w"]), float(se["h"])) * escala
			var p := Vector2(_parede_x + float(chama["dx"]), float(chama["y"]))
			c.draw_texture_rect_region(stex, Rect2(p - tam * 0.5, tam), _regiao_quadro(se, int(chama["frame"])), Color(1.0, 0.58, 0.2, 0.72))
	var be := _arte.entry("fire_embers")
	var btex := _arte.texture("fire_embers")
	if btex != null:
		for brasa in amostra["brasas"]:
			var p := Vector2(_parede_x + float(brasa["dx"]), float(brasa["y"]))
			c.draw_texture_rect_region(btex, Rect2(p, Vector2(float(be["w"]), float(be["h"])) * 0.7), _regiao_quadro(be, int(brasa["frame"])), Color(1.0, 0.74, 0.28, 0.72))
