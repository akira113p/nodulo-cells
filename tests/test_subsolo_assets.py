"""Assets do Subsolo extraídos via REA: VFX e sons do res.pak do Dead Cells, o elenco e as pendências (ULTRAKILL,
Dark Souls). Tudo tem fonte, evidência exportada pelo REA e hash na proveniência; nada com `loadsc`."""

import gzip
import hashlib
import json
import struct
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
        if not p.is_file():
            continue
        try:
            texto = gzip.open(p, "rt").read() if p.suffix == ".gz" else p.read_text()
            ids.update(r["evidence_id"] for r in json.loads(texto).get("records", []))
        except (ValueError, AttributeError, OSError, UnicodeDecodeError):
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


ULTRA = ROOT / "assets/rea/subsolo_ultrakill"


def ler_glb(caminho: Path) -> dict:
    d = caminho.read_bytes()
    assert d[:4] == b"glTF" and struct.unpack("<I", d[4:8])[0] == 2
    tam = struct.unpack("<I", d[12:16])[0]
    return json.loads(d[20:20 + tam])


class Ultrakill(unittest.TestCase):
    def test_personagens_com_modelo_e_gesto_do_jogo(self):
        cat = json.loads((ULTRA / "catalogo_ultrakill.json").read_text())
        self.assertEqual(set(cat["personagens"]), {"gabriel", "v2", "minos_prime", "v1"})
        for pid, p in cat["personagens"].items():
            js = ler_glb(ULTRA / p["glb"])
            self.assertTrue(js["meshes"], pid)
            self.assertTrue(js["accessors"][js["meshes"][0]["primitives"][0]["attributes"]["POSITION"]]["count"] > 100, pid)
            self.assertTrue(p["gesto"]["origem"].startswith(("Animator do prefab", "pose do prefab")), pid)
            self.assertTrue((ROOT / p["evidencia"]).is_file(), pid)
        for pid in ("gabriel", "minos_prime"):
            self.assertTrue(cat["personagens"][pid]["gesto"]["clipe"], pid)
            self.assertGreater(cat["personagens"][pid]["gesto"]["nos_animados"], 10, pid)

    def test_sons_do_jogo(self):
        cat = json.loads((ULTRA / "catalogo_ultrakill.json").read_text())
        self.assertGreaterEqual(len(cat["sons"]), 3)
        for n, m in cat["sons"].items():
            wav = (ULTRA / m["arquivo"]).read_bytes()
            self.assertEqual(wav[:4], b"RIFF", n)
            self.assertIn("AudioClip", m["fonte"], n)

    def test_proveniencia_com_hash_e_evidencia_do_rea(self):
        prov = json.loads((ULTRA / "REA_PROVENIENCIA.json").read_text())
        exportadas = evidencias_exportadas()
        for ev in prov["evidencias"]:
            self.assertIn(ev, exportadas, ev)
        for rel, sha in prov["arquivos"].items():
            self.assertEqual(hashlib.sha256((ULTRA / rel).read_bytes()).hexdigest(), sha, rel)
        for b, m in prov["fontes"].items():
            self.assertEqual(len(m["sha256"]), 64, b)


ELENCO = ROOT / "assets/rea/subsolo_elenco"


class Elenco2D(unittest.TestCase):
    def test_dezenove_personagens_com_tira_e_gesto(self):
        el = json.loads((ELENCO / "elenco.json").read_text())
        self.assertEqual(len(el), 19)  # 13 do Smash, Steve e os 5 do Dead Cells (estes ficam nos arquivos, fora do jogo)
        for c in el:
            for tipo in ("idle", "gesto"):
                a = c["arquivos"][tipo]
                img = Image.open(ELENCO / a["arquivo"])
                self.assertEqual(img.size, (a["w"] * a["frames"], a["h"]), c["id"])
            self.assertTrue(c["gesto"]["origem"], c["id"])
            self.assertTrue((ROOT / c["evidencia"]).is_file(), c["id"])
        self.assertEqual({c["jogo"] for c in el}, {"Dead Cells", "Super Smash Flash 2", "Minecraft"})

    def test_proveniencia_com_hash_e_evidencia_do_rea(self):
        prov = json.loads((ELENCO / "REA_PROVENIENCIA.json").read_text())
        exportadas = evidencias_exportadas()
        for ev in prov["evidencias"]:
            self.assertIn(ev, exportadas, ev)
        for rel, sha in prov["arquivos"].items():
            self.assertEqual(hashlib.sha256((ELENCO / rel).read_bytes()).hexdigest(), sha, rel)


GTA = ROOT / "assets/rea/subsolo_gta"


class Gta(unittest.TestCase):
    def test_quatro_personagens_3d_com_animacao_real_do_ped_ifp(self):
        cat = json.loads((GTA / "catalogo_gta.json").read_text())
        self.assertEqual(set(cat["personagens"]), {"cj", "sweet", "ryder", "smoke"})
        for pid, p in cat["personagens"].items():
            js = ler_glb(GTA / p["glb"])
            self.assertTrue(js["meshes"] and js["skins"], pid)
            nomes = {a["name"] for a in js.get("animations", [])}
            self.assertIn(p["gesto"]["clipe"], nomes, pid)
            self.assertIn(p["idle"], nomes, pid)
            self.assertIn("ped.ifp", p["gesto"]["origem"], pid)
            self.assertTrue((ROOT / p["evidencia"]).is_file(), pid)

    def test_proveniencia_com_hash_e_evidencia_do_rea(self):
        prov = json.loads((GTA / "REA_PROVENIENCIA.json").read_text())
        exportadas = evidencias_exportadas()
        for ev in prov["evidencias"]:
            self.assertIn(ev, exportadas, ev)
        for rel, sha in prov["arquivos"].items():
            self.assertEqual(hashlib.sha256((GTA / rel).read_bytes()).hexdigest(), sha, rel)


class DarkSouls(unittest.TestCase):
    def test_inventario_coerente_e_sem_personagem_inventado(self):
        inv = json.loads((ROOT / "docs/subsolo/darksouls_inventario.json").read_text())
        v = inv["varredura"]
        tipos = {k: n for k, n in v["tipos_dos_blocos"].items() if k not in ("erro", "dcx_outro")}
        self.assertEqual(sum(tipos.values()), v["blocos_dcx_decodificados"])
        self.assertLess(inv["bytes_do_zip"], 1_000_000_000)  # o arquivo está truncado
        achou = any(v["personagens"].values())
        em_elenco = [c["id"] for c in json.loads((ELENCO / "elenco.json").read_text()) if c["jogo"] == "Dark Souls"]
        self.assertEqual(bool(em_elenco), achou, "Dark Souls só entra no elenco se o inventário achou personagens")
        pend = (ROOT / "docs/subsolo/PENDENCIAS.md").read_text()
        self.assertTrue(achou or "Dark Souls" in pend)


if __name__ == "__main__":
    unittest.main()
