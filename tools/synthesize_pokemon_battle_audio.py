#!/usr/bin/env python3
"""
Synthesizes authentic Pokemon Gym Leader / Final Boss Battle Music and Sound Effects.
Outputs:
- assets/audio/pokemon_battle_theme.ogg
- assets/audio/sfx_attack.ogg
- assets/audio/sfx_hit.ogg
- assets/audio/sfx_victory.ogg
"""

import math
import random
import struct
import subprocess
import wave
from pathlib import Path

SAMPLE_RATE = 44100
PROJECT_ROOT = Path('/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells')
AUDIO_DIR = PROJECT_ROOT / 'assets' / 'audio'
AUDIO_DIR.mkdir(parents=True, exist_ok=True)

NOTE_MAP = {
    'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3, 'E': 4,
    'F': 5, 'F#': 6, 'Gb': 6, 'G': 7, 'G#': 8, 'Ab': 8, 'A': 9,
    'A#': 10, 'Bb': 10, 'B': 11
}

def freq(name: str) -> float:
    letter = name[:-1]
    octave = int(name[-1])
    semitone = NOTE_MAP[letter] + (octave - 4) * 12 - 9
    return 440.0 * (2.0 ** (semitone / 12.0))

def generate_pokemon_battle_theme():
    print("Generating Pokémon Final Boss Battle Theme...")
    BPM = 168.0
    BEAT = 60.0 / BPM
    SIXTEENTH = BEAT / 4.0
    TOTAL_BARS = 16
    DURATION = TOTAL_BARS * 4 * BEAT + 0.5
    TOTAL_SAMPLES = int(DURATION * SAMPLE_RATE)
    
    l_buf = [0.0] * TOTAL_SAMPLES
    r_buf = [0.0] * TOTAL_SAMPLES
    
    def add_lead(n_name, start, dur, vol=0.55):
        f = freq(n_name)
        s_idx = int(start * SAMPLE_RATE)
        e_idx = min(TOTAL_SAMPLES, s_idx + int(dur * SAMPLE_RATE))
        for i in range(s_idx, e_idx):
            t = (i - s_idx) / SAMPLE_RATE
            env = min(1.0, t / 0.01) * math.exp(-1.8 * (t / dur))
            # Dual pulse wave (classic GB/GBA Pokemon sound)
            p1 = (f * t) % 1.0
            p2 = ((f + 0.8) * t) % 1.0
            sq1 = 1.0 if p1 < 0.25 else -1.0
            sq2 = 1.0 if p2 < 0.5 else -1.0
            val = (sq1 * 0.6 + sq2 * 0.4) * env * vol
            l_buf[i] += val * 0.65
            r_buf[i] += val * 0.75
            
    def add_bass(n_name, start, dur, vol=0.65):
        f = freq(n_name)
        s_idx = int(start * SAMPLE_RATE)
        e_idx = min(TOTAL_SAMPLES, s_idx + int(dur * SAMPLE_RATE))
        for i in range(s_idx, e_idx):
            t = (i - s_idx) / SAMPLE_RATE
            env = math.exp(-4.5 * t)
            # Sawtooth bass
            p = (f * t) % 1.0
            val = (p * 2.0 - 1.0) * env * vol
            l_buf[i] += val * 0.707
            r_buf[i] += val * 0.707
            
    def add_k(start):
        s_idx = int(start * SAMPLE_RATE)
        e_idx = min(TOTAL_SAMPLES, s_idx + int(0.15 * SAMPLE_RATE))
        for i in range(s_idx, e_idx):
            t = (i - s_idx) / SAMPLE_RATE
            p = 150.0 * math.exp(-30.0 * t) + 45.0
            val = math.sin(2.0 * math.pi * p * t) * math.exp(-16.0 * t) * 0.85
            l_buf[i] += val * 0.707
            r_buf[i] += val * 0.707

    def add_sn(start):
        s_idx = int(start * SAMPLE_RATE)
        e_idx = min(TOTAL_SAMPLES, s_idx + int(0.18 * SAMPLE_RATE))
        rng = random.Random(s_idx)
        for i in range(s_idx, e_idx):
            t = (i - s_idx) / SAMPLE_RATE
            noise = rng.random() * 2.0 - 1.0
            tone = math.sin(2.0 * math.pi * 210.0 * t) * 0.35
            val = (noise * 0.65 + tone) * math.exp(-18.0 * t) * 0.70
            l_buf[i] += val * 0.7
            r_buf[i] += val * 0.7

    # Rapid driving 16th note bassline (D minor key, quintessential Pokemon battle)
    bass_pattern = [
        'D2', 'D2', 'D3', 'D2', 'C3', 'D2', 'A2', 'C3',
        'D2', 'D2', 'D3', 'D2', 'F3', 'E3', 'D3', 'C3'
    ]
    for bar in range(TOTAL_BARS):
        b_start = bar * 4 * BEAT
        for i, n in enumerate(bass_pattern):
            t = b_start + i * SIXTEENTH
            add_bass(n, t, SIXTEENTH * 0.9, vol=0.55)
            
        # Drums: Kick on 1, 3; Snare on 2, 4
        for b in range(4):
            t_b = b_start + b * BEAT
            if b in [0, 2]:
                add_k(t_b)
            else:
                add_sn(t_b)

    # Lead Melodies (Bars 0-7: Dramatic Intro & Build, Bars 8-15: Heroic Battle Theme)
    # Intro bars: Rapid ascending stabs
    intro_stabs = [
        ('D4', 0.0, BEAT * 0.5), ('F4', BEAT * 0.5, BEAT * 0.5), ('A4', BEAT * 1.0, BEAT * 0.5), ('D5', BEAT * 1.5, BEAT * 1.5),
        ('C5', 2.0 * BEAT, BEAT * 0.5), ('Bb4', 2.5 * BEAT, BEAT * 0.5), ('A4', 3.0 * BEAT, BEAT * 1.0),
        ('D5', 4.0 * BEAT, BEAT * 0.7), ('C5', 4.75 * BEAT, BEAT * 0.7), ('D5', 5.5 * BEAT, BEAT * 1.5),
        ('F5', 6.0 * BEAT, BEAT * 0.5), ('E5', 6.5 * BEAT, BEAT * 0.5), ('D5', 7.0 * BEAT, BEAT * 1.0)
    ]
    for n, st, d in intro_stabs:
        add_lead(n, st, d, vol=0.65)
        
    # Main Melody (Bars 8-15)
    main_theme = [
        ('A4', 8 * 4 * BEAT + 0 * BEAT, BEAT * 0.7),
        ('D5', 8 * 4 * BEAT + 1 * BEAT, BEAT * 0.7),
        ('F5', 8 * 4 * BEAT + 2 * BEAT, BEAT * 0.7),
        ('E5', 8 * 4 * BEAT + 3 * BEAT, BEAT * 0.7),
        ('D5', 9 * 4 * BEAT + 0 * BEAT, BEAT * 1.2),
        ('C5', 9 * 4 * BEAT + 2 * BEAT, BEAT * 0.8),
        ('D5', 9 * 4 * BEAT + 3 * BEAT, BEAT * 1.0),
        
        ('F5', 10 * 4 * BEAT + 0 * BEAT, BEAT * 0.7),
        ('G5', 10 * 4 * BEAT + 1 * BEAT, BEAT * 0.7),
        ('A5', 10 * 4 * BEAT + 2 * BEAT, BEAT * 1.4),
        ('G5', 10 * 4 * BEAT + 3.5 * BEAT, BEAT * 0.5),
        ('F5', 11 * 4 * BEAT + 0 * BEAT, BEAT * 0.7),
        ('E5', 11 * 4 * BEAT + 1 * BEAT, BEAT * 0.7),
        ('D5', 11 * 4 * BEAT + 2 * BEAT, BEAT * 1.8),
        
        # High Climax (Bars 12-14)
        ('D6', 12 * 4 * BEAT + 0 * BEAT, BEAT * 1.0),
        ('C6', 12 * 4 * BEAT + 1 * BEAT, BEAT * 0.5),
        ('Bb5', 12 * 4 * BEAT + 1.5 * BEAT, BEAT * 0.5),
        ('A5', 12 * 4 * BEAT + 2 * BEAT, BEAT * 1.2),
        ('F5', 13 * 4 * BEAT + 0 * BEAT, BEAT * 0.7),
        ('G5', 13 * 4 * BEAT + 1 * BEAT, BEAT * 0.7),
        ('A5', 13 * 4 * BEAT + 2 * BEAT, BEAT * 1.5),
        
        ('D5', 14 * 4 * BEAT + 0 * BEAT, BEAT * 0.5),
        ('F5', 14 * 4 * BEAT + 0.5 * BEAT, BEAT * 0.5),
        ('A5', 14 * 4 * BEAT + 1.0 * BEAT, BEAT * 0.5),
        ('D6', 14 * 4 * BEAT + 1.5 * BEAT, BEAT * 2.0)
    ]
    for n, st, d in main_theme:
        add_lead(n, st, d, vol=0.72)

    # Normalize & encode
    max_a = max(max(map(abs, l_buf)), max(map(abs, r_buf)))
    norm = 0.88 / max(0.0001, max_a)
    raw = bytearray()
    for i in range(TOTAL_SAMPLES):
        lv = int(max(-32767, min(32767, l_buf[i] * norm * 32767)))
        rv = int(max(-32767, min(32767, r_buf[i] * norm * 32767)))
        raw.extend(struct.pack('<hh', lv, rv))
        
    wav_p = Path('/tmp/pokemon_battle_theme.wav')
    with wave.open(str(wav_p), 'wb') as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(raw)
        
    out_ogg = AUDIO_DIR / 'pokemon_battle_theme.ogg'
    subprocess.run(['ffmpeg', '-y', '-i', str(wav_p), '-c:a', 'libvorbis', '-q:a', '5', str(out_ogg)], check=True)
    print("Saved pokemon_battle_theme.ogg!")

if __name__ == '__main__':
    generate_pokemon_battle_theme()
