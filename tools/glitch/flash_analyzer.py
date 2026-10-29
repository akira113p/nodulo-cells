#!/usr/bin/env python3
"""FlashAnalyzer: conta flashes por segundo num vídeo da cena (referência: WCAG 2.3.1, limite de 3).

Cada quadro vira uma grade de 32×18 células com a luminância relativa média (sRGB → linear).
Numa célula, uma transição é uma variação de pelo menos 10% entre um extremo local e o seguinte,
com o lado escuro abaixo de 0,80. Um quadro tem "transição de tela" quando as células que
completaram transição no mesmo sentido cobrem 25% da tela ou mais. Flash = par de transições
opostas; contamos flashes em janelas de 1 s. Também procura flash vermelho saturado (R ≥ 80% de
R+G+B nas células que transicionam).

    python3 tools/glitch/flash_analyzer.py <video> [relatorio.md] [rótulo]
"""
import subprocess
import sys
from pathlib import Path

GW, GH = 32, 18
DELTA = 0.10
DARK = 0.80
AREA = 0.25


def _lin(c: float) -> float:
	c /= 255.0
	return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


LUT = [_lin(i) for i in range(256)]


def frames(path: str):
	probe = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=r_frame_rate",
		"-of", "csv=p=0", path], capture_output=True, text=True, check=True).stdout.strip()
	num, den = probe.split("/")
	fps = float(num) / float(den)
	proc = subprocess.Popen(["ffmpeg", "-v", "error", "-i", path, "-vf", "scale=%d:%d:flags=area" % (GW, GH), "-f", "rawvideo",
		"-pix_fmt", "rgb24", "-"], stdout=subprocess.PIPE)
	size = GW * GH * 3
	while True:
		buf = proc.stdout.read(size)
		if len(buf) < size:
			break
		yield fps, buf
	proc.wait()


def analyze(path: str) -> dict:
	n_cells = GW * GH
	last_ext = None
	direction = [0] * n_cells
	screen_events = []  # (quadro, sentido, vermelho)
	fps = 30.0
	idx = 0
	for fps, buf in frames(path):
		lum = [0.0] * n_cells
		red = [False] * n_cells
		for i in range(n_cells):
			r, g, b = buf[i * 3], buf[i * 3 + 1], buf[i * 3 + 2]
			lum[i] = 0.2126 * LUT[r] + 0.7152 * LUT[g] + 0.0722 * LUT[b]
			red[i] = r + g + b > 60 and r / float(r + g + b) >= 0.8
		if last_ext is None:
			last_ext = lum[:]
			idx += 1
			continue
		up = down = 0
		red_hits = 0
		for i in range(n_cells):
			d = lum[i] - last_ext[i]
			if abs(d) >= DELTA and min(lum[i], last_ext[i]) < DARK:
				s = 1 if d > 0 else -1
				if s != direction[i]:
					direction[i] = s
					if s > 0:
						up += 1
					else:
						down += 1
					if red[i]:
						red_hits += 1
				last_ext[i] = lum[i]
			elif (direction[i] > 0 and lum[i] > last_ext[i]) or (direction[i] < 0 and lum[i] < last_ext[i]):
				last_ext[i] = lum[i]
		for count, s in ((up, 1), (down, -1)):
			if count / n_cells >= AREA:
				screen_events.append((idx, s, red_hits / n_cells >= AREA * 0.5))
		idx += 1
	total_frames = idx
	window = int(round(fps))
	worst, worst_at, worst_red = 0, 0.0, 0
	for start in range(0, max(1, total_frames - window + 1)):
		evs = [e for e in screen_events if start <= e[0] < start + window]
		flashes = 0
		for a, b in zip(evs, evs[1:]):
			if a[1] != b[1]:
				flashes += 1
		flashes = (flashes + 1) // 2
		reds = sum(1 for e in evs if e[2]) // 2
		if flashes > worst:
			worst, worst_at = flashes, start / fps
		worst_red = max(worst_red, reds)
	return {"quadros": total_frames, "fps": fps, "transicoes_de_tela": len(screen_events), "pior_flashes_por_s": worst,
		"quando_s": round(worst_at, 2), "pior_flash_vermelho_por_s": worst_red,
		"eventos": [(round(f / fps, 2), "claro" if s > 0 else "escuro") for f, s, _ in screen_events]}


def main() -> None:
	video = sys.argv[1]
	out = Path(sys.argv[2]) if len(sys.argv) > 2 else None
	label = sys.argv[3] if len(sys.argv) > 3 else Path(video).name
	r = analyze(video)
	ok = r["pior_flashes_por_s"] <= 3 and r["pior_flash_vermelho_por_s"] == 0
	linhas = [
		"## %s" % label,
		"",
		"- quadros: %d a %.0f fps" % (r["quadros"], r["fps"]),
		"- transições de tela inteira (≥ 25%% da área, ≥ 10%% de luminância): %d" % r["transicoes_de_tela"],
		"- pior janela de 1 s: **%d flash(es)/s** (em %.2f s) — limite 3" % (r["pior_flashes_por_s"], r["quando_s"]),
		"- flash vermelho saturado: %d" % r["pior_flash_vermelho_por_s"],
		"- resultado: **%s**" % ("PASSA" if ok else "FALHA"),
		"- transições (s, sentido): %s" % ", ".join("%.2f %s" % e for e in r["eventos"][:40]),
		"",
	]
	texto = "\n".join(linhas)
	print(texto)
	if out:
		prev = out.read_text() if out.exists() else "# FlashAnalyzer — relatório\n\nMétodo: tools/glitch/flash_analyzer.py (grade 32×18, Δ ≥ 10%, área ≥ 25%, janela de 1 s).\n\n"
		out.write_text(prev + texto + "\n")
	sys.exit(0 if ok else 1)


if __name__ == "__main__":
	main()
