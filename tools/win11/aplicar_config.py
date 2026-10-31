#!/usr/bin/env python3
"""Liga o notebook do Open Space ao onboarding (idempotente): a sala `salao` passa a liberar o 3º andar com a
missão `notebook_configurado` (junto com `dossies_cultura`, checada em scripts/win11/win11_andar.gd)."""
import json
import re
import sys
from pathlib import Path

CAMINHO = Path(__file__).resolve().parents[2] / "data" / "onboarding_config.json"
MISSAO = {
    "id": "notebook_configurado",
    "titulo": "3. Configurar o Notebook",
    "descricao": "Sente na sua mesa do Open Space (E) e conclua as 5 tarefas do Windows 11: ligar, email, arquivos, intranet e setup. Com os 3 pergaminhos, libera o 3º andar.",
}


def aplicar(cfg: dict) -> bool:
    mudou = False
    missoes = cfg["missoes_onboarding"]
    if not any(m["id"] == MISSAO["id"] for m in missoes):
        i = next(k for k, m in enumerate(missoes) if m["id"] == "dossies_cultura") + 1
        for m in missoes[i:]:
            m["titulo"] = re.sub(r"^(\d+)\.", lambda x: f"{int(x.group(1)) + 1}.", m["titulo"])
        missoes.insert(i, dict(MISSAO))
        mudou = True
    sala = next(s for s in cfg["salas"] if s["id"] == "salao")
    if sala.get("libera") != MISSAO["id"]:
        sala["libera"] = MISSAO["id"]
        mudou = True
    if sala.get("missoes") != ["dossies_cultura", MISSAO["id"]]:
        sala["missoes"] = ["dossies_cultura", MISSAO["id"]]
        mudou = True
    return mudou


def main() -> int:
    cfg = json.loads(CAMINHO.read_text(encoding="utf-8"))
    if aplicar(cfg):
        CAMINHO.write_text(json.dumps(cfg, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print("config atualizada")
    else:
        print("config já estava aplicada")
    return 0


if __name__ == "__main__":
    sys.exit(main())
