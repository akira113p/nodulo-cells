#!/usr/bin/env python3
"""Inventário do que dá para recuperar do DARK.SOULS.Prepare.To.Die.Edition.v1.1.zip (truncado: 413 MiB de 1,7 GB).

O 7z lê as entradas locais do zip e recupera o começo do dvdbnd0.bdt; este script decodifica os blocos DCX (zlib) dele, conta o
que há (texturas TPF, pacotes BND3, ...) e procura os personagens do elenco (Solaire c5260, Artorias c4100, Siegmeyer c5280) por
nome dentro dos pacotes. Grava docs/subsolo/darksouls_inventario.json. Se um download completo aparecer em ~/Downloads, é só rodar
de novo: o inventário passa a achar (ou não) os .chrbnd/.flver deles.

Uso: python3 tools/subsolo/recuperar_darksouls.py [caminho do zip]
"""
import collections
import json
import mmap
import re
import struct
import subprocess
import sys
import tempfile
import zlib
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
ZIP = Path.home() / "Downloads/DARK.SOULS.Prepare.To.Die.Edition.v1.1.zip"
SAIDA = RAIZ / "docs/subsolo/darksouls_inventario.json"
ALVOS = {"Solaire": "c5260", "Artorias": "c4100", "Siegmeyer": "c5280"}


def varrer(bdt: Path) -> dict:
    f = open(bdt, "rb")
    m = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
    tipos = collections.Counter()
    ext = collections.Counter()
    achados = {k: [] for k in ALVOS}
    lidos = pos = 0
    while True:
        i = m.find(b"DCX\x00", pos)
        if i < 0:
            break
        pos = i + 4
        try:
            h = m[i:i + 0x4C]
            if h[0x28:0x2C] != b"DFLT":
                tipos["dcx_outro"] += 1
                continue
            dcs = h.find(b"DCS\x00")
            csize = struct.unpack(">II", h[dcs + 4:dcs + 12])[1]
            dca = h.find(b"DCA\x00")
            raw = zlib.decompressobj().decompress(bytes(m[i + dca + 8:i + dca + 8 + csize]))
            lidos += 1
            tipos[raw[:4].decode("latin1", "replace") if raw[:4].isascii() else "binario"] += 1
            if raw[:4] in (b"BND3", b"BND4"):
                for nome in re.findall(rb"[\w\-/\\:.]+\.(?:flver|tpf|anibnd|chrbnd|hkx|fsb|fev|msb|tae)", raw[:200000]):
                    n = nome.decode("latin1").replace("\\", "/").split("/")[-1]
                    ext[n.rsplit(".", 1)[-1]] += 1
                    for quem, cid in ALVOS.items():
                        if n.lower().startswith(cid):
                            achados[quem].append(n)
        except Exception:
            tipos["erro"] += 1
    return {"blocos_dcx_decodificados": lidos, "tipos_dos_blocos": dict(tipos.most_common()), "extensoes_nos_pacotes": dict(ext.most_common()),
            "personagens": {k: sorted(set(v)) for k, v in achados.items()}}


def main() -> None:
    zip_path = Path(sys.argv[1]) if len(sys.argv) > 1 else ZIP
    with tempfile.TemporaryDirectory() as tmp:
        saida = subprocess.run(["7z", "x", "-y", "-bso0", "-bsp0", "-o" + tmp, str(zip_path), "*/DATA/dvdbnd*.bdt", "*/DATA/*.bhd5"],
                               capture_output=True, text=True)
        bdts = sorted(Path(tmp).rglob("dvdbnd*.bdt"))
        bhd = sorted(Path(tmp).rglob("*.bhd5"))
        inv = {"arquivo": zip_path.name, "bytes_do_zip": zip_path.stat().st_size, "bdt_recuperados": {p.name: p.stat().st_size for p in bdts},
               "bhd5_encontrados": [p.name for p in bhd], "aviso_7z": (saida.stderr or saida.stdout).strip().splitlines()[-1:] or []}
        inv["varredura"] = varrer(bdts[0]) if bdts else {}
    inv["conclusao"] = ("personagens recuperados" if any(inv["varredura"].get("personagens", {}).values()) else
                        "nenhum personagem (cXXXX) no que foi recuperado; falta o download completo (os índices .bhd5 e os outros .bdt)")
    SAIDA.parent.mkdir(parents=True, exist_ok=True)
    SAIDA.write_text(json.dumps(inv, indent=1, ensure_ascii=False) + "\n")
    print(inv["conclusao"])


if __name__ == "__main__":
    main()
