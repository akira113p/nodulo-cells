extends Node2D
## VFX do Subsolo com os efeitos extraídos do res.pak do Dead Cells via REA (assets/rea/catalogo.json → "subsolo"):
## faísca, curto, fogo, fumaça, explosão, luz de emergência e o Núcleo. Tem teto de partículas, no máximo 3 flashes por
## segundo e respeita o "Reduzir efeitos" (`reduzido`).

const CATALOGO := "res://assets/rea/catalogo.json"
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


func _ready() -> void:
	var cat = JSON.parse_string(FileAccess.get_file_as_string(CATALOGO))
	if cat is Dictionary:
		_meta = (cat.get("subsolo", {}) as Dictionary).get("vfx", {})
	_normal = Node2D.new()
	_normal.draw.connect(func(): _desenhar(_normal, false))
	add_child(_normal)
	_aditiva = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_aditiva.material = m
	_aditiva.draw.connect(func(): _desenhar(_aditiva, true))
	add_child(_aditiva)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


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


func explosao(pos: Vector2, escala: float) -> void:
	_novo("explosao_a", pos, escala * 2.0, Color(1.0, 0.85, 0.7, 1.0), -1.0, Vector2.ZERO, false, true)
	faisca(pos + Vector2(0.0, -60.0 * escala), 2.0)
	fumaca(pos + Vector2(randf_range(-30.0, 30.0), -40.0))
	fumaca(pos + Vector2(randf_range(-60.0, 60.0), -70.0))
	_flash(0.55)


func luz_emergencia(ligada: bool) -> void:
	_luz_ligada = ligada


func definir_luzes(pontos: Array) -> void:
	_luzes = pontos


## O Núcleo corrompido: quanto maior a carga (0 a 1,3), mais arcos e faíscas saem dele.
func nucleo(carga: float) -> void:
	_nucleo_carga = carga


func definir_nucleo(pos: Vector2) -> void:
	_nucleo_pos = pos


func _process(delta: float) -> void:
	_relogio += delta
	for i in range(_ativos.size() - 1, -1, -1):
		var a: Dictionary = _ativos[i]
		a["t"] = float(a["t"]) + delta
		a["p"] = (a["p"] as Vector2) + (a["v"] as Vector2) * delta
		if float(a["t"]) >= float(a["dur"]):
			_ativos.remove_at(i)
	if _nucleo_carga > 0.02:
		_nucleo_acc += _nucleo_carga * 24.0 * delta
		while _nucleo_acc >= 1.0:
			_nucleo_acc -= 1.0
			var d := Vector2.from_angle(randf_range(0.0, TAU)) * randf_range(40.0, 150.0) * (0.6 + _nucleo_carga)
			_novo("faisca_b" if randf() < 0.5 else "curto_eletrico", _nucleo_pos + d, randf_range(0.8, 1.6), Color(1.0, 0.9, 0.6, 1.0), -1.0, d * 0.4)
	if not _ativos.is_empty() or _luz_ligada:
		_aditiva.queue_redraw()
		_normal.queue_redraw()


func _desenhar(c: Node2D, aditivo: bool) -> void:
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
	if aditivo and _luz_ligada:
		var halo := textura("luz_emergencia")
		var pulso := 0.55 + 0.45 * sin(_relogio * 4.0)
		if halo != null:
			for l in _luzes:
				c.draw_texture_rect(halo, Rect2((l as Vector2) - Vector2(160.0, 160.0), Vector2(320.0, 320.0)), false, Color(1.0, 0.2, 0.15, 0.5 * pulso))
