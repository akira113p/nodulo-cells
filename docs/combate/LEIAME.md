# Combate do Subsolo (monstros do Dead Cells)

O estagiário agora luta no Subsolo, enquanto o Banco de Dados explode. Sprites, animações e sons vêm do `res.pak` do Dead Cells (cópia da
Steam do usuário) pelo REA; o comportamento é escrito por nós. Dados em `data/combate.json`; testes em `tests/test_combate.gd`.

## Como jogar

| Tecla | Ação |
|-------|------|
| X ou botão esquerdo | Abridor de Cartas Enferrujado (era a Espada Enferrujada): combo de 3 golpes, 25 / 30 / 40 |
| Z ou botão direito | Estilingue de Elásticos do Iniciante (era o Arco do Iniciante): 22 por tiro |
| Q | Café do RH (a poção de cura): +55 de vida, 3 cargas, enche a cada área |
| Shift / K | rolamento: invulnerável enquanto rola |

O equipamento vem de uma cena na antecâmara (`combate_entrega.gd`, especificação em `CENA_ENTREGA_SPEC.md`): o estagiário anda até
Mestre Forja, O Colecionador e Guilhermina, com barras de cinema e câmera de cena; as falas aparecem em balões letra a letra; cada item voa
da mão do NPC até ele, que o ergue, e um cartão de "item obtido" mostra nome, nome original, descrição, números e tecla. Enter completa ou
avança a fala, Esc pula a cena (o equipamento vem igual). Ícones em pixel art: `tools/combate/gerar_icones_itens.py`.

## Regras

- **Nenhum monstro nas áreas dos NPCs** (antecâmara e final) e **nenhum ataque durante uma tarefa** (o painel aberto para os monstros).
- **Todos têm a mesma vida (90) e quase o mesmo dano (10 a 14)**; o que muda é o jeito de atacar. Todos avisam antes de bater (piscam em vermelho).
- **Os mais fortes só chegam perto do fim:** corredor dos racks = Zumbi, Arqueiro Morto-Vivo, Granadeiro; hub = + Corredor, Lacerador, Escorpião;
  fuga e poço B = Verme Nojento, Escorpião, Corredor.
- **Morrer** volta ao checkpoint do trecho. Os monstros mortos antes do checkpoint seguem mortos; os mortos depois voltam.
- O labirinto dos racks e o poço B são sorteados a cada partida: os monstros nascem pelo layout gerado (`combate_spawns.gd`), nunca na sala
  inicial, longe das estações e presos à sala. Paredes bloqueiam ataque e flecha. Monstros sobre plataforma que cai, caem junto.

## Arquivos

| Arquivo | O que faz |
|---------|-----------|
| `scripts/combate/combate.gd` | entrada, golpe, tiro, café, projéteis, HUD, morte e recomeço |
| `scripts/combate/inimigo.gd` | um monstro: estados (parado, mover, carga, ataque, dano), tipos corpo / arco / granada / giro |
| `scripts/combate/combate_spawns.gd` | onde nascem nas áreas sorteadas |
| `scripts/combate/combate_entrega.gd` | a cena dos NPCs |
| `tools/combate/extrair_inimigos.py` | extrai os sprites do pak da Steam (o magenta do Dead Cells vira a `glowInnerColor` de cada mob) |
| `tools/combate/build_estagiario_combate.py` | gera as animações de golpe, arco, dano e morte do estagiário (skin Terraria recolorida) |
| `tools/combate/fotos_combate.gd` | fotos do combate (precisa de janela) |
| `assets/rea/combate/`, `assets/audio/combate/` | sprites e sons extraídos, com `REA_PROVENIENCIA.json` |

## Para mexer

- Novo monstro: extrair (acrescentar em `MOBS` do `extrair_inimigos.py`), uma entrada em `inimigos` e uma linha em `areas` (ou `gerado`).
- Os tempos de carga e acerto vêm do `data.cdb` do Dead Cells (`mob@skill`: charge, coolDown, hitFrame); as unidades não foram confirmadas, então foram
  ajustadas no jogo.
- Os sons foram escolhidos pelo nome do arquivo no pak, sem ouvir; trocar em `assets/audio/combate/`.
- O Corredor foi identificado pela silhueta do ícone do bestiário (`heroTracker`); confira se é o inimigo certo.
