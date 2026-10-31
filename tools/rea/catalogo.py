"""assets/rea/catalogo.json: o que a colisão de mundos pode usar, em caminhos res://.

Só entram arquivos listados nas proveniências do REA (Minecraft, SSF2, GTA e as lutas do SSF2). A exceção são os
dois destroços do GTA, que o projeto já tinha extraído de effectsPC.txd antes do REA
(assets/sprites/gta_fx). Rodar de novo gera o mesmo arquivo, byte a byte.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REA = ROOT / "assets/rea"
DESTINO = REA / "catalogo.json"

ITENS_MINECRAFT = [
	"assets/minecraft/textures/item/diamond.png",
	"assets/minecraft/textures/item/emerald.png",
	"assets/minecraft/textures/block/tnt_side.png",
	"assets/minecraft/textures/block/grass_block_side.png",
]
ITENS_GTA = ["assets/sprites/gta_fx/cardebris_01.png", "assets/sprites/gta_fx/fireball6.png"]
PANORAMAS = ["assets/minecraft/textures/gui/title/background/panorama_%d.png" % i for i in range(4)]
# loadsc0 é o aviso legal; eax, nvidia e title são logotipos. Ficam as artes 1..14.
TELAS_GTA = ["telas/loadsc%d_loadsc%d.png" % (i, i) for i in range(1, 15)]


def _proveniencia(pasta: str) -> set:
	return set(json.loads((REA / pasta / "REA_PROVENIENCIA.json").read_text())["arquivos"])


def _res(pasta: str, relativo: str, listados: set) -> str:
	if relativo not in listados:
		raise SystemExit("%s/%s não está na proveniência" % (pasta, relativo))
	return "res://assets/rea/%s/%s" % (pasta, relativo)


def _strips(pasta: str, listados: set) -> dict:
	saida = {}
	for rel in sorted(r for r in listados if r.startswith(pasta + "/") and r.endswith(".json")):
		nome = Path(rel).stem
		meta = json.loads((REA / "ssf2" / rel).read_text())
		saida[nome] = dict(meta, strip=_res("ssf2", "%s/%s_strip.png" % (pasta, nome), listados))
	return saida


def _subsolo() -> dict:
	"""VFX e sons do Subsolo (assets/rea/subsolo, extraídos do res.pak do Dead Cells), em caminhos res://."""
	listados = _proveniencia("subsolo")
	bruto = json.loads((REA / "subsolo/catalogo_subsolo.json").read_text())
	saida = {"vfx": {}, "sons": {}}
	for nome, meta in bruto["vfx"].items():
		saida["vfx"][nome] = dict(meta, strip=_res("subsolo", meta["strip"], listados))
	for nome, meta in bruto["sons"].items():
		saida["sons"][nome] = dict(meta, arquivo=_res("subsolo", meta["arquivo"], listados))
	return saida


def montar() -> dict:
	mc, ssf2, gta = _proveniencia("minecraft"), _proveniencia("ssf2"), _proveniencia("gta")
	luta = _proveniencia("ssf2/luta")
	da_luta = lambda rel: _res("ssf2/luta", rel, luta)
	for caminho in ITENS_GTA:
		if not (ROOT / caminho).is_file():
			raise SystemExit("%s não existe" % caminho)
	do_ssf2 = lambda prefixo, ext: sorted(_res("ssf2", r, ssf2) for r in ssf2 if r.startswith(prefixo) and r.endswith(ext))
	return {
		"itens": {
			"minecraft": [_res("minecraft", r, mc) for r in ITENS_MINECRAFT],
			"ssf2": do_ssf2("itens/", ".png"),
			"gta": ["res://" + c for c in ITENS_GTA],
		},
		"pokemon": do_ssf2("pokemon/", ".png"),
		"partida": _strips("partida", ssf2),
		"efeitos": _strips("efeitos", ssf2),
		"sons": {Path(c).stem: c for c in do_ssf2("sons/", ".ogg")},
		"fonte_hud": do_ssf2("fonte_hud/", ".fnt")[0],
		"soco": {
			"tira": _res("ssf2", "soco/ganondorf_b_strip.png", ssf2),
			"meta": _res("ssf2", "soco/ganondorf_b.json", ssf2),
			"efeito": _strips("soco", ssf2)["effect_darkhit"],
			"sons": {Path(c).stem: c for c in do_ssf2("soco/", ".ogg")},
		},
		"mundos": {
			"minecraft": [_res("minecraft", r, mc) for r in PANORAMAS],
			"gta": [_res("gta", r, gta) for r in TELAS_GTA],
			"ssf2": do_ssf2("fundos/", ".png"),
		},
		"subsolo": _subsolo(),
		"luta": {
			"motor": da_luta("motor.json"),
			"palco": da_luta("palco_desk.json"),
			"comum": da_luta("comum/comum.json"),
			"lutadores": {i: da_luta("%s/lutador.json" % i) for i in ("estagiario", "meta_knight", "ganondorf")},
			"musica": {
				"luta": da_luta("comum/musica/Main_bgm_desk.ogg"),
				"resultado": da_luta("comum/musica/Main_battle_results.ogg"),
			},
		},
	}


def main() -> None:
	DESTINO.write_text(json.dumps(montar(), indent=1, sort_keys=True, ensure_ascii=False) + "\n")
	print(DESTINO.relative_to(ROOT))


if __name__ == "__main__":
	main()
