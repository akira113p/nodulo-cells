#!/usr/bin/env python3
"""Gera a variante "aérea" do palco Desk para as lutas do onboarding: sem a mesa, as gavetas e a caixa; ficam só as
plataformas verdes empilhadas da luminária, as duas prateleiras da parede (vermelha e azul) e a cúpula da luminária.

Lê assets/rea/ssf2/luta/palco_desk.json e desk/{fundo,frente}.png (não os altera) e escreve palco_desk_aereo.json,
desk/fundo_aereo.png e desk/frente_aereo.png. O papel de parede do fundo tem período exato de 82x84 px, então a
área da mesa é repintada com o próprio padrão (e a faixa do rodapé é refeita).
Uso: python tools/ssf2/luta_palco_aereo.py
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

LUTA = Path(__file__).resolve().parents[2] / "assets" / "rea" / "ssf2" / "luta"
PER_X, PER_Y = 82, 84  # período do papel de parede em px do png (2 px por unidade do SSF2)
# regiões da mesa em unidades do SSF2 (x0, y0, x1, y1): mesa, caixa com gavetas e grampeador
REGIOES = [(232, 468, 1400, 900), (565, 380, 1400, 900), (700, 330, 1400, 900)]
PECAS_FORA = {"staplerPlatform_32"}
ENTRADAS = {"p1": [367.6, 296.0], "p2": [778.0, 208.0]}
RENASCER = {"p1": [367.6, 100.0], "p2": [778.0, 100.0]}


def retangulos(camada: dict, largura: int, altura: int):
    k = float(camada["escala"])
    px, py = camada["pos"]
    for x0, y0, x1, y1 in REGIOES:
        a = max(0, int((x0 - px) * k)), max(0, int((y0 - py) * k))
        b = min(largura, int((x1 - px) * k)), min(altura, int((y1 - py) * k))
        if b[0] > a[0] and b[1] > a[1]:
            yield a[0], a[1], b[0], b[1]


def main() -> None:
    d = json.loads((LUTA / "palco_desk.json").read_text(encoding="utf-8"))
    camadas = {Path(c["png"]).stem: c for c in d["camadas"]}

    # fundo: repinta com o papel de parede e refaz o rodapé
    fc = camadas["fundo"]
    fundo = np.array(Image.open(LUTA / "desk" / "fundo.png").convert("RGBA"))
    ox, oy = 60, 100  # canto de um trecho limpo de parede (confirmado: período exato)
    ladrilho = fundo[oy:oy + PER_Y, ox:ox + PER_X].copy()
    original = fundo.copy()
    # linhas do rodapé: onde a coluna limpa difere do ladrilho
    col = ox + 20
    rodape = [y for y in range(fundo.shape[0]) if not np.array_equal(original[y, col], ladrilho[(y - oy) % PER_Y, (col - ox) % PER_X])
              and 1300 < y < 1500]
    for x0, y0, x1, y1 in retangulos(fc, fundo.shape[1], fundo.shape[0]):
        ys = np.arange(y0, y1)
        xs = np.arange(x0, x1)
        fundo[y0:y1, x0:x1] = ladrilho[np.ix_((ys - oy) % PER_Y, (xs - ox) % PER_X)]
        for y in rodape:
            if y0 <= y < y1:
                fundo[y, x0:x1] = original[y, ox + 20]
    Image.fromarray(fundo).save(LUTA / "desk" / "fundo_aereo.png")

    # frente: apaga a mesa (transparente)
    gc = camadas["frente"]
    frente = np.array(Image.open(LUTA / "desk" / "frente.png").convert("RGBA"))
    for x0, y0, x1, y1 in retangulos(gc, frente.shape[1], frente.shape[0]):
        frente[y0:y1, x0:x1, 3] = 0
    Image.fromarray(frente).save(LUTA / "desk" / "frente_aereo.png")

    d["camadas"] = [
        {**fc, "png": "desk/fundo_aereo.png"},
        {**gc, "png": "desk/frente_aereo.png"},
    ]
    d["superficies"] = [s for s in d["superficies"] if s["tipo"] == "plataforma" and s["peca"] not in PECAS_FORA]
    d["bordas"] = []
    d.pop("mascara_solida", None)
    d["entradas"] = ENTRADAS
    d["renascer"] = RENASCER
    (LUTA / "palco_desk_aereo.json").write_text(json.dumps(d, indent=1), encoding="utf-8")
    print("plataformas:", len(d["superficies"]), "rodapé:", len(rodape), "linhas")


if __name__ == "__main__":
    main()
