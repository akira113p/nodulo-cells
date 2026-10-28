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
import sys
import tarfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import extract_ssf2 as X  # noqa: E402
import swf as S  # noqa: E402

ROOT = X.ROOT
OUT = ROOT / "assets/rea/ssf2"
EVIDENCIAS = Path(__file__).resolve().parent / "evidencias_colisao.json"

RECURSOS = {
	"itens": "DAT231.ssf", "pokemon": "DAT148.ssf", "efeitos": "DAT75.ssf", "audio": "DAT141.ssf",
	"misc": "DAT67.ssf", "fundos": "DAT366.ssf", "meta_knight": "DAT162.ssf", "ganondorf": "DAT230.ssf",
}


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


def gravar_proveniencia(destino: Path, fontes: dict, arquivos: dict, evidencias: list) -> None:
	"""Chamado só depois de todos os arquivos gravados: uma execução interrompida deixa a
	proveniência antiga, e o teste de hashes acusa a diferença."""
	destino.mkdir(parents=True, exist_ok=True)
	prov = {
		"ferramenta": "tools/ssf2/rea_ssf2.py (SWF decodificado pelo projeto; identidade e conteúdo provados pelo REA)",
		"origem": str(X.TAR_DEFAULT),
		"origem_sha256": _sha256_file(X.TAR_DEFAULT),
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
