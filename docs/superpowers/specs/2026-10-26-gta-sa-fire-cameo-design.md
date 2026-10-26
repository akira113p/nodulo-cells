# Design: cameo 3D GTA San Andreas — personagem em chamas

## Objetivo

Adicionar à recepção da Dunder Mifflin um acontecimento rápido de aproximadamente cinco segundos: CJ entra pela lateral esquerda, atravessa o escritório correndo em pânico e pegando fogo, passa diante do jogador e sai pela porta da frente/direita. O gameplay não vira uma cutscene longa e volta imediatamente ao controle normal.

O cameo é uma colisão visual proposital: o escritório continua pertencendo ao jogo atual, enquanto tudo que faz parte do evento GTA mantém exclusivamente a linguagem de GTA San Andreas. CJ, rig, animação, materiais, fogo, fumaça, luz, som e tratamento de câmera não serão convertidos para pixel art ou para o estilo de Dead Cells.

## Momento e duração

- O evento toca uma única vez, logo depois que a abertura de The Office termina ou é pulada.
- 0,0–0,5 s: grito original começa fora da tela à esquerda.
- 0,5–1,0 s: clarão e fumaça anunciam a entrada.
- 1,0–4,0 s: CJ atravessa a recepção em corrida de pânico.
- 4,0–5,0 s: atravessa/abre a porta direita, sai do enquadramento e o áudio se afasta.
- O jogador continua visível e recebe apenas um bloqueio breve de colisão se houver risco de sobreposição; não há tela preta, diálogo ou tutorial.

## Renderização e composição

- Um `SubViewport` 3D transparente será composto sobre a fase 2D.
- A câmera 3D será ortográfica, alinhada ao chão e à perspectiva lateral da recepção.
- O personagem terá escala e contato de pés calibrados para o mesmo piso visual do jogador.
- Uma sombra elíptica suave e uma sombra direcional curta fixam CJ ao chão 2D.
- O tratamento final reproduzirá o render de GTA SA: geometria low-poly, textura difusa de baixa resolução, contraste moderado, iluminação simples e sem aparência PBR moderna.
- Bloom forte, materiais realistas, profundidade de campo e estética Dead Cells ficam proibidos neste cameo.

## Personagem, rig e animação

- Fonte local: `models/player.img`, `anim/ped.ifp` e arquivos relacionados extraídos do RAR fornecido pelo usuário.
- O modelo e a textura serão convertidos para um formato importável pelo Godot sem alterar a silhueta GTA SA.
- O esqueleto terá os ossos necessários para quadril, coluna, cabeça, braços, antebraços, mãos, coxas, pernas e pés.
- A animação `sprint_panic` será recuperada do `ped.ifp` quando tecnicamente possível. Se a conversão não preservar corretamente o movimento, ela será reconstruída sobre o mesmo rig usando a animação original apenas como referência temporal e corporal.
- A corrida terá inclinação do tronco, braços descontrolados, oscilação lateral, passos rápidos e duas pequenas correções de trajetória.
- Nenhuma animação genérica de corrida substituirá silenciosamente `sprint_panic`.

## Sistema de fogo

O efeito segue as evidências do GTA SA, e não uma partícula única presa ao centro:

- Pontos de emissão presos a torso, costas, ombros, braços e pernas.
- Três camadas principais: chama, fumaça e distorção térmica.
- Chamas curtas com subida rápida, rotação e variação de tamanho/cor.
- Fumaça mais lenta e escura, herdando parte da velocidade do personagem.
- Brasas persistem brevemente no trajeto e desaparecem sem sujar permanentemente a fase.
- Uma luz laranja de alcance curto acompanha o corpo e reage visualmente ao piso/porta.
- O sistema acompanha os ossos durante toda a animação e não atravessa o corpo de forma estática.
- O fogo termina quando CJ sai; não causa dano nem espalha incêndio real no gameplay.

## Áudio

- Não será extraído nem redistribuído áudio proprietário dos bancos do GTA.
- Será criado ou usado um grito original curto com intenção de dor, pânico e exagero cômico.
- Passos, fogo e grito usam áudio espacial relativo à trajetória esquerda → centro → porta direita → distância.
- O fogo usa duas camadas com pequenas diferenças de tom, inspirado no comportamento observado do GTA SA.
- A atenuação e o Doppler serão discretos, mantendo legibilidade sem dominar a música/ambiente.

## Integração com a recepção

- Pam e Erin interrompem o idle, viram-se para CJ e recuam/estremecem conforme a distância.
- A porta direita inicia sua animação de abertura antes da colisão e termina de fechar depois da saída.
- A câmera faz somente um pequeno impulso e retorno; não segue CJ como protagonista.
- O evento possui estado próprio e não interfere em missões, itens, diálogos, batalha ou final Loki.
- O evento pode ser repetido em modo de desenvolvimento por uma tecla/argumento de preview, mas ocorre uma única vez no fluxo normal.

## Arquitetura prevista

- `scripts/gta_fire_cameo.gd`: máquina de estados, temporização, trajetória, áudio, sinais e limpeza.
- `scripts/gta_fire_actor_3d.gd`: rig, animação, sockets de fogo e materiais GTA SA.
- `scenes/gta_fire_cameo.tscn`: `SubViewport`, mundo 3D, câmera, luzes e composição transparente.
- `assets/models/gta_cameo/`: conversões locais do modelo, rig e animação.
- `assets/audio/gta_cameo/`: somente efeitos originais/licenciados para o projeto.
- `game.gd`: gatilho após a intro, reações dos NPCs e coordenação da porta.

O conteúdo extraído do GTA permanece local e não será enviado para repositórios ou pacotes públicos sem confirmação de licença/autorização.

## Falhas e alternativas controladas

- Se a extração do DFF/TXD falhar, não será substituída por um boneco moderno. Será usado um modelo low-poly reconstruído com a mesma direção GTA SA.
- Se `sprint_panic` não converter corretamente, a animação será reconstruída quadro a quadro no rig, preservando timing, passada e gestual observados.
- Se a distorção térmica não funcionar bem dentro do `SubViewport`, ela será desativada sem remover chama, fumaça, brasas ou luz.

## Critérios de aceitação

- CJ aparece em 3D com leitura inequívoca de GTA San Andreas.
- Nenhum componente do cameo usa pixel art ou visual Dead Cells.
- A corrida transmite pânico e não parece uma animação genérica.
- O fogo permanece preso a múltiplas regiões do rig durante a corrida.
- Há fumaça, brasas, luz, sombra e áudio espacial sincronizados.
- Pam, Erin e a porta reagem ao acontecimento.
- A sequência completa dura aproximadamente cinco segundos e não quebra o gameplay.
- O projeto inicia sem erros no Godot e o cameo possui modo de preview reproduzível.

## Fora do escopo desta etapa

- Melhorias na cutscene Loki.
- Sistema geral de dano/incêndio para o jogador.
- Conversão do restante do jogo para 3D ou para a estética GTA SA.
- Distribuição pública dos arquivos proprietários extraídos.
