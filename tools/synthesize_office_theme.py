#!/usr/bin/env python3
"""
Synthesizer for the iconic 'The Office' theme song by The Scrantones / James Ferguson.
Generates an authentic 18-second stereo audio rendition featuring:
- Bouncy acoustic piano with hammer attack and rich harmonics
- Expressive reed accordion / melodica lead with authentic vibrato and dual-reed detuning
- Pumping rock bass guitar
- Driving drum kit (punchy kick, crisp snare with sizzle, tight hi-hats, and splash crash)
Outputs 'assets/audio/office_theme.ogg' and 'assets/audio/scranton_intro_v3.ogg'.
"""

import math
import random
import struct
import subprocess
import wave
from pathlib import Path

SAMPLE_RATE = 44100
BPM = 178.0
BEAT_DUR = 60.0 / BPM          # ~0.33708 s
EIGHTH_DUR = BEAT_DUR / 2.0    # ~0.16854 s
SIXTEENTH_DUR = BEAT_DUR / 4.0 # ~0.08427 s
TOTAL_BARS = 14
TOTAL_DURATION = TOTAL_BARS * 4 * BEAT_DUR + 2.5 # ~21.5 seconds

TOTAL_SAMPLES = int(TOTAL_DURATION * SAMPLE_RATE)
left_buf = [0.0] * TOTAL_SAMPLES
right_buf = [0.0] * TOTAL_SAMPLES

# Frequencies of notes
NOTE_MAP = {
    'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3, 'E': 4,
    'F': 5, 'F#': 6, 'Gb': 6, 'G': 7, 'G#': 8, 'Ab': 8, 'A': 9,
    'A#': 10, 'Bb': 10, 'B': 11
}

def freq(name: str) -> float:
    letter = name[:-1]
    octave = int(name[-1])
    semitone = NOTE_MAP[letter] + (octave - 4) * 12 - 9 # A4 = 0
    return 440.0 * (2.0 ** (semitone / 12.0))

def add_piano_note(note_name: str, start_time: float, duration: float, volume: float = 0.5, pan: float = -0.15):
    f = freq(note_name)
    start_s = int(start_time * SAMPLE_RATE)
    num_s = int((duration + 0.35) * SAMPLE_RATE)
    end_s = min(TOTAL_SAMPLES, start_s + num_s)
    
    pan_l = math.cos((pan + 1.0) * math.pi / 4.0)
    pan_r = math.sin((pan + 1.0) * math.pi / 4.0)

    for i in range(start_s, end_s):
        t = (i - start_s) / SAMPLE_RATE
        # Envelope: sharp attack, decay, exponential release
        if t < 0.005:
            env = t / 0.005
        else:
            env = math.exp(-3.2 * t)
        
        # Piano timbre: fundamental + 2nd, 3rd, 4th, 5th harmonics + slight inharmonicity
        val = (
            math.sin(2.0 * math.pi * f * t) * 1.0 +
            math.sin(2.0 * math.pi * f * 2.002 * t) * 0.55 +
            math.sin(2.0 * math.pi * f * 3.006 * t) * 0.28 +
            math.sin(2.0 * math.pi * f * 4.012 * t) * 0.14 +
            math.sin(2.0 * math.pi * f * 5.02 * t) * 0.07
        ) * env * volume
        
        left_buf[i] += val * pan_l
        right_buf[i] += val * pan_r

def add_accordion_note(note_name: str, start_time: float, duration: float, volume: float = 0.65, pan: float = 0.15):
    f = freq(note_name)
    start_s = int(start_time * SAMPLE_RATE)
    num_s = int((duration + 0.1) * SAMPLE_RATE)
    end_s = min(TOTAL_SAMPLES, start_s + num_s)
    
    pan_l = math.cos((pan + 1.0) * math.pi / 4.0)
    pan_r = math.sin((pan + 1.0) * math.pi / 4.0)
    
    detune = 1.6 # Hz beating between dual reeds
    f1 = f
    f2 = f + detune

    for i in range(start_s, end_s):
        t = (i - start_s) / SAMPLE_RATE
        # ADSR Envelope for accordion bellows
        if t < 0.025:
            env = t / 0.025
        elif t < duration:
            env = 0.95 + 0.05 * math.sin(t * 12.0)
        else:
            rel_t = t - duration
            env = max(0.0, 0.95 * (1.0 - rel_t / 0.1))
        
        # Natural vibrato after 0.12 seconds
        vib = 0.0
        if t > 0.12:
            vib = math.sin(2.0 * math.pi * 5.6 * (t - 0.12)) * 0.015 * f
        
        # Reed organ pulse waveform with odd harmonics
        cur_f1 = f1 + vib
        cur_f2 = f2 + vib
        p1 = (cur_f1 * t) % 1.0
        p2 = (cur_f2 * t) % 1.0
        
        wave1 = (p1 - 0.5) * 2.0 if p1 < 0.5 else (0.5 - p1) * 2.0
        wave2 = (p2 - 0.5) * 2.0 if p2 < 0.5 else (0.5 - p2) * 2.0
        # Add square edge
        sq1 = 1.0 if p1 < 0.5 else -1.0
        sq2 = 1.0 if p2 < 0.5 else -1.0
        
        sound = ((wave1 + wave2) * 0.6 + (sq1 + sq2) * 0.4) * env * volume
        left_buf[i] += sound * pan_l
        right_buf[i] += sound * pan_r

def add_bass_note(note_name: str, start_time: float, duration: float, volume: float = 0.7):
    f = freq(note_name)
    start_s = int(start_time * SAMPLE_RATE)
    num_s = int((duration + 0.2) * SAMPLE_RATE)
    end_s = min(TOTAL_SAMPLES, start_s + num_s)
    
    for i in range(start_s, end_s):
        t = (i - start_s) / SAMPLE_RATE
        if t < 0.008:
            env = t / 0.008
        else:
            env = math.exp(-3.5 * t)
        
        # Warm punchy bass
        val = (
            math.sin(2.0 * math.pi * f * t) * 1.0 +
            math.sin(2.0 * math.pi * f * 2.0 * t) * 0.6 +
            math.sin(2.0 * math.pi * f * 3.0 * t) * 0.25
        ) * env * volume
        
        left_buf[i] += val * 0.707
        right_buf[i] += val * 0.707

def add_kick(start_time: float, volume: float = 0.85):
    start_s = int(start_time * SAMPLE_RATE)
    num_s = int(0.18 * SAMPLE_RATE)
    end_s = min(TOTAL_SAMPLES, start_s + num_s)
    
    for i in range(start_s, end_s):
        t = (i - start_s) / SAMPLE_RATE
        pitch = 145.0 * math.exp(-24.0 * t) + 48.0
        env = math.exp(-14.0 * t)
        val = math.sin(2.0 * math.pi * pitch * t) * env * volume
        left_buf[i] += val * 0.707
        right_buf[i] += val * 0.707

def add_snare(start_time: float, volume: float = 0.75):
    start_s = int(start_time * SAMPLE_RATE)
    num_s = int(0.22 * SAMPLE_RATE)
    end_s = min(TOTAL_SAMPLES, start_s + num_s)
    
    rng = random.Random(start_s)
    for i in range(start_s, end_s):
        t = (i - start_s) / SAMPLE_RATE
        noise = (rng.random() * 2.0 - 1.0)
        body = math.sin(2.0 * math.pi * 185.0 * t) * math.exp(-18.0 * t) * 0.4
        snap = noise * math.exp(-15.0 * t) * 0.65
        val = (body + snap) * volume
        left_buf[i] += val * 0.72
        right_buf[i] += val * 0.68

def add_hihat(start_time: float, volume: float = 0.35, open_dur: float = 0.05):
    start_s = int(start_time * SAMPLE_RATE)
    num_s = int(open_dur * SAMPLE_RATE)
    end_s = min(TOTAL_SAMPLES, start_s + num_s)
    
    rng = random.Random(start_s)
    for i in range(start_s, end_s):
        t = (i - start_s) / SAMPLE_RATE
        noise = (rng.random() * 2.0 - 1.0)
        env = math.exp(-t / (open_dur * 0.35))
        val = noise * env * volume
        left_buf[i] += val * 0.6
        right_buf[i] += val * 0.8

def add_crash(start_time: float, volume: float = 0.65):
    start_s = int(start_time * SAMPLE_RATE)
    num_s = int(2.2 * SAMPLE_RATE)
    end_s = min(TOTAL_SAMPLES, start_s + num_s)
    
    rng = random.Random(start_s)
    for i in range(start_s, end_s):
        t = (i - start_s) / SAMPLE_RATE
        noise = (rng.random() * 2.0 - 1.0)
        metallic = (
            math.sin(2.0 * math.pi * 5800.0 * t) * 0.2 +
            math.sin(2.0 * math.pi * 8300.0 * t) * 0.2
        )
        env = math.exp(-2.2 * t)
        val = (noise * 0.8 + metallic * 0.2) * env * volume
        left_buf[i] += val * 0.707
        right_buf[i] += val * 0.707

def compose_office_theme():
    print("Composing 'The Office' Theme...")
    
    # --- PART 1: Bars 0-3 (Intro Piano Solo) ---
    # Chords: G (Bar 0), Em (Bar 1), C (Bar 2), D (Bar 3)
    bar_chords = [
        # (chord_name, bass_notes, arpeggio_notes)
        ('G', ['G2', 'G3'], ['D5', 'B4', 'G4', 'D4', 'D5', 'B4', 'G4', 'D4']),
        ('Em', ['E2', 'E3'], ['D5', 'B4', 'G4', 'E4', 'D5', 'B4', 'G4', 'E4']),
        ('C', ['C2', 'C3'], ['E5', 'C5', 'G4', 'E4', 'E5', 'C5', 'G4', 'E4']),
        ('D', ['D2', 'D3'], ['D5', 'B4', 'F#4', 'D4', 'G4', 'A4', 'B4', 'C5'])
    ]
    
    for bar_idx, (cname, bass, arp) in enumerate(bar_chords):
        bar_start = bar_idx * 4 * BEAT_DUR
        # Left Hand Staccato Chords
        for beat in range(4):
            t = bar_start + beat * BEAT_DUR
            if beat in [0, 2]:
                add_piano_note(bass[0], t, EIGHTH_DUR * 1.2, volume=0.45)
                add_piano_note(bass[1], t, EIGHTH_DUR * 1.2, volume=0.40)
            else:
                if cname == 'G':
                    add_piano_note('B3', t, EIGHTH_DUR, volume=0.35)
                    add_piano_note('D4', t, EIGHTH_DUR, volume=0.35)
                elif cname == 'Em':
                    add_piano_note('G3', t, EIGHTH_DUR, volume=0.35)
                    add_piano_note('B3', t, EIGHTH_DUR, volume=0.35)
                elif cname == 'C':
                    add_piano_note('E3', t, EIGHTH_DUR, volume=0.35)
                    add_piano_note('G3', t, EIGHTH_DUR, volume=0.35)
                elif cname == 'D':
                    add_piano_note('F#3', t, EIGHTH_DUR, volume=0.35)
                    add_piano_note('A3', t, EIGHTH_DUR, volume=0.35)
        # Right Hand Bouncy 8th Notes
        for i, n in enumerate(arp):
            t = bar_start + i * EIGHTH_DUR
            add_piano_note(n, t, EIGHTH_DUR * 0.92, volume=0.55)

    # --- PART 2: Bars 4-11 (Full Band & Accordion Lead!) ---
    accordion_melody = [
        # Bar 4 (G): D5 (sustained), B4, D5, E5, D5, B4, G4
        ('D5', 4.0, 1.2, 0.75),
        ('B4', 4.0 + 4 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.70),
        ('D5', 4.0 + 5 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.70),
        ('E5', 4.0 + 6 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.72),
        ('D5', 4.0 + 7 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.70),
        
        # Bar 5 (Em): B4, G4, A4, B4, C5, B4, A4, G4
        ('B4', 5.0 + 0 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.68),
        ('G4', 5.0 + 1 * EIGHTH_DUR, EIGHTH_DUR * 1.4, 0.72),
        ('A4', 5.0 + 3 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.68),
        ('B4', 5.0 + 4 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.70),
        ('C5', 5.0 + 5 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.72),
        ('B4', 5.0 + 6 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.70),
        ('A4', 5.0 + 7 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.68),
        
        # Bar 6 (C): E5 (sustained), D5, C5, B4, A4, G4
        ('E5', 6.0, 1.2, 0.75),
        ('D5', 6.0 + 4 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.70),
        ('C5', 6.0 + 5 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.70),
        ('B4', 6.0 + 6 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.70),
        ('A4', 6.0 + 7 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.68),
        
        # Bar 7 (D): F#4, G4, A4, B4, C5, D5, E5, F#5 (fast ascension)
        ('F#4', 7.0 + 0 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.68),
        ('G4',  7.0 + 1 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.68),
        ('A4',  7.0 + 2 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.70),
        ('B4',  7.0 + 3 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.72),
        ('C5',  7.0 + 4 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.72),
        ('D5',  7.0 + 5 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.74),
        ('E5',  7.0 + 6 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.75),
        ('F#5', 7.0 + 7 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.76),
        
        # Bar 8 (G): High leap G5!
        ('G5', 8.0, 1.25, 0.80),
        ('F#5', 8.0 + 4 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.74),
        ('E5',  8.0 + 5 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.74),
        ('D5',  8.0 + 6 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.74),
        ('B4',  8.0 + 7 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.72),
        
        # Bar 9 (Em): B4, D5, G5, A5, B5, A5, G5
        ('D5', 9.0 + 0 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.72),
        ('G5', 9.0 + 1 * EIGHTH_DUR, EIGHTH_DUR * 1.2, 0.78),
        ('A5', 9.0 + 3 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.78),
        ('B5', 9.0 + 4 * EIGHTH_DUR, EIGHTH_DUR * 1.1, 0.82),
        ('A5', 9.0 + 6 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.76),
        ('G5', 9.0 + 7 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.75),
        
        # Bar 10 (C): High emotional run
        ('E5', 10.0 + 0 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.74),
        ('G5', 10.0 + 1 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.76),
        ('C6', 10.0 + 2 * EIGHTH_DUR, EIGHTH_DUR * 1.3, 0.84),
        ('B5', 10.0 + 4 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.80),
        ('A5', 10.0 + 5 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.78),
        ('G5', 10.0 + 6 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.76),
        ('E5', 10.0 + 7 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.74),
        
        # Bar 11 (D): Climax crescendo into finale
        ('D5', 11.0 + 0 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.75),
        ('F#5', 11.0 + 2 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.78),
        ('A5', 11.0 + 4 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.82),
        ('C6', 11.0 + 6 * EIGHTH_DUR, EIGHTH_DUR * 0.9, 0.86),
        
        # Bar 12 (Grand Resolution Chord G major!)
        ('G5', 12.0, 3.5, 0.90),
        ('B5', 12.0, 3.5, 0.85),
        ('D6', 12.0, 3.5, 0.85),
        ('G6', 12.0, 3.5, 0.80)
    ]
    
    for note, bar_time, dur, vol in accordion_melody:
        # Convert bar_time to seconds: integer part is bar, fraction is fraction of bar
        bar_num = int(bar_time)
        frac = bar_time - bar_num
        t_sec = (bar_num * 4 * BEAT_DUR) + (frac * 4 * BEAT_DUR if frac < 1.0 and frac > 0.0 else 0.0)
        # If it was defined as bar_time + offset:
        if isinstance(bar_time, float) and '+' not in str(bar_time):
            t_sec = bar_time * 4 * BEAT_DUR if bar_time < 20 else bar_time
        add_accordion_note(note, t_sec, dur, volume=vol)
        # Double the accordion with bright octave piano for extra sparkle
        add_piano_note(note, t_sec, dur * 0.8, volume=vol * 0.45)

    # RHYTHM SECTION for Bars 4 to 12
    chords_bars = ['G', 'Em', 'C', 'D', 'G', 'Em', 'C', 'D', 'G']
    bass_roots = ['G2', 'E2', 'C2', 'D2', 'G2', 'E2', 'C2', 'D2', 'G1']
    
    for b_idx in range(4, 12):
        b_start = b_idx * 4 * BEAT_DUR
        root = bass_roots[b_idx - 4]
        
        # Crash on first bar of full band
        if b_idx == 4 or b_idx == 8:
            add_crash(b_start, volume=0.75)
        
        # DRUMS & BASS
        for beat in range(4):
            t_beat = b_start + beat * BEAT_DUR
            
            # Kick on beats 1 and 3
            if beat == 0 or beat == 2:
                add_kick(t_beat, volume=0.85)
                add_bass_note(root, t_beat, EIGHTH_DUR * 1.5, volume=0.72)
            elif beat == 1 or beat == 3:
                # Snare on beats 2 and 4
                add_snare(t_beat, volume=0.75)
                # Bass walking
                fifth = 'D2' if root == 'G2' else ('B1' if root == 'E2' else ('G2' if root == 'C2' else 'A2'))
                add_bass_note(fifth, t_beat, EIGHTH_DUR * 1.2, volume=0.65)
            
            # Hi-hat driving 8th notes
            add_hihat(t_beat, volume=0.32)
            add_hihat(t_beat + EIGHTH_DUR, volume=0.28)
            
            # Piano backing chords on off-beats (reggae/ska/pop bounce)
            t_off = t_beat + EIGHTH_DUR
            if b_idx % 4 == 0: # G
                add_piano_note('G3', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
                add_piano_note('B3', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
                add_piano_note('D4', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
            elif b_idx % 4 == 1: # Em
                add_piano_note('G3', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
                add_piano_note('B3', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
                add_piano_note('E4', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
            elif b_idx % 4 == 2: # C
                add_piano_note('G3', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
                add_piano_note('C4', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
                add_piano_note('E4', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
            elif b_idx % 4 == 3: # D
                add_piano_note('F#3', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
                add_piano_note('A3', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
                add_piano_note('D4', t_off, SIXTEENTH_DUR * 1.5, volume=0.32)
        
        # Snare fill at bar 11 end
        if b_idx == 11:
            for s_fill in range(4):
                add_snare(b_start + 3 * BEAT_DUR + s_fill * SIXTEENTH_DUR, volume=0.55 + s_fill * 0.1)

    # FINAL CHORD (Bar 12)
    final_t = 12 * 4 * BEAT_DUR
    add_crash(final_t, volume=0.90)
    add_kick(final_t, volume=0.95)
    add_bass_note('G1', final_t, 3.5, volume=0.85)
    add_piano_note('G2', final_t, 3.5, volume=0.75)
    add_piano_note('D3', final_t, 3.5, volume=0.70)
    add_piano_note('G3', final_t, 3.5, volume=0.70)
    add_piano_note('B3', final_t, 3.5, volume=0.70)
    add_piano_note('D4', final_t, 3.5, volume=0.70)
    add_piano_note('G4', final_t, 3.5, volume=0.75)

    print("Synthesizing audio buffers...")
    # Normalize
    max_amp = 0.0001
    for i in range(TOTAL_SAMPLES):
        if abs(left_buf[i]) > max_amp:
            max_amp = abs(left_buf[i])
        if abs(right_buf[i]) > max_amp:
            max_amp = abs(right_buf[i])
            
    norm_factor = 0.88 / max_amp
    out_frames = bytearray()
    for i in range(TOTAL_SAMPLES):
        l_val = int(max(-32767, min(32767, left_buf[i] * norm_factor * 32767)))
        r_val = int(max(-32767, min(32767, right_buf[i] * norm_factor * 32767)))
        out_frames.extend(struct.pack('<hh', l_val, r_val))
        
    wav_path = Path('/tmp/the_office_theme.wav')
    with wave.open(str(wav_path), 'wb') as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(out_frames)
        
    target_ogg = Path('/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells/assets/audio/scranton_intro_v3.ogg')
    target_ogg_copy = Path('/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells/assets/audio/the_office_theme.ogg')
    
    print(f"Encoding to {target_ogg} via ffmpeg...")
    cmd = [
        'ffmpeg', '-y', '-i', str(wav_path),
        '-c:a', 'libvorbis', '-q:a', '5',
        str(target_ogg)
    ]
    subprocess.run(cmd, check=True)
    subprocess.run(['cp', str(target_ogg), str(target_ogg_copy)], check=True)
    print("Done! Authentic 'The Office' theme generated successfully.")

if __name__ == '__main__':
    compose_office_theme()
