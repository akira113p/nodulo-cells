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

# as superfícies em números, na ordem de `superficies`: o moveSprite/attachToGround do SSF2 testa o chão centenas
# de vezes por passo. Plataformas: x mín, x máx, a.x, a.y, b.x, b.y, espessura, instancia, x_influence, quique;
# sólidos: x mín, x máx, a.x, a.y, b.x, b.y, instancia, x_influence
var plataformas_num := PackedFloat64Array()
var solidos_num := PackedFloat64Array()
const PLATAFORMA_CAMPOS := 10
const SOLIDO_CAMPOS := 8
# índice por faixas de x de BALDE px: para cada faixa, os deslocamentos (em *_num) das superfícies que a cruzam, na
# ordem de `superficies` (a primeira que serve continua a mesma); faixa f vai de *_inicio[f] a *_inicio[f + 1]
const BALDE := 4.0
var baldes_x0 := 0.0
var baldes_n := 0
var plataformas_inicio := PackedInt32Array()
var plataformas_lista := PackedInt32Array()
var solidos_inicio := PackedInt32Array()
var solidos_lista := PackedInt32Array()

var _mascara: Image
var _mascara_bytes := PackedByteArray()  # o canal vermelho da máscara, 1 byte por pixel (FORMAT_R8)
var _mascara_w := 0
var _mascara_h := 0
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


## PNG com res:// vale como está (palcos fora de assets/rea); senão é relativo a RAIZ.
static func _caminho(png: String) -> String:
	return png if png.begins_with("res://") else RAIZ + png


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
		camadas.append({"png": _caminho(String(c["png"])), "pos": _v(c["pos"]), "z": int(c.get("z", 0)),
			"paralaxe": float(c.get("paralaxe", 1.0)), "escala": float(c.get("escala", 2.0))})
	var ms: Dictionary = d.get("mascara_solida", {})
	if not ms.is_empty():
		_mascara = imagem(_caminho(String(ms["png"])))
		_mascara_pos = _v(ms["pos"])
		_mascara_k = float(ms.get("px_por_unidade", 2.0))
		if _mascara != null:
			var r := _mascara.duplicate() as Image
			if r.is_compressed():
				r.decompress()
			r.convert(Image.FORMAT_R8)
			_mascara_bytes = r.get_data()
			_mascara_w = r.get_width()
			_mascara_h = r.get_height()
	for sup in superficies:
		var a: Vector2 = sup["a"]
		var b: Vector2 = sup["b"]
		if String(sup["tipo"]) == "plataforma":
			plataformas_num.append_array([minf(a.x, b.x), maxf(a.x, b.x), a.x, a.y, b.x, b.y, float(sup.get("espessura", 1.0)),
				float(sup.get("instancia", -1)), float(sup.get("x_influence", 0.0)), float(sup.get("quique", 0.0))])
		else:
			solidos_num.append_array([minf(a.x, b.x), maxf(a.x, b.x), a.x, a.y, b.x, b.y, float(sup.get("instancia", -1)),
				float(sup.get("x_influence", 0.0))])
	_indexar()


func _indexar() -> void:
	var x0 := INF
	var x1 := -INF
	for sup in superficies:
		var a: Vector2 = sup["a"]
		var b: Vector2 = sup["b"]
		x0 = minf(x0, minf(a.x, b.x))
		x1 = maxf(x1, maxf(a.x, b.x))
	if superficies.is_empty():
		return
	baldes_x0 = x0 - EPS - BALDE
	baldes_n = int(ceilf((x1 + EPS + BALDE - baldes_x0) / BALDE)) + 1
	var p := _baldes(plataformas_num, PLATAFORMA_CAMPOS)
	plataformas_inicio = p[0]
	plataformas_lista = p[1]
	var q := _baldes(solidos_num, SOLIDO_CAMPOS)
	solidos_inicio = q[0]
	solidos_lista = q[1]


func _baldes(num: PackedFloat64Array, campos: int) -> Array:
	var listas: Array = []
	for i in baldes_n:
		listas.append([])
	var k := 0
	while k < num.size():
		var f0 := clampi(int(floorf((num[k] - EPS - baldes_x0) / BALDE)), 0, baldes_n - 1)
		var f1 := clampi(int(floorf((num[k + 1] + EPS - baldes_x0) / BALDE)), 0, baldes_n - 1)
		for f in range(f0, f1 + 1):
			(listas[f] as Array).append(k)
		k += campos
	var inicio := PackedInt32Array()
	var lista := PackedInt32Array()
	for f in baldes_n:
		inicio.append(lista.size())
		for v in listas[f]:
			lista.append(int(v))
	inicio.append(lista.size())
	return [inicio, lista]



## y da superfície no x (ou NAN se o x está fora dela).
static func y_em(s: Dictionary, x: float) -> float:
	var a: Vector2 = s["a"]
	var b: Vector2 = s["b"]
	return y_no_segmento(a.x, a.y, b.x, b.y, x)


static func y_no_segmento(ax: float, ay: float, bx: float, by: float, x: float) -> float:
	if x < minf(ax, bx) - EPS or x > maxf(ax, bx) + EPS:
		return NAN
	if is_equal_approx(ax, bx):
		return minf(ay, by)
	return ay + (by - ay) * (x - ax) / (bx - ax)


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
	if _mascara_bytes.is_empty():
		return false
	var px := int(floorf((p.x - _mascara_pos.x) * _mascara_k))
	var py := int(floorf((p.y - _mascara_pos.y) * _mascara_k))
	if px < 0 or py < 0 or px >= _mascara_w or py >= _mascara_h:
		return false
	return _mascara_bytes[py * _mascara_w + px] > 127  # get_pixel().r > 0.5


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


## O canto esquerdo e o piso do palco, para o computador saber onde é "dentro": a borda da mesa no palco original; no palco só
## de plataformas, o x da plataforma mais à esquerda e o y da mais baixa.
func ancora() -> Vector2:
	if not bordas.is_empty():
		return bordas[0]["pos"]
	var x := INF
	var y := -INF
	for s in superficies:
		if String(s["tipo"]) != "plataforma":
			continue
		x = minf(x, minf((s["a"] as Vector2).x, (s["b"] as Vector2).x))
		y = maxf(y, (s["a"] as Vector2).y)
	return Vector2(x, y)


## Para onde o computador deve ir para voltar ao palco: no original, o meio da mesa; sem mesa, o meio da plataforma mais perto de x.
func centro_seguro(x: float) -> float:
	if not bordas.is_empty():
		return (bordas[0]["pos"] as Vector2).x + 260.0
	var melhor := x
	var melhor_d := INF
	for s in superficies:
		if String(s["tipo"]) != "plataforma":
			continue
		var cx := ((s["a"] as Vector2).x + (s["b"] as Vector2).x) * 0.5
		if absf(cx - x) < melhor_d:
			melhor_d = absf(cx - x)
			melhor = cx
	return melhor


## Limite à direita em que o computador ainda anda: o fixo de antes no palco original; sem mesa, a ponta da última plataforma.
func direita_segura(padrao: float) -> float:
	if not bordas.is_empty():
		return padrao
	var x := -INF
	for s in superficies:
		if String(s["tipo"]) == "plataforma":
			x = maxf(x, maxf((s["a"] as Vector2).x, (s["b"] as Vector2).x))
	return x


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
