"""Leitor mínimo de SWF (Flash) para os personagens do Super Smash Flash 2 Beta.

Os arquivos ./data/data/DAT*.ssf do SSF2 são zlib; dentro: tamanho do SWF (uint32 BE),
quantidade de chaves (uint32 BE), as chaves (uint32 cada) e o SWF descompactado ("FWS").
Este módulo lê as tags que importam para os personagens: bitmaps (DefineBitsLossless/2,
DefineBitsJPEG2/3), formas (DefineShape1-4), MovieClips (DefineSprite com PlaceObject2/3,
RemoveObject2, ShowFrame, FrameLabel), sons (DefineSound) e os nomes (SymbolClass).
"""
import io
import struct
import zlib


def ssf_to_swf(raw: bytes) -> bytes:
	d = zlib.decompress(raw)
	size, count = struct.unpack(">II", d[:8])
	head = 8 + count * 4
	swf = d[head:head + size]
	if swf[:3] != b"FWS":
		raise ValueError("payload não é um SWF descompactado")
	return swf


class Bits:
	"""Leitura de bits (SWF é big-endian nos campos de bits) e de bytes little-endian."""

	def __init__(self, data: bytes, pos: int = 0):
		self.d = data
		self.p = pos
		self.bit = 0
		self.cur = 0

	def align(self):
		self.bit = 0

	def ub(self, n: int) -> int:
		v = 0
		for _ in range(n):
			if self.bit == 0:
				self.cur = self.d[self.p]
				self.p += 1
				self.bit = 8
			self.bit -= 1
			v = (v << 1) | ((self.cur >> self.bit) & 1)
		return v

	def sb(self, n: int) -> int:
		if n == 0:
			return 0
		v = self.ub(n)
		if v & (1 << (n - 1)):
			v -= 1 << n
		return v

	def fb(self, n: int) -> float:
		return self.sb(n) / 65536.0

	def u8(self) -> int:
		self.align()
		v = self.d[self.p]
		self.p += 1
		return v

	def u16(self) -> int:
		self.align()
		v = struct.unpack_from("<H", self.d, self.p)[0]
		self.p += 2
		return v

	def s16(self) -> int:
		self.align()
		v = struct.unpack_from("<h", self.d, self.p)[0]
		self.p += 2
		return v

	def u32(self) -> int:
		self.align()
		v = struct.unpack_from("<I", self.d, self.p)[0]
		self.p += 4
		return v

	def fixed8(self) -> float:
		return self.s16() / 256.0

	def string(self) -> str:
		self.align()
		e = self.d.index(0, self.p)
		s = self.d[self.p:e].decode("utf-8", "replace")
		self.p = e + 1
		return s

	def rect(self):
		self.align()
		n = self.ub(5)
		r = (self.sb(n), self.sb(n), self.sb(n), self.sb(n))  # xmin xmax ymin ymax (twips)
		self.align()
		return r

	def matrix(self):
		"""(a, b, c, d, tx, ty): x' = a*x + c*y + tx ; y' = b*x + d*y + ty (twips)."""
		self.align()
		a = d = 1.0
		b = c = 0.0
		if self.ub(1):
			n = self.ub(5)
			a = self.fb(n)
			d = self.fb(n)
		if self.ub(1):
			n = self.ub(5)
			b = self.fb(n)
			c = self.fb(n)
		n = self.ub(5)
		tx = self.sb(n)
		ty = self.sb(n)
		self.align()
		return (a, b, c, d, float(tx), float(ty))

	def cxform(self, alpha: bool):
		"""(mul r g b a, add r g b a); mul em 1/256."""
		self.align()
		has_add = self.ub(1)
		has_mul = self.ub(1)
		n = self.ub(4)
		mul = [256, 256, 256, 256]
		add = [0, 0, 0, 0]
		k = 4 if alpha else 3
		if has_mul:
			for i in range(k):
				mul[i] = self.sb(n)
		if has_add:
			for i in range(k):
				add[i] = self.sb(n)
		self.align()
		return (tuple(mul), tuple(add))

	def rgb(self):
		return (self.u8(), self.u8(), self.u8(), 255)

	def rgba(self):
		return (self.u8(), self.u8(), self.u8(), self.u8())


def mat_mul(m, n):
	"""m depois de n (aplica n primeiro)."""
	a1, b1, c1, d1, x1, y1 = m
	a2, b2, c2, d2, x2, y2 = n
	return (a1 * a2 + c1 * b2, b1 * a2 + d1 * b2, a1 * c2 + c1 * d2, b1 * c2 + d1 * d2,
		a1 * x2 + c1 * y2 + x1, b1 * x2 + d1 * y2 + y1)


def mat_apply(m, x, y):
	a, b, c, d, tx, ty = m
	return (a * x + c * y + tx, b * x + d * y + ty)


def mat_inv(m):
	a, b, c, d, tx, ty = m
	det = a * d - b * c
	if abs(det) < 1e-12:
		return None
	ia, ib, ic, id_ = d / det, -b / det, -c / det, a / det
	return (ia, ib, ic, id_, -(ia * tx + ic * ty), -(ib * tx + id_ * ty))


IDENTITY = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
CX_IDENTITY = ((256, 256, 256, 256), (0, 0, 0, 0))


def cx_mul(outer, inner):
	"""Aplica inner e depois outer."""
	(om, oa), (im, ia) = outer, inner
	mul = tuple(om[i] * im[i] // 256 for i in range(4))
	add = tuple(oa[i] + om[i] * ia[i] // 256 for i in range(4))
	return (mul, add)


def iter_tags(data: bytes, pos: int, end: int):
	p = pos
	while p < end:
		h = struct.unpack_from("<H", data, p)[0]
		p += 2
		code, ln = h >> 6, h & 0x3F
		if ln == 0x3F:
			ln = struct.unpack_from("<I", data, p)[0]
			p += 4
		yield code, p, ln
		p += ln
		if code == 0:
			break


class Place:
	__slots__ = ("depth", "move", "char", "matrix", "cx", "ratio", "name", "clip", "blend", "visible", "filters", "image")

	def __init__(self):
		self.depth = 0
		self.move = False
		self.char = None
		self.matrix = None
		self.cx = None
		self.ratio = None
		self.name = None
		self.clip = None
		self.blend = None
		self.visible = None
		self.filters = None
		self.image = False


def parse_place(code: int, data: bytes, p: int, ln: int) -> Place:
	r = Bits(data, p)
	pl = Place()
	if code == 4:  # PlaceObject
		pl.char = r.u16()
		pl.depth = r.u16()
		pl.matrix = r.matrix()
		if r.p < p + ln:
			pl.cx = r.cxform(False)
		return pl
	flags = r.u8()
	flags2 = r.u8() if code == 70 else 0
	pl.depth = r.u16()
	# PlaceObject3: o SSF2 põe bitmaps direto na linha do tempo (HasImage + CharacterId de um
	# DefineBitsLossless); o ClassName só existe com HasClassName
	if code == 70 and flags2 & 0x08:
		r.string()  # ClassName
	pl.image = bool(flags2 & 0x10)
	pl.move = bool(flags & 0x01)
	if flags & 0x02:
		pl.char = r.u16()
	if flags & 0x04:
		pl.matrix = r.matrix()
	if flags & 0x08:
		pl.cx = r.cxform(True)
	if flags & 0x10:
		pl.ratio = r.u16()
	if flags & 0x20:
		pl.name = r.string()
	if flags & 0x40:
		pl.clip = r.u16()
	if code == 70:
		if flags2 & 0x01:
			pl.filters = _skip_filters(r)
		if flags2 & 0x02:
			pl.blend = r.u8()
		if flags2 & 0x04:
			r.u8()  # BitmapCache
		if flags2 & 0x20:
			pl.visible = r.u8()
		if flags2 & 0x40:
			r.rgba()  # cor de fundo opaca
	return pl


def _skip_filters(r: Bits):
	n = r.u8()
	out = []
	# bytes depois do FilterID: DropShadow 23, Blur 9, Glow 15 (cor, blurX, blurY, força, flags),
	# Bevel 27, ColorMatrix 80
	sizes = {0: 23, 1: 9, 2: 15, 3: 27, 6: 80}
	for _ in range(n):
		fid = r.u8()
		if fid in sizes:
			start = r.p
			r.p += sizes[fid]
			out.append((fid, r.d[start:r.p]))
		elif fid in (4, 7):  # gradient glow / gradient bevel
			nc = r.u8()
			r.p += nc * 5 + 19
			out.append((fid, b""))
		elif fid == 5:  # convolution
			mx, my = r.u8(), r.u8()
			r.p += 8 + mx * my * 4 + 4 + 1
			out.append((fid, b""))
		else:
			raise ValueError("filtro desconhecido %d" % fid)
	return out


class Sprite:
	"""Linha do tempo de um MovieClip: lista de quadros, cada um com as operações daquele quadro."""

	def __init__(self, cid: int, frame_count: int):
		self.id = cid
		self.frame_count = frame_count
		self.frames = []  # lista de listas de ("place", Place) / ("remove", depth)
		self.labels = {}  # nome -> índice do quadro


def parse_timeline(data: bytes, p: int, end: int, cid: int, frame_count: int) -> Sprite:
	sp = Sprite(cid, frame_count)
	ops = []
	for code, tp, ln in iter_tags(data, p, end):
		if code in (4, 26, 70):
			ops.append(("place", parse_place(code, data, tp, ln)))
		elif code in (5, 28):
			r = Bits(data, tp)
			if code == 5:
				r.u16()
			ops.append(("remove", r.u16()))
		elif code == 43:
			r = Bits(data, tp)
			sp.labels[r.string()] = len(sp.frames)
		elif code == 1:
			sp.frames.append(ops)
			ops = []
	if ops:
		sp.frames.append(ops)
	return sp


# --- formas -------------------------------------------------------------------------------

def _fill_style(r: Bits, shape_ver: int):
	t = r.u8()
	if t == 0x00:
		return {"type": "solid", "color": r.rgba() if shape_ver >= 3 else r.rgb()}
	if t in (0x10, 0x12, 0x13):
		m = r.matrix()
		r.align()
		spread = r.ub(2)
		interp = r.ub(2)
		n = r.ub(4)
		stops = []
		for _ in range(n):
			ratio = r.u8()
			col = r.rgba() if shape_ver >= 3 else r.rgb()
			stops.append((ratio, col))
		focal = r.fixed8() if t == 0x13 else 0.0
		return {"type": "linear" if t == 0x10 else "radial", "matrix": m, "stops": stops, "spread": spread, "focal": focal}
	if t in (0x40, 0x41, 0x42, 0x43):
		bid = r.u16()
		m = r.matrix()
		return {"type": "bitmap", "bitmap": bid, "matrix": m, "repeat": t in (0x40, 0x42), "smooth": t in (0x40, 0x41)}
	raise ValueError("fill style 0x%02x" % t)


def _fill_styles(r: Bits, shape_ver: int):
	n = r.u8()
	if n == 0xFF and shape_ver >= 2:
		n = r.u16()
	return [_fill_style(r, shape_ver) for _ in range(n)]


def _line_styles(r: Bits, shape_ver: int):
	n = r.u8()
	if n == 0xFF:
		n = r.u16()
	out = []
	for _ in range(n):
		w = r.u16()
		if shape_ver == 4:
			r.align()
			r.ub(2)  # start cap
			join = r.ub(2)
			has_fill = r.ub(1)
			r.ub(1); r.ub(1); r.ub(1)
			r.ub(5)
			r.ub(1)
			r.ub(2)  # end cap
			if join == 2:
				r.u16()
			if has_fill:
				fs = _fill_style(r, shape_ver)
				col = fs.get("color", (0, 0, 0, 255)) if fs["type"] == "solid" else (fs["stops"][0][1] if "stops" in fs else (0, 0, 0, 255))
			else:
				col = r.rgba()
		else:
			col = r.rgba() if shape_ver >= 3 else r.rgb()
		out.append({"width": w, "color": col})
	return out


class Shape:
	def __init__(self, cid, bounds):
		self.id = cid
		self.bounds = bounds
		self.groups = []  # cada grupo: (fills, lines, edges); edge = (f0, f1, ln, pts)


def parse_shape(code: int, data: bytes, p: int, ln: int) -> Shape:
	ver = {2: 1, 22: 2, 32: 3, 83: 4}[code]
	r = Bits(data, p)
	cid = r.u16()
	bounds = r.rect()
	if ver == 4:
		r.rect()
		r.u8()
	sh = Shape(cid, bounds)
	fills = _fill_styles(r, ver)
	lines = _line_styles(r, ver)
	r.align()
	nfb = r.ub(4)
	nlb = r.ub(4)
	edges = []
	x = y = 0
	f0 = f1 = ls = 0
	path = None

	def flush():
		nonlocal path
		if path is not None and len(path[3]) > 1:
			edges.append(path)
		path = None

	while True:
		if r.ub(1) == 0:
			new_styles = r.ub(1)
			s_line = r.ub(1)
			s_f1 = r.ub(1)
			s_f0 = r.ub(1)
			s_move = r.ub(1)
			if not (new_styles or s_line or s_f1 or s_f0 or s_move):
				break
			flush()
			if s_move:
				n = r.ub(5)
				x = r.sb(n)
				y = r.sb(n)
			if s_f0:
				f0 = r.ub(nfb)
			if s_f1:
				f1 = r.ub(nfb)
			if s_line:
				ls = r.ub(nlb)
			if new_styles:
				sh.groups.append((fills, lines, edges))
				fills = _fill_styles(r, ver)
				lines = _line_styles(r, ver)
				r.align()
				nfb = r.ub(4)
				nlb = r.ub(4)
				edges = []
				f0 = f1 = ls = 0
		else:
			if path is None:
				path = (f0, f1, ls, [(x, y)])
			if r.ub(1):  # reta
				n = r.ub(4) + 2
				if r.ub(1):
					x += r.sb(n)
					y += r.sb(n)
				elif r.ub(1):
					y += r.sb(n)
				else:
					x += r.sb(n)
				path[3].append((x, y))
			else:  # curva quadrática
				n = r.ub(4) + 2
				cx = x + r.sb(n)
				cy = y + r.sb(n)
				ax = cx + r.sb(n)
				ay = cy + r.sb(n)
				px, py = x, y
				# subdivide em segmentos
				steps = max(2, min(16, int((abs(cx - px) + abs(cy - py) + abs(ax - cx) + abs(ay - cy)) / 40) + 2))
				for i in range(1, steps + 1):
					t = i / steps
					u = 1 - t
					path[3].append((u * u * px + 2 * u * t * cx + t * t * ax, u * u * py + 2 * u * t * cy + t * t * ay))
				x, y = ax, ay
	flush()
	sh.groups.append((fills, lines, edges))
	return sh


# --- bitmaps ------------------------------------------------------------------------------

def decode_lossless(code: int, data: bytes, p: int, ln: int):
	"""Devolve (id, largura, altura, bytes RGBA não pré-multiplicados)."""
	r = Bits(data, p)
	cid = r.u16()
	fmt = r.u8()
	w = r.u16()
	h = r.u16()
	alpha = code == 36
	if fmt == 3:
		ncol = r.u8() + 1
		raw = zlib.decompress(data[r.p:p + ln])
		csz = 4 if alpha else 3
		pal = raw[:ncol * csz]
		pix = raw[ncol * csz:]
		stride = (w + 3) & ~3
		out = bytearray(w * h * 4)
		colors = []
		for i in range(ncol):
			c = pal[i * csz:(i + 1) * csz]
			if alpha:
				colors.append(_unpremul(c[0], c[1], c[2], c[3]))
			else:
				colors.append((c[0], c[1], c[2], 255))
		cb = [bytes(c) for c in colors]
		o = 0
		for yy in range(h):
			row = pix[yy * stride:yy * stride + w]
			for v in row:
				out[o:o + 4] = cb[v] if v < ncol else b"\0\0\0\0"
				o += 4
		return cid, w, h, bytes(out)
	if fmt == 4:
		raw = zlib.decompress(data[r.p:p + ln])
		stride = ((w * 2) + 3) & ~3
		out = bytearray(w * h * 4)
		o = 0
		for yy in range(h):
			for xx in range(w):
				v = struct.unpack_from(">H", raw, yy * stride + xx * 2)[0]
				out[o:o + 4] = bytes((((v >> 10) & 31) * 255 // 31, ((v >> 5) & 31) * 255 // 31, (v & 31) * 255 // 31, 255))
				o += 4
		return cid, w, h, bytes(out)
	if fmt == 5:
		raw = zlib.decompress(data[r.p:p + ln])
		n = w * h
		out = bytearray(n * 4)
		# ARGB (pré-multiplicado no Lossless2) -> RGBA
		out[0::4] = raw[1::4]
		out[1::4] = raw[2::4]
		out[2::4] = raw[3::4]
		out[3::4] = raw[0::4] if alpha else b"\xff" * n
		if alpha:
			_unpremul_buf(out)
		return cid, w, h, bytes(out)
	raise ValueError("formato de bitmap %d" % fmt)


def _unpremul(r, g, b, a):
	if a == 0:
		return (0, 0, 0, 0)
	if a == 255:
		return (r, g, b, 255)
	return (min(255, r * 255 // a), min(255, g * 255 // a), min(255, b * 255 // a), a)


_UNPREMUL = None


def _unpremul_buf(buf: bytearray):
	global _UNPREMUL
	if _UNPREMUL is None:
		_UNPREMUL = [bytes(min(255, (c * 255 + a // 2) // a) if a else 0 for c in range(256)) for a in range(256)]
	alphas = buf[3::4]
	if alphas.count(255) + alphas.count(0) == len(alphas):
		# só alfa 0/255: zera o RGB dos transparentes e pronto
		for i in range(len(alphas)):
			if alphas[i] == 0:
				buf[i * 4:i * 4 + 3] = b"\0\0\0"
		return
	for i in range(len(alphas)):
		a = alphas[i]
		if a != 255:
			t = _UNPREMUL[a]
			j = i * 4
			buf[j] = t[buf[j]]
			buf[j + 1] = t[buf[j + 1]]
			buf[j + 2] = t[buf[j + 2]]


class SWF:
	def __init__(self, data: bytes):
		self.data = data
		r = Bits(data, 8)
		self.frame_rect = r.rect()
		self.frame_rate = r.fixed8() if False else struct.unpack_from("<H", data, r.p)[0] / 256.0
		r.p += 2
		self.frame_count = struct.unpack_from("<H", data, r.p)[0]
		r.p += 2
		self.body = r.p
		self.tags = {}  # id -> (code, pos, len)
		self.symbols = {}  # nome -> id
		self.names = {}  # id -> nome
		self.jpeg_tables = None
		self._shapes = {}
		self._sprites = {}
		self._bitmaps = {}
		for code, p, ln in iter_tags(data, self.body, len(data)):
			if code in (2, 22, 32, 83, 39, 20, 36, 21, 35, 90, 6, 14, 46, 84, 11, 33, 37, 10, 48, 75, 87):
				cid = struct.unpack_from("<H", data, p)[0]
				self.tags[cid] = (code, p, ln)
			elif code == 8:
				self.jpeg_tables = data[p:p + ln]
			elif code in (76, 56):
				r = Bits(data, p)
				for _ in range(r.u16()):
					cid = r.u16()
					name = r.string()
					self.symbols[name] = cid
					self.names[cid] = name

	def kind(self, cid):
		t = self.tags.get(cid)
		if t is None:
			return None
		c = t[0]
		if c in (2, 22, 32, 83):
			return "shape"
		if c == 39:
			return "sprite"
		if c in (20, 36, 21, 35, 90, 6):
			return "bitmap"
		if c == 14:
			return "sound"
		if c in (46, 84):
			return "morph"
		return "other"

	def shape(self, cid) -> Shape:
		if cid not in self._shapes:
			code, p, ln = self.tags[cid]
			self._shapes[cid] = parse_shape(code, self.data, p, ln)
		return self._shapes[cid]

	def sprite(self, cid) -> Sprite:
		if cid not in self._sprites:
			code, p, ln = self.tags[cid]
			r = Bits(self.data, p)
			r.u16()
			fc = r.u16()
			self._sprites[cid] = parse_timeline(self.data, r.p, p + ln, cid, fc)
		return self._sprites[cid]

	def bitmap(self, cid):
		"""(largura, altura, RGBA bytes)"""
		if cid not in self._bitmaps:
			code, p, ln = self.tags[cid]
			if code in (20, 36):
				_, w, h, px = decode_lossless(code, self.data, p, ln)
			else:
				w, h, px = self._decode_jpeg(code, p, ln)
			self._bitmaps[cid] = (w, h, px)
		return self._bitmaps[cid]

	def _decode_jpeg(self, code, p, ln):
		from PIL import Image
		d = self.data
		if code == 6:
			img_data = (self.jpeg_tables or b"")[:-2] + d[p + 2 + 2:p + ln] if self.jpeg_tables else d[p + 2:p + ln]
			alpha = None
		elif code == 21:
			img_data = d[p + 2:p + ln]
			alpha = None
		else:
			off = struct.unpack_from("<I", d, p + 2)[0]
			start = p + 6 + (2 if code == 90 else 0)
			img_data = d[start:start + off]
			alpha = d[start + off:p + ln]
		# alguns JPEGs do Flash têm marcadores FFD9 FFD8 extras no começo
		if img_data[:4] == b"\xff\xd9\xff\xd8":
			img_data = img_data[4:]
		im = Image.open(io.BytesIO(img_data)).convert("RGBA")
		w, h = im.size
		if alpha and img_data[:3] != b"\x89PN" and img_data[:3] != b"GIF":
			try:
				a = zlib.decompress(alpha)
				if len(a) >= w * h:
					im.putalpha(Image.frombytes("L", (w, h), a[:w * h]))
					# o JPEG com alfa do Flash é pré-multiplicado
					px = bytearray(im.tobytes())
					_unpremul_buf(px)
					return w, h, bytes(px)
			except zlib.error:
				pass
		return w, h, im.tobytes()

	def sound(self, cid):
		"""(formato, taxa, 16 bits?, estéreo?, amostras, dados)"""
		code, p, ln = self.tags[cid]
		d = self.data
		flags = d[p + 2]
		fmt = flags >> 4
		rate = [5512, 11025, 22050, 44100][(flags >> 2) & 3]
		is16 = bool(flags & 2)
		stereo = bool(flags & 1)
		samples = struct.unpack_from("<I", d, p + 3)[0]
		return fmt, rate, is16, stereo, samples, d[p + 7:p + ln]
