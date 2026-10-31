"""Assets do Subsolo extraídos via REA: VFX e sons do res.pak do Dead Cells, o elenco e as pendências (ULTRAKILL,
Dark Souls). Tudo tem fonte, evidência exportada pelo REA e hash na proveniência; nada com `loadsc`."""

import hashlib
import json
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SUB = ROOT / "assets/rea/subsolo"
VFX_MINIMOS = ["faisca_a", "faisca_b", "curto_eletrico", "fogo", "fumaca", "explosao_a", "explosao_b", "luz_emergencia"]
SONS_MINIMOS = ["explosao", "faisca", "fogo_loop", "desabamento", "curto"]


def catalogo() -> dict:
    return json.loads((ROOT / "assets/rea/catalogo.json").read_text())["subsolo"]


def evidencias_exportadas() -> set:
    ids = set()
    for p in (ROOT / "docs/rea").iterdir():
        if p.suffix == ".json":
            try:
                ids.update(r["evidence_id"] for r in json.loads(p.read_text()).get("records", []))
            except (ValueError, AttributeError):
                pass
    return ids


class Vfx(unittest.TestCase):
    def test_catalogo_tem_os_nomes_minimos(self):
        c = catalogo()
        for n in VFX_MINIMOS:
            self.assertIn(n, c["vfx"], n)
        for n in SONS_MINIMOS:
            self.assertIn(n, c["sons"], n)

    def test_arquivos_existem_e_tiras_batem(self):
        c = catalogo()
        for n, m in c["vfx"].items():
            png = ROOT / m["strip"].replace("res://", "")
            self.assertTrue(png.is_file(), n)
            img = Image.open(png)
            self.assertEqual(img.width, m["w"] * m["frames"], n)
            self.assertEqual(img.height, m["h"], n)
            self.assertLessEqual(img.width, 8192, n)
        for n, m in c["sons"].items():
            self.assertTrue((ROOT / m["arquivo"].replace("res://", "")).is_file(), n)

    def test_fonte_e_evidencia_de_cada_item(self):
        c = catalogo()
        for grupo in ("vfx", "sons"):
            for n, m in c[grupo].items():
                self.assertTrue(m["fonte"], n)
                self.assertTrue((ROOT / m["evidencia"]).is_file(), n)

    def test_proveniencia_com_hash_e_evidencia_do_rea(self):
        prov = json.loads((SUB / "REA_PROVENIENCIA.json").read_text())
        exportadas = evidencias_exportadas()
        for ev in prov["evidencias"]:
            self.assertIn(ev, exportadas, ev)
        for rel, sha in prov["arquivos"].items():
            self.assertEqual(hashlib.sha256((SUB / rel).read_bytes()).hexdigest(), sha, rel)
        for n in VFX_MINIMOS:
            self.assertIn("vfx/%s_strip.png" % n, prov["arquivos"])
        self.assertEqual(len(prov["origem_sha256"]), 64)

    def test_nenhuma_tela_de_carregamento(self):
        for p in SUB.rglob("*"):
            self.assertNotIn("loadsc", p.name.lower())
        self.assertNotIn("loadsc", json.dumps(catalogo()))


if __name__ == "__main__":
    unittest.main()
