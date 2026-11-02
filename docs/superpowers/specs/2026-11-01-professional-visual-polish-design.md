# Passe visual profissional — design aprovado

## Intenção

Deixar os sete andares do jogo mais bonitos, coerentes e profissionais sem remover nenhum personagem, prop, cenário,
sistema, referência, missão ou efeito existente. O trabalho melhora o que já existe: composição, posição, escala,
profundidade, iluminação, chão, plataformas, interface e intensidade dos VFX.

## Diagnóstico visual

As capturas dos sete andares mostram bastante conteúdo e personalidade. O principal problema não é falta de assets,
mas hierarquia inconsistente:

- personagens, props e efeitos disputam atenção em algumas salas;
- outras áreas têm grandes espaços visualmente vazios;
- nomes, prompts, objetivo, HUD e banner de entrada podem competir entre si;
- iluminação, filtros e contraste não diferenciam suficientemente os andares;
- chão, plataformas e fundo nem sempre parecem compartilhar profundidade;
- objetos grandes às vezes encobrem o jogador;
- o Data Center possui o acabamento mais coeso e serve como referência de qualidade.

## Abordagem escolhida

Passe híbrido em duas camadas:

1. regras globais de composição, escala, iluminação, profundidade, interface e intensidade de VFX;
2. polimento individual de cada andar, preservando sua identidade e todo o conteúdo atual.

## Restrições

- Não remover conteúdo existente.
- Não alterar missões, física, colisões, progressão, boss fights ou regras de gameplay.
- Reposicionamentos não podem bloquear interação, portas, elevadores ou plataformas.
- Assets externos só entram após análise de licença, estilo e função; nenhuma instalação é necessária neste momento.
- Efeitos não podem encobrir o jogador, perigos, plataformas ou HUD.
- Descargas elétricas longas permanecem verticais e justificadas por cabos; sem raios laterais atravessando a tela.
- O tom continua descontraído, colorido e legível; não transformar o jogo em um cenário sombrio.
- Preservar o modo reduzido e as opções existentes de flashes/tremor.

## Resultado visual esperado

- Silhueta do jogador legível em todos os andares.
- Cada andar reconhecível por paleta, iluminação e detalhes, mas pertencendo ao mesmo jogo.
- Props ancorados ao chão ou parede, sem flutuação ou sobreposição acidental.
- Planos de fundo mais calmos que os elementos interativos.
- Chão e plataformas com contato, bordas e profundidade consistentes.
- Banners, nomes e prompts aparecem por prioridade e não se atropelam.
- VFX existentes recebem escala, cor, filtro, camada e orçamento coerentes.
- Data Center preservado e usado como referência, não refeito.

## Ordem aprovada

1. Congelar uma linha de base visual e inventário para garantir que nada seja removido.
2. Aplicar regras globais de UI, contraste, profundidade e iluminação.
3. Polir Recepção, Open Space e Laboratório, hoje mais carregados.
4. Polir Segurança, Sala de Crise e Diretoria, hoje mais vazios.
5. Harmonizar VFX de movimento e ambiente sem mudar gameplay.
6. Revisar o Data Center apenas para consistência global.
7. Capturar todos os andares e corrigir problemas visuais óbvios antes da entrega.

## Critérios de aceitação

- Todos os sete andares possuem capturas de entrada e de gameplay sem banner.
- Contagem de decoração nunca fica abaixo da linha de base: Recepção 16, Open Space 27, Laboratório 17,
  Segurança 11, Sala de Crise 10, Diretoria 13 e Data Center 18.
- Nenhum NPC, item, porta, elevador ou plataforma desaparece.
- Prompts próximos não se sobrepõem; todo prompt continua acessível no contexto correto.
- Jogador mantém contraste suficiente contra fundo, NPCs e VFX.
- Testes existentes permanecem verdes e novas regras visuais possuem testes puros.
- Revisão visual não encontra objetos flutuando, enterrados, atravessando o HUD ou cobrindo rotas.

