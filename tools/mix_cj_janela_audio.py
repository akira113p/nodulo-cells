#!/usr/bin/env python3
"""Sons do pulo do CJ pela janela da recepção, montados com os sons originais do GTA San
Andreas do autor (bancos de efeitos em audio/SFX, uso acadêmico) e um pouco de síntese:

  cj_salto.wav  - o voo em câmera lenta até o vidro: o ar e o fogo puxados para trás
  cj_vidro.wav  - o vidro estourando: pancada do corpo, estalo, o estouro do vidro (pak GENRL,
                  banco 32: os sons de vidro do jogo), cacos tilintando por mais de um segundo,
                  um grave de cinema e a reverberação da recepção
  cj_queda.wav  - o grito do CJ (pak PAIN_A, banco 0: a voz do CJ, a mesma da gravação do fogo)
                  indo embora enquanto ele cai: esticado sem mudar a voz, cada vez mais longe
                  (volume caindo com a distância, agudos sumindo, tom descendo como num Doppler,
                  eco nos prédios da rua); lá embaixo, a batida num carro e o alarme dele
                  (o alarme é sintetizado)

Uso: <python com numpy> tools/mix_cj_janela_audio.py [pasta_do_gta]
     (o Python do Blender tem numpy: ~/.local/opt/blender-5.2/5.2/python/bin/python3.13)
Saída: assets/audio/gta_cameo/
GTA San Andreas © Rockstar Games — uso acadêmico, sem fins lucrativos (CREDITOS.md).
"""
import struct
import sys
import wave
from pathlib import Path

import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parents[1]
GTA = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(
    "/home/samuel/Documents/Codex/2026-10-25/cha/work/gta_sa_thirore_extracted")
OUT = PROJECT_ROOT / "assets/audio/gta_cameo"
R = 44100
HEADER = 4804
rng = np.random.default_rng(1992)


# ------------------------------------------------------------------ leitura dos bancos do SA

def _banks():
    d = (GTA / "audio/CONFIG/PakFiles.dat").read_bytes()
    paks = [d[i:i + 52].split(b"\0")[0].decode() for i in range(0, len(d), 52)]
    lk = (GTA / "audio/CONFIG/BankLkup.dat").read_bytes()
    out = {}
    for i in range(0, len(lk), 12):
        pak = paks[lk[i]]
        off, size = struct.unpack_from("<II", lk, i + 4)
        out.setdefault(pak, []).append((off, size))
    return out


BANKS = _banks()


def sa(pak, bank, sound):
    """Som `sound` do banco `bank` (índice dentro do pak), reamostrado para 44,1 kHz."""
    off, size = BANKS[pak][bank]
    with open(GTA / "audio/SFX" / pak, "rb") as f:
        f.seek(off)
        hdr = f.read(HEADER)
        n = struct.unpack_from("<H", hdr, 0)[0]
        ents = [struct.unpack_from("<IiHH", hdr, 4 + 12 * k) for k in range(n)]
        boff, _loop, rate, _head = ents[sound]
        end = ents[sound + 1][0] if sound + 1 < n else size - HEADER
        f.seek(off + HEADER + boff)
        pcm = np.frombuffer(f.read(end - boff), dtype="<i2").astype(np.float64) / 32768.0
    return resample(pcm, rate / R)


def resample(x, step):
    """Lê x avançando `step` amostras por amostra de saída (step < 1 deixa mais grave e longo)."""
    pos = np.arange(0.0, len(x) - 1, step)
    return np.interp(pos, np.arange(len(x)), x)


# ------------------------------------------------------------------ processamento

def lowpass(x, cutoff):
    """Passa-baixa de 2 polos; cutoff pode variar no tempo (array)."""
    fc = np.broadcast_to(np.asarray(cutoff, dtype=np.float64), x.shape)
    a = 1.0 - np.exp(-2.0 * np.pi * np.minimum(fc, R * 0.45) / R)
    y = x.copy()
    for _ in range(2):
        out = np.empty_like(y)
        acc = 0.0
        for i in range(len(y)):
            acc += a[i] * (y[i] - acc)
            out[i] = acc
        y = out
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def stretch(x, factor, grain=0.046, hop=0.0115):
    """Estica sem mudar o tom (sobreposição de grãos com janela de Hann)."""
    g = int(grain * R)
    h = int(hop * R)
    win = np.hanning(g)
    n_out = int(len(x) * factor)
    out = np.zeros(n_out + g)
    norm = np.zeros(n_out + g)
    o = 0
    while o < n_out:
        src = int(o / factor + rng.uniform(-0.25, 0.25) * h)
        src = int(np.clip(src, 0, len(x) - g - 1))
        out[o:o + g] += x[src:src + g] * win
        norm[o:o + g] += win
        o += h
    return out[:n_out] / np.maximum(norm[:n_out], 1e-3)


def glide(x, ratio):
    """Toca x com velocidade/tom variando (ratio por amostra de saída, 1 = original)."""
    pos = [0.0]
    i = 0
    while pos[-1] < len(x) - 2:
        r = ratio[min(i, len(ratio) - 1)]
        pos.append(pos[-1] + r)
        i += 1
    return np.interp(np.array(pos), np.arange(len(x)), x)


def reverb(n_seconds, decay, tone, seed):
    """Resposta de sala estéreo: ruído decaindo, mais escura com o tempo."""
    n = int(n_seconds * R)
    t = np.arange(n) / R
    r = np.random.default_rng(seed)
    ir = np.stack([r.standard_normal(n), r.standard_normal(n)]) * np.exp(-t / decay)
    for c in range(2):
        ir[c] = lowpass(ir[c], tone)
    ir[:, : int(0.012 * R)] *= np.linspace(0, 1, int(0.012 * R))
    return ir / np.sqrt((ir ** 2).sum(axis=1, keepdims=True))


def convolve(x, ir):
    n = len(x) + ir.shape[1]
    size = 1 << (n - 1).bit_length()
    X = np.fft.rfft(x, size)
    return np.stack([np.fft.irfft(X * np.fft.rfft(ir[c], size), size)[:n] for c in range(2)])


def pan(x, p):
    """Mono -> estéreo de potência constante (p de -1 = esquerda a 1 = direita)."""
    a = (p + 1.0) * np.pi / 4.0
    return np.stack([x * np.cos(a), x * np.sin(a)])


def place(mix, x, at, gain_db=0.0, p=0.0):
    s = int(at * R)
    st = pan(x, p) if x.ndim == 1 else x
    end = min(mix.shape[1], s + st.shape[1])
    mix[:, s:end] += st[:, : end - s] * 10 ** (gain_db / 20.0)


def fade(x, a=0.004, b=0.03):
    x = x.copy()
    na, nb = int(a * R), int(b * R)
    x[:na] *= np.linspace(0, 1, na)
    x[-nb:] *= np.linspace(1, 0, nb)
    return x


def save(name, mix, peak_db=-0.8):
    mix = mix / np.abs(mix).max() * 10 ** (peak_db / 20.0)
    pcm = (np.clip(mix.T, -1, 1) * 32767).astype("<i2")
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(R)
        w.writeframes(pcm.tobytes())
    print("OK", OUT / name, f"{mix.shape[1] / R:.2f}s")


def noise(seconds):
    return rng.standard_normal(int(seconds * R))


def env_exp(seconds, tau, attack=0.003):
    t = np.arange(int(seconds * R)) / R
    return np.minimum(1.0, t / attack) * np.exp(-t / tau)


# ------------------------------------------------------------------ o voo em câmera lenta

def salto():
    """0,95 s: o ar rasgando e o fogo puxado para trás, crescendo até o vidro."""
    n = int(0.95 * R)
    t = np.arange(n) / R
    swell = (t / t[-1]) ** 2.2
    air = lowpass(noise(0.95), 300 + 2600 * swell) * swell
    roar = lowpass(noise(0.95), 160.0) * (0.4 + 0.6 * swell) * (1.0 + 0.5 * np.sin(2 * np.pi * 7.0 * t))
    sub = np.sin(2 * np.pi * (38 + 22 * swell) * t) * swell * 0.5
    mix = np.zeros((2, n + int(0.6 * R)))
    place(mix, fade(air, 0.05, 0.01), 0.0, 0.0, -0.3)
    place(mix, fade(air[::-1].copy() * swell, 0.05, 0.01), 0.0, -4.0, 0.3)
    place(mix, fade(roar, 0.08, 0.02), 0.0, -2.0)
    place(mix, fade(sub, 0.1, 0.02), 0.0, -3.0)
    wet = convolve(mix[0] + mix[1], reverb(1.0, 0.25, 3000, 3))[:, : mix.shape[1]]
    save("cj_salto.wav", mix + wet * 0.25)


# ------------------------------------------------------------------ o vidro

def vidro():
    mix = np.zeros((2, int(2.8 * R)))
    # pancada do corpo no vidro e um grave de cinema
    place(mix, fade(sa("GENRL", 32, 4)), 0.0, -11.0)
    place(mix, fade(sa("GENRL", 32, 12)), 0.002, -11.0, -0.1)
    t = np.arange(int(0.5 * R)) / R
    boom = np.sin(2 * np.pi * (34 + 40 * np.exp(-t / 0.05)) * t) * env_exp(0.5, 0.16)
    place(mix, boom, 0.0, -10.0)
    # estalo do vidro trincando e o estouro (três camadas de vidro do SA, abertas no estéreo)
    place(mix, fade(sa("GENRL", 32, 11)), 0.003, 0.0)
    place(mix, fade(resample(sa("GENRL", 32, 71), 0.94)), 0.008, 0.0, -0.35)
    place(mix, fade(sa("GENRL", 32, 69)), 0.022, -1.0, 0.35)
    place(mix, fade(resample(sa("GENRL", 32, 70), 1.06)), 0.04, -3.0, 0.05)
    place(mix, fade(resample(sa("GENRL", 32, 7), 0.9)), 0.06, -5.0, -0.6)
    # cacos caindo e tilintando no chão de dentro e de fora
    debris = [5, 7, 9, 6, 53, 68, 5, 9, 6, 7, 53, 5]
    at = 0.32
    for k, s in enumerate(debris):
        x = resample(sa("GENRL", 32, s), rng.uniform(0.85, 1.2))
        place(mix, fade(x), at, -7.0 - k * 1.3, rng.uniform(-0.8, 0.8))
        at += rng.uniform(0.07, 0.16)
    # chuvinha de pó de vidro (ruído agudo granulado decaindo)
    sparkle = highpass(noise(1.6), 5500) * env_exp(1.6, 0.45, 0.05)
    sparkle *= (rng.random(len(sparkle)) < 0.02) * 6.0 + 0.15
    place(mix, sparkle, 0.12, -16.0, 0.2)
    # a recepção devolve só o vidro (sem embolar o grave)
    wet = convolve(highpass(mix[0] + mix[1], 380.0), reverb(1.4, 0.38, 6200, 7))[:, : mix.shape[1]]
    save("cj_vidro.wav", mix + wet * 0.32)


# ------------------------------------------------------------------ a queda

def alarme_carro(seconds):
    """Alarme de carro sintetizado: sirene que sobe e desce, depois bipes rápidos."""
    n = int(seconds * R)
    t = np.arange(n) / R
    f = np.where(t < 1.6, 900 + 500 * np.sin(2 * np.pi * 3.2 * t), 1250.0)
    gate = np.where(t < 1.6, 1.0, (np.sin(2 * np.pi * 7.0 * t) > 0).astype(np.float64))
    ph = 2 * np.pi * np.cumsum(f) / R
    tone = sum(np.sin(ph * k) / k for k in (1, 3, 5, 7))
    tone = highpass(tone * gate, 500.0)
    return lowpass(tone, 3200.0) * 0.6


def queda():
    total = 7.2
    mix = np.zeros((2, int(total * R)))
    # o grito do CJ: o "AAAH" sustentado (PAIN_A banco 0, som 83) emendado no 98, esticado
    a = sa("PAIN_A", 0, 83)
    b = sa("PAIN_A", 0, 98)
    cut = int(0.04 * R)
    scream = np.concatenate([a[:-cut], a[-cut:] * np.linspace(1, 0, cut) + b[:cut] * np.linspace(0, 1, cut), b[cut:]])
    scream = stretch(scream, 1.75)
    n = len(scream)
    t = np.arange(n) / R
    # Doppler da queda: o tom desce um pouco enquanto ele se afasta
    ratio = 1.0 - 0.17 * np.clip(t / (n / R), 0, 1) ** 1.4
    scream = glide(scream, ratio)
    n = len(scream)
    t = np.arange(n) / R
    # distância: começa na janela e cai em queda livre (1/d no volume, ar comendo os agudos)
    d = 2.0 + 0.5 * 9.8 * np.maximum(0.0, t - 0.15) ** 2
    gain = 2.0 / d
    gain *= np.minimum(1.0, t / 0.02) * np.clip((t[-1] - t) / 0.25, 0, 1)
    voice = lowpass(scream, 11000.0 / (1.0 + d / 3.5)) * gain
    voice = highpass(voice, 140.0)
    place(mix, voice, 0.0, 0.0, 0.05)
    # eco na fachada do outro lado da rua: chega cada vez mais parecido com o som direto
    for delay, g, p in ((0.19, -9.0, -0.55), (0.33, -14.0, 0.6)):
        place(mix, lowpass(voice, 2600.0), delay, g, p)
    # lá embaixo: a batida no carro, abafada e longe, e o alarme disparando
    land = t[-1] + 0.12
    crash = sa("GENRL", 32, 20)
    crash = lowpass(np.concatenate([crash, np.zeros(int(0.2 * R))]), 900.0)
    place(mix, fade(highpass(crash, 120.0)), land, -27.0, 0.1)
    place(mix, fade(lowpass(sa("GENRL", 32, 12), 500.0)), land, -27.0, 0.1)
    alarm = alarme_carro(total - land - 0.25)
    alarm *= np.clip((len(alarm) / R - np.arange(len(alarm)) / R) / 1.6, 0, 1)
    place(mix, alarm, land + 0.2, -31.0, 0.15)
    # a cidade devolve tudo (reverberação longa e escura)
    wet = convolve(mix[0] + mix[1], reverb(2.6, 0.75, 2400, 11))[:, : mix.shape[1]]
    save("cj_queda.wav", mix + wet * 0.42, -1.5)


if __name__ == "__main__":
    salto()
    vidro()
    queda()
