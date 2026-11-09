# Cena da entrega do equipamento — especificação (rodada 2)

A cena atual (`scripts/combate/combate_entrega.gd`) funciona, mas passa despercebida: só legenda no rodapé, NPCs parados e o item
aparece como um toast. O jogador nem percebe que houve uma cena. Esta rodada a transforma numa cena de verdade, no estilo do Dead Cells.

## Onde e quando

- Antecâmara do Subsolo (`data/combate.json` → `entrega`). Sem monstros. Uma vez por partida (`concluida`).
- Gatilho: estagiário no chão com x ≥ 1150. Ele perde o controle e **anda sozinho** até x = 1300 (`player.auto_move = 1.0`,
  `player.auto_speed` ~0.42, que o `player.gd` já usa quando `input_locked`), para e olha para a direita.
- Sem dano durante a cena (`subsolo.dano` já ignora com `combate.entrega.ativa`).

## Câmera e enquadramento

- Barras de cinema: `sacrificio.letterbox_para(1.0)` no começo, `0.0` no fim.
- Câmera: `sacrificio.camera_para(foco, zoom, taxa, mistura)`. Enquadre o grupo (estagiário + 3 NPCs) com zoom ~1.25; quando um NPC
  entrega item, aproxime (zoom ~1.5) entre ele e o estagiário. No fim, devolva (mistura 0 → câmera normal).
- O `subsolo.gd` reposiciona a câmera todo quadro quando `_cena_id == ""` (função `_process`). Acrescente lá a condição para NÃO mexer
  na câmera enquanto `combate.entrega.ativa` (é a única mudança permitida no `subsolo.gd`).

## Falas

- **Balão sobre a cabeça** de quem fala (NPC ou estagiário), no estilo do Dead Cells: caixa escura semitransparente, borda clara,
  nome em amarelo, texto branco que aparece letra a letra (~45 letras/s), com um bip curto a cada poucas letras. Use as fontes do
  jogo em `assets/fonts/dc/` (veja como `scripts/ui/dc_overlay.gd` carrega e desenha `adys_12`/`dosis_18`). Quebra de linha automática,
  largura máxima ~360 px. O balão não sai da tela.
- Não use mais `sacrificio._say` (a legenda do rodapé duplicaria).
- **Enter**: se o texto ainda está aparecendo, completa; senão, vai para a próxima fala. **Esc**: pula a cena inteira (entrega o que faltar).
  Mostre a dica discreta "Enter: avançar · Esc: pular" no canto inferior direito durante a cena.
- O tempo `dur` de cada passo vira o tempo mínimo depois do texto completo antes de avançar sozinho.

## NPCs vivos

- Quem fala dá um passo (~16 px) na direção do estagiário e volta quando termina; pequeno "pulo" de ênfase no início da fala.
- Os outros continuam no idle. Todos olham para o estagiário.

## O estagiário reage

- Campo opcional `"gesto"` em cada passo do JSON: animação de contexto do estagiário naquele passo (`player.play_context(nome)`;
  existem: `what`, `yes`, `no`, `oh_yes`, `wow`, `me`, `show`, `look_self`, `wave`, `hey`, `think`). Ex.: `what` em
  "Eu só vim entregar um currículo...", `oh_yes` ao receber a espada, `show` ao receber o estilingue, `wow` no café.

## A entrega do item (o momento principal)

1. O item sai da mão do NPC e voa num arco até acima da cabeça do estagiário (~0,6 s), girando, com rastro de brilho.
2. Ao chegar: flash curto, som `pegar_item` (já existe em `assets/audio/combate/`), e o estagiário levanta o item (ícone parado
   acima da cabeça por ~1 s, como "item obtido" de jogo antigo).
3. **Cartão do item** (CanvasLayer, centro-baixo da tela, entra com escala/fade): ícone grande (96 px, pixel art ampliada sem
   filtro), nome do item, nome original em cinza ("era: Espada Enferrujada"), uma linha de descrição engraçada, os números
   (golpes 25/30/40; tiro 22; cura 55 x3) e a tecla ("X / botão esquerdo"). Fica até a próxima fala começar ou Enter.
4. `combate.dar(item)` no momento em que o item chega.

## Ícones dos itens (arte nova)

- Crie `tools/combate/gerar_icones_itens.py` (Pillow) que desenha em pixel art 32×32, com contorno escuro de 1 px e 3–4 tons por
  material, salvando em `assets/sprites/combate/itens/`: `abridor.png` (abridor de cartas de metal enferrujado, cabo de madeira),
  `estilingue.png` (estilingue de madeira com elástico vermelho de escritório e um clipe), `cafe.png` (caneca branca "RH" com café
  e vapor). Gere, abra com Read e ajuste até ficar bonito e legível.
- Use os mesmos PNGs no HUD do combate (`combate.gd`, `_desenhar_hud`/`_icone`) no lugar dos ícones desenhados por linhas, com
  `texture_filter` nearest.

## Fim

- Última fala; barras somem; câmera volta; aviso único: "X golpe · Z estilingue · Q café · Shift rolar" (toast `game._show_toast`);
  o HUD do combate aparece com um brilho de 0,5 s nos três espaços.

## Dados

- Continue lendo o roteiro de `data/combate.json` (`entrega.passos`). Pode reescrever/melhorar as falas (português do Brasil,
  humor sobre onboarding, RH, TI, Banco de Dados, estagiário; curtas: ≤ 110 caracteres), manter ≥ 10 passos e os 3 itens
  (`"da": "espada" | "arco" | "cafe"`). Campos novos opcionais por passo: `gesto`, `camera` ("grupo" | "npc" | "estagiario"),
  `descricao` (a linha do cartão do item).

## Testes e prova

- Atualize `tests/test_combate.gd` (`_entrega`): a cena começa no gatilho, trava o jogador, o estagiário anda até o ponto, Enter completa o
  texto e depois avança, Esc entrega tudo, os 3 itens chegam, letterbox liga e desliga, não repete, não leva dano.
- Atualize `tools/combate/fotos_combate.gd` para fotografar: o balão com texto, o item voando, o cartão do item, o fim. Rode com janela,
  abra as fotos e corrija o que estiver feio (balão fora da tela, texto cortado, cartão sobre o balão).
- Rodar: `GODOT="/c/Users/cerfr/Downloads/Godot_v4.7-stable_win64.exe/Godot_v4.7-stable_win64_console.exe" bash tools/glitch/rodar_testes.sh combate`
  e `... subsolo`. Todos devem passar.
