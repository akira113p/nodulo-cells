"""Escreve assets/rea/subsolo_darksouls/REA_PROVENIENCIA.json: os .glb saem dos binders (chrbnd/chrtpfbdt) do índice dvdbnd0.bhd5 e
dos dados dvdbnd0.bdt do Dark Souls (hashes e evidências do REA em docs/rea/subsolo_darksouls_evidence.json)."""
import hashlib
import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
PASTA = RAIZ / "assets/rea/subsolo_darksouls"
EV = json.loads((RAIZ / "docs/rea/subsolo_darksouls_evidence.json").read_text())
DADOS = Path.home() / "Downloads/DARK.SOULS.Prepare.To.Die.Edition.v1.1/DATA"


def sha(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 22), b""):
            h.update(b)
    return h.hexdigest()


ids = [r["evidence_id"] for r in EV.get("records", []) if "evidence_id" in r]
arquivos = {str(p.relative_to(PASTA)): sha(p) for p in sorted(PASTA.rglob("*")) if p.is_file() and (p.suffix in (".glb", ".json") or p.name == "idle.png") and p.name != "REA_PROVENIENCIA.json"}  # os c*_N.png vêm do import do Godot, não entram
prov = {
    "ferramenta": "tools/subsolo/extrair_darksouls.py + baker_ds.gd (índice BHD5 e binders DCX/BND3/FLVER/TPF lidos com soulstruct; identidade dos arquivos provada pelo REA)",
    "origem": str(DADOS), "origem_sha256": sha(DADOS / "dvdbnd0.bhd5"), "evidencias": ids,
    "fontes": {"DATA/dvdbnd0.bhd5": {"sha256": sha(DADOS / "dvdbnd0.bhd5")}, "DATA/dvdbnd0.bdt": {"sha256": "5ba004380a984a08acbe7e231a26ebe5aeafba68cf2803ee76d5b73e61cfd41b"}},
    "arquivos": arquivos,
}
(PASTA / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, sort_keys=True, ensure_ascii=False) + "\n")
print(len(arquivos), "arquivos,", len(ids), "evidências")
