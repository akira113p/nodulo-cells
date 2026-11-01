# Pendências do Subsolo (assets e elenco)

## Dark Souls: extraído, mas sem Solaire, Artorias e Siegmeyer
A cópia completa (`~/Downloads/DARK.SOULS.Prepare.To.Die.Edition.v1.1`, 3,7 GB, `dvdbnd0..3.bdt/.bhd5`) foi lida de ponta a ponta
(`tools/subsolo/extrair_darksouls.py`: o índice BHD5 usa o hash `h*37+c` do caminho em minúsculas). O índice só lista modelos
(`chrbnd`: FLVER + TPF) de **9 criaturas** (c2232, c2520, c2680, c2731, c2780, c2790, c2900, c3421, c3491). Nenhum personagem
humano (Solaire, Artorias, Siegmeyer) tem modelo nesta cópia; do c5270 só sobraram texturas e animações. Os modelos extraídos estão em
`assets/rea/subsolo_darksouls` (`.glb` em T-pose, pois as animações são Havok `.hkx`, ainda sem leitor); duas viraram referências no
jogo (o demônio c2232 no poço B e a besta c3421 no corredor dos racks). **O que fazer:** se existir outra cópia com os
personagens, apontar o caminho e rodar o extrator de novo. As vozes (FSB4 em `dvdbnd1`) ainda não foram extraídas.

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
