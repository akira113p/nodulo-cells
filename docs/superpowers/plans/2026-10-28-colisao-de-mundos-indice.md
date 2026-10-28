# Colisão de mundos — índice dos planos

Spec: `docs/superpowers/specs/2026-10-28-colisao-de-mundos-design.md` (aprovada em 2026-10-28).

A spec cobre cinco subsistemas que funcionam e se testam sozinhos. Um plano por subsistema,
nesta ordem (cada um escrito quando o anterior terminar, com o que ele produziu à mão):

| # | Plano | Entrega testável | Depende de |
|---|---|---|---|
| A | `2026-10-28-colisao-A-assets-rea.md` | Todos os assets de outros jogos que B–E usam, extraídos de arquivos reais, com evidência do REA, proveniência por SHA-256 e um catálogo que o Godot carrega | — |
| B | Corrupção da Diretoria | As três etapas no alarme (`dc_sacrificio.start_alarm`): objetos piscando em itens reais, rachaduras com mundos reais, itens caindo e trocas permanentes, contador de integridade; sem perder FPS | A |
| C | Lutas na linguagem do SSF2 | Meta Knight e Ganondorf em sequência na Diretoria limpa; fórmulas reais (`Utils.as`), dados de golpe reais, HUD/fonte/sons/efeitos do SSF2, kit do estagiário com ataques reais do Dead Cells, cartões de lição e recomeço | A |
| D | Terno da Nódulo em todos | Uniforme no traço de cada jogo em todos os personagens (menos o estagiário), em todo o jogo, sem mudar quadros/poses/pés | A (Pokémon), Minecraft já importado |
| E | Epílogo do multiverso | Todos os personagens de todos os jogos, de terno, reunidos diante da porta do Núcleo | A, D |
