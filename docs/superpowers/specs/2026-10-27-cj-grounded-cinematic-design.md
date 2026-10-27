# CJ grounded cinematic — design curto

## Intenção

Corrigir o cameo do CJ para que o corpo esteja completo e visualmente apoiado no piso durante toda a corrida, sem interferir fisicamente com jogador ou NPCs, e elevar a apresentação cinematográfica sem alterar o áudio fornecido nem a direção direita→esquerda.

## Objetivos

- Reconstruir a parte superior como no sistema de roupas do GTA: `torso.dff/torso.txd` fornece pele, braços e mãos; `vest.dff/vest.txd` fica sobreposto como a regata branca.
- Preservar do `ped.ifp:sprint_panic` o movimento vertical e a gesticulação de pânico; retirar somente a translação horizontal que conflita com a timeline do Godot.
- Ancorar o pé mais baixo do rig no piso em runtime, com correção suavizada e sombra de contato vinculada ao ponto de apoio.
- Tornar o cameo estritamente visual: nenhuma colisão, bloqueio, cancelamento de roll ou deslocamento do jogador; CJ e personagens podem se atravessar.
- Reforçar a linguagem cinematográfica com entrada ampla, push-in suave, tracking central, microimpacto de câmera sincronizado aos passos, letterbox discreto e saída com easing.

## Não objetivos

- Alterar o áudio de 10,37 segundos, inverter a direção da corrida ou substituir a animação GTA por uma animação genérica.
- Dar colisão física ao CJ ou mudar o gameplay permanente da recepção.
- Criar IK complexo que reescreva a pose original de braços/pernas.

## Abordagens consideradas

1. **Abaixar o ator com um número fixo.** Mudança pequena, mas volta a flutuar em outros quadros da animação. Rejeitada.
2. **Montagem GTA em camadas + movimento vertical original + ancoragem de pé em runtime.** Mantém braços, regata e pânico originais, corrige o contato em cada pose e permite polimento cinematográfico independente. Recomendada.
3. **IK completo nos pés.** Contato rígido, porém altera a corrida original, aumenta complexidade e pode produzir joelhos artificiais. Rejeitada para este cameo curto.

## Comportamento verificável

- O GLB deve conter simultaneamente `CJ_Torso` e `CJ_Vest`.
- Durante amostras representativas da corrida, o pé mais baixo deve permanecer dentro da tolerância configurada do plano do chão.
- `_apply_gta_cameo_collision_block()` deve retornar `false` e não modificar posição, velocidade ou roll do jogador.
- A câmera principal deve entrar e sair do close sem salto; barras e impacto devem zerar ao terminar/resetar o cameo.
- A suíte existente da cutscene Loki e do extrator GTA deve continuar passando.
