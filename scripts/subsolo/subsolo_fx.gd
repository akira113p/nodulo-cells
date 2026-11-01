extends Node2D
## Efeitos pixel animados (folhas de quadros CC0 do OpenGameArt, assets/externos/oga_cc0): explosões, vórtices de rachadura,
## impactos, poeira, escudo, bolhas de cura. Duas camadas (aditiva e normal); `tocar` devolve um identificador, e os efeitos em
## laço ficam até `parar`. Teto de efeitos ativos para não pesar.

const BASE := "res://assets/externos/oga_cc0/"
const LIMITE := 90

var _cat := {}
var _tex := {}
var _ativos: Array = []
var _prox := 1
var _aditiva: Node2D
var _normal: Node2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cat = JSON.parse_string(FileAccess.get_file_as_string(BASE + "catalogo_fx.json"))
	_normal = Node2D.new()
	_normal.draw.connect(func(): _desenhar(_normal, false))
	add_child(_normal)
	_aditiva = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_aditiva.material = m
	_aditiva.draw.connect(func(): _desenhar(_aditiva, true))
	add_child(_aditiva)


func existe(nome: String) -> bool:
	return _cat.has(nome)


func contagem() -> int:
	return _ativos.size()


func duracao(nome: String) -> float:
	var e: Dictionary = _cat[nome]
	return float(e["frames"]) / float(e["fps"])


## Toca um efeito em `pos`. `base` = o pé do quadro fica em pos (poeira, fogo); `laco` = repete até parar(); `vida` encurta.
func tocar(nome: String, pos: Vector2, escala := 1.0, cor := Color.WHITE, laco := false, aditivo := true, base := false, vida := -1.0, rot := 0.0, espelho := false) -> int:
	if not _cat.has(nome):
		return -1
	if _ativos.size() >= LIMITE:
		for i in _ativos.size():
			if not bool(_ativos[i]["laco"]):
				_ativos.remove_at(i)
				break
		if _ativos.size() >= LIMITE:
			return -1
	var e: Dictionary = _cat[nome]
	var id := _prox
	_prox += 1
	_ativos.append({"id": id, "n": nome, "p": pos, "e": escala, "c": cor, "laco": laco, "ad": aditivo, "base": base, "vida": vida if vida > 0.0 else float(e["frames"]) / float(e["fps"]), "t": 0.0, "rot": rot, "esp": espelho})
	return id


func parar(id: int) -> void:
	for a in _ativos:
		if int(a["id"]) == id:
			a["laco"] = false
			a["vida"] = minf(float(a["vida"]), float(a["t"]) + 0.25)


func mover(id: int, pos: Vector2) -> void:
	for a in _ativos:
		if int(a["id"]) == id:
			a["p"] = pos
			return


func limpar() -> void:
	_ativos.clear()
	_normal.queue_redraw()
	_aditiva.queue_redraw()


func _process(dt: float) -> void:
	for i in range(_ativos.size() - 1, -1, -1):
		var a: Dictionary = _ativos[i]
		a["t"] = float(a["t"]) + dt
		if not bool(a["laco"]) and float(a["t"]) >= float(a["vida"]):
			_ativos.remove_at(i)
	if not _ativos.is_empty() or _normal.visible:
		_normal.queue_redraw()
		_aditiva.queue_redraw()


func _desenhar(c: Node2D, aditivo: bool) -> void:
	for a in _ativos:
		if bool(a["ad"]) != aditivo:
			continue
		var e: Dictionary = _cat[a["n"]]
		var tex := _textura(String(e["arquivo"]))
		if tex == null:
			continue
		var n := int(e["frames"])
		var f := int(float(a["t"]) * float(e["fps"]))
		f = f % n if bool(a["laco"]) else mini(f, n - 1)
		var cols := int(e["cols"])
		var w := float(e["w"])
		var h := float(e["h"])
		var tam := Vector2(w, h) * float(a["e"])
		var cor: Color = a["c"]
		# some devagar nos últimos 12% da vida (efeito com vida curta) para não cortar seco
		var resta := float(a["vida"]) - float(a["t"])
		if not bool(a["laco"]) and resta < 0.15:
			cor.a *= clampf(resta / 0.15, 0.0, 1.0)
		var origem := Vector2(-tam.x * 0.5, -tam.y if bool(a["base"]) else -tam.y * 0.5)
		c.draw_set_transform(a["p"], float(a["rot"]), Vector2(-1.0 if bool(a["esp"]) else 1.0, 1.0))
		c.draw_texture_rect_region(tex, Rect2(origem, tam), Rect2(float(f % cols) * w, float(f / cols) * h, w, h), cor)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _textura(arq: String) -> Texture2D:
	if not _tex.has(arq):
		_tex[arq] = load(BASE + arq) as Texture2D
	return _tex[arq]
