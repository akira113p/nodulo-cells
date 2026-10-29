extends RefCounted
## Palco do SSF2 (Desk, DAT66) para a luta: superfícies de chão e plataformas, máscara do chão
## sólido (paredes e tetos por ponto, como o hitTestPoint do SSF2), borda, limites de KO e de câmera,
## entradas e pontos de renascimento — tudo de assets/rea/ssf2/luta/palco_desk.json, gerado por
## tools/ssf2/luta_palco.py a partir do próprio palco. Unidades: px do SSF2, y para baixo.

const RAIZ := "res://assets/rea/ssf2/luta/"
const EPS := 0.01

var superficies: Array = []  # {"tipo", "a": Vector2, "b": Vector2, "peca", "x_influence"?, "quique"?}
var bordas: Array = []  # {"pos": Vector2, "lado": int}
var limite_ko := Rect2()
var limite_camera := Rect2()
var entradas: Dictionary = {}  # "p1"/"p2" -> Vector2
var renascer: Dictionary = {}
var camadas: Array = []  # {"png": caminho res://, "pos": Vector2, "z": int, "paralaxe": float, "escala": float}

var _mascara: Image
var _mascara_pos := Vector2.ZERO
var _mascara_k := 2.0


static func carregar(caminho: String) -> RefCounted:
	var d = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if not (d is Dictionary):
		push_error("SSF2: palco inválido: " + caminho)
		return null
	var p = new()
	p._ler(d)
	return p


static func _v(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


static func _ret(a) -> Rect2:
	return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))


## Imagem de um PNG do projeto: importado (load) ou, se ainda não foi importado, lido do disco.
static func imagem(caminho: String) -> Image:
	if ResourceLoader.exists(caminho):
		var t = load(caminho)
		if t is Texture2D:
			return (t as Texture2D).get_image()
	var bytes := FileAccess.get_file_as_bytes(caminho)
	var img := Image.new()
	if bytes.is_empty() or img.load_png_from_buffer(bytes) != OK:
		push_error("SSF2: PNG ilegível: " + caminho)
		return null
	return img


func _ler(d: Dictionary) -> void:
	for s in d.get("superficies", []):
		var item: Dictionary = (s as Dictionary).duplicate()
		item["a"] = _v(s["a"])
		item["b"] = _v(s["b"])
		superficies.append(item)
	for b in d.get("bordas", []):
		bordas.append({"pos": _v(b["pos"]), "lado": int(b["lado"])})
	limite_ko = _ret(d["limite_ko"])
	limite_camera = _ret(d["limite_camera"])
	for k in d.get("entradas", {}):
		entradas[k] = _v(d["entradas"][k])
	for k in d.get("renascer", {}):
		renascer[k] = _v(d["renascer"][k])
	for c in d.get("camadas", []):
		camadas.append({"png": RAIZ + String(c["png"]), "pos": _v(c["pos"]), "z": int(c.get("z", 0)),
			"paralaxe": float(c.get("paralaxe", 1.0)), "escala": float(c.get("escala", 2.0))})
	var ms: Dictionary = d.get("mascara_solida", {})
	if not ms.is_empty():
		_mascara = imagem(RAIZ + String(ms["png"]))
		_mascara_pos = _v(ms["pos"])
		_mascara_k = float(ms.get("px_por_unidade", 2.0))


## y da superfície no x (ou NAN se o x está fora dela).
static func y_em(s: Dictionary, x: float) -> float:
	var a: Vector2 = s["a"]
	var b: Vector2 = s["b"]
	if x < minf(a.x, b.x) - EPS or x > maxf(a.x, b.x) + EPS:
		return NAN
	if is_equal_approx(a.x, b.x):
		return minf(a.y, b.y)
	return a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x)


## Primeira superfície cruzada descendo de y_de até y_para no x; `atravessar` ignora plataformas.
func chao_sob(x: float, y_de: float, y_para: float, atravessar: bool) -> Dictionary:
	var melhor: Dictionary = {}
	var melhor_y := INF
	for i in superficies.size():
		var s: Dictionary = superficies[i]
		if atravessar and String(s["tipo"]) == "plataforma":
			continue
		var ys := y_em(s, x)
		if is_nan(ys) or ys < y_de - EPS or ys > y_para + EPS:
			continue
		if ys < melhor_y:
			melhor_y = ys
			var a: Vector2 = s["a"]
			var b: Vector2 = s["b"]
			melhor = {"y": ys, "tipo": s["tipo"], "inclinacao": (b.y - a.y) / maxf(absf(b.x - a.x), EPS) * signf(b.x - a.x),
				"indice": i, "x_influence": float(s.get("x_influence", 0.0)), "quique": float(s.get("quique", 0.0))}
	return melhor


## O ponto está dentro do chão sólido?
func solido_em(p: Vector2) -> bool:
	if _mascara == null:
		return false
	var px := int(floorf((p.x - _mascara_pos.x) * _mascara_k))
	var py := int(floorf((p.y - _mascara_pos.y) * _mascara_k))
	if px < 0 or py < 0 or px >= _mascara.get_width() or py >= _mascara.get_height():
		return false
	return _mascara.get_pixel(px, py).r > 0.5


## Andando de x_de a x_para com o corpo entre y_topo e y_pe: x travado antes do sólido, ou NAN se livre.
func parede(x_de: float, x_para: float, y_topo: float, y_pe: float) -> float:
	if is_equal_approx(x_de, x_para):
		return NAN
	var dir := signf(x_para - x_de)
	var passo := 0.5
	var x := x_de
	var y_baixo := y_pe - 1.0
	while (x_para - x) * dir > 0.0:
		var nx := x + dir * minf(passo, absf(x_para - x))
		var y := y_topo
		while y <= y_baixo:
			if solido_em(Vector2(nx, y)):
				return x
			y += 2.0
		if solido_em(Vector2(nx, y_baixo)):
			return x
		x = nx
	return NAN


func borda_perto(pos: Vector2, raio: float) -> Dictionary:
	var melhor: Dictionary = {}
	var melhor_d := raio
	for b in bordas:
		var d := pos.distance_to(b["pos"])
		if d <= melhor_d:
			melhor_d = d
			melhor = b
	return melhor


func fora_do_ko(pos: Vector2) -> String:
	if pos.y > limite_ko.end.y:
		return "baixo"
	if pos.x < limite_ko.position.x:
		return "esquerda"
	if pos.x > limite_ko.end.x:
		return "direita"
	if pos.y < limite_ko.position.y:
		return "cima"
	return ""
