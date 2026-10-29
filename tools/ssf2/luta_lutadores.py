#!/usr/bin/env python3
"""Meta Knight (DAT162) e Ganondorf (DAT230) do Super Smash Flash 2 para as lutas dos andares 3 e 4
(docs/superpowers/specs/2026-10-29-lutas-ssf2-andares-3-4-design.md).

O REA prova a identidade e os rótulos dos SWF (docs/rea/ssf2_luta_{meta_knight,ganondorf}_evidence.json);
as ferramentas do projeto decodificam. Para cada rótulo da linha do tempo principal do personagem, a
instância `stance` daquele quadro é renderizada quadro a quadro (figurino padrão, 2 px por px do SSF2)
e, de cada quadro, saem as caixas do próprio jogo: filhos `hitBox*` (onde ele pode ser atingido) e
`attackBox*` (onde o golpe acerta), já com a matriz da `stance`, em px do SSF2 a partir da origem do
personagem. Quadros repetidos são guardados uma vez (grade PNG + índices). Os números (getOwnStats e
getAttackStats) são os já extraídos em assets/rea/ssf2/chefes/; os sons citados por eles saem do
próprio SWF ou do DAT141 (áudio comum).

    python3 tools/ssf2/luta_lutadores.py [meta_knight|ganondorf]
    python3 tools/ssf2/luta_lutadores.py --caixas   # só refaz caixas (hurt, atk, mão) e linha do tempo
"""
import hashlib
import json
import sys
import tarfile
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import avm2 as A  # noqa: E402
import extract_ssf2 as X  # noqa: E402
import luta_palco as LP  # noqa: E402
import luta_scripts as SC  # noqa: E402
import rea_ssf2 as RS  # noqa: E402
import render as R  # noqa: E402
import swf as S  # noqa: E402

ROOT = X.ROOT
LUTA = ROOT / "assets/rea/ssf2/luta"
CHEFES = ROOT / "assets/rea/ssf2/chefes"
EVIDENCIA = ROOT / "docs/ssf2/evidencia/chefes_contato.png"
PX = 2.0  # px da imagem por px do SSF2
TELA = (1400, 1100)
ORIGEM = (700.0, 760.0)  # onde fica a origem do personagem na tela de render
MAX_LARGURA = 4096
LUTADORES = {"meta_knight": ("DAT162", "meta_knight", "metaknight"), "ganondorf": ("DAT230", "ganondorf", "ganondorf")}
AUDIO = "DAT141"
ROTULOS = ["stand", "entrance", "revival", "win", "lose", "walk", "run", "skid", "jump", "jump_midair", "fall", "helpless",
	"land", "heavyland", "crouch", "crouch_attack", "a", "a_forward", "a_forward_tilt", "a_forwardsmash", "a_up_tilt",
	"a_up", "a_down", "a_air", "a_air_up", "a_air_forward", "a_air_backward", "a_air_down", "b", "b_air", "b_up",
	"b_up_air", "b_forward", "b_forward_air", "b_down", "b_down_air", "grab", "throw_up", "throw_forward",
	"throw_down", "throw_back", "defend", "dodgeroll", "sidestep", "airdodge", "hurt", "flying", "falling", "crash",
	"roll", "getup_attack", "dizzy", "stunned", "hang", "climbup", "rollup", "ledge_attack", "tech_ground", "tech_roll",
	"taunt", "starko", "screenko", "edgelean"]
LACO = {"stand", "walk", "run", "fall", "helpless", "crouch", "defend", "hang", "dizzy", "stunned", "flying",
	"falling", "edgelean"}


def abrir(tar, dat: str) -> S.SWF:
	return S.SWF(S.ssf_to_swf(X.read_member(tar, "./data/data/%s.ssf" % dat)))


def _caixa(w: S.SWF, o, matriz) -> list:
	"""Retângulo [x, y, w, h] (px do SSF2, relativo à origem do personagem) de uma caixa de colisão."""
	pts = LP.cantos(w, o.char, matriz)
	if not pts:
		return None
	xs = [p[0] for p in pts]
	ys = [p[1] for p in pts]
	return [round(min(xs), 2), round(min(ys), 2), round(max(xs) - min(xs), 2), round(max(ys) - min(ys), 2)]


EXTRAS = {"hand": "mao", "grabBox": "agarre", "touchBox": "toque"}


def caixas_do_quadro(w: S.SWF, dl: dict, matriz) -> dict:
	"""hitBox* → "hurt", attackBox* → "atk"; e as caixas de uma só: "hand" (agarra a borda) → "mao", "grabBox"
	(agarra o adversário) → "agarre", "touchBox" (onde o agarrado fica) → "toque"."""
	hurt, atk, extras = [], {}, {}
	for _, o in sorted(dl.items()):
		nome = o.name or ""
		chave = EXTRAS.get(nome.rstrip("0123456789"))
		if not (nome.startswith("hitBox") or nome.startswith("attackBox") or chave):
			continue
		r = _caixa(w, o, S.mat_mul(matriz, o.matrix))
		if r is None:
			continue
		if nome.startswith("hitBox"):
			hurt.append(r)
		elif chave:
			extras.setdefault(chave, r)
		else:
			atk[nome] = r
	out = {"hurt": hurt, "atk": atk}
	for k in ("mao", "agarre", "toque"):
		if k in extras:
			out[k] = extras[k]
	return out


def caixas_da_stance(w: S.SWF, main: int, rotulo: str) -> list:
	"""Só as caixas de cada quadro do rótulo (sem desenhar)."""
	st = X.stance_of(w, main, rotulo)
	dls = R.display_lists(w.sprite(st.char))
	return [caixas_do_quadro(w, dl, st.matrix) for dl in dls]


def linha_do_tempo(w: S.SWF, abcs: list, main: int, rotulo: str) -> dict:
	"""Sub-rótulos e scripts de quadro da stance do rótulo (tools/ssf2/luta_scripts.py)."""
	st = X.stance_of(w, main, rotulo)
	return SC.roteiro(w, abcs, st.char, len(w.sprite(st.char).frames))


def atualizar_dados(tar) -> None:
	"""Refaz só as caixas, a linha do tempo e os sons dos lutador.json já exportados (as imagens não mudam)."""
	audio = abrir(tar, AUDIO)
	for ident, (dat, simbolo, _) in LUTADORES.items():
		caminho = LUTA / ident / "lutador.json"
		d = json.loads(caminho.read_text(encoding="utf-8"))
		w = abrir(tar, dat)
		abcs = [A.ABC(p) for p in A.doabc_payloads(w)]
		for rotulo, a in d["animacoes"].items():
			a["caixas"] = caixas_da_stance(w, w.symbols[simbolo], rotulo)
			a.update(linha_do_tempo(w, abcs, w.symbols[simbolo], rotulo))
		d["sons"], d["sons_ausentes"] = exportar_sons(ident, sorted(set(sons_citados(d)) | sons_dos_scripts(d["animacoes"])),
			[w, audio])
		caminho.write_text(json.dumps(d, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
		print("  caixas e linha do tempo de %s refeitas" % ident)


def paleta_padrao(tar, figurino: str) -> dict:
	"""paletteSwap do figurino padrão (base: true) do personagem, de Misc.getCostumeData (DAT67): os
	bitmaps do SSF2 usam cores-guia que o jogo troca por essa paleta."""
	_, figurinos = X.costume_data(tar, X.engine_manifest(tar))
	looks = figurinos[figurino]
	return next(c for c in looks if c.get("base"))["paletteSwap"]


def renderizar(w: S.SWF, main: int, rotulo: str, paleta=None):
	"""(imagens RGBA na tela de render, caixas por quadro) de todos os quadros da stance do rótulo."""
	st = X.stance_of(w, main, rotulo)
	sp = w.sprite(st.char)
	dls = R.display_lists(sp)
	view = (PX / 20.0, 0.0, 0.0, PX / 20.0, ORIGEM[0], ORIGEM[1])
	rd = R.Renderer(w, TELA, view, palette=paleta)
	imgs = [rd.render_sprite_frame(st.char, f, st.matrix) for f in range(len(sp.frames))]
	caixas = [caixas_do_quadro(w, dls[f], st.matrix) for f in range(len(sp.frames))]
	return imgs, caixas


def grade(imgs: list, destino: Path):
	"""Recorta todos pela mesma caixa, guarda os únicos numa grade e devolve os metadados."""
	bb = X.union_bbox(imgs) or (0, 0, 1, 1)
	cortes = [im.crop(bb) for im in imgs]
	unicos, indices, vistos = [], [], {}
	for c in cortes:
		h = hashlib.sha256(c.tobytes()).hexdigest()
		if h not in vistos:
			vistos[h] = len(unicos)
			unicos.append(c)
		indices.append(vistos[h])
	cw, ch = cortes[0].size
	colunas = max(1, min(len(unicos), MAX_LARGURA // cw))
	linhas = -(-len(unicos) // colunas)
	folha = Image.new("RGBA", (min(len(unicos), colunas) * cw, linhas * ch), (0, 0, 0, 0))
	for i, c in enumerate(unicos):
		folha.paste(c, ((i % colunas) * cw, (i // colunas) * ch))
	destino.parent.mkdir(parents=True, exist_ok=True)
	folha.save(destino, optimize=True)
	return {"quadros": len(imgs), "w": cw, "h": ch, "colunas": colunas, "unicos": len(unicos), "indices": indices,
		"origem": [round(ORIGEM[0] - bb[0], 2), round(ORIGEM[1] - bb[1], 2)]}


def sons_citados(dados: dict) -> list:
	citados = set()
	for atk in dados["ataques"].values():
		for k, v in atk.items():
			if k.endswith("_id") and ("Sound" in k or "Voice" in k) and isinstance(v, str):
				citados.add(v)
		for caixa in (atk.get("attackBoxes") or {}).values():
			if isinstance(caixa.get("effectSound"), str):
				citados.add(caixa["effectSound"])
	for v in (dados["stats"].get("sounds") or {}).values():
		if isinstance(v, str):
			citados.add(v)
	return sorted(citados)


def sons_dos_scripts(animacoes: dict, chave: str = None) -> set:
	"""Sons que os scripts de quadro tocam com nome literal (playSound): passos, pouso, pulo, arrancada…"""
	out = set()
	for a in animacoes.values():
		linha = a.get(chave, a) if chave else a
		listas = list((linha or {}).get("scripts", {}).values()) + list((linha or {}).get("rotinas", {}).values())
		while listas:
			for c in listas.pop():
				if c[0] == "playSound" and len(c) > 1 and isinstance(c[1], str):
					out.add(c[1])
				elif c[0] == "se":  # os dois caminhos de uma condição
					listas += [c[2], c[3]]
	return out


def exportar_sons(ident: str, nomes: list, swfs: list) -> tuple:
	sons, ausentes = {}, []
	for nome in nomes:
		fonte = next((w for w in swfs if w.symbols.get(nome) is not None and w.kind(w.symbols[nome]) == "sound"), None)
		if fonte is None:
			ausentes.append(nome)
			continue
		rel = "%s/sons/%s.ogg" % (ident, nome)
		RS.exportar_som(fonte, nome, LUTA / rel)
		sons[nome] = rel
	return sons, ausentes


def exportar(ident: str, tar, audio: S.SWF) -> dict:
	dat, simbolo, figurino = LUTADORES[ident]
	w = abrir(tar, dat)
	paleta = paleta_padrao(tar, figurino)
	main = w.symbols[simbolo]
	dados = json.loads((CHEFES / ("%s.json" % ident)).read_text(encoding="utf-8"))
	anims = {}
	abcs = [A.ABC(p) for p in A.doabc_payloads(w)]
	for rotulo in ROTULOS:
		imgs, caixas = renderizar(w, main, rotulo, paleta)
		meta = grade(imgs, LUTA / ident / ("%s.png" % rotulo))
		meta.update({"tira": "%s/%s.png" % (ident, rotulo), "fps": 30, "px_por_unidade": PX,
			"laco": rotulo in LACO, "caixas": caixas})
		meta.update(linha_do_tempo(w, abcs, main, rotulo))
		anims[rotulo] = meta
		print("  %s %s: %d quadros (%d únicos)" % (ident, rotulo, meta["quadros"], meta["unicos"]))
	# como o motor: só os sons do próprio personagem e do banco comum (DAT141) tocam numa partida; os
	# citados que não estão em nenhum dos dois (ex.: os do Captain Falcon nos dados do Ganondorf) ficam mudos
	sons, ausentes = exportar_sons(ident, sorted(set(sons_citados(dados)) | sons_dos_scripts(anims)), [w, audio])
	out = {"id": ident, "nome": dados["stats"].get("displayName", ident), "stats": dados["stats"],
		"ataques": dados["ataques"], "animacoes": anims, "sons": sons, "sons_ausentes": ausentes}
	(LUTA / ident / "lutador.json").write_text(json.dumps(out, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
	return out


def contato(lutadores: dict) -> None:
	"""Um quadro de cada rótulo (o primeiro com caixa de ataque, senão o do meio) com as caixas."""
	cel = 150
	linhas = []
	for ident, d in lutadores.items():
		for rotulo in ROTULOS:
			a = d["animacoes"][rotulo]
			com_atk = [i for i, c in enumerate(a["caixas"]) if c["atk"]]
			q = com_atk[0] if com_atk else a["quadros"] // 2
			u = a["indices"][q]
			folha = Image.open(LUTA / a["tira"]).convert("RGBA")
			im = folha.crop(((u % a["colunas"]) * a["w"], (u // a["colunas"]) * a["h"],
				(u % a["colunas"] + 1) * a["w"], (u // a["colunas"] + 1) * a["h"]))
			d2 = ImageDraw.Draw(im)
			ox, oy = a["origem"]
			for r in a["caixas"][q]["hurt"]:
				d2.rectangle([ox + r[0] * PX, oy + r[1] * PX, ox + (r[0] + r[2]) * PX, oy + (r[1] + r[3]) * PX], outline=(60, 220, 90))
			for r in a["caixas"][q]["atk"].values():
				d2.rectangle([ox + r[0] * PX, oy + r[1] * PX, ox + (r[0] + r[2]) * PX, oy + (r[1] + r[3]) * PX], outline=(240, 50, 50))
			d2.ellipse([ox - 2, oy - 2, ox + 2, oy + 2], fill=(255, 255, 0))
			im.thumbnail((cel, cel))
			linhas.append((ident, rotulo, q, im))
	cols = 12
	folha = Image.new("RGBA", (cols * (cel + 6), (-(-len(linhas) // cols)) * (cel + 18)), (30, 30, 36, 255))
	d = ImageDraw.Draw(folha)
	for i, (ident, rotulo, q, im) in enumerate(linhas):
		x, y = (i % cols) * (cel + 6), (i // cols) * (cel + 18)
		folha.alpha_composite(im, (x, y))
		d.text((x + 2, y + cel + 3), "%s %s#%d" % (ident[:2], rotulo, q), fill=(230, 230, 230))
	EVIDENCIA.parent.mkdir(parents=True, exist_ok=True)
	folha.save(EVIDENCIA)


def main() -> None:
	if "--caixas" in sys.argv[1:]:
		with tarfile.open(X.TAR_DEFAULT) as tar:
			atualizar_dados(tar)
		return
	alvos = [a for a in sys.argv[1:] if a in LUTADORES] or list(LUTADORES)
	saida = {}
	with tarfile.open(X.TAR_DEFAULT) as tar:
		audio = abrir(tar, AUDIO)
		for ident in alvos:
			saida[ident] = exportar(ident, tar, audio)
			if saida[ident]["sons_ausentes"]:
				print("  sons ausentes de %s: %s" % (ident, saida[ident]["sons_ausentes"]))
	todos = {i: json.loads((LUTA / i / "lutador.json").read_text(encoding="utf-8")) for i in LUTADORES
		if (LUTA / i / "lutador.json").exists()}
	contato(todos)
	print("ok:", ", ".join(saida))


if __name__ == "__main__":
	main()
