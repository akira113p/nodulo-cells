extends RefCounted
## Os padrões de esquiva da Central de Chamados (lógica pura, sem nós): cada padrão é uma função do tempo `t` (s) que devolve as balas
## vivas naquele instante, em coordenadas da caixa (0,0 = canto de cima à esquerda). Uma bala é um círculo; a lista vem achatada,
## quatro números por bala: x, y, raio, tipo (coluna do atlas assets/conflito/balas.png). O único padrão com estado é a "guiada"
## (bala lenta que segue o jogador), integrada em passos fixos. Tudo é criação própria; os números foram validados com busca de rota
## (tests/test_conflito.gd e tools/conflito/simular_padroes.py).

const AVISO := 0.6       # nada colide nos primeiros 0,6 s
const TETO := 140        # balas vivas ao mesmo tempo, no máximo
const HORIZONTE := 7.0   # os padrões são desenhados para ataques de até 7 s
const CAIXA := Vector2(440.0, 240.0)
const CAIXA_MIN := Vector2(300.0, 200.0)
const JOGADOR_R := 5.0
const JOGADOR_VEL := 160.0

const PADRAO := {
	"linhas": {"n": 5, "vel": 150.0, "passo": 1.2, "lac": 84.0, "esp": 14.0, "r": 7.0, "salto": 90.0, "tipo": 0, "dano": 8},
	"onda": {"hilos": 2, "n": 16, "vel": 140.0, "amp": 60.0, "freq": 0.8, "dt": 0.2, "r": 6.0, "tipo": 1, "dano": 8},
	"chuva": {"taxa": 4.0, "v0": 120.0, "dv": 70.0, "seed": 7, "tipo": 2, "dano": 6},
	"anel": {"m": 4, "n": 18, "vel": 105.0, "giro": 0.6, "inter": 1.5, "lacn": 3, "r": 5.0, "cx": 0.5, "cy": 0.18, "tipo": 3, "dano": 8},
	"grade": {"cols": 4, "lin": 3, "aviso": 0.8, "dura": 0.6, "per": 1.9, "m": 3, "step": 28.0, "r": 16.0, "tipo": 4, "dano": 12},
	"espiral": {"bracos": 3, "giro": 1.1, "taxa": 6.0, "vel": 100.0, "r": 4.0, "cx": 0.5, "cy": 0.5, "tipo": 5, "dano": 6},
	"pendulo": {"n": 2, "r": 18.0, "wx": 0.9, "wy": 1.3, "mx": 30.0, "tipo": 6, "dano": 12},
	"guiada": {"n": 3, "vel": 62.0, "giro": 1.6, "vida": 3.5, "r": 9.0, "inter": 1.2, "tipo": 7, "dano": 9},
}


static func ids() -> Array:
	return PADRAO.keys()


## Os parâmetros de um padrão: os do molde com o que o chamado mudou (`def` = {"id": "anel", "inter": 1.0}).
static func params(def: Dictionary) -> Dictionary:
	var p: Dictionary = (PADRAO[String(def["id"])] as Dictionary).duplicate()
	for k in def:
		if k != "id" and k != "caixa":
			p[k] = def[k]
	return p


static func caixa_de(def: Dictionary) -> Vector2:
	var c = def.get("caixa", null)
	if c is Array and (c as Array).size() == 2:
		return Vector2(maxf(float(c[0]), CAIXA_MIN.x), maxf(float(c[1]), CAIXA_MIN.y))
	return CAIXA


## Número pseudoaleatório fixo (0..1) de `i` e `s`: o mesmo padrão sempre sai igual.
static func h(i: float, s: float) -> float:
	var x := sin(i * 12.9898 + s * 78.233) * 43758.5453
	return x - floorf(x)


## Escala de velocidade e de taxa dos ataques segundo a tensão do problema (0..100).
static func intensidade(tensao: float) -> float:
	return 0.7 + 0.6 * clampf(tensao, 0.0, 100.0) / 100.0


static func duracao(tensao: float) -> float:
	return 4.5 + 0.03 * clampf(tensao, 0.0, 100.0)


## Qual padrão do chamado entra: tensão alta usa os dois primeiros, média o 2º e o 3º, baixa o 4º (calmo). `turno` alterna.
static func escolher(padroes: Array, tensao: float, turno: int) -> Dictionary:
	var pool: Array = [0, 1] if tensao >= 60.0 else ([1, 2] if tensao >= 30.0 else [3])
	var i: int = int(pool[turno % pool.size()])
	return (padroes[mini(i, padroes.size() - 1)] as Dictionary)


static func dano(def: Dictionary) -> int:
	return int(params(def)["dano"])


static func colide(px: float, py: float, pr: float, bx: float, by: float, br: float) -> bool:
	var dx := px - bx
	var dy := py - by
	var r := pr + br
	return dx * dx + dy * dy < r * r


## Alguma bala da lista toca o jogador (círculo contra círculo)?
static func atingido(jog: Vector2, pr: float, b: PackedFloat32Array) -> bool:
	var i := 0
	while i + 3 < b.size():
		if colide(jog.x, jog.y, pr, b[i], b[i + 1], b[i + 2]):
			return true
		i += 4
	return false


## As balas vivas do padrão `def` no instante `t`; `k` é a intensidade (velocidade e taxa). A "guiada" não entra aqui (tem estado).
static func balas(def: Dictionary, t: float, k: float, caixa: Vector2) -> PackedFloat32Array:
	var p := params(def)
	var out := PackedFloat32Array()
	match String(def["id"]):
		"linhas":
			_linhas(out, p, t, k, caixa)
		"onda":
			_onda(out, p, t, k, caixa)
		"chuva":
			_chuva(out, p, t, k, caixa)
		"anel":
			_anel(out, p, t, k, caixa)
		"grade":
			_grade(out, p, t, k, caixa)
		"espiral":
			_espiral(out, p, t, k, caixa)
		"pendulo":
			_pendulo(out, p, t, k, caixa)
	if out.size() > TETO * 4:
		out.resize(TETO * 4)
	return out


static func _add(out: PackedFloat32Array, x: float, y: float, r: float, tipo: float) -> void:
	out.append(x)
	out.append(y)
	out.append(r)
	out.append(tipo)


static func _linhas(out: PackedFloat32Array, p: Dictionary, t: float, k: float, cx: Vector2) -> void:
	var lac := float(p["lac"])
	var r := float(p["r"])
	var esp := float(p["esp"])
	var g := cx.y * 0.5
	for i in int(p["n"]):
		g = clampf(g + (h(i, 1.0) * 2.0 - 1.0) * float(p["salto"]), lac * 0.5 + 8.0, cx.y - lac * 0.5 - 8.0)
		var tau := t - (AVISO + i * float(p["passo"]) / k)
		if tau < 0.0:
			continue
		var x := cx.x + r - float(p["vel"]) * k * tau if i % 2 == 0 else -r + float(p["vel"]) * k * tau
		if x < -20.0 or x > cx.x + 20.0:
			continue
		var y := 0.0
		while y <= cx.y:
			if absf(y - g) >= lac * 0.5:
				_add(out, x, y, r, p["tipo"])
			y += esp


static func _onda(out: PackedFloat32Array, p: Dictionary, t: float, k: float, cx: Vector2) -> void:
	var r := float(p["r"])
	for hl in int(p["hilos"]):
		for j in int(p["n"]):
			var tau := t - (AVISO + j * float(p["dt"]) / k)
			if tau < 0.0:
				continue
			var x := cx.x + r - float(p["vel"]) * k * tau
			if x < -20.0:
				continue
			_add(out, x, cx.y * 0.5 + float(p["amp"]) * sin(TAU * float(p["freq"]) * k * tau + hl * PI), r, p["tipo"])


static func _chuva(out: PackedFloat32Array, p: Dictionary, t: float, k: float, cx: Vector2) -> void:
	var taxa := float(p["taxa"])
	for i in int(taxa * HORIZONTE * k) + 1:
		var tau := t - (AVISO + i / (taxa * k))
		if tau < 0.0:
			continue
		var r := 5.0 + h(i, 3.0) * 3.0
		var y := -r + (float(p["v0"]) + h(i, 13.0) * float(p["dv"])) * k * tau
		if y > cx.y + r:
			continue
		_add(out, 12.0 + h(i, float(p["seed"])) * (cx.x - 24.0), y, r, p["tipo"])


static func _anel(out: PackedFloat32Array, p: Dictionary, t: float, k: float, cx: Vector2) -> void:
	var n := int(p["n"])
	for j in int(p["m"]):
		var tau := t - (AVISO + j * float(p["inter"]) / k)
		if tau < 0.0:
			continue
		var a0 := h(j, 5.0) * TAU
		var gi := int(h(j, 9.0) * n)
		var rad := float(p["vel"]) * k * tau
		if rad > cx.length():
			continue
		for q in n:
			if posmod(q - gi, n) < int(p["lacn"]):
				continue
			var th := a0 + TAU * q / n + float(p["giro"]) * k * tau
			_add(out, cx.x * float(p["cx"]) + rad * cos(th), cx.y * float(p["cy"]) + rad * sin(th), p["r"], p["tipo"])


## A sequência das casas seguras da grade (cada uma vizinha da anterior; a primeira vizinha da casa de baixo, no meio).
static func grade_casas(p: Dictionary) -> Array:
	var cols := int(p["cols"])
	var lin := int(p["lin"])
	var cur := Vector2i(cols / 2, lin - 1)
	var seq: Array = []
	for s in int(p["m"]):
		var nb: Array = []
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				if (dx != 0 or dy != 0) and cur.x + dx >= 0 and cur.x + dx < cols and cur.y + dy >= 0 and cur.y + dy < lin:
					nb.append(Vector2i(cur.x + dx, cur.y + dy))
		cur = nb[int(h(s, 21.0) * nb.size()) % nb.size()]
		seq.append(cur)
	return seq


## Instante (s) em que a rodada `s` da grade fica ativa.
static func grade_t0(p: Dictionary, s: int, k: float) -> float:
	return AVISO + s * float(p["per"]) / k + float(p["aviso"])


## O aviso da grade: quais casas vão acender (Rect2 + se é a segura) quando `t` está dentro da janela de aviso de alguma rodada.
static func grade_aviso(def: Dictionary, t: float, k: float, caixa: Vector2) -> Array:
	var p := params(def)
	var res: Array = []
	if String(def["id"]) != "grade":
		return res
	var seq := grade_casas(p)
	var cw := caixa.x / float(p["cols"])
	var chh := caixa.y / float(p["lin"])
	for s in seq.size():
		var t0 := grade_t0(p, s, k)
		if t >= t0 - float(p["aviso"]) and t < t0 + float(p["dura"]):
			for cxi in int(p["cols"]):
				for cyi in int(p["lin"]):
					res.append({"rect": Rect2(cxi * cw, cyi * chh, cw, chh), "seguro": Vector2i(cxi, cyi) == seq[s], "ativo": t >= t0})
	return res


static func _grade(out: PackedFloat32Array, p: Dictionary, t: float, k: float, cx: Vector2) -> void:
	var cols := int(p["cols"])
	var lin := int(p["lin"])
	var cw := cx.x / cols
	var chh := cx.y / lin
	var step := float(p["step"])
	var seq := grade_casas(p)
	for s in seq.size():
		var t0 := grade_t0(p, s, k)
		if t < t0 or t >= t0 + float(p["dura"]):
			continue
		for cxi in cols:
			for cyi in lin:
				if Vector2i(cxi, cyi) == seq[s]:
					continue
				var x := cxi * cw + step * 0.5
				while x < (cxi + 1) * cw:
					var y := cyi * chh + step * 0.5
					while y < (cyi + 1) * chh:
						_add(out, x, y, p["r"], p["tipo"])
						y += step
					x += step


static func _espiral(out: PackedFloat32Array, p: Dictionary, t: float, k: float, cx: Vector2) -> void:
	var taxa := float(p["taxa"])
	var bracos := int(p["bracos"])
	for m in int(taxa * HORIZONTE * k) + 1:
		var te := AVISO + m / (taxa * k)
		var tau := t - te
		if tau < 0.0:
			continue
		var rad := float(p["vel"]) * k * tau
		if rad > cx.length() * 0.5 + 20.0:
			continue
		for a in bracos:
			var th := float(p["giro"]) * k * te + TAU * a / bracos
			_add(out, cx.x * float(p["cx"]) + rad * cos(th), cx.y * float(p["cy"]) + rad * sin(th), p["r"], p["tipo"])


static func _pendulo(out: PackedFloat32Array, p: Dictionary, t: float, k: float, cx: Vector2) -> void:
	var tt := t - AVISO
	if tt < 0.0:
		return
	var mx := float(p["mx"])
	for i in int(p["n"]):
		var ph := i * PI
		_add(out, cx.x * 0.5 + (cx.x * 0.5 - mx) * sin(float(p["wx"]) * k * tt + ph),
			cx.y * 0.5 + (cx.y * 0.5 - mx) * sin(float(p["wy"]) * k * tt + 2.0 * ph + 0.7), p["r"], p["tipo"])


# ---------------------------------------------------------------- guiada (única com estado)

## Um estado novo (lista vazia de balas; elas nascem sozinhas nos instantes certos).
static func guiada_nova() -> Array:
	return []


## Avança as balas guiadas até `t` (passo `dt`): nascem no topo da caixa, giram no máximo `giro` rad/s em direção a `alvo`, vivem `vida` s.
static func guiada_passo(estado: Array, def: Dictionary, t: float, dt: float, alvo: Vector2, k: float, caixa: Vector2) -> void:
	var p := params(def)
	var n := int(p["n"])
	for i in n:
		var t0 := AVISO + i * float(p["inter"]) / k
		var nasceu := false
		for b in estado:
			if int(b["i"]) == i:
				nasceu = true
		if not nasceu and t >= t0:
			estado.append({"i": i, "t0": t0, "p": Vector2(caixa.x * (0.25 + 0.25 * (i % 3)), float(p["r"])), "a": PI * 0.5})
	for b in estado:
		if t - float(b["t0"]) > float(p["vida"]):
			continue
		var pos: Vector2 = b["p"]
		var alvo_a := (alvo - pos).angle()
		var da := wrapf(alvo_a - float(b["a"]), -PI, PI)
		var lim := float(p["giro"]) * k * dt
		b["a"] = float(b["a"]) + clampf(da, -lim, lim)
		b["p"] = pos + Vector2.from_angle(float(b["a"])) * float(p["vel"]) * k * dt


static func guiada_balas(estado: Array, def: Dictionary, t: float, k: float) -> PackedFloat32Array:
	var p := params(def)
	var out := PackedFloat32Array()
	for b in estado:
		if t - float(b["t0"]) <= float(p["vida"]):
			var pos: Vector2 = b["p"]
			_add(out, pos.x, pos.y, p["r"], p["tipo"])
	return out
