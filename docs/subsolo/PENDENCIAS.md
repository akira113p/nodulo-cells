# Pendências do Subsolo (assets e elenco)

## Dark Souls: sem personagens (arquivo truncado)
`DARK.SOULS.Prepare.To.Die.Edition.v1.1.zip` (em Downloads) tem 413 MiB de 1,7 GB. O 7z recupera `DARKSOULS.exe`, `DATA.exe` e
429 MB do `dvdbnd0.bdt`: 4.855 blocos DCX decodificados, entre eles 1.933 texturas TPF e 45 pacotes BND3 com modelos de mapa
(`sNNNNN.flver`). Não há nenhum personagem (`cXXXX`: Solaire c5260, Artorias c4100, Siegmeyer c5280); eles ficam em outros
`.bdt` com índices `.bhd5` que não estão no arquivo. **O que fazer:** refazer o download completo e rodar de novo a
Tarefa 11 do plano (`tools/subsolo/recuperar_darksouls.py`). Nada foi inventado no lugar.

## ULTRAKILL: limites da extração
- **V1:** o prefab (`v1_combined`) não tem clipe de Animator utilizável, então o modelo sai na pose do próprio prefab, e as
  cores do V1 vêm de uma paleta aplicada pelo jogo em tempo de execução (shader), não de textura: o modelo sai com a cor
  do material, sem a paleta.
- **V2:** o clipe `Idle (1)` anima só 8 nós; o resto fica na pose do prefab.
- Os personagens são `.glb` estáticos posados no primeiro quadro do `Idle` do Animator do jogo (sem animação). Gesto de
  respeito próprio do jogo não existe para eles; vale a regra "pose parada mais sóbria do próprio jogo".
