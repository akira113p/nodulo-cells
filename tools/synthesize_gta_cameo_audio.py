"""Create original procedural audio for the GTA fire cameo.

No samples, voice banks, or recordings from GTA are read by this generator.
"""

from __future__ import annotations

import math
from pathlib import Path
import random
import struct
import wave


SAMPLE_RATE = 44_100
OUTPUT_DIR = Path(__file__).resolve().parents[1] / "assets/audio/gta_cameo"


def clamp_sample(value: float) -> int:
    return int(max(-1.0, min(1.0, value)) * 32767)


def write_wav(name: str, samples: list[float]) -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUTPUT_DIR / name), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(SAMPLE_RATE)
        output.writeframes(b"".join(struct.pack("<h", clamp_sample(sample)) for sample in samples))


def panic_scream(duration: float = 2.15) -> list[float]:
    rng = random.Random(0xC1F1A3)
    phase = 0.0
    samples: list[float] = []
    for index in range(int(duration * SAMPLE_RATE)):
        t = index / SAMPLE_RATE
        attack = min(1.0, t / 0.055)
        release = min(1.0, (duration - t) / 0.30)
        envelope = attack * max(0.0, release) * (0.78 + 0.22 * math.sin(t * 7.2) ** 2)
        pitch = 178.0 + 46.0 * math.sin(t * 5.8) + 22.0 * math.sin(t * 19.0)
        phase += 2.0 * math.pi * pitch / SAMPLE_RATE
        glottal = math.sin(phase) + 0.42 * math.sin(phase * 2.0) + 0.18 * math.sin(phase * 3.0)
        formants = 0.32 * math.sin(phase * 4.15) + 0.19 * math.sin(phase * 7.9)
        breath = (rng.random() * 2.0 - 1.0) * (0.10 + 0.08 * math.sin(t * 12.0) ** 2)
        samples.append((glottal * 0.38 + formants + breath) * envelope * 0.72)
    return samples


def fire_loop(duration: float = 2.4) -> list[float]:
    rng = random.Random(0xF1AE)
    low = 0.0
    crackle = 0.0
    samples: list[float] = []
    for index in range(int(duration * SAMPLE_RATE)):
        t = index / SAMPLE_RATE
        noise = rng.random() * 2.0 - 1.0
        low = low * 0.965 + noise * 0.035
        if rng.random() < 0.0019:
            crackle = rng.uniform(0.4, 1.0)
        crackle *= 0.988
        flame = low * (0.46 + 0.12 * math.sin(t * 9.3)) + noise * 0.075
        samples.append((flame + crackle * noise) * 0.44)
    return samples


def footsteps_loop(duration: float = 0.56) -> list[float]:
    rng = random.Random(0x57E9)
    samples: list[float] = []
    for index in range(int(duration * SAMPLE_RATE)):
        t = index / SAMPLE_RATE
        value = 0.0
        for onset in (0.03, 0.30):
            age = t - onset
            if 0.0 <= age < 0.16:
                envelope = math.exp(-age * 34.0)
                thud = math.sin(2.0 * math.pi * (78.0 - age * 150.0) * age)
                grit = rng.uniform(-1.0, 1.0) * math.exp(-age * 65.0)
                value += (thud * 0.72 + grit * 0.28) * envelope
        samples.append(value * 0.55)
    return samples


def main() -> None:
    write_wav("panic_scream_original.wav", panic_scream())
    write_wav("fire_loop_original.wav", fire_loop())
    write_wav("panic_footsteps_original.wav", footsteps_loop())
    for path in sorted(OUTPUT_DIR.glob("*.wav")):
        print(f"wrote {path} ({path.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
