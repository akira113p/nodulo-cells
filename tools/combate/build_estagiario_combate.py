#!/usr/bin/env python3
"""Animações de combate do estagiário (atk1/atk2/atk3, arco, dano, morte, aparar).

Reaproveita a recoloração do tools/build_intern_skin.py (classe Pak: paleta trocada,
luz dos mapas de normais, cabeça menor, cinto, gravata) e lê o res.pak da Steam
(ou DC_PAK). Gera as tiras <anim>_strip.png (150x150 por quadro, pés em y=76) em
assets/sprites/skins/estagiario/ e MESCLA no anim.json existente: só adiciona as chaves
novas; as outras animações ficam intactas.

Campos extras além de frames/fps/loop/tie:
  hit      índice (0-based) do quadro do acerto = hitFrame do data.cdb menos 1 (o cdb conta
           a partir de 1: o quadro mais esticado do golpe fica em hitFrame-1);
  hit_cdb  o hitFrame original do cdb;
  alcance  pixels à frente do corpo (x=74, voltado para a direita) que o golpe atinge, do
           quadro do acerto em diante;
  fonte    animações do Dead Cells usadas.

Uso: python tools/combate/build_estagiario_combate.py [folha_de_contato.png]
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import build_intern_skin as bis  # noqa: E402  (reutiliza Pak, OUT, PROJECT_ROOT)

CENTRO_X = 74  # eixo do corpo nos quadros 150x150
PES_Y = 76     # linha dos pés (exclusiva): último pixel do sapato em y=75

# nome -> (partes [(prefixo no atlas, fatia de quadros)], fps, laço, quadros repetidos, gravata visível)
# "rep" repete quadros por índice da lista final: {índice: vezes}
ANIMS = {
    "atk1": dict(parts=[("atkBackStabberA", slice(0, 11))], fps=60, loop=False, sword=0),
    "atk2": dict(parts=[("atkBackStabberB", slice(0, 12))], fps=60, loop=False, sword=1),
    "atk3": dict(parts=[("atkSaberA", slice(0, 12))], fps=60, loop=False, sword=2),
    # puxa a corda em 9 quadros (a cada 3) e solta em 2: o tiro sai no 1º quadro de soltura
    "arco": dict(parts=[("startBow", slice(0, 25, 3)), ("startBowShoot", slice(0, 2))],
                 fps=60, loop=False, shoot=True),
    "dano": dict(parts=[("stun", slice(0, 10))], fps=60, loop=False),
    # cambaleia (lethalHit, 1 quadro) e cai (dead, 2 quadros); apoia o corpo na linha dos pés
    "morte": dict(parts=[("lethalHit", slice(0, 1)), ("lethalHit", slice(0, 1)), ("lethalHit", slice(0, 1)),
                         ("dead", slice(0, 1)), ("dead", slice(0, 1)), ("dead", slice(1, 2))],
                  fps=12, loop=False, ground=True, tie_off_from=3),
    "aparar": dict(parts=[("blockParryShield", slice(0, 1)), ("blockParryShield", slice(0, 1)),
                          ("blockParryShield", slice(0, 1)), ("blockEnd", slice(0, 9))],
                   fps=60, loop=False),
}


def cdb_sword(pak):
    """strikeChain da StartSword no data.cdb: animId, hitFrame, animSpd de cada golpe."""
    pos, size, _ = pak.files["data.cdb"]
    pak.f.seek(pos)
    cdb = json.loads(pak.f.read(size).decode("utf-8"))
    sheets = {s["name"]: s for s in cdb["sheets"]}
    for line in sheets["weapon"]["lines"]:
        if line["item"] == "StartSword":
            return line["strikeChain"]
    return []


def render_anim(pak, spec):
    frames, ties = [], []
    for part, (prefix, sl) in enumerate(spec["parts"]):
        keys = pak.keys(prefix)[sl]
        for k in keys:
            idx = len(frames)
            show_tie = idx < spec.get("tie_off_from", 10 ** 6)
            img, anchor = pak.render(k, show_tie)
            shift = 0
            if spec.get("ground"):
                bb = img.getbbox()
                shift = bb[3] - PES_Y  # sobe o corpo caído até a linha dos pés
                if shift:
                    moved = Image.new("RGBA", img.size, (0, 0, 0, 0))
                    moved.paste(img, (0, -shift))
                    img = moved
            frames.append(img)
            if anchor is None:
                ties.append([75.0, 40.0, 0])
            else:
                ties.append([round(anchor[0], 1), round(anchor[1] - shift, 1), 1 if show_tie else 0])
    return frames, ties


def alcance(frames, first):
    return max(fr.getbbox()[2] for fr in frames[first:]) - CENTRO_X


def contact_sheet(rows, path, sc=2, box=(22, 12, 138, 88)):
    w, h = (box[2] - box[0]) * sc, (box[3] - box[1]) * sc
    cols = max(len(f) for _, f, _ in rows)
    sheet = Image.new("RGBA", (cols * w + 90, len(rows) * h), (52, 56, 70, 255))
    d = ImageDraw.Draw(sheet)
    for r, (name, frames, meta) in enumerate(rows):
        d.text((4, r * h + 4), f"{name}\n{len(frames)}q {meta['fps']}fps", fill=(255, 225, 140, 255))
        for i, fr in enumerate(frames):
            x, y = 90 + i * w, r * h
            sheet.alpha_composite(fr.crop(box).resize((w, h), Image.NEAREST), (x, y))
            d.line([(x, y + (PES_Y - box[1]) * sc), (x + w, y + (PES_Y - box[1]) * sc)], fill=(60, 255, 90, 110))
            d.line([(x + (CENTRO_X - box[0]) * sc, y), (x + (CENTRO_X - box[0]) * sc, y + h)], fill=(255, 60, 60, 70))
            tie = meta["tie"][i]
            if tie[2]:
                tx, ty = x + (tie[0] - box[0]) * sc, y + (tie[1] - box[1]) * sc
                d.ellipse([tx - 2, ty - 2, tx + 2, ty + 2], outline=(80, 200, 255, 255))
            d.text((x + 2, y + 2), str(i) + ("*" if meta.get("hit") == i else ""), fill=(255, 255, 0, 255))
        # marca o fim de cada linha
    sheet.save(path)


def main():
    pak = bis.Pak()
    chain = cdb_sword(pak)
    out = bis.OUT
    anim_path = out / "anim.json"
    meta_all = json.loads(anim_path.read_text(encoding="utf-8"))
    rows = []
    for name, spec in ANIMS.items():
        frames, ties = render_anim(pak, spec)
        strip = Image.new("RGBA", (150 * len(frames), 150))
        for i, fr in enumerate(frames):
            strip.paste(fr, (i * 150, 0))
        strip.save(out / f"{name}_strip.png")
        meta = {"frames": len(frames), "fps": spec["fps"], "loop": spec["loop"], "tie": ties,
                "fonte": sorted({p for p, _ in spec["parts"]}, key=[p for p, _ in spec["parts"]].index)}
        if "sword" in spec:
            c = chain[spec["sword"]]
            assert c["animId"].lower() == spec["parts"][0][0].lower(), (c["animId"], spec["parts"][0][0])
            meta["hit_cdb"] = c["hitFrame"]
            meta["hit"] = min(c["hitFrame"] - 1, len(frames) - 1)
            meta["alcance"] = alcance(frames, meta["hit"])
        elif spec.get("shoot"):
            meta["hit"] = len(pak.keys("startBow")[spec["parts"][0][1]])  # 1º quadro de soltura
            meta["alcance"] = alcance(frames, meta["hit"])  # só a ponta do arco; a flecha é projétil
            meta["tiro"] = tiro_ponto(frames[meta["hit"]])
        elif name == "aparar":
            meta["alcance"] = alcance(frames, 3)
        meta_all[name] = meta
        rows.append((name, frames, meta))
        print(f"  {name}: {len(frames)} quadros, {meta['fps']} fps, hit={meta.get('hit')}, alcance={meta.get('alcance')}")
    anim_path.write_text(json.dumps(meta_all), encoding="utf-8")
    dest = Path(sys.argv[1]) if len(sys.argv) > 1 else bis.PROJECT_ROOT / "pixel-art" / "estagiario_combate.png"
    contact_sheet(rows, dest)
    print("folha:", dest)


def tiro_ponto(img):
    """Ponto de saída da flecha: centro dos pixels do arco (laranja) no quadro de soltura."""
    px = img.load()
    pts = [(x, y) for y in range(150) for x in range(150)
           if px[x, y][3] and px[x, y][0] > 170 and px[x, y][1] < 130 and px[x, y][2] < 110]
    if not pts:
        return [96.0, 44.0]
    return [round(sum(p[0] for p in pts) / len(pts), 1), round(sum(p[1] for p in pts) / len(pts), 1)]


if __name__ == "__main__":
    main()
