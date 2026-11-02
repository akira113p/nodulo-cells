# O final: "alguém tem que ficar"

Contexto da história: depois do desafio do Colecionador, o **banco de dados central** da Nódulo
começa a se corromper. Alguém precisa entrar no **Núcleo** e segurar as conexões por dentro, e
quem entra não sai. O estagiário se oferece. O final mistura 2D e 3D num lugar só: a antessala
do Núcleo é o mesmo cenário 3D nos dois mundos.

## Sequência

| Parte | Onde | O que acontece | Código |
| --- | --- | --- | --- |
| Alarme | Diretoria (2D) | luz vermelha, tremor, o Colecionador explica a pane; o estagiário aponta para si ("Eu vou.") | `scripts/world/dc_sacrificio.gd` (`start_alarm`) |
| Descida | elevador (2D) | o Subsolo só abre depois do desafio (`"requer"` no JSON); o prédio tem quedas de energia | `dc_elevator.gd`, `data/onboarding_config.json` |
| Chegada | Subsolo (2D) | apagão: o disjuntor cai, o gerador de emergência pega e as luzes voltam piscando | `dc_sacrificio.gd` (`on_room_loaded`, `power_dim`) |
| Corredor | Data Center (2D) | racks soltando faísca nas piscadas de energia, giroflex, o Mestre Forja grita | `dc_sacrificio.gd`, `dc_layouts.gd` |
| Antessala | depois da porta de aço (2D) | **o cenário 3D renderizado ao vivo** atrás dos sprites: parede de painéis, passarela, racks, armário, painel com a integridade do banco caindo (9% → 1%) e a porta do Núcleo com o anel de gomos | `efetivado_set_antessala.gd`, `set_backdrop`/`backdrop_view` em `efetivado_cutscene.gd` |
| Despedida | na frente da porta (2D) | conversa com o Buddy | `_start_farewell` |
| O Núcleo chama | (2D) | os gomos do anel acendem do chão para o alto, os veios da porta ficam dourados e soltam faíscas, raios de luz, os dados do prédio inteiro correndo para a porta, a sala treme; o estagiário falha entre as dimensões (por instantes o sprite some e aparece o humano 3D no lugar) | `dc_sacrificio.gd` (`charge`, `FLICKERS`) |
| A quebra | 2D → 3D | o último quadro 2D vira uma placa de vidro na frente da câmera 3D, que está exatamente onde estava a câmera do jogo; a placa trinca a partir do peito dele com luz dourada e explode em cacos 3D (câmera lenta no começo); a câmera atravessa os cacos e voa para dentro da sala abrindo a perspectiva (lente fechada → 30°), contornando o estagiário, que se vira para ela; os pixels grandes do 2D somem e o mundo ganha resolução | `efetivado_shards.gd`, `efetivado_shard.gdshader`, `_s00` em `efetivado_cutscene.gd`, `efetivado_post.gdshader` |
| Cena 3D | antessala → Núcleo | planos 1-3 na mesma antessala (o close com o anel atrás, a lágrima, o crachá no leitor ao lado da porta, que destrava); depois o corredor dourado, a camisa branca vira o paletó preto andando, as conexões (cordas com física), a cadeira executiva dourada, os olhos acendendo e a árvore | `scripts/efetivado_cutscene.gd`, `scripts/efetivado/*` |
| Epílogo | a mesma antessala (2D) | tudo verde, painel em 100%; os colegas diante da porta; o terminal responde "estagiario: online — pode deixar, eu seguro daqui :)" | `dc_sacrificio.gd` (`_start_epilogue`) |

## Como o 2D e o 3D são o mesmo lugar

- **Um cenário só.** `efetivado_set_antessala.gd` monta a antessala uma vez. A porta do Núcleo
  fica em x = 0, o chão em y = 0 e a linha onde os personagens andam em z = 0.
- **Mapa entre os mundos.** 76 px do 2D = 1 m do 3D; a porta fica em x = 2480 no Data Center
  (`DOOR_X`, `PX_PER_M` em `dc_sacrificio.gd`). O teste confere que a base da porta 3D cai a
  menos de 3 px da porta 2D.
- **Fundo vivo.** Um segundo viewport (640x360) olha o mesmo `World3D` da cena final com uma
  câmera longe (25 m) e de lente fechada, seguindo a câmera do jogo 2D (posição, zoom e tremor).
  Cada pixel do 3D vira 2x2 na tela, como a arte do jogo, e o retângulo é alinhado à grade de
  pixels para o cenário não "tremer". O fundo é desenhado no espaço do mundo, recortado na porta
  de aço (`ANTE_X0`), então pode renderizar a 30 Hz e ainda acompanhar a câmera a 60 Hz.
- **A passagem.** Na hora da quebra a câmera 3D é posta exatamente na vista da tela; o primeiro
  quadro 3D é o último 2D (a placa de vidro com o quadro capturado). Atrás da placa está a mesma
  sala, agora em resolução cheia, com o humano 3D no lugar do sprite.
- **Mesma roupa, mesma ação, mesmas falas.** Camisa branca e gravata vermelha nos dois; ele está
  na frente da porta olhando para o Buddy; a fonte e a posição das legendas são iguais.

## Personagem 3D

- Humano do MakeHuman/MPFB2 (CC0) com o esqueleto "game_engine" (53 ossos).
- As poses do roteiro são convertidas em rotações de osso (`efetivado_human.gd`).
- Rosto: 39 unidades faciais do pacote "Faceunits 01" (padrão ARKit) viram blend shapes.
- Cordas: simulação de Verlet presa nas mãos e nas pontas (`efetivado_fx.gd`).

## Bônus: o CJ pela janela

O fogo do CJ reacende e ele dispara direto para a janela da recepção, numa corrida só (na
diagonal, para a direita e para o fundo), decola correndo e mergulha de cabeça (`EV_dive`) em
câmera lenta. A vidraça de vidro temperado estoura inteira: cacos que giram em 3D, faíscam quando
ficam de frente para a luz, refletem o fogo, uns caem para a rua (atrás da moldura) e outros
quicam no chão da recepção e ficam brilhando (`glass_burst` em `scripts/world/dc_fx.gd`). Lá fora
ele cai se debatendo (`FALL_fall`); o grito dele vai sumindo com a distância até a batida num
carro e o alarme disparando lá embaixo (`tools/mix_cj_janela_audio.py`). A janela fica quebrada
pelo resto do jogo (`_draw_broken_window` em `scripts/world/dc_world.gd`).

## Ferramentas e IAs usadas

- **Claude (Claude Code):** roteiro, código Godot/GDScript, shaders, scripts Blender/Python,
  análise dos bancos de som do GTA SA (espectrogramas e correlação para achar a voz do CJ).
- **REA** (engenharia reversa): leitura do `res.pak` do Dead Cells e do `gta_sa.exe`.
- **Blender 5.2 + MPFB2 (MakeHuman):** os dois humanos 3D, roupas, expressões faciais; o INU
  Tools converte o CJ e as animações do `ped.ifp`.
- **Godot 4.7:** jogo, antessala ao vivo, gravação com o Movie Maker.
- Assets: Dead Cells (Motion Twin/Evil Empire) e GTA San Andreas (Rockstar), uso acadêmico.

## Testes

`tests/test_sacrificio_final.gd` percorre o final inteiro (alarme → subsolo → antessala ao vivo
→ despedida → o Núcleo chama → quebra para o 3D → epílogo → FIM) e confere a fase, o fundo 3D,
o mapa entre os mundos, a falha de dimensão, as missões e a volta do controle ao jogador.
`tests/test_gta_fire_cameo_timeline.gd` confere que o CJ corre sem parar e sem teleporte até a
janela, mergulha de frente para ela e cai do lado de fora.
