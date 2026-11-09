#!/usr/bin/env python3
"""Extrai do res.pak do Dead Cells (cópia da Steam do usuário) os sprites dos inimigos do combate do Subsolo.

Uso:
    python tools/combate/extrair_inimigos.py [--pak CAMINHO] [--out assets/rea/combate] [mob ...]

Para cada inimigo grava, em <out>/<mob>/, uma tira horizontal por animação (<anim>_strip.png) e um anim.json com
{anim: {frames, w, h, fps, pe}}. O quadro de cada animação é o "canvas" original do atlas (ow x oh), com o recorte
colocado em (dx, dy); os pés (a origem do Dead Cells) ficam no CENTRO do canvas, em "pe". Também grava
<out>/REA_PROVENIENCIA.json.

Só leitura do pak. Funciona no Windows (sem caminhos de Linux). Precisa de Pillow.
"""
import argparse
import hashlib
import io
import json
import os
import re
import struct
import sys
from pathlib import Path

from PIL import Image

PAK_PADRAO = os.environ.get(
    "DC_PAK", r"C:\Program Files (x86)\Steam\steamapps\common\Dead Cells\res.pak"
)
RAIZ = Path(__file__).resolve().parents[2]

# inimigo do jogo -> (atlas do Dead Cells, id do mob no data.cdb)
MOBS = {
    "zumbi": ("zombie", "Zombie"),
    "arqueiro": ("deadArcher", "Archer"),  # Arqueiro Morto-Vivo
    "granadeiro": ("grenadier", "Grenader"),
    "lacerador": ("spinner", "Spinner"),  # Lacerator (Fouetard)
    "verme": ("unstableWorm", "Worm"),  # Verme Nojento
    "corredor": ("heroTracker", "Runner"),  # Coureur; identificado pela silhueta do ícone do bestiário
    "escorpiao": ("spitter", "Scorpio"),
}
GLOW_PADRAO = 0xFFAA46

# só as animações usadas pelo combate (o resto, como escalada e rompimento, fica de fora)
ANIM_OK = re.compile(
    r"^(idle\w*|walk|run|atk\w*|shoot\w*|throw\w*|spit\w*|volte|hit|fall|stun|stunIdle|dead\w*|die\w*|death\w*|jump\w*|land|backDash|dash\w*|rise)$",
    re.I,
)


def ler_indice(f):
    assert f.read(3) == b"PAK", "não é um res.pak do Dead Cells"
    versao = f.read(1)[0]
    tam_cab, _tam_dados = struct.unpack("<ii", f.read(8))
    if versao >= 1:
        f.read(64)
    arquivos = {}

    def entrada(prefixo=""):
        b = f.read(1)
        if not b:
            return
        n = b[0]
        nome = f.read(n).decode("utf-8", errors="replace") if n else ""
        completo = f"{prefixo}/{nome}".strip("/") if prefixo or nome else ""
        flags = f.read(1)[0]
        if flags & 1:
            cont = struct.unpack("<i", f.read(4))[0]
            for _ in range(cont):
                entrada(completo)
        else:
            pos = tam_cab + (struct.unpack("<q", f.read(8))[0] if flags & 2 else struct.unpack("<i", f.read(4))[0])
            tam, _ck = struct.unpack("<ii", f.read(8))
            arquivos[completo] = (pos, tam)

    entrada()
    return arquivos


def parse_batl(dados: bytes) -> dict:
    """nome -> lista de (pagina, fidx, (x, y, w, h, dx, dy, ow, oh))"""
    if dados[:4] != b"BATL":
        raise ValueError("atlas inválido")
    pos = 4
    atlas = {}

    def texto():
        nonlocal pos
        if pos >= len(dados):
            return ""
        n = dados[pos]
        pos += 1
        if n == 0:
            return ""
        if n == 255:
            n = struct.unpack_from("<H", dados, pos)[0]
            pos += 2
        s = dados[pos : pos + n].decode("utf-8", errors="replace")
        pos += n
        return s

    while pos < len(dados):
        pagina = texto()
        if not pagina:
            break
        while pos < len(dados):
            nome = texto()
            if not nome:
                break
            if pos + 18 > len(dados):
                break
            fidx, x, y, w, h, dx, dy, ow, oh = struct.unpack_from("<9H", dados, pos)
            pos += 18
            atlas.setdefault(nome, []).append((pagina, fidx, (x, y, w, h, dx, dy, ow, oh)))
    return atlas


def agrupar(atlas: dict) -> dict:
    """animação -> lista ordenada de (pagina, caixa). Cobre os dois padrões do atlas:
    um nome com N entradas (fidx 0..N-1) ou um nome por quadro (anim_00, pasta/anim_0000)."""
    anims = {}
    for nome, itens in atlas.items():
        if len(itens) > 1:
            base = nome.split("/")[-1]
            anims.setdefault(base, []).extend((fidx, 0, pag, cx) for pag, fidx, cx in itens)
            continue
        base = nome.split("/")[-1]
        m = re.match(r"^(.*?)_?(\d+)$", base)
        if m and m.group(1):
            anims.setdefault(m.group(1), []).append((int(m.group(2)), 0, itens[0][0], itens[0][2]))
        else:
            anims.setdefault(base, []).append((0, 0, itens[0][0], itens[0][2]))
    r = {a: [(p, c) for _i, _j, p, c in sorted(v, key=lambda t: (t[0], t[1]))] for a, v in anims.items()}
    # o Windows não diferencia maiúsculas: "spitLoad" e "SpitLoad" virariam o mesmo arquivo. Fica a de mais quadros.
    por_minuscula = {}
    for a in sorted(r, key=lambda a: -len(r[a])):
        por_minuscula.setdefault(a.lower(), a)
    return {a: r[a] for a in por_minuscula.values()}


def e_magenta(r, g, b):
    return r > 90 and b > 90 and g < 0.45 * min(r, b)


def aplicar_brilho(img: Image.Image, cor: int) -> Image.Image:
    """O Dead Cells pinta de magenta puro as partes que brilham (olhos, lâminas, cauda): o jogo troca o magenta pela
    `glowInnerColor` do mob (data.cdb) em tempo de execução. Aqui isso vira a cor de verdade, mantendo o sombreado."""
    cr, cg, cb = (cor >> 16) & 255, (cor >> 8) & 255, cor & 255
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a and e_magenta(r, g, b):
                k = min(1.0, (r + b) / 510.0)
                px[x, y] = (min(255, int(cr * k)), min(255, int(cg * k)), min(255, int(cb * k)), a)
    return img


def montar_tira(frames, paginas):
    ow = max(c[6] for _p, c in frames)
    oh = max(c[7] for _p, c in frames)
    ow = max(ow, max(c[2] + c[4] for _p, c in frames))
    oh = max(oh, max(c[3] + c[5] for _p, c in frames))
    tira = Image.new("RGBA", (ow * len(frames), oh), (0, 0, 0, 0))
    for i, (pag, (x, y, w, h, dx, dy, _ow, _oh)) in enumerate(frames):
        recorte = paginas[pag].crop((x, y, x + w, y + h))
        tira.paste(recorte, (i * ow + dx, dy))
    return tira, ow, oh


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pak", default=PAK_PADRAO)
    ap.add_argument("--out", default=str(RAIZ / "assets" / "rea" / "combate"))
    ap.add_argument("mobs", nargs="*", help="subconjunto de: " + ", ".join(MOBS))
    a = ap.parse_args()
    escolhidos = a.mobs or list(MOBS)
    for m in escolhidos:
        if m not in MOBS:
            sys.exit(f"inimigo desconhecido: {m}")
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    tamanho_pak = os.path.getsize(a.pak)
    with open(a.pak, "rb") as f:
        arquivos = ler_indice(f)

        def ler(nome):
            pos, tam = arquivos[nome]
            f.seek(pos)
            return f.read(tam)

        cdb = json.loads(ler("data.cdb").decode("utf-8"))
        brilhos = {}
        for sh in cdb["sheets"]:
            if sh["name"] == "mob":
                for ln in sh["lines"]:
                    if ln.get("glowInnerColor"):
                        brilhos[ln["id"]] = int(ln["glowInnerColor"])
        prov = {"pak": os.path.basename(os.path.dirname(a.pak)) + "/res.pak", "bytes": tamanho_pak, "inimigos": {}}
        for mob in escolhidos:
            nome_atlas, id_cdb = MOBS[mob]
            brilho = brilhos.get(id_cdb, GLOW_PADRAO)
            atlas = parse_batl(ler(f"atlas/{nome_atlas}.atlas"))
            paginas = {}
            for it in atlas.values():
                for pag, _fi, _cx in it:
                    if pag not in paginas:
                        paginas[pag] = Image.open(io.BytesIO(ler(f"atlas/{pag}"))).convert("RGBA")
            anims = agrupar(atlas)
            pasta = out / mob
            pasta.mkdir(parents=True, exist_ok=True)
            meta = {}
            for anim, frames in sorted(anims.items()):
                if not ANIM_OK.match(anim):
                    continue
                tira, w, h = montar_tira(frames, paginas)
                aplicar_brilho(tira, brilho)
                tira.save(pasta / f"{anim}_strip.png")
                # os pés ficam no CENTRO do canvas (a origem do Dead Cells), não na base
                meta[anim] = {"frames": len(frames), "w": w, "h": h, "fps": 60.0, "pe": [w / 2.0, h / 2.0]}
            (pasta / "anim.json").write_text(json.dumps(meta, indent=1, ensure_ascii=False), encoding="utf-8")
            prov["inimigos"][mob] = {"atlas": f"atlas/{nome_atlas}.atlas", "mob_cdb": id_cdb, "brilho": f"#{brilho:06x}", "animacoes": sorted(meta)}
            print(f"{mob}: {len(meta)} animações -> {pasta}")
    (out / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, ensure_ascii=False), encoding="utf-8")


if __name__ == "__main__":
    main()
