# Pendências do Subsolo (assets e elenco)

## Dark Souls: sem personagens (arquivo truncado)
`DARK.SOULS.Prepare.To.Die.Edition.v1.1.zip` (em Downloads) tem 413 MiB de 1,7 GB. O 7z recupera `DARKSOULS.exe`, `DATA.exe` e
429 MB do `dvdbnd0.bdt`: 4.855 blocos DCX decodificados, entre eles 1.933 texturas TPF e 45 pacotes BND3 com modelos de mapa
(`sNNNNN.flver`). Não há nenhum personagem (`cXXXX`: Solaire c5260, Artorias c4100, Siegmeyer c5280); eles ficam em outros
`.bdt` com índices `.bhd5` que não estão no arquivo. **O que fazer:** refazer o download completo e rodar de novo a
Tarefa 11 do plano (`tools/subsolo/recuperar_darksouls.py`). Nada foi inventado no lugar.

## ULTRAKILL: extração e animação (Resolvido)
- **V1:** as texturas `v1colour_tex` (256×256) e `v1_wingcolour_tex` (128×128) foram extraídas de `models.bundle` e embutidas no `v1.glb` junto com o `AnimationClip` real de 60 nós de `animations.bundle`.
- **Animação 2D e 3D:** `SubsoloAtor3D` e `baker_billboards.gd` agora animam respiração contínua (`idle_strip.png` com 12 quadros) e reverência solene (`gesto_strip.png` com 15 quadros) para V1, V2, Gabriel e Minos Prime.

## Ganchos consolidados
Os ganchos de `scripts/game.gd` (`docs/subsolo/ganchos_game.patch`: limite da câmera pela altura da área) e de
`scripts/efetivado_cutscene.gd` (`docs/subsolo/ganchos_efetivado.patch`: monta o elenco na antessala 3D via `_ensure_elenco()` e recua a câmera do plano `_s03`) estão ativos na árvore de trabalho e sincronizados com os arquivos `.patch`.

## Visual da fuga (Resolvido)
A parede de fogo da fuga (`SubsoloVfx._desenhar_parede`) não usa mais `draw_rect` primitivos: agora compõe `assets/sprites/gta_fx/fireball6.png` (extraído do `effects.fxp` do GTA SA) com as tiras `fogo_strip.png` (`fxLHFire1` do Dead Cells) e `luz_emergencia_strip.png` (`fxFireHalo0`), além dos emissores `fire_wall_primary`, `fire_wall_secondary` e `fire_embers`.

## Tempo de jogo
O mínimo inevitável medido é 6,2 min; o intervalo de 8 a 12 min vem de uma estimativa de primeira jogada (1,5×). Falta medir com jogadores.

## `tools/glitch/rodar_cena.gd` (Resolvido)
Atualizado para transicionar da fase `subsolo` (após o elevador) para a área `final` (`corredor`), mantendo a medição automática até a quebra 3D.

## V2: um quadro só
A animação `Idle (1)` do V2 tira o modelo do quadro nos últimos passos; as tiras dele (`assets/rea/subsolo_elenco3d/v2`) têm só o primeiro quadro.

## Gancho extra no efetivado_cutscene.gd
Além do que está em `ganchos_efetivado.patch`, `_ensure_stage` precisa de `backdrop_cam.cull_mask = 1` logo depois de `backdrop_cam.current = true`:
o elenco 3D fica na camada 2 e, sem essa linha, aparece duplicado no fundo vivo da antessala (onde o 2D já tem os sprites).
