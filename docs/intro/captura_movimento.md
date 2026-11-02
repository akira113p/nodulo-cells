# Abertura do quarto: cena refeita a partir do vídeo de referência

Pedido: a abertura do menu igual ao vídeo `~/Downloads/iniciogame.mp4` (encenação de Homem-Aranha 2),
com o esqueleto do estagiário fazendo os mesmos movimentos — corpo, mãos e dedos — com peso e
fluidez; no fim, uma mensagem no celular (passou no estágio, amanhã às 8h, arrumado) e a entrada
no jogo. A cena final (Loki) não foi mexida.

## O vídeo (576x1024, 30 fps)
- Plano aberto fixo até o quadro 494 (16,47 s); close do rosto do 495 até o fade (23,7–24,5 s).
- Ele **não tira o colete**: fica com ele até o close.
- Porta: começa a abrir aos 0,6 s e chega a ~59° aos 2,6 s, desacelerando (medido pela borda
  livre da folha); fecha empurrada entre 5,5 s e 6,45 s.
- Luz: acende aos 2,27 s e sobe em ~0,7 s (rampa medida na parede).
- Câmera parada (o interruptor e o batente não se mexem no quadro todo).

## Calibração da câmera
O recorte vertical do meme **não é centrado**: o horizonte (eixo óptico) fica em v=705 de 1024.
Isso sai da regressão da altura de nariz, olhos e ombros contra a escala do corpo em 264 quadros
(interceptos 716, 710 e 699). Altura da câmera 0,69 m (o ator a 1,73 m, com a mesma proporção
do estagiário). Lente f=2247 px, pela folha aberta a 70°. Porta a 5,68 m, folha 0,81 x 1,95 m. A
câmera fica atrás da cabeceira, 12 cm acima do colchão, olhando ao longo da cama até a porta.
No Godot, `IntroMocap.setup_reference_camera()` usa frustum com deslocamento de lente, então
qualquer proporção de tela mantém o mesmo enquadramento vertical do vídeo.

## Pipeline (`tools/intro/mocap/gerar.sh [--captura]`)
1. `run_pose.py`, `run_hands.py`, `run_face.py`: MediaPipe nos quadros. As mãos são procuradas em
   recortes ampliados em volta dos pulsos. Os dados ficam em `tools/intro/mocap/dados/`. O ambiente
   e os modelos ficam em `~/.cache/nodulo_mocap`, porque o /tmp é apagado no boot.
2. `retarget.py`: corrige a troca de lados quando ele está de costas (Viterbi), filtra, monta os
   ossos e resolve a raiz pela reprojeção mais a profundidade dos pés. Depois ajusta coluna,
   cabeça e membros ao 2D, trava a fase sentada e relaxa o braço que o detector não enxerga.
3. `fit.py`: ajuste completo por quadro. Os 18 ossos e a raiz são otimizados juntos para cada
   marcador cair no ponto do vídeo, com continuidade de velocidade (movimento fluido), coluna
   curvando por igual, joelho e cotovelo só dobrando para o lado certo e pés presos.
4. `polish.py`: filtro forte só na silhueta escura do começo; acha os apoios de novo e crava cada
   pé no chão por IK.
5. `postura.py`: corrige o que um corpo de verdade não faz.
   - **Entrada:** até o quadro 66 o vídeo é só silhueta, e o ajuste dava um corpo dobrado dentro do
     quarto antes de a porta abrir. Ela vira uma pose em pé na soleira, com o peso mudando de leve,
     e se funde na captura até o quadro 80.
   - **Tronco:** a torção ombro contra quadril fica em até 40° e a inclinação lateral em até 12°.
   - **Cabeça:** a inclinação para o ombro fica em até 10°.
   - **Braço atrás das costas:** com ele de frente para a câmera, o ajuste às vezes punha o braço
     atrás. O braço passa para a frente ao longo do raio da câmera, quase sem mudar o pixel.
   - **Pés:** a base fica em até 30 cm, e os pés são cravados de novo, com o joelho sem trocar de lado.
6. `autoral.py`: estilo do jogo. Da captura ficam o trajeto do quadril, as pernas e o ponto onde
   cada mão está. Tronco (só dobra, sem torção nem inclinação lateral), pescoço, cabeça e clavículas
   são regras próprias, e os braços são IK com o cotovelo para baixo e para trás. A câmera do plano
   aberto é 16:9 e acompanha o ator; sem colete; camisa branca do jogo.
7. `maos.py`: limites de anatomia no pulso. O giro da mão vai para o antebraço; a flexão fica entre
   -20° e +22° e o desvio em ±10°. Sem detecção da mão, o pulso volta a uma flexão leve. Para onde a
   palma olha sai de um alvo anatômico: para o corpo com o braço caído, para baixo e para dentro
   com o braço à frente. Esse alvo é ajustado com continuidade, então a palma nunca vira de uma vez.
   O detector não serve aqui: os três pontos da mão do corpo dão giros ao acaso, e a normal da palma
   do detector de mãos troca de sinal entre quadros.
8. `fingers.py`: cada dedo tem um fechamento só, e as três falanges dobram em sinergia natural
   (juntas isoladas do detector numa mão de 20 px viravam garra). Ele vem dos 21 pontos da mão onde
   ela foi achada e, entre as detecções, da pegada do que ele segura: chaves, papel, capacete, alça,
   mochila. Na mão relaxada, o mínimo fecha mais que o indicador.
9. `face_to_asset.py`: 52 blendshapes ARKit, os mesmos nomes das shape keys do estagiário, e a
   rotação da cabeça.
10. `avaliar.py`: erro 2D por articulação em todos os quadros, estalos e pés deslizando.

O resultado vai para `assets/intro/mocap_corpo.json` (48 ossos) e `assets/intro/mocap_rosto.json`.
`scripts/intro/intro_mocap.gd` toca os dois com slerp mais Catmull-Rom, a qualquer instante (seek).

## Cena (`scripts/intro/intro_quarto.gd`)
| Tempo | O que acontece |
| --- | --- |
| 0–16,47 s | Plano aberto: corpo e dedos capturados. Objetos presos às mãos, com queda física (chaves e papel na cômoda, capacete e mochila no chão). Porta e luz pelas curvas medidas. |
| 16,47 s | Close frontal com o rosto capturado. |
| 21,3 s | O celular vibra e a luz da tela sobe pelo rosto. |
| 22,6 s | Inserto do celular na mão dele (`intro_celular.gd`), com a câmera de frente para a tela e o aparelho quase na altura do quadro. Primeiro aparece a notificação na tela de bloqueio. |
| 23,7 s | Ele abre a conversa e as mensagens chegam uma a uma: o RH da Nódulo diz que ele passou, que o primeiro dia é amanhã às 8h e que deve vir arrumado. As palavras-chave ficam em negrito e cor. |
| 31,1 s | A reação: susto bom, sorriso e o ar saindo. |
| Depois | Fade, cartão "No dia seguinte — 07:52" e o jogo na recepção. |

Quarto: `tools/intro/build_quarto_blender.py`, com as medidas do vídeo. Sons novos (papel,
celular, mensagem, respiro, relógio): `tools/intro/synthesize_intro_audio.py --celular`.
A mochila fica em pé nas costas e acompanha só um terço da inclinação do tronco, sem as alças
rígidas. Presa ao peito, ela virava uma mochila a jato quando ele se curvava.
A pegada do celular: a palma fica atrás do aparelho, as pontas dos dedos abraçam a borda esquerda
e o polegar fica atrás da direita, então nada cobre a tela.
Teste: `tests/test_intro_quarto.gd`. Ele confere continuidade a 120 Hz, pés sem deslizar, texto da
mensagem, câmera de frente para a tela, nenhum dedo sobre a tela e a volta ao jogo. Capturas: `tools/capture_intro.gd` (cena) e `tools/intro/capture_mocap.gd`
(estagiário sobre o quadro do vídeo, `--quarto` para o cenário).
