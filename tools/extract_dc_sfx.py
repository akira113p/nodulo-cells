#!/usr/bin/env python3
"""Sons do Dead Cells usados no jogo, copiados do res.pak para assets/audio/dc_sfx/.

Os ".wav" do Dead Cells já são Ogg Vorbis por dentro (o REA/Ghidra mostrou que o jogo
usa a HashLink e carrega tudo como Ogg), então basta copiar os bytes com a extensão .ogg;
o Godot lê com AudioStreamOggVorbis.load_from_file.

Dead Cells © Motion Twin / Evil Empire — uso acadêmico, sem fins lucrativos (CREDITOS.md).
Uso: python3 tools/extract_dc_sfx.py
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from extract_and_reskin import PAK_PATH, PROJECT_ROOT, read_pak_index  # noqa: E402

OUT = PROJECT_ROOT / "assets/audio/dc_sfx"

# nome no jogo -> caminho no res.pak
SFX = {
    # herói
    "jump": "sfx/hero/jump.wav", "jump2": "sfx/hero/jump2.wav", "land": "sfx/hero/land.wav",
    "roll": "sfx/hero/roll.wav", "dive": "sfx/hero/stomp_air.wav", "stomp": "sfx/hero/stomp_floorbreak.wav",
    "step1": "sfx/hero/step1.wav", "step2": "sfx/hero/step2.wav", "step3": "sfx/hero/step3.wav",
    "step4": "sfx/hero/step4.wav", "duck": "sfx/hero/duck.wav", "drink": "sfx/hero/use_potion.wav",
    # portas, coleta e elevador do Banco
    "door": "sfx/inter/door_close.wav", "door_open": "sfx/inter/door_open.wav",
    "knock": "sfx/inter/door_knock.wav", "lock": "sfx/inter/door_lock1.wav",
    "pick_scroll": "sfx/inter/pick_scroll_breakglass.wav", "pick_book": "sfx/inter/pick_book.wav",
    "pick_flask": "sfx/inter/pick_flask.wav", "pick_cell": "sfx/inter/pick_precious.wav",
    "pour": "sfx/inter/use_fountain.wav", "rune_ping": "sfx/inter/rune_ping.wav",
    "elev_call": "sfx/inter/bank_elevator_call.wav", "elev_button": "sfx/inter/bank_elevator_button.wav",
    "elev_start": "sfx/inter/elevator.wav", "elev_loop": "sfx/inter/elevator_loop.wav",
    "elev_stop": "sfx/inter/elevator_stop.wav", "elev_bell": "sfx/inter/bank_elevator_bell1.wav",
    # interface e recompensas
    "ui_select": "sfx/ui/menu_select.wav", "ui_click": "sfx/ui/menu_click1.wav",
    "ui_back": "sfx/ui/menu_back.wav", "ui_error": "sfx/ui/menu_error.wav", "ui_error2": "sfx/ui/menu_error2.wav",
    "unlock": "sfx/ui/jingle_unlock.wav", "skin": "sfx/ui/menu_character_sheet.wav",
    "new_item": "sfx/ui/upgrade_new_item.wav", "jingle_win": "sfx/gpfeedback/jingle_elite_win.wav",
    "jingle_pop": "sfx/gpfeedback/jingle_elite_pop.wav", "ping": "sfx/gpfeedback/lore_room_ping.wav",
    "bonus": "sfx/gpfeedback/daily_pickbonus.wav", "perfect": "sfx/gpfeedback/perk_perfectdodge.wav",
    # ambiente: gravata ao vento, zumbido das luminárias, servidores, bebedouro
    "flag": "sfx/env/flag.wav", "lamp_hum": "sfx/env/temple_lightloop.wav",
    "electric": "sfx/env/trap_electric_loop.wav", "machine": "sfx/dist_backmachine_loop.wav",
    "fountain": "sfx/env/garden_fountain.wav",
    # músicas das salas de crossover tocando nos fliperamas
    "arcade_katana": "sfx/inter/loreroom_katanazero.wav", "arcade_terraria": "sfx/inter/loreroom_terraria_amb.wav",
    "arcade_shovel": "sfx/inter/loreroom_shovelknight_amb.wav", "arcade_ror": "sfx/inter/loreroom_ror.wav",
}
# vozes "blá-blá" dos NPCs do Dead Cells (uma família por personagem)
VOICES = ["npc_speech_taylor", "npc_speech_scribe", "npc_speech_forge", "npc_speech_collector",
          "npc_speech_lady", "npc_speech_boy", "npc_speech_mentor", "npc_speech_architect",
          "npc_speech_king", "npc_daughter_voice"]

# trilhas do próprio Dead Cells para o final "alguém tem que ficar" (assets/audio/sacrificio/)
MUSIC_OUT = PROJECT_ROOT / "assets/audio/sacrificio"
MUSIC = {
    "subsolo_tensao": "music/default/prisoncorrupt_loop.ogg",   # corredor em alarme
    "despedida": "music/default/ending_cutscene.ogg",           # despedida antes do Núcleo
    "epilogo": "music/default/toplighthouse_cutscene.ogg",      # o banco de dados voltou
}


def main():
    f = open(PAK_PATH, "rb")
    _, files = read_pak_index(f)

    def copy(src, dst):
        pos, size, _ = files[src]
        f.seek(pos)
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.write_bytes(f.read(size))

    for name, src in SFX.items():
        copy(src, OUT / f"{name}.ogg")
    count = len(SFX)
    for fam in VOICES:
        rx = re.compile(r"sfx/npc/" + re.escape(fam) + r"_?(\d+)\.wav")
        found = sorted((int(m.group(1)), p) for p in files if (m := rx.fullmatch(p)))
        for i, (_, src) in enumerate(found):
            copy(src, OUT / "voice" / f"{fam.replace('npc_speech_', '').replace('npc_', '')}_{i + 1}.ogg")
        count += len(found)
        print(f"  {fam}: {len(found)}")
    for name, src in MUSIC.items():
        copy(src, MUSIC_OUT / f"{name}.ogg")
    count += len(MUSIC)
    print("ok,", count, "sons em", OUT, "e", MUSIC_OUT)


if __name__ == "__main__":
    main()
