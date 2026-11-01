"""Extrai do SSF2 (via as rotinas do projeto, identidade do .tar provada pelo REA) as vozes de cada lutador do elenco e o
anúncio do nome (narrator_*): assets/rea/subsolo_vozes/<id>/<n>.ogg + catalogo_vozes.json + REA_PROVENIENCIA.json."""
import hashlib
import json
import sys
import tarfile
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent / "ssf2"))
import extract_ssf2 as X  # noqa: E402
import swf as S  # noqa: E402

ROOT = X.ROOT
DESTINO = ROOT / "assets/rea/subsolo_vozes"
# id: (DAT, [sons de voz do próprio lutador], som do narrador do menu)
VOZES = {
    "mario": ("DAT357", ["mario_tauntSide", "mario_win2", "mario_grunt2"], "narrator_mario"),
    "luigi": ("DAT118", ["luigi_taunt2", "luigi_win", "luigi_grunt2"], "narrator_luigi"),
    "link": ("DAT370", ["link_grunt1", "link_victory", "link_hurt"], "narrator_link"),
    "samus": ("DAT323", ["samus_victory", "samus_gun_close"], "narrator_samus"),
    "kirby": ("DAT117", ["kirby_taunt_brawl", "kirbytauntstar", "kirby_grunt1"], "narrator_kirby"),
    "pikachu": ("DAT362", ["pika_taunt", "pika_win1", "pika_grunt1"], "narrator_pikachu"),
    "donkey_kong": ("DAT114", ["dk_taunt2", "DKVictory", "dk_grunt1"], "narrator_donkeykong"),
    "meta_knight": ("DAT162", ["mk_taunt", "mk_victory", "mk_grunt1"], "narrator_metaknight"),
    "ganondorf": ("DAT230", ["ganondorf_taunt1", "ganondorf_attackvc1", "ganondorf_victory"], "narrator_ganondorf"),
    "sonic": ("DAT35", ["sonic_taunt1", "sonic_win1", "sonic_grunt1"], "narrator_sonic"),
    "fox": ("DAT325", ["fox_taunt", "victory", "fox_grunt1"], "narrator_fox"),
    "falco": ("DAT198", ["falco_taunt", "falco_win", "falco_grunt1"], "narrator_falco"),
    "bowser": ("DAT222", ["bowser_sspec_vc", "bowser_grunt1", "bowser_jump_vc"], "narrator_bowser"),
}


def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def main() -> None:
    DESTINO.mkdir(parents=True, exist_ok=True)
    cat = {}
    with tarfile.open(X.TAR_DEFAULT) as tar:
        menu = S.SWF(S.ssf_to_swf(X.read_member(tar, "./data/data/DAT141.ssf")))
        for cid, (dat, sons, narr) in VOZES.items():
            w = S.SWF(S.ssf_to_swf(X.read_member(tar, "./data/data/%s.ssf" % dat)))
            itens = []
            for i, nome in enumerate(sons):
                d = X.export_sound(w, nome, DESTINO / cid / ("%d.ogg" % i))
                if d:
                    itens.append({"arquivo": "%s/%d.ogg" % (cid, i), "som": nome, "duracao": d})
            nd = X.export_sound(menu, narr, DESTINO / cid / "nome.ogg")
            cat[cid] = {"dat": dat, "vozes": itens, "nome": {"arquivo": "%s/nome.ogg" % cid, "som": narr, "duracao": nd} if nd else None}
            print(cid, len(itens), "vozes", "nome" if nd else "sem nome")
    (DESTINO / "catalogo_vozes.json").write_text(json.dumps(cat, indent=1, ensure_ascii=False) + "\n")
    ssf = json.loads((ROOT / "assets/rea/ssf2/REA_PROVENIENCIA.json").read_text())
    arquivos = {str(p.relative_to(DESTINO)): sha(p) for p in sorted(DESTINO.rglob("*")) if p.is_file() and p.suffix in (".ogg", ".json") and p.name != "REA_PROVENIENCIA.json"}
    prov = {"ferramenta": "tools/subsolo/extrair_vozes.py (DefineSound do SSF2 via tools/ssf2/extract_ssf2.py; identidade do .tar provada pelo REA)",
            "origem": str(X.TAR_DEFAULT), "origem_sha256": ssf["origem_sha256"], "evidencias": ssf["evidencias"],
            "fontes": {"SSF2BetaLinux.v1.4.0.1.tar": {"sha256": ssf["origem_sha256"]}}, "arquivos": arquivos}
    (DESTINO / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, sort_keys=True, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
