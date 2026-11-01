#!/usr/bin/env python3
"""Trilhas do Dead Cells por andar, copiadas do res.pak para assets/rea/dc_musica/ (o mesmo arquivo que já alimenta os efeitos).

As faixas do Dead Cells já são Ogg Vorbis por dentro; basta copiar os bytes. A origem, o SHA-256 do res.pak, o de cada faixa e as
evidências do REA ficam em assets/rea/dc_musica/REA_PROVENIENCIA.json (o teste tests/test_rea_proveniencia.py confere).
Dead Cells © Motion Twin / Evil Empire — uso acadêmico, sem fins lucrativos (CREDITOS.md).
Uso: python3 tools/extrair_dc_musica.py
"""
import hashlib
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from extract_and_reskin import PAK_PATH, PROJECT_ROOT, read_pak_index  # noqa: E402

OUT = PROJECT_ROOT / "assets/rea/dc_musica"
EVIDENCIA = PROJECT_ROOT / "docs/rea/deadcells_zip_evidence.json"

# nome no jogo -> caminho no res.pak
FAIXAS = {
    "recepcao": "music/default/bank_shop.ogg",            # o Banco, calmo (Térreo)
    "open_space": "music/cv/bank_loop.ogg",               # o Banco, em movimento (1º andar)
    "laboratorio": "music/retro/bank_shop.ogg",           # a versão retrô do Banco (2º andar, fliperamas)
    "seguranca": "music/retro/clocktower.ogg",            # a Torre do Relógio (3º andar, Meta Knight)
    "crise": "music/default/dc_eliteloops.ogg",           # elite (4º andar, Ganondorf)
    "diretoria": "music/cv/throne.ogg",                   # o trono (5º andar)
    "colecionador_intro": "music/cv/boss_collector1_intro.ogg",  # o duelo do Colecionador
    "colecionador_loop": "music/cv/boss_collector1_loop.ogg",
}


def sha256(dados: bytes) -> str:
    return hashlib.sha256(dados).hexdigest()


def sha256_arquivo(caminho: str) -> str:
    h = hashlib.sha256()
    with open(caminho, "rb") as f:
        for bloco in iter(lambda: f.read(1 << 20), b""):
            h.update(bloco)
    return h.hexdigest()


def main():
    f = open(PAK_PATH, "rb")
    _, files = read_pak_index(f)
    OUT.mkdir(parents=True, exist_ok=True)
    arquivos = {}
    for nome, src in FAIXAS.items():
        pos, size, _ = files[src]
        f.seek(pos)
        dados = f.read(size)
        assert dados[:4] == b"OggS", src
        (OUT / f"{nome}.ogg").write_bytes(dados)
        arquivos[f"{nome}.ogg"] = sha256(dados)
        print(f"  {nome}: {size / 1e6:.1f} MB  <- {src}")
    evidencias = []
    if EVIDENCIA.exists():
        registros = json.loads(EVIDENCIA.read_text()).get("records", [])
        evidencias = [r["evidence_id"] for r in registros if "evidence_id" in r][:3]
    prov = {
        "ferramenta": "tools/extrair_dc_musica.py (leitor do res.pak do Dead Cells; identidade do jogo provada pelo REA)",
        "origem": PAK_PATH,
        "origem_sha256": sha256_arquivo(PAK_PATH),
        "evidencias": evidencias,
        "fontes": FAIXAS,
        "arquivos": arquivos,
    }
    (OUT / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, ensure_ascii=False) + "\n")
    print("ok,", len(FAIXAS), "faixas em", OUT)


if __name__ == "__main__":
    main()
