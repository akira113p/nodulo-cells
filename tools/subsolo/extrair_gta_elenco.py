#!/usr/bin/env python3
"""Elenco 3D do GTA San Andreas: CJ (o .glb que o projeto já converteu do player.img e do ped.ifp), Sweet, Ryder e Big Smoke
(sweet/ryder/smoke.dff+txd do gta3.img, convertidos com o Blender + INU Tools fixado de tools/subsolo/gta_ped_blender.py), cada um
com as animações reais do ped.ifp: a parada ("IDLE_stance", "Idlestance_fat" no Big Smoke) e o gesto ("IDLE_tired").

Uso: python3 tools/subsolo/extrair_gta_elenco.py   (precisa do blender no PATH)
"""
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ / "tools"))
import extract_gta_img as E  # noqa: E402

JOGO = Path("/home/samuel/Documents/Codex/2026-10-25/cha/work/gta_sa_thirore_extracted")
DESTINO = RAIZ / "assets/rea/subsolo_gta"
EVID = "docs/rea/subsolo_gta_evidence.json"
EVIDENCIAS = [
    "ev_7f87f7cc60f003db9d69d950145db786dcff14372f14ee2f516bfe81c0d6496f", "ev_551e0b9740bbb4db7569dcce53bc2bf6b5952daafa27ccd73f39862923092245",
    "ev_0a25dbd534b404ca2fe70cca2a408b08cf0d4ceb2172a4d2524d517a4abc052a", "ev_b7f00ab3e78b116c80a2e2a9f130e49355328223ad71473055c86ae37c648248",
    "ev_80ad94b49374b8a95ce2271a7b6f376d8fd0a096d1fe94fea08e6eff09947985", "ev_8fce24a784e69ac84f778cb1728b1506203a1dd025cebfa20442d33fbfc5035c",
]
PEDS = [("sweet", "Sweet", "IDLE_stance"), ("ryder", "Ryder", "IDLE_stance"), ("smoke", "Big Smoke", "Idlestance_fat")]
GESTO = "IDLE_tired"


def sha(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def main() -> None:
    cat = {"personagens": {}, "sons": {}}
    with tempfile.TemporaryDirectory() as tmp:
        nomes = [n + ext for n, _, _ in PEDS for ext in (".dff", ".txd")]
        E.extract_selected(JOGO / "models/gta3.img", tmp, nomes, overwrite=True)
        for pid, nome, idle in PEDS:
            pasta = DESTINO / pid
            pasta.mkdir(parents=True, exist_ok=True)
            subprocess.check_call(["blender", "--background", "--factory-startup", "--python", str(RAIZ / "tools/subsolo/gta_ped_blender.py"), "--",
                                   tmp, pid, str(pasta / (pid + ".glb")), idle, GESTO], stdout=subprocess.DEVNULL)
            info = json.loads((pasta / (pid + ".anim.json")).read_text())
            cat["personagens"][pid] = {"nome": nome, "jogo": "GTA San Andreas", "formato": "3d", "glb": "%s/%s.glb" % (pid, pid),
                                       "idle": idle, "evidencia": EVID,
                                       "gesto": {"origem": "GTA SA anim/ped.ifp: '%s' (as animações reais do ped, no .glb)" % GESTO, "clipe": GESTO,
                                                 "duracao": round(info["animacoes"][GESTO]["segundos"], 3)}}
    cj = DESTINO / "cj"
    cj.mkdir(parents=True, exist_ok=True)
    shutil.copy(RAIZ / "assets/models/gta_cameo/cj_fire_cameo.glb", cj / "cj.glb")
    anim = json.loads((RAIZ / "assets/models/gta_cameo/cj_animations.json").read_text())
    (cj / "cj.anim.json").write_text(json.dumps(anim, indent=1, ensure_ascii=False) + "\n")
    cat["personagens"]["cj"] = {"nome": "CJ", "jogo": "GTA San Andreas", "formato": "3d", "glb": "cj/cj.glb", "idle": "IDLE_tired", "evidencia": EVID,
                                "gesto": {"origem": "GTA SA anim/ped.ifp: 'IDLE_tired' (já convertida no cj_fire_cameo.glb)", "clipe": "IDLE_tired",
                                          "duracao": round(anim["animations"]["IDLE_tired"]["seconds"], 3)}}
    (DESTINO / "catalogo_gta.json").write_text(json.dumps(cat, indent=1, sort_keys=True, ensure_ascii=False) + "\n")
    fontes = {"models/gta3.img": {"sha256": sha(JOGO / "models/gta3.img")}, "models/player.img": {"sha256": sha(JOGO / "models/player.img")},
              "anim/ped.ifp": {"sha256": sha(JOGO / "anim/ped.ifp")}}
    arquivos = {str(p.relative_to(DESTINO)): sha(p) for p in sorted(DESTINO.rglob("*"))
                if p.is_file() and p.name != "REA_PROVENIENCIA.json" and not p.name.endswith(".import")}
    prov = {"ferramenta": "tools/subsolo/extrair_gta_elenco.py (DFF/TXD/IFP convertidos com Blender + INU Tools; identidade dos arquivos provada pelo REA)",
            "origem": str(JOGO), "origem_sha256": fontes["models/gta3.img"]["sha256"], "evidencias": EVIDENCIAS, "fontes": fontes, "arquivos": arquivos}
    (DESTINO / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, sort_keys=True, ensure_ascii=False) + "\n")
    print(len(cat["personagens"]), "personagens")


if __name__ == "__main__":
    main()
