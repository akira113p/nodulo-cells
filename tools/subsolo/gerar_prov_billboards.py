"""Escreve assets/rea/subsolo_elenco3d/REA_PROVENIENCIA.json: as tiras 2D do elenco 3D (ULTRAKILL e GTA SA) são renderizações
dos .glb extraídos (ver baker_billboards.gd); a origem e as evidências do REA são as dos dois jogos."""
import hashlib
import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
PASTA = RAIZ / "assets/rea/subsolo_elenco3d"
UK = json.loads((RAIZ / "assets/rea/subsolo_ultrakill/REA_PROVENIENCIA.json").read_text())
GTA = json.loads((RAIZ / "assets/rea/subsolo_gta/REA_PROVENIENCIA.json").read_text())


def sha(p: Path) -> str:
	return hashlib.sha256(p.read_bytes()).hexdigest()


arquivos = {str(p.relative_to(PASTA)): sha(p) for p in sorted(PASTA.rglob("*")) if p.is_file() and p.suffix in (".png", ".json") and p.name != "REA_PROVENIENCIA.json"}
saida = {
	"ferramenta": "tools/subsolo/baker_billboards.gd (renderiza os .glb de assets/rea/subsolo_ultrakill e subsolo_gta, extraídos e provados pelo REA, em tiras com fundo transparente)",
	"origem": "assets/rea/subsolo_ultrakill + assets/rea/subsolo_gta",
	"origem_sha256": UK["origem_sha256"],
	"evidencias": sorted(set(UK["evidencias"]) | set(GTA["evidencias"])),
	"fontes": {"ultrakill": UK["fontes"], "gta": GTA["fontes"]},
	"arquivos": arquivos,
}
(PASTA / "REA_PROVENIENCIA.json").write_text(json.dumps(saida, indent=1, ensure_ascii=False) + "\n")
print(len(arquivos), "arquivos")
