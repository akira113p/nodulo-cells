# NÓDULO CELLS — Onboarding de Estagiários (Godot 4.7)

Jogo 2D de plataforma sobre o primeiro dia de um estagiário na **Nódulo**, um prédio de
escritórios onde **cada andar é uma fase**: Térreo (Recepção), 1º andar (Open Space), 2º andar
(Laboratório de Jogos) e 3º andar (Diretoria). O elevador liga os andares e só libera o próximo
quando a fase atual termina. Por enquanto o prédio usa só elementos do *Dead Cells*:
o escritório é original (pixel art gerada por código), e os colegas de trabalho, efeitos,
itens, interface e fontes vêm do *Dead Cells*. Trabalho acadêmico, sem fins lucrativos —
veja [CREDITOS.md](CREDITOS.md).

---

## Como rodar

```bash
./jogar.sh            # roda o jogo no Godot 4.7
./editar_godot.sh     # abre no editor
```

**Controles:** `A/D` correr · `Espaço` pulo duplo · `Shift` rolar · `C` (ou `S` + `Espaço` no ar) = descida ·
`E` conversar / entrar nas portas / chamar o elevador (`W`/`S` escolhem o andar) · `T` trocar skin · `B` chefe final · `L` cena final
(Efetivado) · `F5` recarrega o JSON e os sprites.

---

## Onde fica cada coisa

| Caminho | O que é |
| :--- | :--- |
| `data/onboarding_config.json` | História: andares (`andar`, `fase`, `elevador_x`, `missoes`, `libera`), missões, NPCs, falas, itens, portas e o desafio final |
| `scripts/world/dc_elevator.gd` | Elevador: portas automáticas, painel de andares, bloqueio por fase e a viagem |
| `scripts/world/dc_layouts.gd` | Planta de cada andar: móveis, janelas, paredes de concreto, pilares, luminárias, pôsteres, elevador |
| `scripts/world/dc_world.gd` | Cenário 2.5D: cidade pelas janelas, fileiras de mesas ao fundo, parede, móveis, portas, telas animadas e luz 2D |
| `scripts/world/dc_fx.gd` | Efeitos do Dead Cells: poeira, rolamento, impacto, coleta, câmera com antecipação e tremor |
| `scripts/ui/dc_overlay.gd` | HUD, objetivo, nome da sala, diálogo com retrato animado e texto digitado, desafio, transições |
| `assets/shaders/dc_post.gdshader` | Pós-processamento: cor, contraste, vinheta, aberração leve e grão |
| `pixel-art/catalog/build.py` | Recorta o catálogo de escritório e os kits de prédios neon (gerados no ChatGPT) em sprites com mapas de normais |
| `tools/build_intern_skin.py` | Skin do estagiário (camisa social branca e gravata vermelha) a partir da skin do Guia do Terraria do Dead Cells |
| `scripts/world/dc_sfx.gd` | Sons do Dead Cells: passos, pulo, aterrissagem, rolamento, coleta, portas, interface e elevador |
| `pixel-art/office/build.py` | Gera os 49 sprites do prédio (móveis, concreto, elevador, luminárias, cidade, lua, nuvens, rua) em `assets/sprites/dc_office/office/` |
| `tools/extract_dc_office.py` | Extrai do `res.pak` do Dead Cells os NPCs, efeitos, interface, pôsteres e fontes usados |
| `tools/capture_rooms.gd` | Salva capturas das salas para conferir o visual |
| `tools/measure_fps.gd` | Mede o FPS de cada sala |

---

| `scripts/andares/`, `data/andares_desafios.json`, `data/andares_props.json` | Desafios dos andares 3 a 5 (triagem de phishing, quadro de riscos, duelo do Colecionador), cenário vivo, sete células e o mundo vivo dos andares 0–2 (fliperama, segredos, recordes); ver `docs/andares/LEIAME.md` |
## Como mudar o escritório

- **Mover ou trocar móveis:** edite a lista `"decor"` da sala em `scripts/world/dc_layouts.gd`
  (`"o"` = nome do sprite, `"x"`/`"y"` = posição, `"z"` = `back`/`mid`/`front`, `"f"` = espelhar).
- **Redesenhar um móvel:** edite a função dele em `pixel-art/office/build.py` e rode
  `python3 pixel-art/office/build.py`. A prévia sai em `pixel-art/office/preview.png`.
- **Regerar os assets do Dead Cells:** `python3 tools/extract_dc_office.py` (precisa do
  `res.pak` do jogo no caminho configurado em `tools/extract_and_reskin.py`).
- **Novo andar (nova fase):** acrescente uma sala em `data/onboarding_config.json` com `andar`,
  `andar_nome`, `fase`, `elevador_x`, `missoes` (objetivos da fase) e `libera` (missão que
  destrava o andar de cima), e a planta dela em `scripts/world/dc_layouts.gd` com o mesmo `id`.
- **História, NPCs e falas:** `data/onboarding_config.json` (`F5` recarrega com o jogo aberto).
  Cada NPC usa uma animação do Dead Cells em `"sprite"` (ex.: `npc_tailor`, `npc_gamer`).

## Como editar o personagem principal

A skin padrão é `estagiario` (assets/sprites/skins/estagiario, com `anim.json` dizendo fps e
quadros de cada animação). Para mudar cores ou a gravata, edite `RECOLOR`/`TIE` em
`tools/build_intern_skin.py` e rode `python3 tools/build_intern_skin.py`.

1. Coloque `idle_strip.png`, `run_strip.png`, `jump_strip.png`, `roll_strip.png` em
   `assets/custom_override/player/` (ou substitua os de `assets/sprites/player/`) e aperte `F5`.
2. `python3 tools/trocar_personagem.py --camisa "#dbe9f6" --calca "#1d2432" --cabeca "#f4c29f"`
   recolore o personagem; `--imagem seu_personagem.png` importa uma folha própria.
3. Física, velocidade e pulo ficam no bloco `"player"` de `data/onboarding_config.json`.

Os sprites antigos da versão anterior foram guardados em `_arquivo_the_office/` (o Godot
ignora essa pasta).
