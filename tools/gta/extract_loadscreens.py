#!/usr/bin/env python3
"""Telas de carregamento reais do GTA San Andreas: o mundo atrás da rachadura do GTA na
colisão de mundos (docs/superpowers/specs/2026-10-28-colisao-de-mundos-design.md).

O REA leu no gta_sa.exe as strings que o jogo usa para carregá-las ("loadscs", "loadsc%d",
"loadscs.txd", "MODELS\\TXD\\" — docs/rea/gta_loadscreens_evidence.json); os TXD são
decodificados pelo leitor do projeto (tools/extract_gta_fx.read_txd).

    python3 tools/gta/extract_loadscreens.py [pasta do GTA SA]
"""
import hashlib
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
sys.path.insert(0, str(TOOLS / "ssf2"))
import rea_ssf2  # noqa: E402
from extract_gta_fx import read_txd  # noqa: E402

GTA_DEFAULT = Path("/home/samuel/Documents/Codex/2026-10-25/cha/work/gta_sa_thirore_extracted")
OUT = rea_ssf2.ROOT / "assets/rea/gta"
TXDS = ["models/txd/LOADSCS.txd"] + ["models/txd/loadsc%d.txd" % i for i in range(15)]
EVIDENCIAS = ["ev_19cda6cb0711a1589eb4378cedb8cb86ef210224ac4ae8bf460d5fdf3340f6cf"]


def _sha(path: Path) -> str:
	return hashlib.sha256(path.read_bytes()).hexdigest()


def main(gta: Path = GTA_DEFAULT) -> None:
	exe = gta / "gta_sa.exe"
	if not exe.is_file():
		raise SystemExit("GTA SA não encontrado em %s" % gta)
	fontes = {"gta_sa.exe": {"sha256": _sha(exe)}}
	arquivos = {}
	for rel in TXDS:
		txd = gta / rel
		if not txd.is_file():
			raise SystemExit("faltou %s" % txd)
		fontes[rel] = {"sha256": _sha(txd)}
		for nome, img in sorted(read_txd(txd).items()):
			dst = OUT / "telas" / ("%s_%s.png" % (txd.stem.lower(), nome.lower()))
			dst.parent.mkdir(parents=True, exist_ok=True)
			img.save(dst)
			arquivos[str(dst.relative_to(OUT))] = _sha(dst)
	rea_ssf2.gravar_proveniencia(OUT, fontes, arquivos, EVIDENCIAS, origem=exe,
		ferramenta="tools/gta/extract_loadscreens.py (TXD decodificado pelo projeto; strings do exe provadas pelo REA)")
	print("%d telas em %s" % (len(arquivos), OUT / "telas"))


if __name__ == "__main__":
	main(Path(sys.argv[1]) if len(sys.argv) > 1 else GTA_DEFAULT)
