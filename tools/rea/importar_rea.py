#!/usr/bin/env python3
"""Copia para o projeto só arquivos que o REA extraiu, conferindo cada SHA-256.

O REA (`extract_artifact`) materializa o conteúdo de um jogo numa pasta temporária e
registra, na Evidence do pacote exportado (`export_evidence_bundle`), o caminho e o
SHA-256 de cada arquivo. Esta ferramenta lê esse registro, confere os bytes na pasta
de saída do REA e copia os caminhos pedidos para `destino`, gravando ao lado um
`REA_PROVENIENCIA.json` com o ID da Evidence, o hash do artefato de origem e o de
cada arquivo. Nada é lido do jogo original por fora do REA.

    python3 tools/rea/importar_rea.py docs/rea/minecraft_26.3_evidence.json.gz \\
        assets/rea/minecraft --lista tools/minecraft/arquivos_rea.txt
"""
import argparse
import gzip
import hashlib
import json
import shutil
import sys
from pathlib import Path


def load_bundle(path: Path) -> dict:
    opener = gzip.open if path.suffix == ".gz" else open
    with opener(path, "rt") as f:
        return json.load(f)


def extraction_record(bundle: dict) -> dict:
    recs = [r for r in bundle["records"] if r["operation"] == "extract_artifact"]
    if not recs:
        sys.exit("o pacote não tem um extract_artifact do REA")
    return recs[-1]


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("evidencia", type=Path, help="pacote exportado pelo REA (.json ou .json.gz)")
    ap.add_argument("destino", type=Path)
    ap.add_argument("--lista", type=Path, required=True, help="um caminho relativo por linha (# comenta)")
    ap.add_argument("--raiz", type=Path, help="pasta de saída do REA (padrão: output_root da Evidence)")
    args = ap.parse_args()

    bundle = load_bundle(args.evidencia)
    rec = extraction_record(bundle)
    res = rec["normalized_result"]
    if not res.get("containment_verified"):
        sys.exit("o REA não verificou a contenção da extração")
    root = args.raiz or Path(res["output_root"])
    hashes = {a["relative_path"]: a["sha256"] for a in res["artifacts"]}
    wanted = [l.strip() for l in args.lista.read_text().splitlines() if l.strip() and not l.startswith("#")]

    copied = {}
    for rel in wanted:
        if rel not in hashes:
            sys.exit(f"{rel}: não está entre os arquivos extraídos pelo REA")
        src = root / rel
        if not src.is_file():
            sys.exit(f"{rel}: a pasta do REA ({root}) não tem mais o arquivo; rode extract_artifact de novo")
        got = sha256(src)
        if got != hashes[rel]:
            sys.exit(f"{rel}: SHA-256 {got} difere do registrado pelo REA {hashes[rel]}")
        dst = args.destino / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, dst)
        copied[rel] = got

    subject = rec["subject"]
    origem = subject.get("local_path") or subject["name"]
    prov = {
        "ferramenta": "REA extract_artifact (rea-agents)",
        "origem": origem,
        "origem_sha256": subject["digest"]["sha256"],
        "evidencias": [rec["evidence_id"]],
        "fontes": {Path(origem).name: {
            "sha256": subject["digest"]["sha256"],
            "pacote": str(args.evidencia),
            "extracao_id": res["extraction_manifest"]["extraction_id"],
        }},
        "arquivos": copied,
    }
    (args.destino / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=2, ensure_ascii=False) + "\n")
    print(f"{len(copied)} arquivos conferidos e copiados para {args.destino}")


if __name__ == "__main__":
    main()
