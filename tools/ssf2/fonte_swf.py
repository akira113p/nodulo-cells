"""Fontes embutidas nos SWF do SSF2 (DefineFont3, tag 75) como fonte bitmap BMFont para o Godot.

Os glifos são os contornos guardados no próprio jogo: cada um é um SHAPE com o estilo de
preenchimento 1 implícito, em unidades do EM de 1024 x 20 (o DefineFont3 tem 20x a resolução do
DefineFont2). O espaçamento vem da tabela de layout da fonte (FontAdvanceTable, ascendente e
descendente). O percurso dos SHAPERECORD é o mesmo de swf.parse_shape.
"""
import struct
from pathlib import Path

from PIL import Image

import render as R
import swf as S

EM = 1024 * 20


def _fonte(w: S.SWF, nome_fonte: str):
	for code, p, ln in S.iter_tags(w.data, w.body, len(w.data)):
		if code != 75:
			continue
		nlen = w.data[p + 4]
		nome = w.data[p + 5:p + 5 + nlen].decode("latin-1").rstrip("\0").strip()
		if nome.startswith(nome_fonte):
			return p, ln
	raise KeyError("fonte %r não está no SWF" % nome_fonte)


def _ler(w: S.SWF, nome_fonte: str):
	"""(códigos, shapes, métricas) do DefineFont3."""
	p, ln = _fonte(w, nome_fonte)
	d = w.data
	flags = d[p + 2]
	wide_offsets = bool(flags & 0x08)
	has_layout = bool(flags & 0x80)
	nlen = d[p + 4]
	q = p + 5 + nlen
	n = struct.unpack_from("<H", d, q)[0]
	q += 2
	base = q
	fmt, size = ("<I", 4) if wide_offsets else ("<H", 2)
	offsets = [struct.unpack_from(fmt, d, base + i * size)[0] for i in range(n)]
	code_off = struct.unpack_from(fmt, d, base + n * size)[0]
	shapes = [_glifo(d, base + off) for off in offsets]
	codes = [struct.unpack_from("<H", d, base + code_off + 2 * i)[0] for i in range(n)]
	met = {"ascendente": 0, "descendente": 0, "entrelinha": 0, "avancos": {}}
	if has_layout:
		q = base + code_off + 2 * n
		met["ascendente"], met["descendente"], met["entrelinha"] = struct.unpack_from("<hhh", d, q)
		q += 6
		for i in range(n):
			met["avancos"][chr(codes[i])] = struct.unpack_from("<h", d, q + 2 * i)[0]
	return codes, shapes, met


def _glifo(d: bytes, p: int) -> list:
	"""Contornos (listas de pontos em unidades do EM, y para baixo) de um SHAPE de glifo."""
	r = S.Bits(d, p)
	nfb = r.ub(4)
	nlb = r.ub(4)
	x = y = 0
	contornos = []
	atual = None
	while True:
		if r.ub(1) == 0:
			new_styles, s_line, s_f1, s_f0, s_move = r.ub(1), r.ub(1), r.ub(1), r.ub(1), r.ub(1)
			if not (new_styles or s_line or s_f1 or s_f0 or s_move):
				break
			if atual is not None and len(atual) > 1:
				contornos.append(atual)
			atual = None
			if s_move:
				n = r.ub(5)
				x, y = r.sb(n), r.sb(n)
			if s_f0:
				r.ub(nfb)
			if s_f1:
				r.ub(nfb)
			if s_line:
				r.ub(nlb)
		else:
			if atual is None:
				atual = [(x, y)]
			if r.ub(1):  # reta
				n = r.ub(4) + 2
				if r.ub(1):
					x += r.sb(n)
					y += r.sb(n)
				elif r.ub(1):
					y += r.sb(n)
				else:
					x += r.sb(n)
				atual.append((x, y))
			else:  # curva quadrática
				n = r.ub(4) + 2
				cx, cy = x + r.sb(n), y + r.sb(n)
				ax, ay = cx + r.sb(n), cy + r.sb(n)
				px, py = x, y
				for i in range(1, 9):
					t = i / 8.0
					u = 1.0 - t
					atual.append((u * u * px + 2 * u * t * cx + t * t * ax, u * u * py + 2 * u * t * cy + t * t * ay))
				x, y = ax, ay
	if atual is not None and len(atual) > 1:
		contornos.append(atual)
	return contornos


def glifos_definefont3(w: S.SWF, nome_fonte: str) -> dict:
	"""Caractere -> contornos (pontos em unidades do EM 1024·20) de cada glifo da fonte."""
	codes, shapes, _ = _ler(w, nome_fonte)
	return {chr(c): s for c, s in zip(codes, shapes)}


def metricas_definefont3(w: S.SWF, nome_fonte: str) -> dict:
	"""Ascendente, descendente, entrelinha e o avanço de cada caractere (unidades do EM)."""
	return _ler(w, nome_fonte)[2]


def gerar_bmfont(glifos: dict, tamanho_px: int, destino: Path, metricas: dict = None, chars: str = None) -> None:
	"""BMFont texto (.fnt) + atlas (.png) com os glifos reais em branco. Só entram caracteres que
	existem na fonte; o espaçamento vem das métricas da própria fonte quando dadas."""
	esc = tamanho_px / float(EM)
	met = metricas or {"ascendente": int(EM * 0.8), "descendente": int(EM * 0.2), "entrelinha": 0, "avancos": {}}
	base = int(round(met["ascendente"] * esc))
	altura_linha = int(round((met["ascendente"] + met["descendente"] + met["entrelinha"]) * esc))
	escolhidos = [c for c in (chars or "".join(sorted(glifos))) if c in glifos]
	imagens = {}
	for c in escolhidos:
		pts = [(px * esc, py * esc) for cont in glifos[c] for px, py in cont]
		if not pts:
			imagens[c] = (None, 0, 0)
			continue
		x0 = int(min(p[0] for p in pts)) - 1
		y0 = int(min(p[1] for p in pts)) - 1
		x1 = int(max(p[0] for p in pts)) + 2
		y1 = int(max(p[1] for p in pts)) + 2
		segs = []
		for cont in glifos[c]:
			cs = [(px * esc - x0, py * esc - y0) for px, py in cont]
			segs += list(zip(cs, cs[1:] + cs[:1]))
		mask = R.rasterize(segs, x1 - x0, y1 - y0)
		img = Image.new("RGBA", (x1 - x0, y1 - y0), (255, 255, 255, 0))
		if mask is not None:
			img.putalpha(mask)
		imagens[c] = (img, x0, y0)
	# atlas em linhas, 2 px entre glifos
	larg_atlas, x, y, alt_linha, pos = 512, 2, 2, 0, {}
	for c in escolhidos:
		img = imagens[c][0]
		if img is None:
			pos[c] = (0, 0)
			continue
		if x + img.width + 2 > larg_atlas:
			x, y, alt_linha = 2, y + alt_linha + 2, 0
		pos[c] = (x, y)
		x += img.width + 2
		alt_linha = max(alt_linha, img.height)
	alt_atlas = 1
	while alt_atlas < y + alt_linha + 2:
		alt_atlas *= 2
	atlas = Image.new("RGBA", (larg_atlas, alt_atlas), (255, 255, 255, 0))
	linhas = []
	for c in escolhidos:
		img, gx, gy = imagens[c]
		ax, ay = pos[c]
		if img is not None:
			atlas.paste(img, (ax, ay))
		w_, h_ = (img.width, img.height) if img is not None else (0, 0)
		avanco = met["avancos"].get(c)
		xadv = int(round(avanco * esc)) if avanco is not None else (gx + w_)
		linhas.append("char id=%d x=%d y=%d width=%d height=%d xoffset=%d yoffset=%d xadvance=%d page=0 chnl=15"
			% (ord(c), ax, ay, w_, h_, gx, base + gy, xadv))
	destino.parent.mkdir(parents=True, exist_ok=True)
	png = destino.with_suffix(".png")
	atlas.save(png)
	cab = [
		'info face="%s" size=%d bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=2,2'
		% (destino.stem, tamanho_px),
		"common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0" % (altura_linha, base, larg_atlas, alt_atlas),
		'page id=0 file="%s"' % png.name,
		"chars count=%d" % len(linhas),
	]
	destino.with_suffix(".fnt").write_text("\n".join(cab + linhas) + "\n")
