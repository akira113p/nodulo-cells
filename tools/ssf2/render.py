"""Renderiza quadros de MovieClips do SSF2 (lidos por swf.py) em imagens RGBA com o PIL.

Monta a lista de exibição de cada quadro (PlaceObject/RemoveObject), compõe as matrizes
dos clipes aninhados e desenha bitmaps colocados direto na linha do tempo, formas vetoriais
(preenchimento sólido, de bitmap e aproximação de gradiente, com par/ímpar e 4x de
supersampling) e máscaras (ClipDepth). Caixas de colisão e marcadores do motor do jogo
(hitBox, itemBox, groundRef...) não são desenhados.
"""
from PIL import Image, ImageChops, ImageDraw

import swf as S

# instâncias e símbolos que são do motor do jogo, não da arte
SKIP_NAME_PARTS = ("box", "ledge", "ref", "placeholder", "checker", "hand", "point", "range", "sensor")
SKIP_SYMBOL_PARTS = ("collisonbox", "collisionbox", "groundref", "itemplaceholder", "tetherchecker", "insidetether",
	"hitbox", "_box", "box_")


class Obj:
	__slots__ = ("char", "matrix", "cx", "name", "clip", "ratio", "image", "start", "blend")

	def __init__(self):
		self.char = None
		self.matrix = S.IDENTITY
		self.cx = None
		self.name = None
		self.clip = None
		self.ratio = None
		self.image = False
		self.start = 0
		self.blend = None


def display_lists(sp: S.Sprite):
	"""Lista de exibição (dict profundidade -> Obj) depois de cada quadro."""
	out = []
	cur = {}
	for fi, ops in enumerate(sp.frames):
		for op in ops:
			if op[0] == "remove":
				cur.pop(op[1], None)
				continue
			pl = op[1]
			o = cur.get(pl.depth)
			if pl.move and o is not None:
				n = Obj()
				for k in Obj.__slots__:
					setattr(n, k, getattr(o, k))
				o = n
				if pl.char is not None and pl.char != o.char:
					o.char = pl.char
					o.start = fi
					o.image = pl.image
			else:
				o = Obj()
				o.char = pl.char
				o.start = fi
				o.image = pl.image
			if pl.matrix is not None:
				o.matrix = pl.matrix
			if pl.cx is not None:
				o.cx = pl.cx
			if pl.name is not None:
				o.name = pl.name
			if pl.clip is not None:
				o.clip = pl.clip
			if pl.ratio is not None:
				o.ratio = pl.ratio
			if pl.blend is not None:
				o.blend = pl.blend
			cur[pl.depth] = o
		out.append(dict(cur))
	return out


class Renderer:
	def __init__(self, swf: S.SWF, size, view, skip_names=(), keep_names=(), palette=None):
		"""size = (w, h) da imagem; view = matriz twips -> pixels da imagem; palette =
		{"colors": [...], "replacements": [...]} do figurino (paletteSwap do SSF2)."""
		self.swf = swf
		self.palette = palette
		self.size = size
		self.view = view
		self.skip_names = tuple(n.lower() for n in skip_names)
		self.keep_names = tuple(n.lower() for n in keep_names)
		self._dl = {}
		self._bm = {}

	def _lists(self, cid):
		if cid not in self._dl:
			self._dl[cid] = display_lists(self.swf.sprite(cid))
		return self._dl[cid]

	def _skip(self, o: Obj) -> bool:
		nm = (o.name or "").lower()
		if nm and nm in self.keep_names:
			return False
		if nm and (any(p in nm for p in SKIP_NAME_PARTS) or nm in self.skip_names):
			return True
		sym = (self.swf.names.get(o.char) or "").lower()
		if sym and any(p in sym for p in SKIP_SYMBOL_PARTS):
			return True
		return False

	def _bitmap_img(self, bid):
		if bid not in self._bm:
			w, h, px = self.swf.bitmap(bid)
			if self.palette:
				px = apply_palette(px, self.palette)
			self._bm[bid] = Image.frombytes("RGBA", (w, h), px)
		return self._bm[bid]

	# -- entrada ----------------------------------------------------------------------
	def render_sprite_frame(self, cid, frame, matrix=S.IDENTITY, cx=None):
		img = Image.new("RGBA", self.size, (0, 0, 0, 0))
		self._draw_sprite(img, cid, frame, S.mat_mul(self.view, matrix), cx, 0)
		return img

	# -- desenho ----------------------------------------------------------------------
	def _draw_sprite(self, img, cid, frame, m, cx, level):
		lists = self._lists(cid)
		if not lists:
			return
		dl = lists[min(frame, len(lists) - 1)]
		depths = sorted(dl.keys())
		i = 0
		while i < len(depths):
			d = depths[i]
			o = dl[d]
			i += 1
			if o.char is None or self._skip(o):
				if o.clip:
					# máscara de algo que não desenhamos: desenha o que ela cobre normalmente
					pass
				continue
			if o.clip:
				# máscara: o que está entre d+1 e clip é recortado por ela
				mask_layer = Image.new("RGBA", self.size, (0, 0, 0, 0))
				self._draw_obj(mask_layer, o, frame, m, None, level)
				content = Image.new("RGBA", self.size, (0, 0, 0, 0))
				while i < len(depths) and depths[i] <= o.clip:
					oo = dl[depths[i]]
					i += 1
					if oo.char is None or self._skip(oo):
						continue
					self._draw_obj(content, oo, frame, m, cx, level)
				a = ImageChops.multiply(content.getchannel("A"), mask_layer.getchannel("A").point(lambda v: 255 if v > 0 else 0))
				content.putalpha(a)
				img.alpha_composite(content)
				continue
			self._draw_obj(img, o, frame, m, cx, level)

	def _draw_obj(self, img, o, frame, m, cx, level):
		kind = self.swf.kind(o.char)
		mm = S.mat_mul(m, o.matrix)
		ccx = o.cx if cx is None else (cx if o.cx is None else S.cx_mul(cx, o.cx))
		if kind == "bitmap":
			bm = self._bitmap_img(o.char)
			self._blit(img, bm, S.mat_mul(mm, (20.0, 0.0, 0.0, 20.0, 0.0, 0.0)), ccx, o.blend)
		elif kind == "shape":
			self._draw_shape(img, self.swf.shape(o.char), mm, ccx, o.blend)
		elif kind == "sprite" and level < 12:
			sp = self.swf.sprite(o.char)
			fc = max(1, len(sp.frames))
			self._draw_sprite(img, o.char, (frame - o.start) % fc, mm, ccx, level + 1)

	def _apply_cx(self, im, cx):
		if cx is None or cx == S.CX_IDENTITY:
			return im
		mul, add = cx
		chans = list(im.split())
		for k in range(4):
			mk, ak = mul[k], add[k]
			if mk != 256 or ak != 0:
				chans[k] = chans[k].point(lambda v, mk=mk, ak=ak: max(0, min(255, (v * mk >> 8) + ak)))
		return Image.merge("RGBA", chans)

	def _composite(self, img, layer, blend):
		if blend in (8,):  # add
			rgb = ImageChops.add(img.convert("RGB"), _premul_rgb(layer))
			a = img.getchannel("A")
			out = rgb.convert("RGBA")
			out.putalpha(ImageChops.lighter(a, a))
			img.paste(out)
		elif blend in (4,):  # screen
			rgb = ImageChops.screen(img.convert("RGB"), _premul_rgb(layer))
			out = rgb.convert("RGBA")
			out.putalpha(img.getchannel("A"))
			img.paste(out)
		else:
			img.alpha_composite(layer)

	def _blit(self, img, bm, a, cx, blend):
		"""bm com a matriz a (pixels do bitmap -> pixels da imagem)."""
		bm = self._apply_cx(bm, cx)
		aa, b, c, d, tx, ty = a
		w, h = img.size
		if abs(b) < 1e-6 and abs(c) < 1e-6 and abs(abs(aa) - 1) < 1e-4 and abs(abs(d) - 1) < 1e-4:
			src = bm
			if aa < 0:
				src = src.transpose(Image.FLIP_LEFT_RIGHT)
			if d < 0:
				src = src.transpose(Image.FLIP_TOP_BOTTOM)
			x0 = tx - (src.width if aa < 0 else 0)
			y0 = ty - (src.height if d < 0 else 0)
			layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
			layer.paste(src, (int(round(x0)), int(round(y0))))
			self._composite(img, layer, blend)
			return
		inv = S.mat_inv(a)
		if inv is None:
			return
		ia, ib, ic, id_, itx, ity = inv
		# Image.transform: (x, y) da saída -> (a*x + b*y + c, d*x + e*y + f) da entrada
		layer = bm.transform(img.size, Image.AFFINE, (ia, ic, itx, ib, id_, ity), resample=Image.NEAREST)
		self._composite(img, layer, blend)

	def _draw_shape(self, img, sh: S.Shape, m, cx, blend):
		w, h = img.size
		for fills, lines, edges in sh.groups:
			# preenchimentos
			for fi in range(1, len(fills) + 1):
				segs = []
				for f0, f1, ls, pts in edges:
					if (f0 == fi) != (f1 == fi):
						tp = [S.mat_apply(m, x, y) for x, y in pts]
						segs.extend(zip(tp, tp[1:]))
				if not segs:
					continue
				mask = rasterize(segs, w, h)
				if mask is None:
					continue
				fs = fills[fi - 1]
				if fs["type"] == "solid":
					col = fs["color"]
					layer = Image.new("RGBA", img.size, col[:3] + (0,))
					layer.putalpha(ImageChops.multiply(mask, Image.new("L", img.size, col[3])))
				elif fs["type"] == "bitmap":
					if fs["bitmap"] not in self.swf.tags or self.swf.kind(fs["bitmap"]) != "bitmap":
						continue
					bm = self._bitmap_img(fs["bitmap"])
					a = S.mat_mul(m, fs["matrix"])
					inv = S.mat_inv(a)
					if inv is None:
						continue
					ia, ib, ic, id_, itx, ity = inv
					layer = bm.transform(img.size, Image.AFFINE, (ia, ic, itx, ib, id_, ity), resample=Image.NEAREST)
					layer.putalpha(ImageChops.multiply(layer.getchannel("A"), mask))
				else:
					stops = fs["stops"]
					col = stops[len(stops) // 2][1]
					layer = Image.new("RGBA", img.size, col[:3] + (0,))
					layer.putalpha(ImageChops.multiply(mask, Image.new("L", img.size, col[3])))
				self._composite(img, self._apply_cx(layer, cx), blend)
			# contornos
			for li in range(1, len(lines) + 1):
				st = lines[li - 1]
				layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
				dr = ImageDraw.Draw(layer)
				sc = (abs(m[0] * m[3] - m[1] * m[2])) ** 0.5
				wpx = max(1, int(round(st["width"] * sc)))
				drew = False
				for f0, f1, ls, pts in edges:
					if ls == li:
						tp = [S.mat_apply(m, x, y) for x, y in pts]
						dr.line(tp, fill=tuple(st["color"]), width=wpx, joint="curve")
						drew = True
				if drew:
					self._composite(img, self._apply_cx(layer, cx), blend)


def apply_palette(px: bytes, palette) -> bytes:
	"""Troca de paleta igual à do SSF2 (Utils.replacePaletteHelper): para cada par
	(cor, substituta), em ordem, BitmapData.threshold(..., "==", cor, substituta, 0xFFFFFFFF),
	ou seja, igualdade exata de ARGB; pixels semitransparentes não mudam."""
	pairs = [(c & 0xFFFFFFFF, r & 0xFFFFFFFF) for c, r in zip(palette["colors"], palette["replacements"]) if c != r]
	if not pairs:
		return px
	buf = bytearray(px)
	cache = {}
	for i in range(0, len(buf), 4):
		if buf[i + 3] != 255:
			continue
		key = bytes(buf[i:i + 4])
		out = cache.get(key)
		if out is None:
			argb = 0xFF000000 | (key[0] << 16) | (key[1] << 8) | key[2]
			for c, r in pairs:
				if argb == c:
					argb = r
			out = bytes(((argb >> 16) & 255, (argb >> 8) & 255, argb & 255, (argb >> 24) & 255))
			cache[key] = out
		if out != key:
			buf[i:i + 4] = out
	return bytes(buf)


def _premul_rgb(layer):
	a = layer.getchannel("A")
	r, g, b, _ = layer.split()
	return Image.merge("RGB", [ImageChops.multiply(r, a), ImageChops.multiply(g, a), ImageChops.multiply(b, a)])


def rasterize(segs, w, h, ss=4):
	"""Máscara L (par/ímpar) de uma sopa de segmentos, com ss x ss amostras por pixel."""
	ys = [p[1] for s in segs for p in s]
	xs = [p[0] for s in segs for p in s]
	y0 = max(0, int(min(ys)) - 1)
	y1 = min(h, int(max(ys)) + 2)
	x0 = max(0, int(min(xs)) - 1)
	x1 = min(w, int(max(xs)) + 2)
	if y1 <= y0 or x1 <= x0:
		return None
	bw = (x1 - x0) * ss
	bh = (y1 - y0) * ss
	rows = bytearray(bw * bh)
	prepared = []
	for (ax, ay), (bx, by) in segs:
		if ay == by:
			continue
		if ay > by:
			ax, ay, bx, by = bx, by, ax, ay
		prepared.append(((ay - y0) * ss, (by - y0) * ss, (ax - x0) * ss, (bx - ax) / (by - ay)))
	prepared.sort()
	for row in range(bh):
		yc = row + 0.5
		xs_ = []
		for sy, ey, sx, k in prepared:
			if sy > yc:
				break
			if yc < ey:
				xs_.append(sx + (yc - sy) * k)
		if len(xs_) < 2:
			continue
		xs_.sort()
		base = row * bw
		for j in range(0, len(xs_) - 1, 2):
			a = int(xs_[j] + 0.5)
			b = int(xs_[j + 1] + 0.5)
			a = max(0, a)
			b = min(bw, b)
			if b > a:
				rows[base + a:base + b] = b"\xff" * (b - a)
	small = Image.frombytes("L", (bw, bh), bytes(rows)).resize((x1 - x0, y1 - y0), Image.BOX)
	mask = Image.new("L", (w, h), 0)
	mask.paste(small, (x0, y0))
	return mask
