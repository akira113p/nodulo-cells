"""Importa os efeitos pixel CC0 baixados do OpenGameArt para assets/externos/oga_cc0 e gera o catálogo (grade de quadros por folha).
Pacotes (todos CC0, sem atribuição obrigatória; os créditos ficam em assets/externos/LICENCAS.md):
  - explosions-pack.zip (Luis Zuno / ansimuz): https://opengameart.org/content/animated-explosions
  - Free Pixel Effects Pack.zip (Free Pixel Effects Pack, 20 folhas de 100x100): https://opengameart.org/content/free-pixel-effects-pack
  - vfx_free_pack.zip (CodeManu / DavitMasia, folhas 30 fps em grade 6x5): https://opengameart.org/content/free-vfx-asset-pack
Uso: python3 tools/subsolo/importar_fx_cc0.py <pasta com os zips extraídos>  (a pasta tem explosions-pack/, *_spritesheet.png e **/30fps/Spritesheets)"""
import hashlib
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
DESTINO = ROOT / "assets/externos/oga_cc0"
# nome no jogo -> (arquivo relativo, colunas, linhas) ; None = detectar pela folha de 100x100
VFX_30FPS = {
    "impacto": "Effect_Impact_1", "golpe_grande": "Effect_BigHit_1", "golpe_pequeno": "Effect_SmallHit_1", "explosao_a": "Effect_Explosion_1",
    "explosao_b": "Effect_Explosion2_1", "kabooms": "Effect_Kabooms_1", "fogo_pontilhado": "Effect_DitheredFire_1", "fogo_rapido": "Effect_FastPixelFire_1",
    "magma": "Effect_Magma_1", "poeira_estrelas": "Effect_PuffAndStars_1", "vortice": "Effect_TheVortex_1", "anima": "Effect_Anima_1", "anel_elden": "Effect_EldenRing_1",
    "constelacao": "Effect_Constellation_1", "escudo_eletrico": "Effect_ElectricShield_1", "carregado": "Effect_Charged_1", "hipervelocidade": "Effect_Hyperspeed_1",
    "roda": "Effect_Wheel_1", "acordes": "Effect_PowerChords_1", "tentaculos": "Effect_Tentacles_1", "minhoca": "Effect_Worm_1",
}
EXPLOSOES = {"expl_1": ("explosion-1.png", 8), "expl_2": ("explosion-2.png", 8), "expl_3": ("explosion-3.png", 16), "expl_4": ("explosion-4.png", 12),
             "expl_5": ("explosion-5.png", 22), "expl_6": ("explosion-6.png", 8)}
PACOTE100 = {"magia": "1_magicspell", "magia8": "2_magic8", "fogo_azul": "3_bluefire", "lancamento": "4_casting", "acerto_magico": "5_magickahit", "chicote": "6_flamelash",
             "giro_fogo": "7_firespin", "circulo_protecao": "8_protectioncircle", "fogo_vivo": "9_brightfire", "golpe_arma": "10_weaponhit", "fogo": "11_fire",
             "nebulosa": "12_nebula", "turbilhao": "13_vortex", "fantasma": "14_phantom", "carregando": "15_loading", "sol": "16_sunburn", "feitico": "17_felspell",
             "meia_noite": "18_midnight", "congelar": "19_freezing", "bolhas_magicas": "20_magicbubbles"}


def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def vazio(im: Image.Image) -> bool:
    return im.getchannel("A").getbbox() is None


def main() -> None:
    src = Path(sys.argv[1])
    (DESTINO / "folhas").mkdir(parents=True, exist_ok=True)
    cat = {}
    for nome, (arq, quadros) in EXPLOSOES.items():
        im = Image.open(src / "explosions-pack/spritesheets" / arq).convert("RGBA")
        im.save(DESTINO / "folhas" / (nome + ".png"))
        cat[nome] = {"arquivo": "folhas/%s.png" % nome, "cols": quadros, "rows": 1, "frames": quadros, "w": im.width // quadros, "h": im.height, "fps": 14.0, "pacote": "explosions-pack"}
    for nome, base in PACOTE100.items():
        im = Image.open(src / (base + "_spritesheet.png")).convert("RGBA")
        cols, rows = im.width // 100, im.height // 100
        n = 0
        for i in range(cols * rows):
            if not vazio(im.crop(((i % cols) * 100, (i // cols) * 100, (i % cols) * 100 + 100, (i // cols) * 100 + 100))):
                n = i + 1
        im.save(DESTINO / "folhas" / (nome + ".png"))
        cat[nome] = {"arquivo": "folhas/%s.png" % nome, "cols": cols, "rows": rows, "frames": n, "w": 100, "h": 100, "fps": 18.0, "pacote": "free-pixel-effects-pack"}
    for nome, base in VFX_30FPS.items():
        p = next(src.glob("**/30fps/Spritesheets/%s_*.png" % base))
        im = Image.open(p).convert("RGBA")
        w, h = im.width // 6, im.height // 5
        im.save(DESTINO / "folhas" / (nome + ".png"))
        cat[nome] = {"arquivo": "folhas/%s.png" % nome, "cols": 6, "rows": 5, "frames": 30, "w": w, "h": h, "fps": 30.0, "pacote": "vfx-free-pack"}
    (DESTINO / "catalogo_fx.json").write_text(json.dumps(cat, indent=1, ensure_ascii=False) + "\n")
    print(len(cat), "efeitos")


if __name__ == "__main__":
    main()
