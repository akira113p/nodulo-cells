#!/usr/bin/env python3
"""Fogo e fumaça originais do GTA San Andreas para a participação do CJ.

Lê, da cópia local do jogo do autor (nada é baixado):
- models/effectsPC.txd e models/particle.txd: dicionários de textura do RenderWare
  (blocos 0x16/0x15, rasters D3D8/D3D9 em DXT1/DXT3/DXT5 ou 8888) -> PNG;
- models/effects.fxp: o projeto de efeitos (texto) -> JSON com os sistemas de fogo
  ("fire", "fire_med", "fire_large", "molotov_flame"...) e cada emissor: textura, mistura,
  taxa, vida, velocidade, tamanho, cor e alfa ao longo da vida da partícula.

Saída: assets/sprites/gta_fx/*.png e data/gta_fire_fx.json.
GTA San Andreas © Rockstar Games — uso acadêmico, sem fins lucrativos (CREDITOS.md).
Uso: python3 tools/extract_gta_fx.py [pasta_do_gta]
"""
import json
import struct
import sys
from pathlib import Path

from PIL import Image

PROJECT_ROOT = Path(__file__).resolve().parents[1]
GTA = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(
    "/home/samuel/Documents/Codex/2026-10-25/cha/work/gta_sa_thirore_extracted")
OUT = PROJECT_ROOT / "assets/sprites/gta_fx"
JSON_OUT = PROJECT_ROOT / "data/gta_fire_fx.json"
SYSTEMS = ["fire", "fire_med", "fire_large", "molotov_flame", "flamethrower", "fire_car",
           "explosion_molotov", "prt_smokeII_3_expand", "smoke30lit", "riot_smoke"]


# ------------------------------------------------------------------ TXD (RenderWare)

def _chunk(d, pos):
    t, size, ver = struct.unpack_from("<III", d, pos)
    return t, size, ver, pos + 12


def _rgb565(c):
    return [((c >> 11) & 31) * 255 // 31, ((c >> 5) & 63) * 255 // 63, (c & 31) * 255 // 31]


def _dxt_colors(c0, c1, dxt1):
    a, b = _rgb565(c0), _rgb565(c1)
    cols = [a + [255], b + [255]]
    if c0 > c1 or not dxt1:
        cols += [[(2 * x + y) // 3 for x, y in zip(a, b)] + [255], [(x + 2 * y) // 3 for x, y in zip(a, b)] + [255]]
    else:
        cols += [[(x + y) // 2 for x, y in zip(a, b)] + [255], [0, 0, 0, 0]]
    return cols


def decode_dxt(data, w, h, kind):
    W, H = max(w, 4), max(h, 4)
    out = bytearray(W * H * 4)
    bs = 8 if kind == 1 else 16
    pos = 0
    for by in range(0, max(h, 4), 4):
        for bx in range(0, max(w, 4), 4):
            block = data[pos:pos + bs]
            pos += bs
            if len(block) < bs:
                break
            alpha = None
            if kind == 3:
                bits = int.from_bytes(block[:8], "little")
                alpha = [((bits >> (4 * i)) & 15) * 17 for i in range(16)]
                cb = block[8:]
            elif kind == 5:
                a0, a1 = block[0], block[1]
                bits = int.from_bytes(block[2:8], "little")
                if a0 > a1:
                    pal = [a0, a1] + [((6 - i) * a0 + (i + 1) * a1) // 7 for i in range(6)]
                else:
                    pal = [a0, a1] + [((4 - i) * a0 + (i + 1) * a1) // 5 for i in range(4)] + [0, 255]
                alpha = [pal[(bits >> (3 * i)) & 7] for i in range(16)]
                cb = block[8:]
            else:
                cb = block
            c0, c1, idx = struct.unpack_from("<HHI", cb, 0)
            cols = _dxt_colors(c0, c1, kind == 1)
            for i in range(16):
                px = list(cols[(idx >> (2 * i)) & 3])
                if alpha is not None:
                    px[3] = alpha[i]
                o = ((by + i // 4) * W + bx + i % 4) * 4
                out[o:o + 4] = bytes(px)
    return Image.frombytes("RGBA", (W, H), bytes(out)).crop((0, 0, w, h))


def read_txd(path):
    d = path.read_bytes()
    t, size, ver, pos = _chunk(d, 0)
    assert t == 0x16, f"{path} não é um TXD"
    t, ssize, _, p = _chunk(d, pos)
    count = struct.unpack_from("<H", d, p)[0]
    pos = p + ssize
    textures = {}
    for _ in range(count):
        t, tsize, _, tpos = _chunk(d, pos)
        end = tpos + tsize
        assert t == 0x15
        st, ssize, _, s = _chunk(d, tpos)
        platform = struct.unpack_from("<I", d, s)[0]
        name = d[s + 8:s + 40].split(b"\0")[0].decode("latin-1")
        raster, fmt = struct.unpack_from("<II", d, s + 72)
        w, h, depth, levels, rtype, flags = struct.unpack_from("<HHBBBB", d, s + 80)
        q = s + 88
        palette = None
        if raster & 0x2000:
            palette = d[q:q + 1024]
            q += 1024
        dsize = struct.unpack_from("<I", d, q)[0]
        data = d[q + 4:q + 4 + dsize]
        img = None
        dxt = 0
        if platform == 9:
            four = struct.pack("<I", fmt)
            dxt = {b"DXT1": 1, b"DXT3": 3, b"DXT5": 5}.get(four, 0)
        elif platform == 8:
            dxt = {1: 1, 3: 3}.get(flags, 0)
        if dxt:
            img = decode_dxt(data, w, h, dxt)
        elif palette is not None:
            img = Image.frombytes("RGBA", (w, h), b"".join(palette[i * 4:i * 4 + 4] for i in data[:w * h]))
        elif depth == 32:
            b, g, r, a = Image.frombytes("RGBA", (w, h), data[:w * h * 4]).split()
            if (raster & 0x0F00) == 0x0600:  # 888: sem alfa
                a = a.point(lambda _: 255)
            img = Image.merge("RGBA", (r, g, b, a))
        if img is not None:
            textures[name] = img
        pos = end
    return textures


# ------------------------------------------------------------------ FXP (texto)

def _num(s):
    try:
        return float(s)
    except ValueError:
        return s


def parse_fxp(path):
    """Árvore simples do effects.fxp: sistemas -> emissores -> infos -> curvas."""
    lines = [ln.strip() for ln in path.read_text(encoding="latin-1").splitlines()]
    systems = {}
    i = 0
    while i < len(lines):
        if lines[i] == "FX_SYSTEM_DATA:":
            sysd, i = _parse_system(lines, i + 1)
            systems[sysd["name"]] = sysd
        else:
            i += 1
    return systems


def _kv(line):
    k, _, v = line.partition(":")
    return k.strip(), v.strip()


def _parse_curve(lines, i):
    """FX_INTERP_DATA: LOOPED / NUM_KEYS / FX_KEYFLOAT_DATA (TIME, VAL)..."""
    assert lines[i] == "FX_INTERP_DATA:", lines[i]
    looped = int(_kv(lines[i + 1])[1])
    n = int(_kv(lines[i + 2])[1])
    i += 3
    keys = []
    for _ in range(n):
        assert lines[i] == "FX_KEYFLOAT_DATA:", lines[i]
        keys.append([float(_kv(lines[i + 1])[1]), float(_kv(lines[i + 2])[1])])
        i += 3
    return {"looped": looped, "keys": keys}, i


def _parse_system(lines, i):
    sysd = {"prims": []}
    i += 1  # versão (109)
    while i < len(lines) and not lines[i].startswith("FX_PRIM_EMITTER_DATA"):
        if lines[i]:
            k, v = _kv(lines[i])
            if k in ("NAME", "LENGTH", "PLAYMODE", "CULLDIST", "BOUNDINGSPHERE", "NUM_PRIMS"):
                sysd.setdefault(k.lower(), _num(v) if " " not in v else [float(x) for x in v.split()])
        i += 1
    for _ in range(int(sysd.get("num_prims", 0))):
        prim, i = _parse_prim(lines, i)
        sysd["prims"].append(prim)
    return sysd, i


def _parse_prim(lines, i):
    while lines[i] != "FX_PRIM_BASE_DATA:":
        i += 1
    i += 1
    prim = {"infos": {}}
    while not lines[i].startswith("NUM_INFOS"):
        if lines[i]:
            k, v = _kv(lines[i])
            prim[k.lower()] = _num(v) if k not in ("MATRIX",) else [float(x) for x in v.split()]
        i += 1
    n = int(_kv(lines[i])[1])
    i += 1
    for _ in range(n):
        while not lines[i].startswith("FX_INFO_"):
            i += 1
        kind = lines[i][len("FX_INFO_"):-len("_DATA:")].lower()
        i += 1
        info = {}
        while i < len(lines) and lines[i] and not lines[i].startswith("FX_INFO_") and not lines[i].startswith("LODSTART"):
            k, v = _kv(lines[i])
            if lines[i + 1] == "FX_INTERP_DATA:" and v == "":
                curve, i = _parse_curve(lines, i + 1)
                info[k.lower()] = curve
            else:
                info[k.lower()] = _num(v)
                i += 1
        prim["infos"][kind] = info
        while i < len(lines) and not lines[i]:
            i += 1
    while i < len(lines) and not lines[i].startswith("LODSTART"):
        i += 1
    for _ in range(2):
        if i < len(lines) and lines[i].startswith("LOD"):
            k, v = _kv(lines[i])
            prim[k.lower()] = float(v)
            i += 1
    return prim, i


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    systems = parse_fxp(GTA / "models/effects.fxp")
    chosen = {name: systems[name] for name in SYSTEMS if name in systems}
    wanted = {p.get("texture") for s in chosen.values() for p in s["prims"]}
    wanted |= {p.get(f"texture{k}") for s in chosen.values() for p in s["prims"] for k in (2, 3, 4)}
    wanted.discard("NULL")
    wanted.discard(None)
    found = {}
    for txd in ("effectsPC.txd", "particle.txd"):
        for name, img in read_txd(GTA / "models" / txd).items():
            if name in wanted and name not in found:
                img.save(OUT / f"{name}.png")
                found[name] = txd
    for name in sorted(wanted):
        print(f"  {name}: {found.get(name, 'NÃO ENCONTRADA')}")
    JSON_OUT.write_text(json.dumps({"source": "GTA San Andreas models/effects.fxp (Rockstar Games)",
                                    "textures": found, "systems": chosen}, indent=1), encoding="utf-8")
    print("ok:", len(chosen), "sistemas,", len(found), "texturas")


if __name__ == "__main__":
    main()
