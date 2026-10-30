#!/usr/bin/env python3
"""Palco Desk do Super Smash Flash 2 (DAT66) para as lutas dos andares 3 e 4
(docs/superpowers/specs/2026-10-29-lutas-ssf2-andares-3-4-design.md).

O REA prova a identidade e os nomes do SWF (docs/rea/ssf2_luta_desk_evidence.json); o .ssf é aberto
por swf.ssf_to_swf e o clipe `stage_desk` é percorrido pelas ferramentas do projeto:

- O tipo de cada peça do `terrain` vem do script do quadro 1 da classe dela, desmontado da ABC do
  próprio palco: `type = "terrain"` → chão sólido, `type = "platform"` → plataforma atravessável;
  `x_influence` (rampas da luminária) e `bounce_speed` (grampeador) vão junto. Essas peças são
  invisíveis no jogo (`visible = false`), então ficam de fora das camadas desenhadas.
- A geometria é a dos shapes das peças (arestas preenchidas, em twips → px do SSF2), rasterizada
  sem olhar cor/alfa; a borda de cima de cada coluna vira as superfícies.
- `deathBoundary` → limite de KO, `camBoundary` → limite da câmera, `pN_Start` → entradas,
  `pN_Spawn` → pontos de renascimento, `ledge_mc_left` → borda.
- Camadas: `background`, as partes visíveis do `terrain` e `foreground`, a 2 px por px do SSF2, no
  quadro 0 (interruptor ligado), com as gavetas no rótulo em que a luta começa: `StageData.startGame2`
  inicializa os inimigos do palco antes do `desk.initialize` (que destrói o das gavetas com os perigos
  desligados), então o `DeskDrawer.initialize` já pôs as gavetas do fundo e da frente em `gotoAndStop("open")`
  — o que bate com o `drawersTerrain` sólido (os degraus de x 572 a 690).

    python3 tools/ssf2/luta_palco.py
"""
import json
import sys
import tarfile
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import avm2 as A  # noqa: E402
import extract_ssf2 as X  # noqa: E402
import luta_motor as LM  # noqa: E402
import render as R  # noqa: E402
import swf as S  # noqa: E402

ROOT = X.ROOT
LUTA = ROOT / "assets/rea/ssf2/luta"
SAIDA = LUTA / "palco_desk.json"
PASTA = LUTA / "desk"
EVIDENCIA = ROOT / "docs/ssf2/evidencia/desk_colisao.png"
DAT = "./data/data/DAT66.ssf"
ESCALA = 2.0  # px da imagem por px do SSF2
RES_COLISAO = 4.0  # amostras por px do SSF2 ao rasterizar a colisão
TOL = 0.75  # px do SSF2: simplificação das superfícies
# instâncias/símbolos que são marcadores do editor do SSF2, não arte
AJUDANTES = ("p1_", "p2_", "p3_", "p4_", "light_source", "ledge_mc", "itemgen", "boundary_clip", "warningbounds",
	"collisonbox", "desk_drawer", "shadowmask")


def abrir(tar_path: Path = X.TAR_DEFAULT) -> S.SWF:
	with tarfile.open(tar_path) as tar:
		return S.SWF(S.ssf_to_swf(X.read_member(tar, DAT)))


def classes(w: S.SWF) -> dict:
	"""classe (nome local) -> propriedades que o quadro 1 dela define com literais."""
	out = {}
	for payload in A.doabc_payloads(w):
		abc = A.ABC(payload)
		for m, nome in abc.method_names().items():
			cls, _, met = nome.partition(".")
			if met == "frame1" and m in abc.bodies:
				out[cls] = LM.literais([l for l in A.disasm(abc, abc.bodies[m]) if "debug" not in l])
	return out


def local(w: S.SWF, cid) -> str:
	nome = w.names.get(cid) or ""
	return nome.split(".")[-1]


def filhos(w: S.SWF, cid, matriz=S.IDENTITY):
	"""(objeto, matriz no mundo) dos filhos do quadro 0 de um clipe."""
	sp = w.sprite(cid)
	for _, o in sorted(R.display_lists(sp)[0].items()):
		yield o, S.mat_mul(matriz, o.matrix)


def segmentos(w: S.SWF, cid, matriz) -> list:
	"""Arestas preenchidas de todos os shapes de um clipe (quadro 0), em px do SSF2 no mundo."""
	out = []
	k = w.kind(cid)
	if k == "shape":
		for fills, _lines, edges in w.shape(cid).groups:
			for f0, f1, _ls, pts in edges:
				if f0 == f1:
					continue
				tp = [S.mat_apply(matriz, x, y) for x, y in pts]
				out += [((a[0] / 20.0, a[1] / 20.0), (b[0] / 20.0, b[1] / 20.0)) for a, b in zip(tp, tp[1:])]
	elif k == "sprite":
		for o, m in filhos(w, cid, matriz):
			out += segmentos(w, o.char, m)
	return out


def _rdp(pts: list, tol: float) -> list:
	if len(pts) < 3:
		return pts
	(ax, ay), (bx, by) = pts[0], pts[-1]
	dx, dy = bx - ax, by - ay
	n = (dx * dx + dy * dy) ** 0.5 or 1.0
	pior, idx = -1.0, 0
	for i in range(1, len(pts) - 1):
		d = abs(dy * (pts[i][0] - ax) - dx * (pts[i][1] - ay)) / n
		if d > pior:
			pior, idx = d, i
	if pior <= tol:
		return [pts[0], pts[-1]]
	return _rdp(pts[:idx + 1], tol)[:-1] + _rdp(pts[idx:], tol)


def mascara(segs: list):
	"""(máscara L, x0, y0) da área preenchida pelos segmentos, a RES_COLISAO amostras por px do SSF2."""
	xs = [p[0] for s in segs for p in s]
	ys = [p[1] for s in segs for p in s]
	x0, y0 = min(xs) - 1.0 / RES_COLISAO, min(ys) - 1.0 / RES_COLISAO
	w = int((max(xs) - x0) * RES_COLISAO) + 3
	h = int((max(ys) - y0) * RES_COLISAO) + 3
	local_segs = [(((a[0] - x0) * RES_COLISAO, (a[1] - y0) * RES_COLISAO),
		((b[0] - x0) * RES_COLISAO, (b[1] - y0) * RES_COLISAO)) for a, b in segs]
	return R.rasterize(local_segs, w, h, ss=2), x0, y0


def superficies_de(m, x0: float, y0: float) -> list:
	"""Bordas de cima da área: todo pixel cheio com vazio logo acima, agrupado em componentes (vizinhos
	de coluna com até 4 linhas de diferença, o que segue as rampas), simplificado em segmentos."""
	px = m.load()
	w, h = m.size
	cheio = lambda c, r: 0 <= c < w and 0 <= r < h and px[c, r] > 127  # noqa: E731
	topo = {(c, r) for c in range(w) for r in range(h) if cheio(c, r) and not cheio(c, r - 1)}
	out = []
	vistos = set()
	for inicio in sorted(topo):
		if inicio in vistos:
			continue
		comp, fila = {}, [inicio]
		vistos.add(inicio)
		while fila:
			c, r = fila.pop()
			comp[c] = min(comp.get(c, r), r)
			for dc in (-1, 0, 1):
				for dr in range(-4, 5):
					v = (c + dc, r + dr)
					if (dc or dr) and v in topo and v not in vistos:
						vistos.add(v)
						fila.append(v)
		cols = sorted(comp)
		if len(cols) < 2:
			continue
		# espessura: quantas linhas cheias há logo abaixo da borda de cima (mediana das colunas)
		alturas = []
		for c in cols:
			r = comp[c]
			while cheio(c, r):
				r += 1
			alturas.append(r - comp[c])
		espessura = sorted(alturas)[len(alturas) // 2] / RES_COLISAO
		pts = [(x0 + (c + 0.5) / RES_COLISAO, y0 + comp[c] / RES_COLISAO) for c in cols]
		pts[0] = (x0 + cols[0] / RES_COLISAO, pts[0][1])
		pts[-1] = (x0 + (cols[-1] + 1) / RES_COLISAO, pts[-1][1])
		simples = _rdp(pts, TOL)
		out += [(a, b, espessura) for a, b in zip(simples, simples[1:]) if abs(b[0] - a[0]) >= 1.0]
	return out


def cantos(w: S.SWF, cid, matriz) -> list:
	"""Cantos dos retângulos de limite (bounds) de todos os shapes do clipe, em px do SSF2 no mundo
	— vale para clipes só de contorno, como o boundary_clip do SSF2."""
	k = w.kind(cid)
	if k == "shape":
		x0, x1, y0, y1 = w.shape(cid).bounds
		return [(px / 20.0, py / 20.0) for px, py in
			(S.mat_apply(matriz, x, y) for x, y in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)))]
	out = []
	if k == "sprite":
		for o, m in filhos(w, cid, matriz):
			out += cantos(w, o.char, m)
	return out


def caixa_do(w: S.SWF, cid, matriz) -> list:
	pts = cantos(w, cid, matriz)
	xs = [p[0] for p in pts]
	ys = [p[1] for p in pts]
	return [min(xs), min(ys), max(xs) - min(xs), max(ys) - min(ys)]


def _r(v: float) -> float:
	return round(v, 2)


def colisao(w: S.SWF) -> dict:
	tipos = classes(w)
	stage = w.symbols["stage_desk"]
	terreno = next((o, m) for o, m in filhos(w, stage) if o.name == "terrain")
	superficies, solidos, bordas, entradas, renascer = [], [], [], {}, {}  # solidos: segmentos de cada peça
	limites = {}
	for instancia, (o, m) in enumerate(filhos(w, terreno[0].char, terreno[1])):
		cls = local(w, o.char)
		pos = (m[4] / 20.0, m[5] / 20.0)
		if o.name in ("deathBoundary", "camBoundary"):
			limites[o.name] = caixa_do(w, o.char, m)
			continue
		for n in ("1", "2"):
			if cls.startswith("p%s_Start" % n):
				entradas["p" + n] = [_r(pos[0]), _r(pos[1])]
			elif cls.startswith("p%s_Spawn" % n):
				renascer["p" + n] = [_r(pos[0]), _r(pos[1])]
		if cls.startswith("ledge_mc_"):
			bordas.append({"pos": [_r(pos[0]), _r(pos[1])], "lado": -1 if "left" in cls else 1,
				"caixa": [_r(v) for v in caixa_do(w, o.char, m)]})
			continue
		props = tipos.get(cls, {})
		tipo = props.get("type")
		if tipo not in ("terrain", "platform"):
			continue
		# a colisão do grampeador é o filho invisível "ground"
		alvo, mm = o.char, m
		for f, fm in filhos(w, o.char, m):
			if f.name == "ground":
				alvo, mm = f.char, fm
		segs = segmentos(w, alvo, mm)
		if not segs:
			continue
		m, mx0, my0 = mascara(segs)
		if m is None:
			continue
		sups = superficies_de(m, mx0, my0)
		nome_tipo = "solido" if tipo == "terrain" else "plataforma"
		for a, b, espessura in sups:
			s = {"tipo": nome_tipo, "a": [_r(a[0]), _r(a[1])], "b": [_r(b[0]), _r(b[1])], "peca": cls,
				"instancia": instancia}  # a peça inteira é uma plataforma só (as 5 prateleiras da estante)
			if nome_tipo == "plataforma":
				s["espessura"] = _r(espessura)
			if "x_influence" in props:
				s["x_influence"] = props["x_influence"]
			if "bounce_speed" in props:
				s["quique"] = props["bounce_speed"]
			superficies.append(s)
		if nome_tipo == "solido":
			solidos.append(segs)
	if set(limites) != {"deathBoundary", "camBoundary"}:
		raise ValueError("limites do palco não encontrados: %r" % sorted(limites))
	return {
		"superficies": superficies,
		"mascara_solida": mascara_solida(solidos),
		"bordas": bordas,
		"limite_ko": [_r(v) for v in limites["deathBoundary"]],
		"limite_camera": [_r(v) for v in limites["camBoundary"]],
		"entradas": entradas,
		"renascer": renascer,
	}


def mascara_solida(pecas: list) -> dict:
	"""Máscara de tudo que é chão sólido (para paredes e tetos, como o hitTestPoint do SSF2), em PNG a 2
	amostras por px do SSF2: a união das máscaras de cada peça (o SSF2 testa peça por peça; rasterizar tudo junto
	no par/ímpar abriria um vão onde duas peças se sobrepõem)."""
	todos = [p for segs in pecas for s in segs for p in s]
	x0 = min(p[0] for p in todos) - 1.0 / RES_COLISAO
	y0 = min(p[1] for p in todos) - 1.0 / RES_COLISAO
	w = int((max(p[0] for p in todos) - x0) * RES_COLISAO) + 3
	h = int((max(p[1] for p in todos) - y0) * RES_COLISAO) + 3
	m = Image.new("L", (w, h), 0)
	for segs in pecas:
		mp, px0, py0 = mascara(segs)
		desloc = (int(round((px0 - x0) * RES_COLISAO)), int(round((py0 - y0) * RES_COLISAO)))
		camada = Image.new("L", (w, h), 0)
		camada.paste(mp, desloc)
		m = ImageChops.lighter(m, camada)
	if RES_COLISAO != 2.0:
		m = m.resize((max(1, int(m.width * 2.0 / RES_COLISAO)), max(1, int(m.height * 2.0 / RES_COLISAO))), Image.BOX)
	m = m.point(lambda v: 255 if v > 127 else 0)
	PASTA.mkdir(parents=True, exist_ok=True)
	m.save(PASTA / "solido.png", optimize=True)
	return {"png": "desk/solido.png", "pos": [_r(x0), _r(y0)], "px_por_unidade": 2.0}


def _desmontar(w: S.SWF, nome: str) -> list:
	"""Linhas da ABC do palco para o método "Classe.metodo"."""
	for payload in A.doabc_payloads(w):
		abc = A.ABC(payload)
		for m, n in abc.method_names().items():
			if n == nome and m in abc.bodies:
				return [l for l in A.disasm(abc, abc.bodies[m]) if "debug" not in l]
	raise ValueError("método não encontrado: " + nome)


def rotulos_iniciais(w: S.SWF) -> dict:
	"""{camada: {instância: rótulo}} dos gotoAndStop do DeskDrawer.initialize em filhos do fundo/da frente
	(m_drawersBG = getBackground().getChildByName("drawers") etc.)."""
	camada, texto, alvo, props, out = None, None, None, {}, {}
	for linha in _desmontar(w, "DeskDrawer.initialize"):
		partes = linha.split(None, 2)
		op = partes[1] if len(partes) > 1 else ""
		arg = partes[2] if len(partes) > 2 else ""
		if op == "callproperty" and arg.startswith(("getBackground ", "getForeground ")):
			camada = "background" if arg.startswith("getBackground") else "foreground"
		elif op == "pushstring":
			texto = arg.strip("'")
		elif op == "initproperty":
			if camada:
				props[arg] = (camada, texto)
			camada = None
		elif op == "getproperty" and arg in props:
			alvo = props[arg]
		elif op == "callpropvoid" and arg.startswith("gotoAndStop ") and alvo:
			out.setdefault(alvo[0], {})[alvo[1]] = texto
			alvo = None
	return out


class _SoArte(R.Renderer):
	"""Renderer que esconde os marcadores do editor e as peças de colisão invisíveis e põe os filhos diretos
	nomeados em `rotulos` no quadro do rótulo (gotoAndStop)."""

	def __init__(self, w, size, view, invisiveis, rotulos=None):
		super().__init__(w, size, view)
		self.invisiveis = {c.lower() for c in invisiveis}  # _skip compara o símbolo em minúsculas
		self.rotulos = rotulos or {}

	def _draw_obj(self, img, o, frame, m, cx, level):
		rotulo = self.rotulos.get(o.name or "") if level == 0 else None
		if rotulo and self.swf.kind(o.char) == "sprite":
			ccx = o.cx if cx is None else (cx if o.cx is None else S.cx_mul(cx, o.cx))
			q = self.swf.sprite(o.char).labels[rotulo]
			self._draw_sprite(img, o.char, q, S.mat_mul(m, o.matrix), ccx, level + 1)
			return
		super()._draw_obj(img, o, frame, m, cx, level)

	def _skip(self, o):
		sym = (self.swf.names.get(o.char) or "").lower()
		nm = (o.name or "").lower()
		if sym.split(".")[-1] in self.invisiveis:
			return True
		if any(a in sym for a in AJUDANTES) or any(a in nm for a in AJUDANTES):
			return True
		if nm in ("drawersattackboxes", "lightbox", "smashballboundary", "cambounary", "camboundary",
				"deathboundary", "ground"):
			return True
		return super()._skip(o)


def camadas(w: S.SWF, invisiveis: set, rotulos: dict) -> list:
	"""Uma imagem por filho do stage_desk (fundo, terreno visível, frente), recortada, com a posição no mundo."""
	PASTA.mkdir(parents=True, exist_ok=True)
	stage = w.symbols["stage_desk"]
	out = []
	# tela grande o bastante para o palco inteiro, com a origem do mundo deslocada
	ox, oy, tw, th = -700.0, -500.0, 2600, 1700
	for z, nome in enumerate(("background", "terrain", "foreground")):
		alvo = next(((o, m) for o, m in filhos(w, stage) if o.name == nome), None)
		if alvo is None:
			continue
		view = (ESCALA / 20.0, 0.0, 0.0, ESCALA / 20.0, -ox * ESCALA, -oy * ESCALA)
		r = _SoArte(w, (int(tw * ESCALA), int(th * ESCALA)), view, invisiveis, rotulos.get(nome))
		img = r.render_sprite_frame(alvo[0].char, 0, alvo[1])
		bb = img.getbbox()
		if not bb:
			continue
		arq = "desk/%s.png" % {"background": "fundo", "terrain": "terreno", "foreground": "frente"}[nome]
		img.crop(bb).save(LUTA / arq, optimize=True)
		out.append({"png": arq, "pos": [_r(ox + bb[0] / ESCALA), _r(oy + bb[1] / ESCALA)], "z": z if z < 2 else 3,
			"paralaxe": 1.0, "escala": ESCALA})
	return out


def evidencia(palco: dict) -> None:
	"""Camadas com a colisão desenhada por cima (para conferir de olho)."""
	k = 1.0
	ko = palco["limite_ko"]
	img = Image.new("RGBA", (int(ko[2] * k) + 40, int(ko[3] * k) + 40), (16, 16, 22, 255))
	ox, oy = ko[0] - 20, ko[1] - 20
	for c in sorted(palco["camadas"], key=lambda c: c["z"]):
		im = Image.open(LUTA / c["png"]).convert("RGBA")
		im = im.resize((max(1, int(im.width / c["escala"] * k)), max(1, int(im.height / c["escala"] * k))))
		img.alpha_composite(im, (int((c["pos"][0] - ox) * k), int((c["pos"][1] - oy) * k)))
	d = ImageDraw.Draw(img)

	def p(v):
		return ((v[0] - ox) * k, (v[1] - oy) * k)

	d.rectangle([p(ko[:2]), p((ko[0] + ko[2], ko[1] + ko[3]))], outline=(230, 40, 40), width=2)
	cam = palco["limite_camera"]
	d.rectangle([p(cam[:2]), p((cam[0] + cam[2], cam[1] + cam[3]))], outline=(240, 220, 40), width=2)
	for s in palco["superficies"]:
		cor = (40, 230, 90) if s["tipo"] == "solido" else (60, 140, 255)
		d.line([p(s["a"]), p(s["b"])], fill=cor, width=3)
	ms = palco["mascara_solida"]
	sm = Image.open(LUTA / ms["png"]).convert("L")
	sm = sm.resize((max(1, int(sm.width / ms["px_por_unidade"] * k)), max(1, int(sm.height / ms["px_por_unidade"] * k))))
	verde = Image.new("RGBA", sm.size, (40, 220, 90, 0))
	verde.putalpha(sm.point(lambda v: 70 if v > 127 else 0))
	img.alpha_composite(verde, (int((ms["pos"][0] - ox) * k), int((ms["pos"][1] - oy) * k)))
	d = ImageDraw.Draw(img)
	for chave, v in list(palco["entradas"].items()) + list(palco["renascer"].items()):
		x, y = p(v)
		d.ellipse([x - 5, y - 5, x + 5, y + 5], outline=(240, 60, 220), width=2)
		d.text((x + 7, y - 7), chave, fill=(240, 60, 220))
	for b in palco["bordas"]:
		x, y = p(b["pos"])
		d.rectangle([x - 4, y - 4, x + 4, y + 4], outline=(255, 150, 30), width=2)
	EVIDENCIA.parent.mkdir(parents=True, exist_ok=True)
	img.save(EVIDENCIA)


def main() -> None:
	w = abrir()
	tipos = classes(w)
	invisiveis = {c for c, props in tipos.items() if props.get("visible") is False}
	palco = colisao(w)
	palco["rotulos_iniciais"] = rotulos_iniciais(w)
	palco["camadas"] = camadas(w, invisiveis, palco["rotulos_iniciais"])
	LUTA.mkdir(parents=True, exist_ok=True)
	SAIDA.write_text(json.dumps(palco, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
	evidencia(palco)
	print("ok:", SAIDA, "superfícies:", len(palco["superficies"]), "camadas:", len(palco["camadas"]))


if __name__ == "__main__":
	main()
