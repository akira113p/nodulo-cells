"""Roupa de escritório para os NPCs do SSF2 (funcionários da Nódulo).

Uso: python3 tools/ssf2/office_outfits.py [SSF2BetaLinux.v1.4.0.1.tar]

Cada funcionário veste um figurino alternativo oficial do próprio SSF2 que parece uniforme de
escritório (o mesmo sistema de troca de paleta do jogo: Misc.getCostumeData, ver
extract_ssf2.py) e ganha, desenhados por nós pixel a pixel, colarinho branco, gravata e o crachá
da Nódulo no cordão. O ponto do pescoço é marcado no 1º quadro parado e seguido quadro a quadro
(casamento de padrão na própria arte), então a gravata acompanha até as provocações. Só pinta
em cima do corpo (pixels opacos): nada fica flutuando no ar.

Gera assets/sprites/ssf2/<id>/npc_idle.png e npc_talk.png (as skins do jogador continuam com o
figurino original) e anota o figurino e o rastreio em ssf2_extracao.json.
"""

from __future__ import annotations

import json
import sys
import tarfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import extract_ssf2 as X  # noqa: E402
import swf as S  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = X.ROOT

# figurino (índice na lista do SSF2), pescoço no 1º quadro parado (x, y no quadro do NPC),
# comprimento da gravata, cores e lado do crachá
OFFICE = {
	"link": {"look": 5, "neck": (35, 17), "tie": 9, "tie_col": (196, 32, 40), "badge": 1},
	"zelda": {"look": 8, "neck": (20, 13), "tie": 0, "tie_col": (205, 40, 52), "badge": 1, "bow": True},
	"ganondorf": {"look": 4, "neck": (56, 44), "tie": 15, "tie_col": (170, 22, 36), "badge": 1, "pin": True},
	"meta_knight": {"look": 10, "neck": (17, 16), "tie": 4, "tie_col": (200, 30, 40), "badge": 0},
	"pit": {"look": 11, "neck": (36, 41), "tie": 9, "tie_col": (205, 160, 40), "badge": 1},
	"gameandwatch": {"look": 3, "neck": (22, 17), "tie": 10, "tie_col": (240, 240, 240), "badge": 1, "no_collar": True},
	"pacman": {"look": 3, "neck": (36, 27), "tie": 7, "tie_col": (32, 52, 120), "badge": 1},
	# o Rayman se desmonta na provocação (o tronco voa sozinho): o pescoço vem do próprio
	# moletom, achado pelas cores-chave dele (roxo no figurino original), não do rastreio
	"rayman": {"look": 9, "neck": (46, 38), "tie": 8, "tie_col": (200, 30, 40), "badge": 1, "torso_hue": (250.0, 320.0),
		"badge_at": (2, 3)},
}
MARK = 0xFFFF00FF
COLLAR = (236, 238, 242)
BADGE_CARD = (246, 246, 240)
BADGE_BAND = (40, 110, 210)
LANYARD = (30, 80, 170)


def _alpha(px, w, h, x, y):
	if 0 <= x < w and 0 <= y < h:
		return px[y * w + x][3]
	return 0


def _cost(px, w, h, cx, cy, tmpl, r):
	"""Diferença entre o recorte em (cx, cy) e o padrão (RGBA, alfa pesa como cor)."""
	c = 0
	k = 0
	for dy in range(-r, r + 1):
		y = cy + dy
		for dx in range(-r, r + 1):
			x = cx + dx
			t = tmpl[k]
			k += 1
			p = px[y * w + x] if (0 <= x < w and 0 <= y < h) else (0, 0, 0, 0)
			if t[3] < 128 and p[3] < 128:
				continue
			if (t[3] < 128) != (p[3] < 128):
				c += 3 * 255 * 255
				continue
			c += (t[0] - p[0]) ** 2 + (t[1] - p[1]) ** 2 + (t[2] - p[2]) ** 2
	return c


def _patch(px, w, h, cx, cy, r):
	out = []
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			x = cx + dx
			y = cy + dy
			out.append(px[y * w + x] if (0 <= x < w and 0 <= y < h) else (0, 0, 0, 0))
	return out


def track(frames, start, first_tmpl=None, radius=5, search=7, first_search=12):
	"""Segue o pescoço quadro a quadro (padrão do quadro anterior + o do 1º quadro)."""
	w, h = frames[0].size
	datas = [list(f.getdata()) for f in frames]
	tmpl0 = first_tmpl
	pts = []
	prev = start
	prev_tmpl = tmpl0
	for i, px in enumerate(datas):
		if tmpl0 is None:
			tmpl0 = _patch(px, w, h, start[0], start[1], radius)
			prev_tmpl = tmpl0
			pts.append(start)
			continue
		s = first_search if i == 0 else search
		best = None
		for dy in range(-s, s + 1):
			for dx in range(-s, s + 1):
				cx = prev[0] + dx
				cy = prev[1] + dy
				cost = _cost(px, w, h, cx, cy, prev_tmpl, radius) + 0.35 * _cost(px, w, h, cx, cy, tmpl0, radius) \
					+ 900 * (dx * dx + dy * dy)
				if best is None or cost < best[0]:
					best = (cost, cx, cy)
		prev = (best[1], best[2])
		pts.append(prev)
		prev_tmpl = _patch(px, w, h, prev[0], prev[1], radius)
	return pts, tmpl0


def torso_keys(looks, hue_range):
	"""Cores-chave cujo tom no figurino original cai em hue_range (graus): as do tronco."""
	import colorsys
	base = next(l for l in looks if l.get("base"))["paletteSwap"]
	keys = []
	for i, rep in enumerate(base["replacements"]):
		r, g, b = ((rep >> 16) & 255) / 255.0, ((rep >> 8) & 255) / 255.0, (rep & 255) / 255.0
		h, sat, v = colorsys.rgb_to_hsv(r, g, b)
		if hue_range[0] <= h * 360.0 <= hue_range[1] and sat > 0.2 and v > 0.12:
			keys.append(i)
	return keys


def necks_from_mask(masks, offset):
	"""Pescoço = meio do topo do tronco marcado, mais o ajuste do 1º quadro."""
	pts = []
	last = None
	for m in masks:
		w, h = m.size
		px = m.load()
		rows = [y for y in range(h) if any(px[x, y][3] > 0 and px[x, y][0] > 230 and px[x, y][1] < 40 and px[x, y][2] > 230 for x in range(w))]
		if not rows:
			pts.append(last if last is not None else (0, 0))
			continue
		top = rows[0]
		xs = [x for y in range(top, min(top + 3, h)) for x in range(w) if px[x, y][3] > 0 and px[x, y][0] > 230 and px[x, y][1] < 40 and px[x, y][2] > 230]
		last = (int(round(sum(xs) / len(xs))) + offset[0], top + offset[1])
		pts.append(last)
	return pts


def _put(img, x, y, col):
	w, h = img.size
	if 0 <= x < w and 0 <= y < h and img.getpixel((x, y))[3] >= 200:
		img.putpixel((x, y), col + (255,))


def _shade(col, k):
	return tuple(max(0, min(255, int(c * k))) for c in col)


def dress(img, neck, spec):
	"""Colarinho, gravata (ou laço), crachá no cordão: pixel art em cima do corpo."""
	x, y = neck
	tie = spec["tie_col"]
	if not spec.get("no_collar"):
		# pontas do colarinho branco da camisa
		for cx, cy in ((x - 2, y), (x + 1, y), (x - 2, y + 1), (x + 1, y + 1)):
			_put(img, cx, cy, COLLAR if cy == y else _shade(COLLAR, 0.82))
	if spec.get("bow"):
		# laço no pescoço (a Product Owner)
		for cx, cy in ((x - 2, y + 1), (x - 1, y + 1), (x, y + 1), (x + 1, y + 1), (x - 2, y + 2), (x + 1, y + 2)):
			_put(img, cx, cy, tie if cx in (x - 1, x) else _shade(tie, 0.78))
		_put(img, x - 1, y + 2, _shade(tie, 0.6))
		_put(img, x, y + 2, _shade(tie, 0.6))
	n = spec["tie"]
	if n > 0:
		# nó e a gravata descendo, com sombra de um lado e a ponta
		_put(img, x - 1, y + 1, _shade(tie, 0.72))
		_put(img, x, y + 1, _shade(tie, 0.72))
		for k in range(2, n):
			_put(img, x - 1, y + k, tie)
			_put(img, x, y + k, _shade(tie, 0.7))
			if n >= 12 and k >= n // 2:
				_put(img, x + 1, y + k, _shade(tie, 0.55))
		_put(img, x - 1 if n < 12 else x, y + n, _shade(tie, 0.8))
		if spec.get("pin"):
			# prendedor dourado do CEO
			_put(img, x - 1, y + n // 2, (232, 196, 80))
			_put(img, x, y + n // 2, (180, 140, 50))
	if spec.get("badge", 1):
		# crachá da Nódulo pendurado no cordão, do lado do peito
		bx = x + 3
		by = y + max(4, min(n, 10) // 2 + 2)
		if "badge_at" in spec:
			# tronco pequeno (o do Rayman voa sozinho): crachá colado na gravata
			bx = x + spec["badge_at"][0]
			by = y + spec["badge_at"][1]
		for k in range(1, 4):
			_put(img, x + 1 + k // 2, y + k, LANYARD)
		for dy in range(4):
			for dx in range(3):
				col = BADGE_BAND if dy == 0 else BADGE_CARD
				if dy == 2 and dx == 0:
					col = (120, 126, 140)
				_put(img, bx + dx, by + dy, col)


def build(tar_path: Path) -> None:
	manifest_path = ROOT / "assets" / "sprites" / "ssf2" / "manifest.json"
	manifest = json.loads(manifest_path.read_text())
	resumo_path = ROOT / "assets" / "sprites" / "ssf2" / "ssf2_extracao.json"
	resumo = json.loads(resumo_path.read_text())
	with tarfile.open(tar_path) as tar:
		eng = X.engine_manifest(tar)
		_, costumes = X.costume_data(tar, eng)
		for ch in X.CHARS:
			cid = ch["id"]
			spec = OFFICE[cid]
			w = S.SWF(S.ssf_to_swf(X.read_member(tar, "./data/data/%s.ssf" % ch["dat"])))
			main_id = w.symbols[ch["sym"]]
			st = X.stance_of(w, main_id, "stand")
			base_scale = (st.matrix[0] ** 2 + st.matrix[1] ** 2) ** 0.5
			looks = costumes[ch["costume"]]
			palette = looks[spec["look"]]["paletteSwap"]
			idle, _, _ = X.render_anim(w, main_id, ch["anims"]["idle"], palette, base_scale)
			talk = []
			if ch["talk"]:
				talk, _, _ = X.render_anim(w, main_id, ch["talk"], palette, base_scale)
			# mesmo quadro do extract_ssf2 (simétrico em volta dos pés)
			allb = X.union_bbox(idle + talk)
			half = max(X.ORIGIN[0] - allb[0], allb[2] - X.ORIGIN[0])
			box = (X.ORIGIN[0] - half, allb[1], X.ORIGIN[0] + half, max(allb[3], X.ORIGIN[1]))
			entry = manifest["anims"]["npc_ssf2_%s" % cid]
			if [box[2] - box[0], box[3] - box[1]] != [entry["w"], entry["h"]]:
				raise SystemExit("%s: quadro do NPC mudou (%s) — rode extract_ssf2.py antes" % (cid, box))
			info = {"figurino": spec["look"], "pescoco": list(spec["neck"]), "cracha": bool(spec.get("badge", 1)),
				"gravata": "laço" if spec.get("bow") else ("gravata" if spec["tie"] > 0 else "")}
			tmpl = None
			seg = None
			if "torso_hue" in spec:
				keys = torso_keys(looks, spec["torso_hue"])
				seg = {"colors": list(palette["colors"]), "replacements": list(palette["replacements"])}
				for i in keys:
					seg["replacements"][i] = MARK
				info["cores_do_tronco"] = len(keys)
			offset = None
			for kind, frames in (("idle", idle), ("talk", talk)):
				if not frames:
					continue
				crops = [f.crop(box) for f in frames]
				if seg is not None:
					spec_anim = ch["anims"]["idle"] if kind == "idle" else ch["talk"]
					marked, _, _ = X.render_anim(w, main_id, spec_anim, seg, base_scale)
					masks = [f.crop(box) for f in marked]
					if offset is None:
						raw = necks_from_mask(masks[:1], (0, 0))[0]
						offset = (spec["neck"][0] - raw[0], spec["neck"][1] - raw[1])
					pts = necks_from_mask(masks, offset)
				else:
					pts, tmpl = track(crops, spec["neck"], tmpl)
				for img, p in zip(crops, pts):
					dress(img, p, spec)
				strip = Image.new("RGBA", (crops[0].size[0] * len(crops), crops[0].size[1]))
				for i, img in enumerate(crops):
					strip.paste(img, (i * crops[0].size[0], 0))
				strip.save(ROOT / "assets" / "sprites" / "ssf2" / cid / ("npc_%s.png" % kind), optimize=True)
				xs = [p[0] for p in pts]
				ys = [p[1] for p in pts]
				info["rastreio_" + kind] = {"quadros": len(pts), "x": [min(xs), max(xs)], "y": [min(ys), max(ys)]}
				print("%-13s %-5s %2d quadros  pescoço x %d..%d  y %d..%d" % (cid, kind, len(pts), min(xs), max(xs), min(ys), max(ys)))
			resumo["personagens"][cid]["escritorio"] = info
	resumo["escritorio"] = {"metodo": "figurino alternativo do SSF2 + colarinho, gravata e crachá desenhados, seguindo o pescoço quadro a quadro",
		"ferramenta": "tools/ssf2/office_outfits.py"}
	resumo_path.write_text(json.dumps(resumo, indent=1, ensure_ascii=False) + "\n")


if __name__ == "__main__":
	build(Path(sys.argv[1]) if len(sys.argv) > 1 else X.TAR_DEFAULT)
