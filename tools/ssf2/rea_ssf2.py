#!/usr/bin/env python3
"""Assets reais do Super Smash Flash 2 para a colisão de mundos (docs/superpowers/specs/
2026-10-28-colisao-de-mundos-design.md), com proveniência por SHA-256.

O REA não abre o .tar nem decodifica SWF/AVM2: aqui se lê o .tar, tira-se a camada zlib dos
.ssf (swf.ssf_to_swf) e as ferramentas de tools/ssf2 decodificam o SWF. O REA prova a identidade
e o conteúdo de cada SWF usado (Ghidra, read_bytes nos nomes dos símbolos); os IDs ficam em
evidencias_colisao.json e os pacotes exportados em docs/rea/ssf2_<recurso>_evidence.json.

Os DATs vêm do manifesto do motor (data/run): itens, Pokémon, efeitos, áudio, misc e fundos de
menu; os dos chefes são os mesmos SWF que o REA já analisou (docs/rea/ssf2_meta_knight_evidence,
ssf2_ganondorf_evidence).

    python3 tools/ssf2/rea_ssf2.py
"""
import hashlib
import json
import struct
import sys
import tarfile
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import avm2 as A  # noqa: E402
import extract_ssf2 as X  # noqa: E402
import fonte_swf  # noqa: E402
import render as R  # noqa: E402
import swf as S  # noqa: E402

ROOT = X.ROOT
OUT = ROOT / "assets/rea/ssf2"
EVIDENCIAS = Path(__file__).resolve().parent / "evidencias_colisao.json"

RECURSOS = {
	"itens": "DAT231.ssf", "pokemon": "DAT148.ssf", "efeitos": "DAT75.ssf", "audio": "DAT141.ssf",
	"misc": "DAT67.ssf", "fundos": "DAT366.ssf", "meta_knight": "DAT162.ssf", "ganondorf": "DAT230.ssf",
}


# o que a corrupção deixa cair pelas rachaduras e o elenco do epílogo (símbolos do próprio jogo)
ITENS = ["beamsword", "bobomb", "capsule", "crate", "bumper", "energytank"]
POKEMON = ["charizard", "blastoise", "venusaur", "snorlax", "meowth", "chansey", "magikarp", "mew"]
# peças da partida (misc): escudo, escudo apanhando e a contagem de largada
PARTIDA = ["shield1", "shield1_hit", "countdownTimer"]
# o countdownTimer é o cronômetro inteiro da partida (531 quadros): 3 (0-26), 2 (29-55), 1 (59-83) e
# "GO!" em fogo (90-109), depois SUDDEN DEATH (111+) e os avisos de tempo. Só a largada vira tira,
# um quadro sim, um não (15 fps mantém a duração dos 30 fps do jogo)
TRECHOS = {"countdownTimer": (range(0, 110, 2), 15)}
# faíscas de golpe (effects) e os sons da partida (audio): anunciador, torcida, golpes, escudo, KO
EFEITOS = ["effect_hit1", "effect_hit2", "effect_hit3", "effect_hit4", "effect_heavyHit", "effect_lightHit",
	"effect_swordSlash"]
SONS = ["narrator_ready", "narrator_go", "narrator_game", "narrator_winner", "crowd_cheer", "crowd_gasp_m",
	"ssb_hit1", "ssb_hit2", "ssb_hit3", "sw_brawl_hit_S", "sw_brawl_hit_M", "sw_brawl_hit_H", "brawl_punch_s",
	"brawl_punch_m", "brawl_punch_l", "brawl_kick_m", "brawl_swing_m", "brawl_dodge", "shieldhit", "starkosound"]
# o soco na quarta parede (cena dos glitches): o "Warlock Punch" do Ganondorf, o golpe especial
# neutro ("b" no clipe do personagem; 0-50 é o golpe de frente, 51+ é a versão virada), com os sons
# do próprio golpe (carga, impacto e voz), a risada e a faísca escura do impacto
SOCO = {"recurso": "ganondorf", "simbolo": "ganondorf", "figurino": "ganondorf", "clipe": "b", "quadros": (0, "reversed"),
	"sons": ["ganondorf_nspec1", "ganondorf_nspec2", "ganondorf_nspecvc1", "ganondorf_nspecvc2", "ganondorf_heh"],
	"efeito": "effect_darkhit"}
# a fonte dos campos de texto da partida (o "P1" vermelho é um DefineEditText com ela)
FONTE_HUD = "Nimbus Sans T Black Condensed"
CHARS_HUD = "0123456789%PABCDEFGHIJKLMNOQRSTUVWXYZ!.-: "
FPS = 30
CANVAS = (1024, 1024)
BITMAP_TAGS = (6, 20, 21, 35, 36, 90)


def _sha256(data: bytes) -> str:
	return hashlib.sha256(data).hexdigest()


def abrir_tar(caminho: Path = X.TAR_DEFAULT) -> tarfile.TarFile:
	caminho = Path(caminho)
	if not caminho.is_file():
		raise SystemExit("SSF2 não encontrado em %s" % caminho)
	return tarfile.open(caminho)


def carregar(tar: tarfile.TarFile, recurso: str):
	"""SWF do recurso e a entrada de `fontes` da proveniência."""
	membro = "./data/data/" + RECURSOS[recurso]
	raw = X.read_member(tar, membro)
	data = S.ssf_to_swf(raw)
	return S.SWF(data), {"membro": membro, "ssf_sha256": _sha256(raw), "swf_sha256": _sha256(data)}


def gravar_proveniencia(destino: Path, fontes: dict, arquivos: dict, evidencias: list, origem: Path = None,
		ferramenta: str = None) -> None:
	"""Chamado só depois de todos os arquivos gravados: uma execução interrompida deixa a
	proveniência antiga, e o teste de hashes acusa a diferença. `origem` e `ferramenta` deixam
	outros jogos (GTA) usarem o mesmo formato."""
	destino.mkdir(parents=True, exist_ok=True)
	origem = Path(origem or X.TAR_DEFAULT)
	prov = {
		"ferramenta": ferramenta or "tools/ssf2/rea_ssf2.py (SWF decodificado pelo projeto; identidade e conteúdo provados pelo REA)",
		"origem": str(origem),
		"origem_sha256": _sha256_file(origem),
		"evidencias": list(evidencias),
		"fontes": fontes,
		"arquivos": dict(sorted(arquivos.items())),
	}
	(destino / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, ensure_ascii=False) + "\n")


def _sha256_file(path: Path) -> str:
	h = hashlib.sha256()
	with open(path, "rb") as f:
		for chunk in iter(lambda: f.read(1 << 20), b""):
			h.update(chunk)
	return h.hexdigest()


# --- símbolos ---------------------------------------------------------------------------------

def _renderer(w: S.SWF) -> R.Renderer:
	# 1 px da imagem = 1 px do SWF (twips / 20), origem do símbolo no centro do quadro
	return R.Renderer(w, CANVAS, (1.0 / 20.0, 0.0, 0.0, 1.0 / 20.0, CANVAS[0] / 2.0, CANVAS[1] / 2.0))


def resolver_simbolo(w: S.SWF, nome: str) -> str:
	"""O nome exato se for um MovieClip; senão o primeiro MovieClip (ordem alfabética) que começa
	com `nome` e desenha algo no quadro 0 (os nomes vizinhos costumam ser sons do mesmo personagem)."""
	cid = w.symbols.get(nome)
	if cid is not None and w.kind(cid) == "sprite":
		return nome
	r = _renderer(w)
	for cand in sorted(k for k in w.symbols if k.startswith(nome)):
		cid = w.symbols[cand]
		if w.kind(cid) == "sprite" and r.render_sprite_frame(cid, 0).getbbox():
			return cand
	raise ValueError("nenhum MovieClip desenhável para %r" % nome)


def renderizar_simbolo(w: S.SWF, nome: str, quadros=None) -> list:
	"""Quadros do MovieClip (todos, ou os de `quadros`), recortados pela mesma caixa."""
	cid = w.symbols[resolver_simbolo(w, nome)]
	r = _renderer(w)
	idx = quadros if quadros is not None else range(w.sprite(cid).frame_count)
	frames = [r.render_sprite_frame(cid, f) for f in idx]
	if not any(im.getbbox() for im in frames):
		raise ValueError("%s: nenhum quadro desenha algo (só caixas de colisão ou vazio)" % nome)
	box = X.union_bbox(frames)
	return [im.crop(box) for im in frames]


def exportar_fundos(w: S.SWF, largura_min: int = 480, destino: Path = None) -> list:
	"""Todo bitmap do recurso com largura >= largura_min, como PNG; devolve os caminhos relativos a OUT."""
	destino = destino or OUT / "fundos"
	destino.mkdir(parents=True, exist_ok=True)
	out = []
	for code, p, ln in S.iter_tags(w.data, w.body, len(w.data)):
		if code not in BITMAP_TAGS:
			continue
		cid = struct.unpack_from("<H", w.data, p)[0]
		bw, bh, px = w.bitmap(cid)
		if bw >= largura_min:
			Image.frombytes("RGBA", (bw, bh), px).save(destino / ("%d.png" % cid))
			out.append(str((destino / ("%d.png" % cid)).relative_to(OUT)))
	return out


def exportar_som(w: S.SWF, nome: str, destino: Path) -> float:
	"""DefineSound do jogo em OGG (ffmpeg); duração em segundos. Nunca pula calado."""
	dur = X.export_sound(w, nome, destino)
	if dur is None:
		raise ValueError("som %r ausente ou num formato que export_sound não converte" % nome)
	return dur


# --- chefes ----------------------------------------------------------------------------------

def _executar(w: S.SWF, sufixo: str) -> dict:
	"""Executa o método do personagem que termina em `sufixo` (as classes base SSF2GameObject/
	SSF2CollisionBoundary devolvem {}); exige exatamente um resultado não vazio."""
	achados = {}
	for payload in A.doabc_payloads(w):
		abc = A.ABC(payload)
		for m, nome in abc.method_names().items():
			if nome.endswith(sufixo) and m in abc.bodies:
				valor = A.to_plain(A.run_literal_builder(abc, abc.bodies[m]))
				if valor:
					achados[nome] = valor
	if len(achados) != 1:
		raise ValueError("esperava um %s do personagem, achei %s" % (sufixo, sorted(achados)))
	return next(iter(achados.values()))


def dados_de_golpe(w: S.SWF) -> dict:
	"""Atributos (getOwnStats) e golpes (getAttackStats) do personagem, como o jogo os monta."""
	return {"stats": _executar(w, ".getOwnStats"), "ataques": _executar(w, ".getAttackStats")}


# --- saída ------------------------------------------------------------------------------------

def _salvar(img: Image.Image, rel: str, arquivos: dict) -> None:
	path = OUT / rel
	path.parent.mkdir(parents=True, exist_ok=True)
	img.save(path)
	arquivos[rel] = _sha256_file(path)


def _salvar_tira(frames: list, rel_base: str, fps: float, arquivos: dict) -> None:
	strip, fw, fh = X.strip(frames, (0, 0) + frames[0].size)
	_salvar(strip, rel_base + "_strip.png", arquivos)
	meta = OUT / (rel_base + ".json")
	meta.write_text(json.dumps({"frames": len(frames), "w": fw, "h": fh, "fps": fps}) + "\n")
	arquivos[rel_base + ".json"] = _sha256_file(meta)


def fases_do_soco(frames: list, origem_x: int) -> dict:
	"""Fases do golpe pelos próprios quadros: o braço mais esticado à frente da origem é o pico."""
	alcance = []
	for im in frames:
		bb = im.getbbox()
		alcance.append((bb[2] - origem_x) if bb else 0)
	pico = max(range(len(frames)), key=lambda i: (alcance[i], -i))
	# o golpe começa onde o braço para de voltar: anda para trás do pico enquanto o alcance cai
	ini = pico
	while ini > 0 and alcance[ini - 1] < alcance[ini]:
		ini -= 1
	return {"windup": [0, ini], "strike": [ini, pico], "hold": pico, "recover": [pico + 1, len(frames) - 1],
		"alcance": alcance}


def punho(frame: Image.Image) -> list:
	"""Centroide dos ~12% de pixels opacos mais à frente (direita) no quadro do pico."""
	alpha = frame.getchannel("A")
	w, h = frame.size
	px = alpha.load()
	pts = [(x, y) for y in range(h) for x in range(w) if px[x, y] > 128]
	if not pts:
		return [w // 2, h // 2]
	xs = sorted(p[0] for p in pts)
	corte = xs[int(len(xs) * 0.88)]
	frente = [p for p in pts if p[0] >= corte]
	return [round(sum(p[0] for p in frente) / len(frente)), round(sum(p[1] for p in frente) / len(frente))]


def exportar_soco(tar, arquivos: dict, fontes: dict) -> None:
	w, fontes[SOCO["recurso"]] = carregar(tar, SOCO["recurso"])
	_, figurinos = X.costume_data(tar, X.engine_manifest(tar))
	looks = figurinos[SOCO["figurino"]]
	paleta = looks[next(i for i, c in enumerate(looks) if c.get("base"))]["paletteSwap"]
	main = w.symbols[SOCO["simbolo"]]
	st = X.stance_of(w, main, "stand")
	escala = (st.matrix[0] ** 2 + st.matrix[1] ** 2) ** 0.5
	frames, fps, (a, b) = X.render_anim(w, main, (SOCO["clipe"],) + SOCO["quadros"], paleta, escala)
	box = X.union_bbox(frames)
	tira, fw, fh = X.strip(frames, box)
	_salvar(tira, "soco/ganondorf_b_strip.png", arquivos)
	fases = fases_do_soco(frames, X.ORIGIN[0])
	ataque = dados_de_golpe(w)["ataques"][SOCO["clipe"]]
	meta = {"clipe": SOCO["clipe"], "quadros_no_clipe": [a, b - 1], "frames": len(frames), "w": fw, "h": fh, "fps": fps,
		"origem": [X.ORIGIN[0] - box[0], X.ORIGIN[1] - box[1]], "fases": fases,
		"punho": punho(frames[fases["hold"]].crop(box)), "ataque": ataque,
		"sons": {"carga": "ganondorf_nspec1", "impacto": "ganondorf_nspec2", "voz1": "ganondorf_nspecvc1",
			"voz2": "ganondorf_nspecvc2", "risada": "ganondorf_heh"}}
	path = OUT / "soco/ganondorf_b.json"
	path.write_text(json.dumps(meta, indent=1, ensure_ascii=False) + "\n")
	arquivos["soco/ganondorf_b.json"] = _sha256_file(path)
	for nome in SOCO["sons"]:
		rel = "soco/%s.ogg" % nome
		exportar_som(w, nome, OUT / rel)
		arquivos[rel] = _sha256_file(OUT / rel)
	_salvar_tira(renderizar_simbolo(w, SOCO["efeito"]), "soco/" + SOCO["efeito"], FPS, arquivos)


def main() -> None:
	arquivos, fontes = {}, {}
	with abrir_tar() as tar:
		w, fontes["itens"] = carregar(tar, "itens")
		for nome in ITENS:
			_salvar(renderizar_simbolo(w, nome)[0], "itens/%s.png" % nome, arquivos)
		w, fontes["pokemon"] = carregar(tar, "pokemon")
		for nome in POKEMON:
			_salvar(renderizar_simbolo(w, nome)[0], "pokemon/%s.png" % nome, arquivos)
		w, fontes["misc"] = carregar(tar, "misc")
		for nome in PARTIDA:
			quadros, fps = TRECHOS.get(nome, (None, FPS))
			_salvar_tira(renderizar_simbolo(w, nome, quadros), "partida/" + nome, fps, arquivos)
		base = OUT / "fonte_hud/nimbus_black_cond_48"
		fonte_swf.gerar_bmfont(fonte_swf.glifos_definefont3(w, FONTE_HUD), 48, base,
			fonte_swf.metricas_definefont3(w, FONTE_HUD), CHARS_HUD)
		for ext in (".fnt", ".png"):
			arquivos["fonte_hud/nimbus_black_cond_48" + ext] = _sha256_file(base.with_suffix(ext))
		w, fontes["efeitos"] = carregar(tar, "efeitos")
		for nome in EFEITOS:
			_salvar_tira(renderizar_simbolo(w, nome), "efeitos/" + nome, FPS, arquivos)
		w, fontes["audio"] = carregar(tar, "audio")
		for nome in SONS:
			rel = "sons/%s.ogg" % nome
			exportar_som(w, nome, OUT / rel)
			arquivos[rel] = _sha256_file(OUT / rel)
		for chefe in ("meta_knight", "ganondorf"):
			w, fontes[chefe] = carregar(tar, chefe)
			rel = "chefes/%s.json" % chefe
			(OUT / "chefes").mkdir(parents=True, exist_ok=True)
			(OUT / rel).write_text(json.dumps(dados_de_golpe(w), indent=1, ensure_ascii=False) + "\n")
			arquivos[rel] = _sha256_file(OUT / rel)
		exportar_soco(tar, arquivos, fontes)
		w, fontes["fundos"] = carregar(tar, "fundos")
		for rel in exportar_fundos(w):
			arquivos[rel] = _sha256_file(OUT / rel)
	evid = json.loads(EVIDENCIAS.read_text())
	gravar_proveniencia(OUT, fontes, arquivos, [ev for rec in fontes for ev in evid[rec]])
	print("%d arquivos em %s" % (len(arquivos), OUT))


if __name__ == "__main__":
	main()
