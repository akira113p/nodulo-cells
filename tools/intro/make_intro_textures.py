#!/usr/bin/env python3
"""Texturas procedurais do quarto da abertura (cena do estagiário chegando em casa à noite).

Tudo é gerado aqui com o PIL (sem fotos de terceiros): reboco creme, assoalho escuro, madeira
de mogno, porta pintada, papel de parede do corredor, cobertor xadrez, vidro fosco, a cidade
à noite vista da janela e o tecido da mochila. Os mapas de normal saem do relevo.

Uso: python3 tools/intro/make_intro_textures.py
Saída: assets/textures/intro/*.png
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "intro"


def noise(size, sigma=64, blur=0.0, seed=0):
	random.seed(seed)
	im = Image.effect_noise(size, sigma)
	if blur > 0:
		im = im.filter(ImageFilter.GaussianBlur(blur))
	return im


def octaves(size, layers, seed=0):
	"""Ruído em várias escalas: [(desfoque, peso)], normalizado para 0..255."""
	acc = None
	total = 0.0
	for i, (blur, w) in enumerate(layers):
		n = noise((size[0] + 64, size[1] + 64), 80, blur, seed + i * 17).crop((32, 32, size[0] + 32, size[1] + 32))
		n = autocontrast(n)
		if acc is None:
			acc = n.point(lambda v, w=w: v * w)
		else:
			acc = ImageChops.add(acc, n.point(lambda v, w=w: v * w))
		total += w
	return acc.point(lambda v: min(255, int(v / total)))


def autocontrast(im):
	lo, hi = im.getextrema()
	if hi <= lo:
		return im
	return im.point(lambda v: int((v - lo) * 255 / (hi - lo)))


def tint(gray, dark, light):
	"""Mapeia o cinza para um degradê entre duas cores."""
	r = gray.point(lambda v: int(dark[0] + (light[0] - dark[0]) * v / 255))
	g = gray.point(lambda v: int(dark[1] + (light[1] - dark[1]) * v / 255))
	b = gray.point(lambda v: int(dark[2] + (light[2] - dark[2]) * v / 255))
	return Image.merge("RGB", (r, g, b))


def normal_from_height(h, strength=2.0):
	"""Mapa de normal (OpenGL, +Y para cima) a partir do relevo em tons de cinza."""
	w, hh = h.size
	px = h.load()
	out = Image.new("RGB", (w, hh))
	op = out.load()
	for y in range(hh):
		ym = (y - 1) % hh
		yp = (y + 1) % hh
		for x in range(w):
			dx = (px[(x + 1) % w, y] - px[(x - 1) % w, y]) / 255.0 * strength
			dy = (px[x, yp] - px[x, ym]) / 255.0 * strength
			nx, ny, nz = -dx, dy, 1.0
			ln = math.sqrt(nx * nx + ny * ny + nz * nz)
			op[x, y] = (int((nx / ln * 0.5 + 0.5) * 255), int((ny / ln * 0.5 + 0.5) * 255), int((nz / ln * 0.5 + 0.5) * 255))
	return out


def tileable(im, border=48):
	"""Faz a imagem emendar nas bordas (mistura com a própria cópia deslocada)."""
	w, h = im.size
	shifted = ImageChops.offset(im, w // 2, h // 2)
	mask = Image.new("L", (w, h), 0)
	d = ImageDraw.Draw(mask)
	for i in range(border):
		v = int(255 * (1 - i / border))
		d.rectangle([i, i, w - 1 - i, h - 1 - i], outline=v)
	return Image.composite(shifted, im, mask)


def plaster():
	size = (512, 512)
	h = tileable(octaves(size, [(18, 0.5), (6, 0.3), (1.2, 0.2)], seed=3))
	col = tint(h, (214, 200, 172), (242, 233, 212))
	col.save(OUT / "parede.png")
	normal_from_height(h.filter(ImageFilter.GaussianBlur(1.0)), 1.6).save(OUT / "parede_n.png")


def floor_planks():
	w, h = 1024, 512
	img = Image.new("RGB", (w, h))
	height = Image.new("L", (w, h), 128)
	rnd = random.Random(7)
	planks = 6
	ph = h // planks
	grain = octaves((w * 2, ph), [(0.6, 0.6), (3.0, 0.4)], seed=11).resize((w, ph))
	for i in range(planks):
		shade = rnd.uniform(0.8, 1.15)
		g = grain.copy()
		# veios esticados no sentido da tábua
		streak = noise((w // 8, ph), 90, 0.8, seed=30 + i).resize((w, ph), Image.BILINEAR)
		g = ImageChops.blend(g, autocontrast(streak), 0.55)
		base = tint(g, (int(34 * shade), int(20 * shade), int(12 * shade)), (int(92 * shade), int(58 * shade), int(36 * shade)))
		img.paste(base, (0, i * ph))
		height.paste(g.point(lambda v: 110 + v // 6), (0, i * ph))
		d = ImageDraw.Draw(img)
		dh = ImageDraw.Draw(height)
		d.line([(0, i * ph), (w, i * ph)], fill=(14, 8, 5), width=2)
		dh.line([(0, i * ph), (w, i * ph)], fill=40, width=3)
		# emenda de topo da tábua
		for cut in (rnd.randint(80, 480), rnd.randint(560, 960)):
			d.line([(cut, i * ph), (cut, (i + 1) * ph)], fill=(18, 10, 6), width=2)
			dh.line([(cut, i * ph), (cut, (i + 1) * ph)], fill=50, width=3)
	img.save(OUT / "piso.png")
	normal_from_height(height.resize((512, 256)), 2.2).resize((w, h)).save(OUT / "piso_n.png")


def mahogany():
	w, h = 512, 512
	streak = noise((48, h), 90, 0.7, seed=41).resize((w, h), Image.BICUBIC)
	fine = noise((w, h), 50, 0.5, seed=42)
	g = ImageChops.blend(autocontrast(streak), fine, 0.25)
	# anéis ondulados
	px = g.load()
	out = Image.new("L", (w, h))
	op = out.load()
	for y in range(h):
		for x in range(w):
			wave = math.sin((x * 0.045) + math.sin(y * 0.02) * 2.0) * 22
			op[x, y] = max(0, min(255, int(px[x, y] + wave)))
	tint(out, (38, 14, 8), (104, 44, 24)).save(OUT / "madeira.png")
	normal_from_height(out.filter(ImageFilter.GaussianBlur(1.5)), 0.8).save(OUT / "madeira_n.png")


def door_paint():
	w, h = 512, 1024
	brush = noise((w, 64), 70, 0.8, seed=51).resize((w, h), Image.BICUBIC)
	blot = octaves((w, h), [(20, 0.6), (4, 0.4)], seed=52)
	g = ImageChops.blend(autocontrast(brush), blot, 0.4)
	tint(g, (205, 192, 162), (236, 226, 202)).save(OUT / "porta.png")
	normal_from_height(g.resize((256, 512)).filter(ImageFilter.GaussianBlur(1.2)), 0.9).resize((w, h)).save(OUT / "porta_n.png")


def hallway_paper():
	w, h = 256, 512
	img = Image.new("RGB", (w, h), (118, 116, 92))
	d = ImageDraw.Draw(img)
	for x in range(0, w, 32):
		d.rectangle([x, 0, x + 13, h], fill=(128, 126, 100))
		d.line([(x + 16, 0), (x + 16, h)], fill=(104, 100, 78), width=1)
	# pequenos medalhões
	for y in range(24, h, 64):
		for x in range(16, w, 64):
			d.ellipse([x - 6, y - 9, x + 6, y + 9], outline=(140, 134, 104), width=2)
	grain = noise((w, h), 40, 0.6, seed=61).convert("RGB")
	ImageChops.blend(img, ImageChops.multiply(img, grain.point(lambda v: 180 + v // 3)), 0.6).save(OUT / "corredor.png")


def tartan():
	"""Cobertor xadrez cinza, grafite, branco e um fio azul-marinho, com trama em sarja."""
	s = 512
	stripes = [((58, 58, 62), 64), ((150, 150, 152), 40), ((34, 36, 44), 24), ((220, 218, 210), 10),
		((34, 36, 44), 24), ((150, 150, 152), 40), ((40, 52, 86), 12), ((90, 90, 96), 42)]
	seq = []
	for col, n in stripes:
		seq += [col] * n
	period = len(seq)
	img = Image.new("RGB", (s, s))
	px = img.load()
	for y in range(s):
		cy = seq[(y * period // s * 2) % period]
		for x in range(s):
			cx = seq[(x * period // s * 2) % period]
			# sarja: o fio da trama e o do urdume se alternam na diagonal
			twill = ((x + y) // 2) % 2
			a, b = (cx, cy) if twill else (cy, cx)
			px[x, y] = (int(a[0] * 0.62 + b[0] * 0.38), int(a[1] * 0.62 + b[1] * 0.38), int(a[2] * 0.62 + b[2] * 0.38))
	fuzz = noise((s, s), 30, 0.7, seed=71).point(lambda v: 205 + v // 5).convert("RGB")
	img = ImageChops.multiply(img, fuzz)
	img.save(OUT / "xadrez.png")
	h = Image.new("L", (s, s))
	hp = h.load()
	for y in range(s):
		for x in range(s):
			hp[x, y] = 150 if ((x + y) // 2) % 2 else 100
	normal_from_height(h.filter(ImageFilter.GaussianBlur(0.6)), 0.8).save(OUT / "xadrez_n.png")


def frosted():
	s = 256
	n = octaves((s, s), [(4, 0.5), (1.0, 0.3), (0.5, 0.2)], seed=81)
	n.point(lambda v: 150 + v * 105 // 255).save(OUT / "vidro_fosco.png")


def city():
	w, h = 512, 512
	img = Image.new("RGB", (w, h))
	d = ImageDraw.Draw(img)
	for y in range(h):
		k = y / h
		d.line([(0, y), (w, y)], fill=(int(10 + 30 * k), int(14 + 26 * k), int(34 + 30 * k)))
	rnd = random.Random(91)
	# prédios
	x = 0
	while x < w:
		bw = rnd.randint(40, 110)
		top = rnd.randint(120, 330)
		d.rectangle([x, top, x + bw, h], fill=(rnd.randint(8, 16), rnd.randint(10, 18), rnd.randint(18, 28)))
		for wy in range(top + 10, h - 10, 14):
			for wx in range(x + 6, x + bw - 6, 11):
				if rnd.random() < 0.28:
					c = rnd.choice([(255, 214, 140), (255, 236, 190), (180, 210, 255), (255, 190, 110)])
					f = rnd.uniform(0.35, 1.0)
					d.rectangle([wx, wy, wx + 5, wy + 6], fill=(int(c[0] * f), int(c[1] * f), int(c[2] * f)))
		x += bw + rnd.randint(2, 10)
	glow = img.filter(ImageFilter.GaussianBlur(6))
	img = ImageChops.add(img, glow.point(lambda v: v // 2))
	# desfoque leve: está atrás de um vidro e fora de foco
	img.filter(ImageFilter.GaussianBlur(1.6)).save(OUT / "cidade.png")


def fabric():
	s = 256
	img = Image.new("L", (s, s), 120)
	d = ImageDraw.Draw(img)
	for i in range(0, s, 16):
		d.line([(i, 0), (i, s)], fill=150, width=1)
		d.line([(0, i), (s, i)], fill=150, width=1)
	img = ImageChops.blend(img, noise((s, s), 40, 0.6, seed=101), 0.35)
	tint(img, (52, 56, 62), (96, 100, 108)).save(OUT / "mochila.png")
	normal_from_height(img.filter(ImageFilter.GaussianBlur(0.8)), 1.2).save(OUT / "mochila_n.png")


def main():
	OUT.mkdir(parents=True, exist_ok=True)
	for fn in (plaster, floor_planks, mahogany, door_paint, hallway_paper, tartan, frosted, city, fabric):
		fn()
		print("ok", fn.__name__)


if __name__ == "__main__":
	main()
