#!/usr/bin/env python3
"""VFX, placar, sons e músicas das lutas do SSF2 nos andares 3 e 4, e a proveniência da pasta inteira
(docs/superpowers/specs/2026-10-29-lutas-ssf2-andares-3-4-design.md).

Tudo vem do .tar do SSF2 (o REA prova a identidade e os nomes de cada DAT: tools/ssf2/evidencias_luta.json):
- efeitos (DAT75): os `effect_*` citados pelos golpes dos três lutadores e os gerais (pulo, pulo duplo,
  pouso, corrida, queda rápida, poeiras, faísca do smash, estrela do KO);
- misc (DAT67): escudos (shield1 do jogador, shieldcpu do computador), explosão de KO (deathMC_p1/p2),
  vidro do KO na tela, brilho da carga, efeito de técnica e, do countdownTimer, o "3, 2, 1" (0–90),
  o "GO!" (90–110) e o "GAME!" (467–531);
- placar (DAT55: DamageCounter), ícones de vida (DAT202); o do estagiário é a cabeça dele na própria skin;
- sons do banco comum (DAT141) e as músicas: Main_bgm_desk (DAT45) e Main_battle_results (DAT141).

Grava assets/rea/ssf2/luta/comum/ e, no fim, assets/rea/ssf2/luta/REA_PROVENIENCIA.json com o SHA-256
de todo arquivo da pasta (inclusive os das outras ferramentas luta_*.py).

    python3 tools/ssf2/luta_extras.py
"""
import hashlib
import json
import sys
import tarfile
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import extract_ssf2 as X  # noqa: E402
import fonte_swf as F  # noqa: E402
import luta_lutadores as LL  # noqa: E402
import luta_motor as LM  # noqa: E402
import rea_ssf2 as RS  # noqa: E402
import render as R  # noqa: E402
import swf as S  # noqa: E402

ROOT = X.ROOT
LUTA = ROOT / "assets/rea/ssf2/luta"
COMUM = LUTA / "comum"
PX = 2.0
TELA = (1400, 1400)
CENTRO = (700.0, 700.0)
MAX_LARGURA = 4096
PAK_DEAD_CELLS = Path("/home/samuel/Downloads/Dead.Cells.Gamdie.com/Dead Cells/res.pak")

EFEITOS_GERAIS = ["effect_hit1", "effect_hit2", "effect_hit3", "effect_hit4", "effect_hit5", "effect_hit6",
	"effect_heavyHit", "effect_lightHit", "effect_doublejump", "effect_jump", "effect_land", "effect_run",
	"effect_fastFall", "global_dust_light", "global_dust_heavy", "global_dust_launch", "global_smash_spark",
	"star_mc", "effect_swordSlash", "effect_elechit_light", "effect_darkhit", "effect_firehit_light"]
MISC = ["shield1", "shield1_hit", "shieldcpu", "shieldcpu_hit", "deathMC_p1", "deathMC_p2", "charge_glow",
	"tech_effect"]
SONS_MISC = ["glassbreak"]  # o vidro do KO na tela é um som do DAT67
CONTAGEM = {"contagem": (0, 90), "vai": (90, 110), "game": (467, 531)}
SONS = ["narrator_countdown3", "narrator_countdown2", "narrator_countdown1", "narrator_go", "narrator_game",
	"narrator_winner", "narrator_time", "deathExplosion", "smallblast", "starkosound", "shield_brawl", "shieldhit",
	"shieldhit_strong", "shieldbreak", "roll_brawl", "brawl_dodge", "grab", "grab_swing1", "throw_release",
	"throw_woosh", "tech_sfx", "charge", "chargeclick", "run_start", "crowd_cheer", "crowd_cheer_s", "crowd_cheer_m",
	"crowd_cheer_l", "crowd_clap_m", "crowd_gasp_s", "crowd_gasp_m", "crowd_gasp_l", "menu_pause", "menu_select",
	"menu_back", "brawl_swing_s", "brawl_swing_m", "brawl_swing_l"]


# a fonte do placar, inteira (DAT67), para legendas, pausa, resultado e cartão em português
FONTE_TEXTO = "Nimbus Sans T Black Condensed"
CHARS_TEXTO = (" !\"'(),-./0123456789:;?%ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
	"ÀÁÂÃÇÉÊÍÓÔÕÚàáâãçéêíóôõú")

# números do placar portados do motor (data/run), conferidos na ABC (luta_motor.literal_no_metodo)
PLACAR_NUMEROS = {
	"teto": ("InteractiveSprite.setDamage", 999),  # o dano fica entre 0 e 999
	"um_abaixo_de": ("InteractiveSprite.setDamage", 1.5),  # 0 < dano < 1,5 mostra 1; senão ceil(dano)
	"cor_escala": ("InteractiveSprite.setDamage", 300),  # t = min(dano / 300, 1)
	"cor_vermelho": ("InteractiveSprite.setDamage", 0.6),  # t < 0,6: r 255, g = b = 255 − 255 t / 0,6; depois g = b = 0
	"cor_escurece": ("InteractiveSprite.setDamage", 128),  # t ≥ 0,6: r = 255 − 128 (t − 0,6) / 0,6
	"x0": ("HudMenu.spaceHealthBoxes", 4294967021),  # pushshort −275 (o u30 sem sinal da ABC)
	"passo": ("HudMenu.spaceHealthBoxes", 150),  # placar i em x = Main.Width/2 − 275 + 150 i (até 4)
	"y": ("HudMenu.spaceHealthBoxes", 133.5),  # e y = Main.Height/2 + 133,5
}


def abrir(tar, dat: str) -> S.SWF:
	return S.SWF(S.ssf_to_swf(X.read_member(tar, "./data/data/%s.ssf" % dat)))


def renderizar(w: S.SWF, nome: str, quadros=None) -> list:
	cid = w.symbols[nome]
	rd = R.Renderer(w, TELA, (PX / 20.0, 0.0, 0.0, PX / 20.0, CENTRO[0], CENTRO[1]))
	if w.kind(cid) != "sprite":
		raise ValueError("símbolo %s não é um MovieClip" % nome)
	idx = quadros if quadros is not None else range(len(w.sprite(cid).frames))
	return [rd.render_sprite_frame(cid, f) for f in idx]


def grade(imgs: list, rel: str) -> dict:
	"""Grade com os quadros únicos, recortados pela mesma caixa; a origem é o ponto de registro do símbolo."""
	bb = X.union_bbox(imgs)
	if not bb:
		raise ValueError("%s: nenhum quadro desenha algo" % rel)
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
	(LUTA / rel).parent.mkdir(parents=True, exist_ok=True)
	folha.save(LUTA / rel, optimize=True)
	return {"tira": rel, "quadros": len(imgs), "w": cw, "h": ch, "colunas": colunas, "unicos": len(unicos),
		"indices": indices, "origem": [round(CENTRO[0] - bb[0], 2), round(CENTRO[1] - bb[1], 2)], "fps": 30,
		"px_por_unidade": PX}


def campo_de_texto(w: S.SWF, cid: int) -> dict:
	"""DefineEditText (tag 37): limites, fonte, altura, cor e alinhamento do campo, em px do SSF2."""
	code, p, _ = w.tags[cid]
	if code != 37:
		raise ValueError("%s não é um DefineEditText" % cid)
	r = S.Bits(w.data, p + 2)
	x0, x1, y0, y1 = r.rect()
	f1, f2 = r.u8(), r.u8()
	out = {"limites": [x0 / 20.0, y0 / 20.0, x1 / 20.0, y1 / 20.0]}
	if f1 & 0x01:
		out["fonte"] = r.u16()
	if f2 & 0x80:
		out["classe_fonte"] = r.string()
	if f1 & 0x01 or f2 & 0x80:
		out["altura"] = r.u16() / 20.0
	if f1 & 0x04:
		out["cor"] = list(r.rgba())
	if f1 & 0x02:
		r.u16()
	if f2 & 0x20:
		out["alinhamento"] = ("esquerda", "direita", "centro", "justificado")[r.u8()]
		out["margens"] = [r.u16() / 20.0, r.u16() / 20.0]
	return out


def _px(m) -> list:
	"""Matriz do SWF (twips) → [a, b, c, d, tx, ty] com a translação em px do SSF2."""
	return [round(m[0], 4), round(m[1], 4), round(m[2], 4), round(m[3], 4), round(m[4] / 20.0, 2), round(m[5] / 20.0, 2)]


def placar(w: S.SWF) -> dict:
	"""Layout do DamageCounter (DAT55) e o pulso do damageMC_holder (gotoAndPlay("throb") a cada dano)."""
	filhos = {o.name: o for _, o in sorted(R.display_lists(w.sprite(w.symbols["DamageCounter"]))[0].items()) if o.name}

	def campo_em(clipe):
		return next(o for _, o in sorted(R.display_lists(w.sprite(clipe.char))[0].items()) if w.tags.get(o.char, (0,))[0] == 37)

	holder = filhos["damageMC_holder"]
	sp = w.sprite(holder.char)
	dls = R.display_lists(sp)
	dano_mc = next(o for o in dls[0].values() if o.name == "damageMC")
	pulso = []
	for f in range(sp.labels["throb"], len(dls)):
		o = next(o for o in dls[f].values() if o.name == "damageMC")
		mul, add = o.cx or ((256, 256, 256, 256), (0, 0, 0, 0))
		pulso.append(_px(o.matrix) + [mul[0] / 256.0, mul[1] / 256.0, mul[2] / 256.0, add[0], add[1], add[2]])
	dano = campo_em(dano_mc)
	pc = filhos["percent_mc"]
	campo_pc = campo_em(pc)
	numeros = {}
	for chave, (metodo, valor) in PLACAR_NUMEROS.items():
		if not LM.literal_no_metodo(metodo, valor):
			raise ValueError("%s: %r não está em %s" % (chave, valor, metodo))
		numeros[chave] = valor - 2 ** 32 if isinstance(valor, int) and valor >= 2 ** 31 else valor
	return {
		"dano": {"clipe": _px(holder.matrix), "campo": _px(dano.matrix), "texto": campo_de_texto(w, dano.char)},
		"porcento": {"clipe": _px(pc.matrix), "campo": _px(campo_pc.matrix), "texto": campo_de_texto(w, campo_pc.char)},
		"nome": {"campo": _px(filhos["charName"].matrix), "texto": campo_de_texto(w, filhos["charName"].char)},
		"vidas": [_px(filhos["stockicon%d" % i].matrix) for i in range(5)],
		"pulso": pulso,
		"numeros": numeros,
	}


def origem_do_simbolo(w: S.SWF, nome: str) -> list:
	"""Ponto de registro do símbolo dentro da imagem recortada que a grade() grava."""
	bb = X.union_bbox(renderizar(w, nome, [0]))
	return [round(CENTRO[0] - bb[0], 2), round(CENTRO[1] - bb[1], 2)]


def fonte_texto(w67: S.SWF) -> str:
	base = COMUM / "fonte" / "nimbus_black_cond_32"
	F.gerar_bmfont(F.glifos_definefont3(w67, FONTE_TEXTO), 32, base, F.metricas_definefont3(w67, FONTE_TEXTO), CHARS_TEXTO)
	return "res://assets/rea/ssf2/luta/comum/fonte/nimbus_black_cond_32.fnt"


def atualizar_placar(tar, comum: dict) -> None:
	comum["hud"]["placar"] = placar(abrir(tar, "DAT55"))
	comum["fonte_texto"] = fonte_texto(abrir(tar, "DAT67"))
	w202 = abrir(tar, "DAT202")
	origens = {ident: origem_do_simbolo(w202, simbolo) for ident, simbolo in
		(("meta_knight", "metaknight_stock"), ("ganondorf", "ganondorf_stock"))}
	origens["estagiario"] = list(origens["meta_knight"])  # a cabeça dele vai no mesmo quadro, centrada
	comum["hud"]["estoque_origem"] = origens


def efeitos_citados() -> list:
	citados = set()
	for ident in ("meta_knight", "ganondorf", "estagiario"):
		d = json.loads((LUTA / ident / "lutador.json").read_text(encoding="utf-8"))
		for atk in d["ataques"].values():
			for caixa in (atk.get("attackBoxes") or {}).values():
				if isinstance(caixa.get("effect_id"), str):
					citados.add(caixa["effect_id"])
		for p in (d.get("projeteis") or {}).values():
			for caixa in ((p.get("attack_idle") or {}).get("attackBoxes") or {}).values():
				if isinstance(caixa.get("effect_id"), str):
					citados.add(caixa["effect_id"])
	return sorted(citados)


def efeitos_dos_scripts() -> dict:
	"""Efeito → lutadores cujos scripts de quadro o pedem (attachEffect, nos dois caminhos das condições e nas
	rotinas; no estagiário, também na linha do tempo do Mario)."""
	out = {}
	for ident in ("meta_knight", "ganondorf", "estagiario"):
		d = json.loads((LUTA / ident / "lutador.json").read_text(encoding="utf-8"))
		for a in d["animacoes"].values():
			for ln in [a] + ([a["linha_mario"]] if isinstance(a.get("linha_mario"), dict) else []):
				pilha = list((ln.get("scripts") or {}).values()) + list((ln.get("rotinas") or {}).values())
				while pilha:
					for c in pilha.pop():
						if not isinstance(c, list) or not c:
							continue
						if c[0] == "attachEffect" and len(c) > 1 and isinstance(c[1], str):
							out.setdefault(c[1], set()).add(ident)
						elif c[0] == "se" and len(c) > 3:
							pilha += [c[2], c[3]]
	return out


def sons_do_estagiario() -> list:
	d = json.loads((LUTA / "estagiario" / "lutador.json").read_text(encoding="utf-8"))
	out = set()
	for g in d["golpes"].values():
		caixa = d["ataques"][g["ataque"]]["attackBoxes"][g["caixa"]]
		if isinstance(caixa.get("effectSound"), str):
			out.add(caixa["effectSound"])
	for p in d["projeteis"].values():
		for caixa in ((p.get("attack_idle") or {}).get("attackBoxes") or {}).values():
			if isinstance(caixa.get("effectSound"), str):
				out.add(caixa["effectSound"])
	# e os que os scripts da linha do tempo do Mario tocam (passos, pulo, pouso…)
	out |= LL.sons_dos_scripts(d["animacoes"], "linha_mario")
	return sorted(out | set(sons_das_fontes()))


def _golpes_com_fonte(d: dict) -> list:
	return [(r, g) for r, g in sorted(d["golpes"].items()) if "fonte" in g]


def sons_das_fontes() -> dict:
	"""Som -> DAT da fonte, para os golpes do estagiário tirados de outro lutador (rajada, carregados): os sons do
	golpe e dos scripts dele (sem vozes), que vêm junto com o golpe (design de 2026-10-30)."""
	d = json.loads((LUTA / "estagiario" / "lutador.json").read_text(encoding="utf-8"))
	out = {}
	for r, g in _golpes_com_fonte(d):
		at = d["ataques"][g["ataque"]]
		nomes = {v for k, v in at.items() if k.startswith("attackSound") and k.endswith("_id") and isinstance(v, str)}
		nomes |= {b["effectSound"] for b in (at.get("attackBoxes") or {}).values() if isinstance(b.get("effectSound"), str)}
		nomes |= LL.sons_dos_scripts({r: d["animacoes"][r]})
		for n in nomes:
			out.setdefault(n, g["fonte"]["dat"])
	return out


def efeitos_das_fontes() -> dict:
	"""Efeito -> DAT da fonte, para os golpes do estagiário tirados de outro lutador (caixas e attachEffect)."""
	d = json.loads((LUTA / "estagiario" / "lutador.json").read_text(encoding="utf-8"))
	out = {}
	for r, g in _golpes_com_fonte(d):
		at = d["ataques"][g["ataque"]]
		nomes = {b["effect_id"] for b in (at.get("attackBoxes") or {}).values() if isinstance(b.get("effect_id"), str)}
		a = d["animacoes"][r]
		pilha = list((a.get("scripts") or {}).values()) + list((a.get("rotinas") or {}).values())
		while pilha:
			for c in pilha.pop():
				if isinstance(c, list) and c and c[0] == "attachEffect" and len(c) > 1 and isinstance(c[1], str):
					nomes.add(c[1])
				elif isinstance(c, list) and c and c[0] == "se" and len(c) > 3:
					pilha += [c[2], c[3]]
		for n in nomes:
			out.setdefault(n, g["fonte"]["dat"])
	return out


def estoque_do_estagiario(alvo: tuple) -> str:
	"""Ícone de vida do estagiário: a cabeça do quadro 0 do `stand` dele (a própria skin)."""
	d = json.loads((LUTA / "estagiario" / "lutador.json").read_text(encoding="utf-8"))
	a = d["animacoes"]["stand"]
	folha = Image.open(LUTA / a["tira"]).convert("RGBA")
	q = folha.crop((0, 0, a["w"], a["h"]))
	x0, y0, x1, _y1 = q.getbbox()
	cabeca = q.crop((x0, y0, x1, y0 + 20))
	cabeca = cabeca.crop(cabeca.getbbox())
	lado = max(cabeca.size)
	quad = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
	quad.paste(cabeca, ((lado - cabeca.width) // 2, (lado - cabeca.height) // 2))
	quad = quad.resize(alvo, Image.NEAREST)
	rel = "comum/hud/estoque_estagiario.png"
	quad.save(LUTA / rel)
	return rel


def exportar_som(w, nome: str, rel: str) -> str:
	RS.exportar_som(w, nome, LUTA / rel)
	return rel


def proveniencia() -> None:
	arquivos = {}
	for p in sorted(LUTA.rglob("*")):
		if p.is_file() and p.suffix != ".import" and p.name != "REA_PROVENIENCIA.json":
			arquivos[str(p.relative_to(LUTA))] = hashlib.sha256(p.read_bytes()).hexdigest()
	evid = json.loads((ROOT / "tools/ssf2/evidencias_luta.json").read_text(encoding="utf-8"))
	todas = sorted({i for ids in evid.values() for i in ids})
	fontes = {
		"motor.json": "data/run (Utils, Character, AttackDamage, Main) — tools/ssf2/luta_motor.py",
		"palco_desk.json, desk/": "DAT66 (stage_desk) — tools/ssf2/luta_palco.py",
		"meta_knight/": "DAT162 + sons do DAT141; números de assets/rea/ssf2/chefes — tools/ssf2/luta_lutadores.py",
		"ganondorf/": "DAT230 + sons do DAT141; números de assets/rea/ssf2/chefes — tools/ssf2/luta_lutadores.py",
		"estagiario/": "atlas beheadedTerraria do res.pak do Dead Cells (skin estagiario) + números do Mario (DAT357) "
			"— tools/ssf2/luta_estagiario.py; res.pak sha256 " + _sha256_arquivo(PAK_DEAD_CELLS),
		"comum/": "DAT75 (efeitos), DAT67 (misc), DAT55 (placar), DAT202 (ícones), DAT141 (sons), DAT45 (música) — "
			"tools/ssf2/luta_extras.py",
	}
	RS.gravar_proveniencia(LUTA, fontes, arquivos, todas,
		ferramenta="tools/ssf2/luta_*.py (SWF/AVM2 e atlas decodificados pelo projeto; identidade provada pelo REA)")


def _sha256_arquivo(path: Path) -> str:
	h = hashlib.sha256()
	with open(path, "rb") as f:
		for bloco in iter(lambda: f.read(1 << 20), b""):
			h.update(bloco)
	return h.hexdigest()


def main() -> None:
	if "--placar" in sys.argv[1:]:  # só o layout do placar e as origens dos ícones de vida
		comum = json.loads((COMUM / "comum.json").read_text(encoding="utf-8"))
		with tarfile.open(X.TAR_DEFAULT) as tar:
			atualizar_placar(tar, comum)
		(COMUM / "comum.json").write_text(json.dumps(comum, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
		proveniencia()
		print("ok: placar em", COMUM / "comum.json")
		return
	comum = {"efeitos": {}, "misc": {}, "hud": {"estoque": {}}, "sons": {}, "musica": {},
		"fonte": "res://assets/rea/ssf2/fonte_hud/nimbus_black_cond_48.fnt"}
	with tarfile.open(X.TAR_DEFAULT) as tar:
		w75 = abrir(tar, "DAT75")
		dos_scripts = efeitos_dos_scripts()
		proprios = {}  # o SWF de cada chefe, aberto quando um efeito só existe nele (ex.: tele_effect no DAT162)
		comum["efeitos_omitidos"] = []
		das_fontes = efeitos_das_fontes()
		for nome in sorted(set(EFEITOS_GERAIS) | set(efeitos_citados()) | set(dos_scripts) | set(das_fontes)):
			w = w75 if nome in w75.symbols else None
			if w is None and nome in das_fontes:  # efeito de um golpe novo do estagiário: o SWF do lutador de origem
				dat = das_fontes[nome]
				if dat not in proprios:
					proprios[dat] = abrir(tar, dat)
				if nome in proprios[dat].symbols:
					w = proprios[dat]
			for ident in sorted(dos_scripts.get(nome, ())):
				if w is None and ident in LL.LUTADORES:
					if ident not in proprios:
						proprios[ident] = abrir(tar, LL.LUTADORES[ident][0])
					if nome in proprios[ident].symbols:
						w = proprios[ident]
			if w is None:
				# efeito de outro personagem (ex.: mario_coin): o motor também não o acharia numa partida destes dois
				comum["efeitos_omitidos"].append(nome)
				continue
			comum["efeitos"][nome] = grade(renderizar(w, nome), "comum/efeitos/%s.png" % nome)
			print("  efeito", nome, comum["efeitos"][nome]["quadros"])
		w67 = abrir(tar, "DAT67")
		for nome in MISC:
			comum["misc"][nome] = grade(renderizar(w67, nome), "comum/misc/%s.png" % nome)
		for nome in SONS_MISC:
			comum["sons"][nome] = exportar_som(w67, nome, "comum/sons/%s.ogg" % nome)
		for chave, (a, b) in CONTAGEM.items():
			comum["misc"][chave] = grade(renderizar(w67, "countdownTimer", range(a, b)), "comum/misc/%s.png" % chave)
		w55 = abrir(tar, "DAT55")
		comum["hud"]["contador"] = grade(renderizar(w55, "DamageCounter", [0]), "comum/hud/contador.png")
		w202 = abrir(tar, "DAT202")
		for ident, simbolo in (("meta_knight", "metaknight_stock"), ("ganondorf", "ganondorf_stock")):
			comum["hud"]["estoque"][ident] = grade(renderizar(w202, simbolo, [0]), "comum/hud/estoque_%s.png" % ident)["tira"]
		ref = Image.open(LUTA / comum["hud"]["estoque"]["meta_knight"])
		comum["hud"]["estoque"]["estagiario"] = estoque_do_estagiario(ref.size)
		atualizar_placar(tar, comum)
		w141 = abrir(tar, "DAT141")
		comum["sons_omitidos"] = []
		for nome in sorted(set(SONS) | set(sons_do_estagiario())):
			cid = w141.symbols.get(nome)
			fonte_som = sons_das_fontes().get(nome)
			if (cid is None or w141.kind(cid) != "sound") and fonte_som:  # som de um golpe novo: o SWF da fonte
				if fonte_som not in proprios:
					proprios[fonte_som] = abrir(tar, fonte_som)
				wf = proprios[fonte_som]
				if wf.symbols.get(nome) is not None and wf.kind(wf.symbols[nome]) == "sound":
					comum["sons"][nome] = exportar_som(wf, nome, "comum/sons/%s.ogg" % nome)
					continue
			if cid is None or w141.kind(cid) != "sound":
				# só os do próprio Mario (ex.: a moeda do Super Jump Punch): o estagiário não usa a identidade dele
				comum["sons_omitidos"].append(nome)
				continue
			comum["sons"][nome] = exportar_som(w141, nome, "comum/sons/%s.ogg" % nome)
		comum["musica"]["resultado"] = exportar_som(w141, "Main_battle_results", "comum/musica/Main_battle_results.ogg")
		w45 = abrir(tar, "DAT45")
		comum["musica"]["luta"] = exportar_som(w45, "Main_bgm_desk", "comum/musica/Main_bgm_desk.ogg")
	(COMUM / "comum.json").write_text(json.dumps(comum, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
	proveniencia()
	print("ok:", COMUM / "comum.json")


if __name__ == "__main__":
	main()
