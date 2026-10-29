#!/usr/bin/env python3
"""O estagiário nas lutas do SSF2 (docs/superpowers/specs/2026-10-29-lutas-ssf2-andares-3-4-design.md).

Só a skin `estagiario` (roupa social): toda animação sai do atlas `beheadedTerraria` do Dead Cells pelo
mesmo caminho de tools/build_intern_skin.py (mesma recoloração, mesma cabeça, mesmo nó da gravata),
em quadros 150×150 com os pés em (75, 76). Golpes comuns: socos, chutes, investidas.

Os números são os do Mario do SSF2 (DAT357: getOwnStats, getAttackStats e getProjectileStats lidos por
avm2.py, gravados em estagiario/mario_fonte.json): cada golpe copia o registro do golpe do Mario que faz
a mesma coisa (MAPA), e a caneca do arremesso usa a bola de fogo dele. A escala vem da altura do Mario.

As caixas são medidas dos próprios quadros: o corpo (pixels opacos) vira duas caixas de dano; a caixa de
acerto é a parte além do núcleo do corpo (o `stand`) na direção do golpe, nos quadros em que essa
extensão chega a 60% da máxima. A "mão" (com que o SSF2 agarra a borda) é a caixa "hand" do Mario no
mesmo rótulo, quadro a quadro na mesma proporção do tempo.

Prova de que não entra arma, escudo nem outra roupa: estagiario/indices.json conta, por rótulo, os
pixels com índice de material fora dos usados pelas tiras idle/walk/run da skin (tem que dar 0).

    python3 tools/ssf2/luta_estagiario.py
"""
import hashlib
import json
import sys
import tarfile
from pathlib import Path

from PIL import Image, ImageDraw

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI))
sys.path.insert(0, str(AQUI.parent))
import avm2 as A  # noqa: E402
import build_intern_skin as B  # noqa: E402
import extract_ssf2 as X  # noqa: E402
import luta_lutadores as LL  # noqa: E402
import rea_ssf2 as RS  # noqa: E402
import swf as S  # noqa: E402

ROOT = X.ROOT
LUTA = ROOT / "assets/rea/ssf2/luta"
PASTA = LUTA / "estagiario"
EVIDENCIA = ROOT / "docs/ssf2/evidencia/estagiario_golpes.png"
ORIGEM = (75, 76)
QUADRO = 150
MAX_LARGURA = 4096
MARIO_DAT = "DAT357"
BASE_SKIN = ("idle", "walk", "run")

# rótulo -> (partes do atlas [(prefixo, início, fim)], fps, laço, direção do golpe, espelhar)
MAPA = {
	"stand": ([("idleFight", 0, None)], 12, True, None, False),
	"walk": ([("walk", 0, None)], 24, True, None, False),
	"run": ([("run", 0, None)], 26, True, None, False),
	"skid": ([("endDashRun", 0, None)], 20, False, None, False),
	"jump": ([("jumpUp", 0, None)], 15, False, None, False),
	"jump_midair": ([("richterMode_backflip", 0, None)], 30, False, None, False),
	"fall": ([("jumpDown", 0, None)], 14, True, None, False),
	"land": ([("land", 0, None)], 14, False, None, False),
	"heavyland": ([("endDashCrouch", 0, None)], 20, False, None, False),
	"crouch": ([("crouchIdle", 0, None)], 12, True, None, False),
	"defend": ([("idleFight", 0, None)], 12, True, None, False),
	"helpless": ([("jumpDown", 0, None)], 14, True, None, False),
	"edgelean": ([("idleEdge", 0, None)], 18, True, None, False),
	"a": ([("atkPunchA", 0, None)], 30, False, "frente", False),
	"a2": ([("atkPunchB", 0, None)], 30, False, "frente", False),
	"a3": ([("atkPunchC", 0, None)], 30, False, "frente", False),
	"a_forward_tilt": ([("comboKickB", 0, None)], 30, False, "frente", False),
	"a_up_tilt": ([("kick02B", 0, None)], 30, False, "cima", False),
	"crouch_attack": ([("kick02C", 3, 9)], 30, False, "frente", False),
	"a_forward": ([("richterMode_tackle_start", 0, None), ("richterMode_tackle_loop", 0, None),
		("richterMode_tackle_end", 0, None)], 30, False, "frente", False),
	"a_forwardsmash": ([("kickChest", 0, None)], 30, False, "frente", False),
	"a_up": ([("richterMode_upercut_start", 0, None), ("richterMode_upercut_loop", 0, None),
		("richterMode_upercut_end", 0, None)], 30, False, "cima", False),
	"a_down": ([("kick02C", 0, None)], 30, False, "todos", False),
	"a_air": ([("kick", 0, None)], 30, False, "frente", False),
	"a_air_forward": ([("comboKickA", 0, None)], 30, False, "frente", False),
	"a_air_backward": ([("comboKickA", 0, None)], 30, False, "tras", True),
	"a_air_up": ([("kick02B", 0, None)], 30, False, "cima", False),
	"a_air_down": ([("lethalSlam", 0, 5)], 30, False, "baixo", False),
	"b": ([("throw", 0, None)], 30, False, None, False),
	"b_forward": ([("comboKickC", 0, None)], 30, False, "frente", False),
	"b_up": ([("dragonPunchLoad", 0, None), ("dragonPunchLoop", 0, None)], 30, False, "cima", False),
	"b_down": ([("lethalSlam", 0, None)], 30, False, "baixo", False),
	"grab": ([("atkPunchB", 0, 6)], 30, False, "frente", False),
	"grab_hold": ([("Choke", 0, None)], 24, True, None, False),
	"pummel": ([("atkPunchB", 0, None)], 30, False, None, False),
	"throw_forward": ([("kickChest", 0, None)], 30, False, None, False),
	"throw_back": ([("comboKickA", 0, None)], 30, False, None, True),
	"throw_up": ([("richterMode_upercut_start", 0, None), ("richterMode_upercut_loop", 0, None),
		("richterMode_upercut_end", 0, None)], 30, False, None, False),
	"throw_down": ([("lethalSlam", 0, None)], 30, False, None, False),
	"dodgeroll": ([("rollStart", 0, None), ("rolling", 0, None), ("rollEnd", 0, None)], 35, False, None, False),
	"sidestep": ([("volte", 0, None)], 30, False, None, False),
	"airdodge": ([("rolling", 0, None)], 35, False, None, False),
	"hurt": ([("stun", 0, 6)], 30, False, None, False),
	"flying": ([("fear", 0, None)], 20, True, None, False),
	"falling": ([("jumpDown", 0, None)], 14, True, None, False),
	"crash": ([("lethalSlam", 9, None)], 20, False, None, False),
	"getup": ([("rise", 0, None)], 24, False, None, False),
	"getup_attack": ([("kick02C", 0, None)], 30, False, "todos", False),
	"dizzy": ([("stunIdle", 0, None)], 12, True, None, False),
	"hang": ([("wallIdle", 0, None)], 18, True, None, False),
	"climbup": ([("endClimb", 0, None)], 20, False, None, False),
	"rollup": ([("rolling", 0, None)], 35, False, None, False),
	"ledge_attack": ([("kick02A", 0, None)], 30, False, "frente", False),
	"taunt": ([("mockery", 0, None)], 24, False, None, False),
	"win": ([("ohYes", 0, None)], 24, False, None, False),
	"lose": ([("no", 0, None)], 24, False, None, False),
	"entrance": ([("jumpDown", 0, None), ("land", 0, None)], 14, False, None, False),
	"revival": ([("idleFight", 0, None)], 12, True, None, False),
	"starko": ([("fear", 0, None)], 20, True, None, False),
	"screenko": ([("fear", 0, None)], 20, True, None, False),
}

# golpe do estagiário -> golpe do Mario que faz a mesma coisa (ataque, caixa)
GOLPES = {
	"a": ("a", "attackBox"), "a2": ("a", "attackBox2"), "a3": ("a", "attackBox2"),
	"a_forward_tilt": ("a_forward_tilt", "attackBox"), "a_up_tilt": ("a_up_tilt", "attackBox"),
	"crouch_attack": ("crouch_attack", "attackBox"), "a_forward": ("a_forward", "attackBox"),
	"a_forwardsmash": ("a_forwardsmash", "attackBox"), "a_up": ("a_up", "attackBox"), "a_down": ("a_down", "attackBox"),
	"a_air": ("a_air", "attackBox"), "a_air_forward": ("a_air_forward", "attackBox2"),
	"a_air_backward": ("a_air_backward", "attackBox"), "a_air_up": ("a_air_up", "attackBox"),
	"a_air_down": ("a_air_forward", "attackBox"),  # soco cravado (300°): o mergulho do estagiário
	"b_forward": ("a_forward", "attackBox"),  # chute voador: o golpe que avança do Mario (a capa dele reflete)
	"b_up": ("b_up", "attackBox"), "b_down": ("b_down", "attackBox2"),
	"throw_forward": ("throw_forward", "attackBox"), "throw_back": ("throw_back", "attackBox"),
	"throw_up": ("throw_up", "attackBox"), "throw_down": ("throw_down", "attackBox"),
	"ledge_attack": ("ledge_attack", "attackBox"), "getup_attack": ("getup_attack", "attackBox"),
}
GOLPES_AR = {"b_forward": "b_forward_air", "b_up": "b_up_air", "b_down": "b_down_air"}


def mario_swf(tar) -> S.SWF:
	return S.SWF(S.ssf_to_swf(X.read_member(tar, "./data/data/%s.ssf" % MARIO_DAT)))


def mario(w: S.SWF) -> dict:
	dados = RS.dados_de_golpe(w)
	dados["projeteis"] = RS._executar(w, ".getProjectileStats")
	return dados


def linha_do_mario(w: S.SWF, abcs: list, rotulo: str):
	"""Quadros, sub-rótulos e scripts de quadro do mesmo rótulo do Mario (ou None se ele não tem): o
	motor usa essa linha do tempo para a lógica dos estados de movimento do estagiário."""
	try:
		linha = LL.linha_do_tempo(w, abcs, w.symbols["mario"], rotulo)
	except SystemExit:
		return None
	st = X.stance_of(w, w.symbols["mario"], rotulo)
	return dict(linha, quadros=len(w.sprite(st.char).frames))


def maos_do_mario(w: S.SWF, rotulo: str, n: int) -> list:
	"""A caixa "hand" do Mario no mesmo rótulo, quadro a quadro na mesma proporção do tempo (None onde não há)."""
	try:
		cx = LL.caixas_da_stance(w, w.symbols["mario"], rotulo)
	except SystemExit:  # stance_of sai assim quando o Mario não tem o rótulo (ex.: a2, a3): sem mão
		return [None] * n
	return [cx[min(len(cx) - 1, i * len(cx) // n)].get("mao") for i in range(n)]


def quadros(pak, partes, espelhar: bool) -> tuple:
	"""(imagens 150×150, laços da gravata [x, y, visível], chaves do atlas) das partes, em ordem."""
	imgs, ties, chaves = [], [], []
	for prefixo, ini, fim in partes:
		ks = pak.keys(prefixo)[ini:fim]
		if not ks:
			raise ValueError("sem quadros no atlas: %s" % prefixo)
		for k in ks:
			img, anc = pak.render(k)
			tie = [75.0, 40.0, 0] if anc is None else [round(anc[0], 1), round(anc[1], 1), 1]
			if espelhar:
				flip = img.transpose(Image.FLIP_LEFT_RIGHT)
				img = Image.new("RGBA", flip.size, (0, 0, 0, 0))
				img.paste(flip, (1, 0))
				tie = [round(QUADRO - tie[0], 1), tie[1], tie[2]]
			imgs.append(img)
			ties.append(tie)
			chaves.append(k)
	return imgs, ties, chaves


def caixa_corpo(img: Image.Image, k: float) -> list:
	"""Duas caixas de dano (cabeça+tronco, pernas) em px do SSF2 a partir da origem."""
	bb = img.getbbox()
	if not bb:
		return []
	x0, y0, x1, y1 = bb
	corte = y0 + int((y1 - y0) * 0.55)
	out = []
	for a, b in ((y0, corte), (corte, y1)):
		if b > a:
			out.append([round((x0 - ORIGEM[0]) / k, 2), round((a - ORIGEM[1]) / k, 2), round((x1 - x0) / k, 2),
				round((b - a) / k, 2)])
	return out


def alem_do_nucleo(img: Image.Image, nucleo, direcao: str):
	"""(extensão em px, caixa em px) dos pixels além do núcleo do corpo na direção do golpe."""
	nx0, ny0, nx1, ny1 = nucleo
	a = img.getchannel("A").load()
	xs, ys, ext = [], [], 0
	cy = (ny0 + ny1) / 2.0
	for y in range(QUADRO):
		for x in range(QUADRO):
			if a[x, y] < 40:
				continue
			d = 0
			if direcao in ("frente", "todos"):
				d = max(d, x - (nx1 + 2))
			if direcao in ("tras", "todos"):
				d = max(d, (nx0 - 2) - x)
			if direcao in ("cima", "todos"):
				d = max(d, (ny0 - 2) - y)
			if direcao == "baixo":
				d = max(d, y - cy)
			if d > 0:
				xs.append(x)
				ys.append(y)
				ext = max(ext, d)
	if not xs:
		return 0, None
	return ext, (min(xs) - 1, min(ys) - 1, max(xs) + 2, max(ys) + 2)


def caixas_de_ataque(imgs, nucleo, direcao, k: float) -> list:
	medidas = [alem_do_nucleo(im, nucleo, direcao) for im in imgs]
	maior = max(e for e, _ in medidas)
	out = []
	for e, cx in medidas:
		if direcao and maior >= 4 and cx and e >= 0.6 * maior:
			x0, y0, x1, y1 = cx
			out.append({"attackBox": [round((x0 - ORIGEM[0]) / k, 2), round((y0 - ORIGEM[1]) / k, 2),
				round((x1 - x0) / k, 2), round((y1 - y0) / k, 2)]})
		else:
			out.append({})
	return out


def grade(imgs, destino: Path) -> dict:
	unicos, indices, vistos = [], [], {}
	for im in imgs:
		h = hashlib.sha256(im.tobytes()).hexdigest()
		if h not in vistos:
			vistos[h] = len(unicos)
			unicos.append(im)
		indices.append(vistos[h])
	colunas = max(1, min(len(unicos), MAX_LARGURA // QUADRO))
	linhas = -(-len(unicos) // colunas)
	folha = Image.new("RGBA", (min(len(unicos), colunas) * QUADRO, linhas * QUADRO), (0, 0, 0, 0))
	for i, im in enumerate(unicos):
		folha.paste(im, ((i % colunas) * QUADRO, (i // colunas) * QUADRO))
	destino.parent.mkdir(parents=True, exist_ok=True)
	folha.save(destino, optimize=True)
	return {"quadros": len(imgs), "w": QUADRO, "h": QUADRO, "colunas": colunas, "unicos": len(unicos), "indices": indices}


def materiais(pak, chaves) -> set:
	s = set()
	for k in chaves:
		idx, _ = pak.maps(k)
		s.update(r for r, _row in idx.values())
	return s


def caneca(pak) -> Image.Image:
	"""A caneca de café da skin (a poção do `drink` recolorida), recortada pelos índices de material 197/198."""
	k = pak.keys("drink")[15]
	img, _ = pak.render(k)
	idx, _ = pak.maps(k)
	mask = Image.new("L", img.size, 0)
	mp = mask.load()
	for (x, y), (r, _row) in idx.items():
		if r in (197, 198):
			mp[x, y] = 255
	out = Image.new("RGBA", img.size, (0, 0, 0, 0))
	out.paste(img, (0, 0), mask)
	return out.crop(out.getbbox())


def contato(dados: dict) -> None:
	cel = 120
	itens = []
	for rotulo, a in dados["animacoes"].items():
		ativos = [i for i, c in enumerate(a["caixas"]) if c["atk"]]
		q = ativos[len(ativos) // 2] if ativos else a["quadros"] // 2
		u = a["indices"][q]
		folha = Image.open(LUTA / a["tira"]).convert("RGBA")
		im = folha.crop(((u % a["colunas"]) * QUADRO, (u // a["colunas"]) * QUADRO,
			(u % a["colunas"] + 1) * QUADRO, (u // a["colunas"] + 1) * QUADRO))
		d = ImageDraw.Draw(im)
		k = a["px_por_unidade"]
		for r in a["caixas"][q]["hurt"]:
			d.rectangle([ORIGEM[0] + r[0] * k, ORIGEM[1] + r[1] * k, ORIGEM[0] + (r[0] + r[2]) * k,
				ORIGEM[1] + (r[1] + r[3]) * k], outline=(60, 220, 90))
		for r in a["caixas"][q]["atk"].values():
			d.rectangle([ORIGEM[0] + r[0] * k, ORIGEM[1] + r[1] * k, ORIGEM[0] + (r[0] + r[2]) * k,
				ORIGEM[1] + (r[1] + r[3]) * k], outline=(240, 50, 50))
		im = im.crop((25, 0, 125, 100)).resize((cel, cel), Image.NEAREST)
		itens.append((rotulo, q, im))
	cols = 10
	folha = Image.new("RGBA", (cols * (cel + 6), (-(-len(itens) // cols)) * (cel + 16)), (40, 42, 52, 255))
	d = ImageDraw.Draw(folha)
	for i, (rotulo, q, im) in enumerate(itens):
		x, y = (i % cols) * (cel + 6), (i // cols) * (cel + 16)
		folha.alpha_composite(im, (x, y))
		d.text((x + 2, y + cel + 2), "%s#%d" % (rotulo, q), fill=(235, 235, 235))
	EVIDENCIA.parent.mkdir(parents=True, exist_ok=True)
	folha.save(EVIDENCIA)


def main() -> None:
	pak = B.Pak()
	with tarfile.open(X.TAR_DEFAULT) as tar:
		w_mario = mario_swf(tar)
	fonte = mario(w_mario)
	abcs_mario = [A.ABC(p) for p in A.doabc_payloads(w_mario)]
	PASTA.mkdir(parents=True, exist_ok=True)
	(PASTA / "mario_fonte.json").write_text(json.dumps(fonte, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
	base = materiais(pak, [k for a in BASE_SKIN for k in pak.keys({"idle": "idle", "walk": "walk", "run": "run"}[a])])
	stand, _, _ = quadros(pak, MAPA["stand"][0], False)
	nucleo = stand[0].getbbox()
	altura_px = nucleo[3] - nucleo[1]
	k = altura_px / float(fonte["stats"]["height"])
	anims, fora = {}, {}
	for rotulo, (partes, fps, laco, direcao, espelhar) in MAPA.items():
		imgs, ties, chaves = quadros(pak, partes, espelhar)
		meta = grade(imgs, PASTA / ("%s.png" % rotulo))
		atk = caixas_de_ataque(imgs, nucleo, direcao, k)
		caixas = [{"hurt": caixa_corpo(im, k), "atk": a} for im, a in zip(imgs, atk)]
		for c, mao in zip(caixas, maos_do_mario(w_mario, rotulo, len(imgs))):
			if mao:
				c["mao"] = mao
		meta.update({"tira": "estagiario/%s.png" % rotulo, "fps": fps, "laco": laco, "origem": list(ORIGEM),
			"px_por_unidade": round(k, 4), "tie": ties, "caixas": caixas})
		linha = linha_do_mario(w_mario, abcs_mario, rotulo)
		if linha:
			meta["linha_mario"] = linha
		anims[rotulo] = meta
		fora[rotulo] = sum(1 for kk in chaves for r, _row in pak.maps(kk)[0].values() if r not in base)
		print("  %s: %d quadros (%d únicos), %d ativos" % (rotulo, meta["quadros"], meta["unicos"],
			sum(1 for a in atk if a)))
	caneca(pak).save(PASTA / "caneca.png")
	golpes = {r: {"ataque": a, "caixa": c} for r, (a, c) in GOLPES.items()}
	for r, ar in GOLPES_AR.items():
		golpes[r]["ataque_ar"] = GOLPES[r][0] if r != "b_up" else "b_up_air"
	# onde o agarrado fica: o touchBox do Mario no quadro "grabbed" do agarrão dele
	grab_mario = LL.caixas_da_stance(w_mario, w_mario.symbols["mario"], "grab")
	st_grab = X.stance_of(w_mario, w_mario.symbols["mario"], "grab")
	q_grabbed = w_mario.sprite(st_grab.char).labels["grabbed"]
	toque = grab_mario[q_grabbed].get("toque")
	bola = fonte["projeteis"]["mario_fireball"]
	dados = {"id": "estagiario", "nome": "Estagiário", "stats": fonte["stats"], "ataques": fonte["ataques"],
		"animacoes": anims, "golpes": golpes, "sons": {}, "sons_ausentes": [],
		"projeteis": {"caneca": dict(bola, fonte="mario_fireball", sprite="estagiario/caneca.png")},
		"toque_agarre": toque}
	(PASTA / "lutador.json").write_text(json.dumps(dados, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
	(PASTA / "indices.json").write_text(json.dumps({"base": sorted(base), "fora_da_skin": fora,
		"altura_stand_px": altura_px}, indent=1) + "\n", encoding="utf-8")
	contato(dados)
	print("ok:", PASTA / "lutador.json", "escala", round(k, 3), "px por unidade")


if __name__ == "__main__":
	main()
