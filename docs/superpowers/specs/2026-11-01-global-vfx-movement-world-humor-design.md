# Linguagem global de VFX — movimento, mundo e humor

## Intenção

Transformar o jogo inteiro em uma experiência de ação descontraída, responsiva e reconhecível, na qual o jogador
mantém o controle preciso e o escritório reage de maneira física, exagerada e engraçada. Os efeitos devem melhorar
o *game feel* e a leitura antes de servir como decoração.

O projeto já possui corrida, caminhada, pulo, pulo duplo, mergulho, rolamento, aterrissagem, coyote time e diferentes
andares/sistemas. O Data Center já prova a direção: efeitos localizados, perigo autoritativo, camadas reativas de
ambiente e humor que não interrompe o controle. A proposta amplia essa linguagem para o restante do jogo.

## Objetivos

- Tornar movimentação, aterrissagem, esquiva e travessia imediatamente prazerosas.
- Fazer objetos e setores parecerem parte de um escritório vivo, não um fundo estático.
- Misturar humor discreto contínuo com picos absurdos provocados pelas ações do jogador.
- Dar identidade própria a cada andar sem perder uma linguagem visual comum.
- Fazer VFX, SFX, câmera e reação de cenário nascerem do mesmo evento de gameplay.
- Escalar o espetáculo conforme velocidade, sequência de ações e caos, sem prejudicar leitura ou desempenho.

## Não objetivos

- Não alterar boss fights, balanceamento de combate ou progressão de armas neste passe.
- Não adicionar partículas apenas para preencher a tela.
- Não transformar o movimento em física imprevisível ou retirar controle do jogador por uma piada.
- Não escurecer o tom geral; o jogo deve permanecer descontraído mesmo quando o cenário estiver caótico.
- Não redesenhar todos os mapas nem substituir assets que já funcionam.

## Antiobjetivos

- Assets externos com escalas, filtros e cores diferentes parecendo colados no mapa.
- Feixes e flashes atravessando a tela sem origem legível.
- Tremor de câmera constante, efeitos cobrindo plataformas ou HUD e mensagens que bloqueiam o jogo.
- A mesma piada, o mesmo som ou a mesma explosão repetidos em toda sala.
- Efeitos ambientais sugerindo colisão ou perigo quando são apenas decorativos.

## Abordagens consideradas

### 1. Precisão primeiro

O personagem permanece firme e o caos é quase todo cosmético. É confiável para plataforma, mas deixa o humor pouco
integrado ao mundo.

### 2. Física cômica

Objetos e personagens recebem reações físicas amplas. Gera situações espontâneas, porém aumenta bugs, ruído e perda
de controle.

### 3. Híbrido responsivo — escolhido

O personagem conserva controles previsíveis; cenário, câmera, áudio e objetos decorativos exageram a consequência.
Tropeços só aparecem como animações curtas ou momentos roteirizados e nunca substituem uma entrada válida do jogador.
Essa solução entrega precisão de ação e humor físico ao mesmo tempo.

## Princípio central: ação, consequência e piada

Todo efeito importante deve ter três partes coordenadas:

1. **Ação:** o que o jogador fez — correr, frear, pular, mergulhar, rolar, aterrissar ou atravessar um objeto.
2. **Consequência:** resposta física e audiovisual — papel, poeira, cadeira, tela, luz, som, câmera e decalque.
3. **Piada:** comentário curto do mundo — carimbo, mensagem corporativa, reação de funcionário ou objeto absurdo.

A consequência é obrigatória; a piada é probabilística e tem intervalo mínimo para não cansar.

## Sistema de intensidade

Um `WorldResponseDirector` recebe eventos sem modificar a física do jogador. Ele calcula um nível visual de 0 a 3:

- **0 — expediente normal:** detalhes discretos, poeira baixa e mundo calmo.
- **1 — ritmo:** corrida contínua, pulos encadeados e pequenas reações próximas.
- **2 — produtividade:** esquivas, mergulhos e travessia rápida acionam papéis, props e câmera curta.
- **3 — reestruturação:** sequência excepcional ou evento roteirizado permite destruição cômica e mensagens raras.

O nível sobe com ações variadas e velocidade, não com apertar o mesmo botão. Ele cai suavemente. O diretor aplica
orçamentos separados para partículas, luzes, áudio, câmera e mensagens, respeitando o modo reduzido já existente.

## Movimento

### Corrida

- Pequenos puffs adequados ao piso: carpete, concreto, madeira, poeira técnica ou cinza.
- Papéis próximos inclinam e deslizam na direção do deslocamento; não nascem do nada quando há props disponíveis.
- Rastro de velocidade muito curto, preso à silhueta e ativado apenas acima de um limiar real.
- Passos alternados e variação leve de pitch, sem tocar áudio a cada frame.

### Frenagem e mudança brusca de direção

- Skid curto no piso, compressão da pose e deslocamento de objetos leves próximos.
- Café em copos e plantas reagem com animação secundária.
- Em intensidade alta, um papel recebe carimbo `URGENTE` e cruza a tela por menos de um segundo.

### Pulo e pulo duplo

- Pulo: compressão no chão e poeira lateral baixa.
- Pulo duplo: anel fino feito de folhas, clipes ou pixels de interface, variando por andar.
- O efeito fica abaixo dos pés e nunca encobre a trajetória ou uma plataforma.

### Rolamento/esquiva

- Silhueta limpa, três imagens residuais no máximo e arco curto de papéis/poeira.
- Cadeiras giratórias e caixas leves reagem ao raio de passagem sem alterar a colisão principal.
- Esquiva por pouco pode exibir `DENTRO DO PRAZO` discretamente, com cooldown longo.

### Mergulho e aterrissagem

- Antecipação de velocidade no ar e impacto proporcional à velocidade vertical.
- Onda de chão baixa, poeira do material, props leves saltando e câmera com impulso vertical amortecido.
- Aterrissagem forte rara pode carimbar `RECEBIDO`, `APROVADO` ou `FORA DO ESCOPO` no piso, sem HUD modal.
- TerraLux continua responsável pelas cenas 3D; um compositor 2D equivalente atende os andares pixelados.

## Mundo vivo

### Famílias de objetos reativos

- **Papel:** pilhas, folhas, pastas, post-its e formulários; baratos e frequentes.
- **Mobiliário leve:** cadeiras, lixeiras, caixas, divisórias e carrinhos; movimento curto com retorno ou repouso seguro.
- **Máquinas:** impressoras, monitores, relógios de ponto, vending machines e servidores; estados normal, irritado e falha.
- **Orgânicos:** plantas e café; balanço, respingos e folhas.
- **Infraestrutura:** lâmpadas, sprinklers, cabos, elevadores e portas; resposta contextual e nunca falsa sinalização.

Cada prop usa um perfil declarativo de massa visual, raio de reação, duração, sons permitidos e se pode quebrar. Props
puramente decorativos não entram na física principal; recebem animação controlada e retornam a um estado válido.

### Estados ambientais

Os setores podem assumir estados leves sem reconstruir o mapa:

- normal;
- sobrecarregado;
- danificado;
- em recuperação.

Luzes, telas, partículas e sons mudam juntos. A transição deve ser local e motivada por evento. O Data Center usa
fogo, fumaça e eletricidade; escritórios usam papel, toner, café e iluminação; áreas digitais usam glitches curtos e
interfaces, sem aplicar o mesmo efeito em todos os lugares.

## Humor integrado

### Humor discreto

- Monitores e placas alternam mensagens corporativas absurdas.
- Impressoras recusam tarefas, relógios de ponto julgam atrasos e plantas recebem etiquetas de patrimônio.
- NPCs olham para o estrago ou protegem o café sem interromper o jogador.
- Objetos têm microvariações para que a piada não seja idêntica em toda repetição.

### Picos provocados pelo jogador

- Destruição de divisória: `REESTRUTURAÇÃO DE EQUIPE`.
- Sequência rápida de salas: indicador temporário `PRODUTIVIDADE`.
- Aterrissagem perfeita: carimbo `APROVADO`.
- Quase falha ou recuperação: `PRAZO PRORROGADO`.
- Área secreta: `SALA DE DESCANSO NÃO AUTORIZADA`.
- Morte: avaliação de desempenho curta, pulável e com grande variedade de textos.

Mensagens aparecem no mundo ou em uma faixa pequena; nunca como janela modal. Um gerenciador evita repetição por
categoria e impede duas piadas competindo ao mesmo tempo.

## Linguagem visual global

- Formas grandes primeiro, partículas pequenas depois.
- Paleta do andar controla a cor; emissivos quentes indicam energia/perigo, não simples decoração.
- Pixel art usa snapping e filtro nearest; samplers suaves podem usar linear apenas quando forem fumaça, fogo ou luz.
- Eventos decorativos ficam atrás do jogador; confirmação de ação pode ficar na silhueta; perigos ficam claramente
  separados dos dois.
- Luz e pós-processamento recebem impulsos curtos, nunca uma cobertura constante.
- Raios elétricos têm origem e destino próximos; apenas cabos verticais justificam descargas longas.

## Linguagem sonora e câmera

- Cada evento possui uma camada física principal e, nos eventos fortes, uma camada de escritório ou estrutura.
- Sons repetitivos usam pools, variação pequena de pitch e limite por categoria.
- A câmera usa impulsos direcionais amortecidos: horizontal para frenagem, vertical para pouso e radial para impacto.
- Tremor depende da distância e não é usado para pequenas piadas.
- Opções de intensidade visual, tremor e flashes respeitam o modo reduzido.

## Identidade por área

- **Recepção/escritórios:** papel, café, carpete, divisórias e impressoras.
- **Andares de treinamento:** UI corporativa, carimbos, quadros e objetos didáticos reagindo.
- **Área digital/Windows:** janelas, cursores, pixels e glitches locais.
- **Data Center/Subsolo:** fogo, fumaça, eletricidade, detritos e máquinas — passe já iniciado.
- **Cenas 3D:** TerraLux para contato com piso, partículas volumétricas e reação cinematográfica controlada.

## Arquitetura proposta

- `WorldResponseDirector`: recebe eventos globais, calcula intensidade e aplica orçamentos.
- `PlayerMotionFeedback`: traduz estados já existentes do jogador em eventos sem alterar a física.
- `ReactiveProp`: perfil reutilizável para objetos leves, máquinas e elementos quebráveis.
- `OfficeComedyDirector`: escolhe mensagens/contextos com cooldown e memória de repetição.
- `FxProfile`: recurso por andar com paleta, materiais de piso, pools, limites e efeitos permitidos.

Os sistemas comunicam por eventos como `run_started`, `hard_landed`, `rolled_near_prop`, `room_crossed_fast` e
`environment_state_changed`. A lógica de movimento continua em `player.gd`; os novos módulos observam seus estados e
não substituem velocidade, colisão, coyote time ou timers de entrada.

## Desempenho e segurança visual

- Pools para folhas, detritos, decals e áudio; nada de criar nós continuamente durante corrida.
- Culling por câmera e teto por família de efeito.
- Três níveis de qualidade mais modo reduzido.
- Redução automática antes de remover feedback essencial: primeiro partículas secundárias, depois luzes decorativas.
- Testes garantem que efeitos não alteram posição/velocidade, que cooldowns funcionam e que o orçamento é respeitado.
- Capturas de cada andar validam composição, escala, contraste e ausência de elementos flutuando ou atravessando HUD.

## Ordem recomendada

1. Instrumentar movimento e criar perfis de piso sem mudar a física.
2. Implementar aterrissagem, rolamento, frenagem e corrida em uma sala representativa.
3. Adicionar papel e dois props reativos reutilizáveis.
4. Integrar o diretor de humor com poucas mensagens de alta qualidade.
5. Criar perfis por andar e expandir gradualmente.
6. Fazer passe de SFX/câmera, acessibilidade, desempenho e revisão visual global.

## Critérios de sucesso

- O personagem continua tão previsível quanto antes em testes de movimento.
- Corrida, rolamento, pulo duplo e aterrissagem são distinguíveis sem olhar o HUD.
- O jogador provoca reações visíveis no cenário em menos de cinco segundos de movimento normal.
- Humor aparece tanto em segundo plano quanto em picos, mas nunca bloqueia o controle.
- Cada área é reconhecível por seus efeitos e ainda parece pertencer ao mesmo jogo.
- Modo reduzido mantém sinais de ação e perigo, removendo apenas camadas secundárias.

## Decisões deixadas ao implementador

- Valores exatos de duração, escala, quantidade e cooldown, ajustados por playtest.
- Estrutura final dos recursos Godot, desde que perfis permaneçam declarativos e testáveis.
- Quais assets existentes serão reutilizados em cada protótipo, após auditoria visual e de licença.
