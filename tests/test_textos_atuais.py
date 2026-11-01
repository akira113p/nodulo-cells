"""Os textos que o jogador e o leitor veem não podem dizer que o prédio é só Dead Cells: o jogo é um multiverso
(Dead Cells, Super Smash Flash 2, Windows 11, Minecraft, GTA San Andreas, ULTRAKILL, Dark Souls)."""
import json
import pathlib
import unittest

RAIZ = pathlib.Path(__file__).resolve().parents[1]


class TextosAtuais(unittest.TestCase):
    # sem assertIn/assertNotIn: em falha eles imprimem o texto inteiro (arquivos grandes)
    def sem(self, frase, texto, onde):
        if frase in texto:
            self.fail("%s ainda tem %r" % (onde, frase))

    def com(self, frase, texto, onde):
        if frase not in texto:
            self.fail("%s não tem %r" % (onde, frase))

    def test_config_nao_diz_so_dead_cells(self):
        cfg = json.loads((RAIZ / "data/onboarding_config.json").read_text(encoding="utf-8"))
        texto = json.dumps(cfg, ensure_ascii=False).lower()
        for frase in ["só o dead cells", "por enquanto, só", "andar dead cells", "estagiário decapitado"]:
            self.sem(frase, texto, "o config")

    def test_seu_moeda_avisa_do_multiverso(self):
        cfg = json.loads((RAIZ / "data/onboarding_config.json").read_text(encoding="utf-8"))
        falas = []
        for sala in cfg["salas"]:
            for npc in sala.get("npcs", []):
                if npc.get("nome") == "Seu Moeda":
                    falas += npc.get("dialogos", [])
        self.assertTrue(falas, "o Seu Moeda existe")
        self.assertTrue(any("moeda" in f.lower() and "jogo" in f.lower() for f in falas), "a pista do multiverso")

    def test_readme_nao_diz_so_dead_cells(self):
        texto = (RAIZ / "README.md").read_text(encoding="utf-8")
        self.sem("Por enquanto o prédio usa só", texto, "o README")
        for nome in ["Super Smash Flash 2", "Windows 11", "Minecraft", "ULTRAKILL"]:
            self.com(nome, texto, "o README")

    def test_vitoria_nao_diz_andar_dead_cells(self):
        texto = (RAIZ / "scripts/ui/dc_overlay.gd").read_text(encoding="utf-8")
        self.sem("no Andar Dead Cells da", texto, "o overlay")

    def test_creditos_citam_os_universos(self):
        texto = (RAIZ / "CREDITOS.md").read_text(encoding="utf-8")
        for nome in ["Super Smash Flash 2", "GTA San Andreas", "Minecraft", "ULTRAKILL", "Dark Souls", "OpenGameArt"]:
            self.com(nome, texto, "os créditos")


if __name__ == "__main__":
    unittest.main()
