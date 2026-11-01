"""Texturas do Portal do End, Creeper e Steve do jar do Minecraft (identidade provada pelo REA) e o Herobrine derivado da
skin do Steve: a lenda o define como o Steve com os olhos totalmente brancos, então só os 4 pixels dos olhos viram branco."""
import hashlib
import json
import zipfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
DESTINO = ROOT / "assets/rea/subsolo_minecraft"
BASE = "assets/minecraft/textures/"
TEXTURAS = ["block/end_portal_frame_top.png", "block/end_portal_frame_side.png", "block/end_portal_frame_eye.png", "block/obsidian.png",
            "entity/end_portal/end_portal.png", "environment/end_sky.png", "item/ender_eye.png", "entity/creeper/creeper.png",
            "entity/player/wide/steve.png", "entity/enderman/enderman.png", "entity/enderman/enderman_eyes.png", "block/sandstone.png",
            "block/lava_still.png", "block/grass_block_top.png", "block/lever.png", "block/end_stone.png", "block/netherrack.png",
            "block/anvil.png", "block/sand.png", "block/gravel.png", "block/gold_block.png", "block/diamond_block.png", "block/emerald_block.png",
            "block/cobblestone.png", "block/obsidian.png", "block/glowstone.png", "block/redstone_block.png", "block/oak_planks.png", "block/tnt_side.png", "block/tnt_top.png",
            "item/golden_apple.png", "item/apple.png", "item/emerald.png", "item/gold_ingot.png", "item/ender_pearl.png", "item/egg.png", "item/fire_charge.png",
            "item/lava_bucket.png", "item/water_bucket.png", "item/totem_of_undying.png", "item/experience_bottle.png", "item/nether_star.png", "item/diamond.png"]


def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def main() -> None:
    mc = json.loads((ROOT / "assets/rea/minecraft/REA_PROVENIENCIA.json").read_text())
    with zipfile.ZipFile(mc["origem"]) as z:
        for t in TEXTURAS:
            dst = DESTINO / t
            dst.parent.mkdir(parents=True, exist_ok=True)
            dst.write_bytes(z.read(BASE + t))
    sk = Image.open(DESTINO / "entity/player/wide/steve.png").convert("RGBA")
    for x in (9, 10, 13, 14):
        sk.putpixel((x, 12), (255, 255, 255, 255))
    out = DESTINO / "entity/player/wide/herobrine.png"
    sk.save(out)
    arquivos = {str(p.relative_to(DESTINO)): sha(p) for p in sorted(DESTINO.rglob("*")) if p.is_file() and p.suffix in (".png", ".ogg", ".json") and p.name != "REA_PROVENIENCIA.json"}
    prov = {"ferramenta": "tools/subsolo/extrair_minecraft_portal.py (jar do Minecraft; herobrine.png = steve.png com os pixels dos olhos em branco)",
            "origem": mc["origem"], "origem_sha256": mc["origem_sha256"], "evidencias": mc["evidencias"],
            "fontes": {"Minecraft 26.3.jar": {"sha256": mc["origem_sha256"]}}, "arquivos": arquivos}
    (DESTINO / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, sort_keys=True, ensure_ascii=False) + "\n")
    print(len(arquivos), "arquivos")


if __name__ == "__main__":
    main()
