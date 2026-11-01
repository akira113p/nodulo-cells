# Andares 3, 4 e 5 como fases, polimento e mundo vivo — design

Brainstorm de 2026-11-01 (análise do jogo inteiro) e escolhas do Samuel na caixinha. Este documento registra o porquê, o escopo e as decisões; o plano está em `docs/superpowers/plans/2026-11-01-andares-fases.md`.

## Intenção

O jogo tem um começo forte (andares 0–2) e um clímax forte (Subsolo), mas o meio é fraco e o conjunto ainda parece protótipo:

- Os andares 3, 4 e 5 são corredores com 1 NPC; o 3 e o 4 não têm plataforma.
- O ensino de onboarding é raso: 2 a 4 falas por NPC, o "treinamento de phishing" do Meta Knight é só uma luta, e o quiz do Colecionador é 1 pergunta de resposta óbvia.
- O jogador vê atalhos de debug no HUD ("B Chefe / L Final") e o título do andar aparece duas vezes.
- O elevador não agrada e o mundo dos andares 0–2 é quase só cenário.

Objetivo: cada andar do meio ensina uma parte do onboarding **jogando**, o meio do jogo ganha peso, e a interface deixa de mostrar o que é de desenvolvedor.

## Escopo (escolhido)

- Polimento: ideias 1–5 (atalhos de debug, título único, rótulos sem colisão, textos atualizados, sombra de contato nos NPCs).
- Segurança do repositório: ideia 39 (snapshot local feito em `refs/backup/wip-2026-11-01`).
- Andares 3–5 como fases: ideias 6–11 (triagem de phishing, quadro de riscos, duelo de perguntas, salas ricas, Células, item de outro universo na luta).
- Elevador novo: ideia 34, só nos trechos de animação (o arquivo tem mudanças de outra sessão).
- Mundo vivo nos andares 0–2: ideias 22–25.
- Subsolo, o que resta: ideias 43–44.

## Fora do escopo e anti-objetivos

- Skin nova no estagiário (só a skin social). Nada do MetaHealth. Nada desenhado "de cabeça" a partir de outro jogo: só REA ou o que já está documentado em `assets/externos/LICENCAS.md`; a arte original do escritório continua gerada por código.
- Commitar mudanças de outra sessão. Os trechos meus em arquivos compartilhados vão em commits "só meus" quando o contexto existe no HEAD, e em `docs/andares/ganchos_*.patch` quando não existe (`game.gd` no HEAD não conhece lutas, notebook nem final).
- Falhar o jogador por um desafio: errar custa vantagem, nunca bloqueia a missão.

## Abordagens consideradas

1. **Telas modais próprias (escolhida).** Cada desafio é uma `CanvasLayer` com `_draw()` no estilo da interface do Dead Cells, lógica pura em funções estáticas e dados em JSON. Testa sem janela, não depende do estado do Win11 e fica isolada das outras sessões.
2. Reusar o desktop do Win11 como hospedeiro. Aproveita o app de e-mail, mas amarra o desafio ao `win11_andar` (que só existe no Open Space) e ao tamanho das janelas.
3. Mecânicas no mundo 2D (coletar e-mails, empurrar post-its). É mais "jogo", mas exige física, colisão e plantas novas; fica como evolução.

Efeito do desafio na luta: **nível do computador** (escolhida; o `ssf2_andar` já guarda `nivel_atual` e baixa um nível por derrota). Alternativa descartada: dano inicial do chefe, que mexeria no lutador de 3,2 mil linhas.

## Decisões

- D1. Dados em `data/andares_desafios.json` (6 e-mails, 6 cartas de risco, 5 perguntas, mapa de Células); lógica em `scripts/andares/*_logica.gd`; um controlador `scripts/andares/andares.gd` filho do `game`.
- D2. Triagem (andar 3): 3 e-mails legítimos e 3 de phishing, um deles com remetente com o domínio correto (golpe do "favor do CEO") para ensinar "confirme por outro canal". Acertos 6 → computador −2 níveis; 4–5 → −1; menos → 0. Esc pula (sem bônus).
- D3. Quadro de riscos (andar 4): cartas para Comunicar, Plano ou Escalar contra um relógio de 40 s; erro soma 5 s. Mesma tabela de bônus.
- D4. Duelo (andar 5): 5 perguntas; acertar tira 1 de 5 pontos de paciência do Colecionador; errar chama um ataque de células que se desvia pulando (3 vidas; zerar reinicia a rodada sem punição). Vencer chama o mesmo caminho do quiz antigo (`_answer_quiz`), então o alarme e o Subsolo continuam iguais. Esc desiste sem concluir.
- D5. Cenário vivo (`andares_cenario.gd`, nó filho do `game`): câmeras de CFTV que seguem o estagiário (3), TVs de alerta e sirene (4), retratos do elenco extraído (5). Nada entra em `dc_world.gd`.
- D6. Célula por andar: sete células coloridas no HUD, acesas conforme as missões; no Subsolo elas orbitam o estagiário na despedida.
- D7. Atalhos B e L continuam funcionando; só a dica some do HUD e do banner, a menos que o jogo seja iniciado com `--debug`.
- D8. Elevador: a viagem passa a mostrar o poço (cabos, andares passando, vibração da cabine) e um jingle por universo; tempos e a lógica de bloqueio não mudam.

## O que fica para quem constrói

Ritmo exato e textos dos feedbacks, posições dos adereços de cada sala, cores das Células, e o formato das animações do elevador, desde que os testes do plano passem e o jogo continue em 55+ FPS na UHD 620.
