#!/usr/bin/env python3
"""Sons da abertura (o estagiário chegando em casa à noite), todos sintetizados aqui:

  ambiente_noite   - cidade ao longe (trânsito, um carro passando, sirene distante) e o "som de
                     sala" do quarto; em laço, toca desde o menu
  passos_corredor  - três passos chegando pelo corredor de madeira
  passo_1..4       - passos no assoalho do quarto (um por passada)
  chaves           - o molho de chaves tirado do bolso
  fechadura        - a chave entrando e a fechadura girando
  porta_abre       - a dobradiça rangendo enquanto a porta abre
  interruptor      - o clique do interruptor; lampada - o "tim" e o zumbido da lâmpada
  chaves_comoda    - as chaves largadas na cômoda de madeira
  porta_fecha      - a porta batendo de leve; porta_trinco - o trinco
  capacete_chao    - o capacete de plástico no chão (e uma balançadinha)
  mochila_alca     - a alça de náilon saindo do ombro; mochila_chao - a mochila caindo
  colete           - o náilon do colete saindo pelos braços; colete_cama - o colete na cama
  cama_range       - a cama rangendo quando ele senta; suspiro - um suspiro cansado
  musica_close     - piano lento em lá menor para o close (com reverberação)
  menu_move, menu_ok - os toques do menu
  papel            - o papel jogado na cômoda
  celular_vibra    - o celular vibrando no colchão; mensagem - o toque de cada mensagem
  respiro_alivio   - o ar saindo, meio riso, quando ele lê que passou
  relogio          - o tique-taque do cartão "no dia seguinte"
  (python3 synthesize_intro_audio.py --celular gera só estes cinco)

Uso: ~/.local/opt/blender-5.2/5.2/python/bin/python3.13 tools/intro/synthesize_intro_audio.py
Saída: assets/audio/intro/*.ogg (via ffmpeg)
"""
import subprocess
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "intro"
R = 44100
rng = np.random.default_rng(2024)


def secs(n):
	return np.arange(int(n * R)) / R


def noise(n):
	return rng.standard_normal(int(n * R))


def band(x, lo=None, hi=None, order=2):
	"""Filtro por FFT (Butterworth de fase zero): passa-alta em lo, passa-baixa em hi."""
	n = len(x)
	size = 1 << (n - 1).bit_length()
	X = np.fft.rfft(x, size)
	f = np.fft.rfftfreq(size, 1.0 / R)
	f[0] = 1e-3
	H = np.ones_like(f)
	if lo:
		H /= np.sqrt(1.0 + (lo / f) ** (2 * order))
	if hi:
		H /= np.sqrt(1.0 + (f / hi) ** (2 * order))
	return np.fft.irfft(X * H, size)[:n]


def peak(x, fc, q):
	"""Ressonância (passa-banda estreito) por FFT."""
	n = len(x)
	size = 1 << (n - 1).bit_length()
	X = np.fft.rfft(x, size)
	f = np.fft.rfftfreq(size, 1.0 / R)
	H = 1.0 / (1.0 + (q * (f / fc - fc / np.maximum(f, 1e-3))) ** 2)
	return np.fft.irfft(X * H, size)[:n]


def env(n, attack, tau):
	t = secs(n)
	return np.minimum(1.0, t / max(attack, 1e-4)) * np.exp(-t / tau)


def reverb_ir(n_sec, decay, tone, seed):
	r = np.random.default_rng(seed)
	t = secs(n_sec)
	ir = np.stack([r.standard_normal(len(t)), r.standard_normal(len(t))]) * np.exp(-t / decay)
	for c in range(2):
		ir[c] = band(ir[c], 80, tone)
	k = int(0.01 * R)
	ir[:, :k] *= np.linspace(0, 1, k)
	return ir / np.sqrt((ir ** 2).sum(axis=1, keepdims=True))


def convolve(x, ir):
	n = len(x) + ir.shape[1]
	size = 1 << (n - 1).bit_length()
	X = np.fft.rfft(x, size)
	return np.stack([np.fft.irfft(X * np.fft.rfft(ir[c], size), size)[:n] for c in range(2)])


def stereo(x, p=0.0):
	a = (p + 1.0) * np.pi / 4.0
	return np.stack([x * np.cos(a), x * np.sin(a)])


def room(x, wet=0.18, decay=0.35, tone=5000, seed=1):
	"""Quarto pequeno: um pouco de reflexão."""
	dry = stereo(x)
	w = convolve(x, reverb_ir(decay * 3, decay, tone, seed))
	out = np.zeros((2, w.shape[1]))
	out[:, : dry.shape[1]] += dry
	out += w * wet
	return out


def mixdown(length, parts):
	"""parts = [(sinal estéreo ou mono, início, ganho dB, pan)]"""
	out = np.zeros((2, int(length * R)))
	for x, at, db, p in parts:
		s = stereo(x, p) if x.ndim == 1 else x
		i = int(at * R)
		e = min(out.shape[1], i + s.shape[1])
		if e > i:
			out[:, i:e] += s[:, : e - i] * 10 ** (db / 20.0)
	return out


def save(name, x, peak_db=-1.0, loop=False):
	if x.ndim == 1:
		x = stereo(x)
	m = np.abs(x).max()
	if m > 0:
		x = x / m * 10 ** (peak_db / 20.0)
	OUT.mkdir(parents=True, exist_ok=True)
	wav = OUT / (name + ".wav")
	pcm = (np.clip(x.T, -1, 1) * 32767).astype("<i2")
	with wave.open(str(wav), "wb") as w:
		w.setnchannels(2)
		w.setsampwidth(2)
		w.setframerate(R)
		w.writeframes(pcm.tobytes())
	ogg = OUT / (name + ".ogg")
	subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "5", str(ogg)], check=True)
	wav.unlink()
	print("ok", name, "%.2fs" % (x.shape[1] / R))


# --- peças -----------------------------------------------------------------------------------

def step(variant, hall=False):
	r = np.random.default_rng(100 + variant)
	n = 0.32
	t = secs(n)
	f0 = r.uniform(85, 120)
	thump = np.sin(2 * np.pi * f0 * t) * env(n, 0.002, 0.035)
	knock = band(noise(n), 180, 1300) * env(n, 0.001, 0.022)
	scuff = band(noise(n), 900, 4500) * env(n, 0.03, 0.05) * 0.25
	creak = peak(noise(n), r.uniform(650, 950), 25) * env(n, 0.01, 0.07) * (0.6 if r.random() < 0.5 else 0.0)
	x = thump * 0.9 + knock * 0.6 + np.roll(scuff, int(0.05 * R)) + creak
	return room(x, 0.32 if hall else 0.14, 0.5 if hall else 0.28, 4000, 10 + variant)


def keys_hits(n, count, spread, seed):
	r = np.random.default_rng(seed)
	x = np.zeros(int(n * R))
	for _ in range(count):
		at = int(r.uniform(0, spread) * R)
		ln = int(0.12 * R)
		tt = np.arange(ln) / R
		hit = sum(np.sin(2 * np.pi * f * tt + r.uniform(0, 6)) * np.exp(-tt / r.uniform(0.015, 0.06)) * a
			for f, a in ((r.uniform(2600, 3400), 1.0), (r.uniform(4300, 5200), 0.7), (r.uniform(6400, 7600), 0.5), (r.uniform(8800, 9800), 0.3)))
		e = min(len(x), at + ln)
		x[at:e] += hit[: e - at] * r.uniform(0.3, 1.0)
	return x


def creak(n, rate0, rate1, res, seed, rough=0.5):
	"""Rangido: atrito "gruda e solta" (trem de pulsos irregular) passando por ressonâncias."""
	r = np.random.default_rng(seed)
	t = secs(n)
	rate = np.interp(t, [0, n * 0.3, n * 0.7, n], [rate0, rate1 * 1.2, rate1, rate0 * 0.8])
	rate *= 1.0 + rough * 0.35 * band(r.standard_normal(len(t)), None, 12)
	ph = np.cumsum(rate / R)
	pulses = np.diff(np.floor(ph), prepend=0.0)
	exc = pulses * r.uniform(0.5, 1.0, len(t)) + band(r.standard_normal(len(t)), 300, 3000) * 0.02
	y = sum(peak(exc, f, q) * a for f, q, a in res)
	return y * np.minimum(1, t / 0.05) * np.minimum(1, (n - t) / 0.15)


def ambience():
	n = 26.0
	t = secs(n)
	brown = np.cumsum(rng.standard_normal(len(t)))
	brown = band(brown - np.mean(brown), 30, 220)
	brown /= np.abs(brown).max()
	traffic = brown * (0.65 + 0.35 * np.sin(2 * np.pi * t / 9.0))
	tone = band(noise(n), 40, 260) * 0.15
	x = stereo(traffic * 0.6 + tone)
	# carros passando ao longe
	for at, dur, p in ((2.5, 4.5, -0.6), (11.0, 5.0, 0.5), (19.0, 4.0, -0.2)):
		tt = secs(dur)
		swell = np.sin(np.pi * tt / dur) ** 2
		car = band(noise(dur), 150, 900) * swell
		x[:, int(at * R): int(at * R) + len(car)] += stereo(car * 0.35, p)
	# sirene bem longe
	tt = secs(6.0)
	f = 760 + 180 * np.sin(2 * np.pi * tt / 3.0)
	siren = np.sin(2 * np.pi * np.cumsum(f) / R) * np.sin(np.pi * tt / 6.0) ** 2
	siren = band(siren, 300, 1100) * 0.05
	x[:, int(13.5 * R): int(13.5 * R) + len(siren)] += stereo(siren, 0.4)
	# laço sem emenda: o fim cruza com o começo
	cross = int(2.0 * R)
	head = x[:, :cross].copy()
	x = x[:, cross:]
	w = np.linspace(0, 1, cross)
	x[:, -cross:] = x[:, -cross:] * (1 - w) + head * w
	return x


def piano_note(freq, dur, vel, seed):
	r = np.random.default_rng(seed)
	t = secs(dur)
	B = 0.00035
	tau1 = 2.8 * (220.0 / freq) ** 0.35
	x = np.zeros(len(t))
	for k in range(1, 12):
		fk = k * freq * np.sqrt(1 + B * k * k)
		if fk > 9000:
			break
		a = (1.0 / k ** 1.25) * np.exp(-0.08 * k * (1.0 - vel * 0.6))
		tau = tau1 / (1.0 + 0.55 * (k - 1))
		for det in (-0.0007, 0.0007):
			x += a * np.sin(2 * np.pi * fk * (1 + det) * t + r.uniform(0, 6)) * np.exp(-t / tau) * 0.5
	hammer = band(r.standard_normal(len(t)), 800, 5000) * np.exp(-t / 0.006) * 0.08
	x = (x + hammer) * np.minimum(1, t / 0.004) * vel
	return x


def music():
	n = 10.5
	notes = []
	A2, C3, E3, F2, G2, A3, B3, C4, D4, E4, F4, G4, A4, C5, D5, E5 = (110.0, 130.81, 164.81, 87.31, 98.0, 220.0, 246.94, 261.63, 293.66,
		329.63, 349.23, 392.0, 440.0, 523.25, 587.33, 659.25)
	# acordes arpejados: lá menor, fá, dó, sol (e de volta ao lá)
	chords = [(0.0, A2, [A3, C4, E4]), (2.4, F2, [A3, C4, F4]), (4.8, C3, [G4 / 2, C4, E4]), (7.2, G2, [B3, D4, G4])]
	for at, bass, tri in chords:
		notes.append((at, bass, 4.0, 0.55))
		for i, f in enumerate(tri):
			notes.append((at + 0.18 + i * 0.22, f, 3.2, 0.32))
	melody = [(0.9, E5, 0.38), (2.1, D5, 0.3), (3.3, C5, 0.34), (4.6, A4, 0.3), (6.0, C5, 0.26), (7.5, B3 * 2, 0.28), (8.9, A4, 0.3)]
	for at, f, v in melody:
		notes.append((at, f, 3.0, v))
	x = np.zeros(int((n + 3) * R))
	for i, (at, f, dur, v) in enumerate(notes):
		s = piano_note(f, dur, v, 300 + i)
		k = int(at * R)
		x[k:k + len(s)] += s[: len(x) - k]
	x = band(x, 40, 6500)
	wet = convolve(x, reverb_ir(3.2, 1.3, 4200, 77))
	dry = stereo(x)
	out = np.zeros((2, wet.shape[1]))
	out[:, : dry.shape[1]] += dry * 0.8
	out += wet * 0.45
	out = out[:, : int(n * R)]
	fade = np.ones(out.shape[1])
	fl = int(2.5 * R)
	fade[-fl:] = np.linspace(1, 0, fl) ** 1.5
	return out * fade


def novos():
	slap = band(noise(0.25), 300, 3500) * env(0.25, 0.001, 0.025) + band(noise(0.25), 2500, 8000) * env(0.25, 0.002, 0.05) * 0.4
	save("papel", room(slap, 0.15, 0.3, 5000, 41))
	n = 0.42
	tt = secs(n)
	motor = np.sign(np.sin(2 * np.pi * 172 * tt)) * 0.35 + np.sin(2 * np.pi * 344 * tt) * 0.3
	rattle = band(noise(n), 150, 900) * (0.5 + 0.5 * np.sin(2 * np.pi * 172 * tt))
	shape = np.minimum(1, tt / 0.02) * np.minimum(1, (n - tt) / 0.04)
	save("celular_vibra", room((band(motor, 90, 700) * 0.6 + rattle * 0.5) * shape, 0.08, 0.2, 3000, 42))
	n = 0.5
	tt = secs(n)
	ding = sum(np.sin(2 * np.pi * f * tt) * a for f, a in ((1318.5, 1.0), (2637, 0.25))) * env(n, 0.003, 0.09)
	ding2 = np.pad(sum(np.sin(2 * np.pi * f * secs(0.4)) * a for f, a in ((1760, 1.0), (3520, 0.2))) * env(0.4, 0.003, 0.08), (int(0.07 * R), int(n * R)))[: len(ding)]
	save("mensagem", room((ding + ding2) * 0.4, 0.12, 0.25, 6000, 43))
	breath = band(noise(1.2), 250, 2400)
	breath = peak(breath, 650, 2) * 0.7 + peak(breath, 1150, 3) * 0.4
	shape = np.interp(secs(1.2), [0, 0.08, 0.2, 0.32, 0.45, 0.6, 1.2], [0, 1, 0.45, 0.9, 0.35, 0.5, 0]) ** 1.2
	save("respiro_alivio", room(breath * shape * 0.55, 0.15, 0.3, 4000, 44))
	tick = band(noise(0.04), 1500, 6000) * env(0.04, 0.0003, 0.004)
	parts = [(room(tick * (1.0 if i % 2 == 0 else 0.7), 0.2), i * 0.5, 0 if i % 2 == 0 else -3, 0) for i in range(7)]
	save("relogio", mixdown(3.6, parts))


def main():
	if "--celular" in __import__("sys").argv:
		novos()
		return
	save("ambiente_noite", ambience(), -6.0, loop=True)
	save("passos_corredor", mixdown(1.0, [(step(1, True), 0.0, -8, 0.0), (step(2, True), 0.31, -4, 0.0), (step(3, True), 0.6, 0, 0.0)]))
	for i in range(1, 5):
		save("passo_%d" % i, step(10 + i))
	save("chaves", room(keys_hits(0.45, 14, 0.32, 5), 0.2, 0.4, 6000, 3))
	scrape = band(noise(0.16), 2000, 6000) * env(0.16, 0.02, 0.06)
	click = band(noise(0.03), 1200, 5000) * env(0.03, 0.0005, 0.004)
	clunk = band(noise(0.12), 120, 900) * env(0.12, 0.001, 0.03) + np.sin(2 * np.pi * 150 * secs(0.12)) * env(0.12, 0.001, 0.03)
	save("fechadura", mixdown(0.6, [(room(scrape, 0.15), 0.0, -6, 0), (room(click), 0.2, 0, 0), (room(click), 0.27, -3, 0), (room(clunk), 0.33, -1, 0)]))
	hinge = creak(1.45, 35, 70, [(620, 9, 1.0), (1130, 12, 0.6), (2350, 18, 0.25)], 7)
	air = band(noise(1.45), 100, 800) * np.sin(np.pi * secs(1.45) / 1.45) * 0.08
	save("porta_abre", room(hinge + air, 0.2, 0.4, 5000, 5))
	sw = band(noise(0.05), 1800, 7000) * env(0.05, 0.0003, 0.003) + band(noise(0.05), 600, 2000) * env(0.05, 0.0003, 0.008) * 0.5
	save("interruptor", room(sw, 0.12, 0.25, 6000, 6))
	hum = np.sin(2 * np.pi * 120 * secs(0.9)) * 0.03 + np.sin(2 * np.pi * 240 * secs(0.9)) * 0.015
	tink = np.sin(2 * np.pi * 3400 * secs(0.9)) * env(0.9, 0.001, 0.03) * 0.2
	save("lampada", (hum + tink) * np.minimum(1, secs(0.9) / 0.02) * np.minimum(1, (0.9 - secs(0.9)) / 0.4))
	wood = np.pad(band(noise(0.2), 350, 1200) * env(0.2, 0.001, 0.03), (0, int(0.3 * R)))
	save("chaves_comoda", room(keys_hits(0.5, 9, 0.12, 9) * 0.8 + wood, 0.15, 0.3, 5000, 8))
	swing = band(noise(0.5), 80, 500) * np.sin(np.pi * secs(0.5) / 0.5) ** 2 * 0.4
	thud = np.sin(2 * np.pi * 95 * secs(0.4)) * env(0.4, 0.001, 0.06) + band(noise(0.4), 250, 1400) * env(0.4, 0.001, 0.03)
	save("porta_fecha", mixdown(1.0, [(room(swing, 0.1), 0.0, -8, 0), (room(thud, 0.3, 0.45, 4000, 12), 0.42, 0, 0)]))
	save("porta_trinco", room(band(noise(0.06), 1500, 6000) * env(0.06, 0.0004, 0.006) + band(noise(0.06), 400, 1500) * env(0.06, 0.0005, 0.012), 0.15))
	shell = peak(noise(0.3), 460, 8) * env(0.3, 0.001, 0.06) + peak(noise(0.3), 1350, 10) * env(0.3, 0.001, 0.04) * 0.6
	save("capacete_chao", mixdown(0.7, [(room(shell, 0.2), 0.0, 0, 0), (room(shell * 0.5), 0.13, -8, 0), (room(shell * 0.3), 0.22, -14, 0)]))
	rust = band(noise(0.45), 1200, 6500) * (0.5 + 0.5 * np.abs(band(noise(0.45), None, 40)) * 6) * np.sin(np.pi * secs(0.45) / 0.45) ** 2
	save("mochila_alca", room(rust * 0.4, 0.1))
	bag = band(noise(0.5), 40, 420) * env(0.5, 0.002, 0.08) + band(noise(0.5), 1500, 5000) * env(0.5, 0.01, 0.12) * 0.12
	save("mochila_chao", room(bag + keys_hits(0.5, 3, 0.05, 21) * 0.15, 0.2, 0.35, 4500, 13))
	swish = band(noise(1.0), 900, 7000) * (0.4 + 0.6 * np.abs(band(noise(1.0), None, 30)) * 5)
	shape = np.interp(secs(1.0), [0, 0.15, 0.35, 0.5, 0.7, 1.0], [0, 1, 0.3, 0.9, 0.2, 0])
	save("colete", room(swish * shape * 0.5, 0.12))
	save("colete_cama", room(band(noise(0.3), 60, 600) * env(0.3, 0.005, 0.05), 0.12))
	bedwood = creak(0.9, 18, 40, [(260, 6, 1.0), (520, 9, 0.5), (900, 12, 0.25)], 31, 0.8)
	springs = sum(np.sin(2 * np.pi * f * secs(0.9)) * np.exp(-secs(0.9) / 0.25) * a for f, a in ((330, 0.5), (510, 0.35), (780, 0.2)))
	whoosh = band(noise(0.9), 80, 600) * env(0.9, 0.05, 0.2) * 0.4
	save("cama_range", room(bedwood + springs * 0.15 + whoosh, 0.15, 0.3, 4000, 14))
	breath = band(noise(1.5), 300, 2600)
	breath = peak(breath, 700, 2) * 0.7 + peak(breath, 1250, 3) * 0.4 + breath * 0.1
	shape = np.interp(secs(1.5), [0, 0.25, 0.7, 1.5], [0, 1, 0.6, 0]) ** 1.3
	save("suspiro", room(breath * shape * 0.6, 0.18, 0.3, 4000, 15))
	save("musica_close", music(), -3.0)
	tick = band(noise(0.06), 600, 3000) * env(0.06, 0.0005, 0.01)
	save("menu_move", room(tick, 0.2))
	chime = (np.sin(2 * np.pi * 523.25 * secs(1.2)) + 0.5 * np.sin(2 * np.pi * 784 * secs(1.2))) * env(1.2, 0.004, 0.35)
	save("menu_ok", room(chime * 0.5, 0.35, 0.6, 5000, 16))
	novos()


if __name__ == "__main__":
	main()
