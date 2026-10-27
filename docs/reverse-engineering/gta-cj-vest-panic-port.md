# CJ em chamas — rastreabilidade REA

## Escopo

Reconstruir o cameo do CJ usando os dados locais fornecidos pelo usuário, sem substituir o gameplay 2D do projeto: modelo GTA renderizado somente na cena, regata branca original, animação de pânico original e áudio completo fornecido separadamente.

## Fontes locais e identidade

| Artefato | SHA-256 | Uso |
|---|---|---|
| `GTA San Andreas by thirore.rar` | `319d96e345fb0d7bde2e182129e307d513c17eab2fe17b4affcbfc4bf7a0f641` | contêiner enviado pelo usuário |
| `models/player.img` | `bd6d43c065fd7767958c5c363e67fdaa92f203d7c766419524d9f220eec98256` | inventário de roupas e partes do CJ |
| `data/clothes.dat` | `5fff15c81a5f8c32f4d3dff22ad6748c9b8c0a45af7b9f67e22fb2b9ae05c593` | nomes e regras das roupas |
| `anim/ped.ifp` | `f7483f49080a0f833dc73ef09aa2224f99a9e90757fa5c2b7db5505cbef33eac` | animação `sprint_panic` |
| `vest.dff` | `1c4d005a0358b0b186fd492218969f3cd6757822dafa73895a88200474854edc` | malha original da regata |
| `vest.txd` | `b03ec80d98415574a4cedd5b0c54a88f9755b0daf35b49857d5a87e5dfb9eab5` | textura original da regata branca |
| `cj_fire_cameo.glb` | `79ec48a6716e52133b4b5663b8d600157e8096691451e898a7403d69ab8120e2` | resultado local importado no Godot |

Os binários proprietários permanecem locais e não fazem parte de um pacote redistribuível.

## Procedimento de engenharia reversa

1. `rea inspect-artifact` e o `7z` do sistema reconheceram o RAR, mas recusaram o método de compressão. A extração foi limitada a três arquivos necessários usando um binário portátil do `unrar`, sem instalar nada no sistema.
2. O parser delimitado `tools/extract_gta_img.py` inventariou `player.img`. O inventário contém `vest.dff`, `vest.txd`, `vestblack.txd`, `torso.dff` e `torso.txd` como membros distintos.
3. `clothes.dat` e os nomes do inventário estabelecem que `vest` é a peça da regata; o antigo `torso` não representa a roupa pedida.
4. O REA registrou a cobertura/identidade binária de `vest.dff`/`vest.txd` no conjunto de evidências `ev_515eb8a0c0900b23623963352c671c0a43abe29732abd14330db29b33ae0445c` e de `ped.ifp` em `ev_4409c1fc6fa5b3b7ae157c8aefc0f65d9263e3c1ad1927ef45c9401f89476a27`.
5. O conversor Blender usa INU Tools fixado no commit `4389b708994c708da49b29cff66c991661d10d38`, consolida `head`, `torso`, `vest`, `legs` e `feet` em um rig comum de 37 ossos, remove somente a translação frontal da raiz e preserva a oscilação vertical de `sprint_panic` no GLB.

## Separação entre fatos e decisões

### Observado

- A malha importada como `CJ_Vest` possui 405 vértices e usa a imagem TXD `vest` de 256×256.
- O GLB contém cinco malhas (`CJ_Torso` sob `CJ_Vest`), um esqueleto e a animação `sprint_panic`.
- O áudio enviado dura aproximadamente 10,37 segundos.

### Inferido com suporte do inventário

- `vest.dff` + `vest.txd` é a combinação correta para o visual clássico do CJ de regata branca.
- `ped.ifp:sprint_panic` é a animação apropriada para a corrida em desespero.

### Decisão de adaptação ao jogo

- A animação original toca a `1,45×` para comunicar mais urgência.
- O CJ entra pela direita, atravessa até `5,4 s` e sai totalmente até `6,4 s`.
- O grito continua até `10,37 s` mesmo após a saída, como cauda sonora fora de quadro.
- O zoom pertence à câmera principal 2D; a câmera interna do personagem 3D permanece estável para não criar um segundo zoom conflitante.

## Limites da evidência

A análise de entropia do REA confirma leitura e identidade dos binários, não o significado artístico da roupa. A identificação semântica da regata vem do inventário `player.img`, de `clothes.dat` e da validação visual do modelo convertido.
