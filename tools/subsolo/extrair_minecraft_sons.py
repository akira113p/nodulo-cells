"""Sons do Minecraft instalado (índice de assets do launcher -> objetos por hash) para o Subsolo: pavio e chiado do Creeper,
Enderman, portal do End e olhos de Ender, passos, sino e o ambiente de caverna (o som clássico da lenda do Herobrine).
Copia para assets/rea/subsolo_minecraft/sons e atualiza a proveniência dessa pasta."""
import hashlib
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MC = Path.home() / ".minecraft/assets"
DESTINO = ROOT / "assets/rea/subsolo_minecraft"
# nome: alternativas (nomes mudam entre versões do índice)
SONS = {
    "creeper_pavio": ["minecraft/sounds/entity/creeper/primed.ogg", "minecraft/sounds/random/fuse.ogg"],
    "creeper_chiado": ["minecraft/sounds/mob/creeper/say1.ogg", "minecraft/sounds/entity/creeper/say1.ogg"],
    "enderman_olhar": ["minecraft/sounds/mob/endermen/stare.ogg", "minecraft/sounds/entity/enderman/stare.ogg"],
    "enderman_teleporte": ["minecraft/sounds/mob/endermen/portal.ogg", "minecraft/sounds/entity/enderman/teleport1.ogg"],
    "portal_ativa": ["minecraft/sounds/block/end_portal/endportal.ogg"],
    "olho_ender_1": ["minecraft/sounds/block/end_portal/eyeplace1.ogg"],
    "olho_ender_2": ["minecraft/sounds/block/end_portal/eyeplace2.ogg"],
    "olho_ender_3": ["minecraft/sounds/block/end_portal/eyeplace3.ogg"],
    "passo_grama_1": ["minecraft/sounds/block/grass/step1.ogg", "minecraft/sounds/step/grass1.ogg"],
    "passo_grama_2": ["minecraft/sounds/block/grass/step2.ogg", "minecraft/sounds/step/grass2.ogg"],
    "sino": ["minecraft/sounds/block/bell/bell_use01.ogg"],
    "caverna_1": ["minecraft/sounds/ambient/cave/cave1.ogg", "minecraft/sounds/ambient/cave/cave1.ogg"],
    "explosao": ["minecraft/sounds/random/explode1.ogg", "minecraft/sounds/entity/generic/explode1.ogg", "minecraft/sounds/entity/generic/explode.ogg"],
    "explosao_2": ["minecraft/sounds/random/explode2.ogg", "minecraft/sounds/entity/generic/explode2.ogg", "minecraft/sounds/entity/generic/explode1.ogg"],
    "bigorna": ["minecraft/sounds/random/anvil_land.ogg", "minecraft/sounds/block/anvil/land.ogg"],
    "xp": ["minecraft/sounds/random/orb.ogg", "minecraft/sounds/entity/experience_orb/pickup1.ogg"],
    "comer": ["minecraft/sounds/random/eat1.ogg", "minecraft/sounds/entity/generic/eat1.ogg"],
    "pedra_quebra": ["minecraft/sounds/dig/stone1.ogg", "minecraft/sounds/block/stone/break1.ogg"],
    "dano": ["minecraft/sounds/damage/hit1.ogg", "minecraft/sounds/entity/player/hurt.ogg", "minecraft/sounds/random/classic_hurt.ogg"],
    "caverna_2": ["minecraft/sounds/ambient/cave/cave5.ogg", "minecraft/sounds/ambient/cave/cave2.ogg"],
}


def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def main() -> None:
    indices = [json.loads(p.read_text())["objects"] for p in sorted((MC / "indexes").glob("*.json"), key=lambda p: -p.stat().st_size)]
    (DESTINO / "sons").mkdir(parents=True, exist_ok=True)
    origem = {}
    for nome, alternativas in SONS.items():
        achou = False
        for chave in alternativas:
            for idx in indices:
                if chave in idx:
                    h = idx[chave]["hash"]
                    src = MC / "objects" / h[:2] / h
                    if src.exists():
                        shutil.copyfile(src, DESTINO / "sons" / (nome + ".ogg"))
                        origem[nome] = {"chave": chave, "hash_sha1": h}
                        achou = True
                        break
            if achou:
                break
        print(nome, "ok" if achou else "NÃO ENCONTRADO")
    prov_p = DESTINO / "REA_PROVENIENCIA.json"
    prov = json.loads(prov_p.read_text())
    for p in sorted((DESTINO / "sons").glob("*.ogg")):
        prov["arquivos"]["sons/" + p.name] = sha(p)
    prov["fontes"]["assets do launcher (objetos por hash)"] = origem
    prov["ferramenta"] = prov["ferramenta"].split(" + sons")[0] + " + sons (tools/subsolo/extrair_minecraft_sons.py: objetos do ~/.minecraft/assets, do mesmo Minecraft instalado)"
    (DESTINO / "catalogo_sons.json").write_text(json.dumps(origem, indent=1) + "\n")
    prov["arquivos"]["catalogo_sons.json"] = sha(DESTINO / "catalogo_sons.json")
    prov_p.write_text(json.dumps(prov, indent=1, sort_keys=True, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
