"""O FlashAnalyzer pega flash de tela inteira acima de 3/s e deixa passar o que está abaixo."""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "glitch"))

import flash_analyzer as F  # noqa: E402


def piscar(path: Path, hz: float, segundos: float = 3.0, cor=(255, 255, 255)) -> None:
	# alterna preto e a cor em `hz` flashes por segundo (um claro + um escuro por flash), 30 fps
	w, h, fps = 160, 90, 30
	proc = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (w, h),
		"-r", str(fps), "-i", "-", "-pix_fmt", "yuv444p", "-crf", "1", str(path)], stdin=subprocess.PIPE)
	claro = bytes(cor) * (w * h)
	escuro = bytes(3 * w * h)
	for f in range(int(segundos * fps)):
		proc.stdin.write(claro if (f / fps * hz) % 1.0 < 0.5 else escuro)
	proc.stdin.close()
	proc.wait()


class FlashAnalyzerTest(unittest.TestCase):
	def test_five_flashes_per_second_fail(self):
		with tempfile.TemporaryDirectory() as d:
			v = Path(d) / "p5.mp4"
			piscar(v, 5.0)
			r = F.analyze(str(v))
			self.assertGreaterEqual(r["pior_flashes_por_s"], 4)

	def test_two_flashes_per_second_pass(self):
		with tempfile.TemporaryDirectory() as d:
			v = Path(d) / "p2.mp4"
			piscar(v, 2.0)
			r = F.analyze(str(v))
			self.assertLessEqual(r["pior_flashes_por_s"], 3)
			self.assertGreaterEqual(r["pior_flashes_por_s"], 1)

	def test_saturated_red_is_flagged(self):
		with tempfile.TemporaryDirectory() as d:
			v = Path(d) / "red.mp4"
			piscar(v, 4.0, cor=(255, 0, 0))
			r = F.analyze(str(v))
			self.assertGreater(r["pior_flash_vermelho_por_s"], 0)


if __name__ == "__main__":
	unittest.main()
