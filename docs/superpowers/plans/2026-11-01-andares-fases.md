# Andares 3, 4 e 5 como fases — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (inline) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** polir a interface, transformar os andares 3–5 em fases com ensino jogável, dar vida aos andares 0–2, renovar o elevador e fechar as pendências do Subsolo.

**Architecture:** lógica pura (funções estáticas) + dados JSON + telas modais `CanvasLayer` com `_draw()`, ligadas ao jogo por ganchos mínimos; testes Godot headless em `tests/` (`tools/glitch/rodar_testes.sh <padrão>`).

**Tech Stack:** Godot 4.7.2 (GDScript), Python 3 para ferramentas, REA para assets.

**Spec:** `docs/superpowers/specs/2026-11-01-andares-fases-design.md`

## Global Constraints

- Estagiário só com a skin social; nada do MetaHealth; assets de outros jogos só via REA (proveniência em `assets/rea/*/REA_PROVENIENCIA.json`) ou CC0 registrado em `assets/externos/LICENCAS.md`.
- `scripts/game.gd`, `scripts/ui/dc_overlay.gd`, `scripts/world/dc_world.gd`, `dc_elevator.gd`, `dc_layouts.gd` e `data/onboarding_config.json` têm mudanças de outra sessão: antes de editar, guardar cópia; depois, gerar o diff só meu. Commitar só os meus trechos (`git apply --cached`) ou guardar em `docs/andares/ganchos_*.patch`.
- Suite verde (menos testes de outra sessão): `tools/glitch/rodar_testes.sh`. Flashes ≤ 3/s (o SafetyGovernor vale para qualquer efeito novo de tela cheia).
- Texto de jogo em português; sem emoji na interface.

## Review Focus

- Jogador que aperta teclas durante o desafio: nenhuma tecla pode vazar para o escritório (E, B, L, F1) — testar no controlador.
- Esc no meio de qualquer desafio: volta ao andar sem conceder a missão e sem travar o controle.
- Trocar de sala ou usar o elevador/admin durante um desafio: encerra limpo (sem nó órfão).
- Desafio repetido depois de derrota na luta: não refaz a triagem; o bônus continua.
- Andar já vencido: sem desafio, só a fala final.

---

### Task 1: Regras puras da interface (atalhos, rótulos, título)

**Files:** Create `scripts/ui/dc_ui_regras.gd`; Test `tests/test_dc_ui_regras.gd`; Modify (ganchos) `scripts/ui/dc_overlay.gd`.

**Interfaces:** Produces `DcUiRegras.atalhos_visiveis(args: PackedStringArray) -> bool` (true só com `--debug`); `DcUiRegras.empilhar_rotulos(rects: Array[Rect2], folga: float) -> Array[float]` (deslocamento vertical de cada rótulo, ≤ 0, sem sobreposição, ordem preservada).

- [ ] Teste (RED): sem `--debug` falso, com `--debug` verdadeiro; três rótulos sobrepostos viram três sem interseção; rótulos distantes ficam em 0.
- [ ] Implementar as duas funções; ligar no overlay: `_draw_hotkeys` sai cedo sem atalhos, o banner de vitória só mostra `[E] Continuar`, o cartão de título não repete a fase, `_draw_labels` aplica os deslocamentos.
- [ ] Rodar `tools/glitch/rodar_testes.sh dc_ui_regras`; commit dos arquivos novos e dos trechos do overlay.

### Task 2: Textos e créditos atualizados

**Files:** Modify `data/onboarding_config.json` (fala do Seu Moeda, título), `README.md`, `CREDITOS.md`; Test `tests/test_textos_atuais.py`.

- [ ] Teste (RED): nenhuma fala nem o README dizem "só o Dead Cells"; CREDITOS cita SSF2, GTA San Andreas, Minecraft, ULTRAKILL, Dark Souls e OpenGameArt.
- [ ] Reescrever as frases (o Seu Moeda vira pista do multiverso), a introdução do README e a seção de créditos.
- [ ] Rodar `python3 -m unittest tests.test_textos_atuais`; commit só dos meus trechos.

### Task 3: Sombra de contato nos NPCs

**Files:** Modify `scripts/world/dc_world.gd` (desenho dos NPCs); Test `tests/test_npc_sombra.gd`.

- [ ] Teste (RED): função pura `DcUiRegras.sombra_npc(rect: Rect2) -> Dictionary` devolve elipse centrada nos pés, largura entre 50% e 90% da do sprite.
- [ ] Desenhar a elipse (alfa 0,35) e um contorno de luz fino do lado da luminária mais próxima.
- [ ] Rodar o teste e conferir em foto (`tools/capture_rooms.gd`).

### Task 4: Dados e lógica dos desafios

**Files:** Create `data/andares_desafios.json`, `scripts/andares/desafio_dados.gd`, `scripts/andares/triagem_logica.gd`, `scripts/andares/riscos_logica.gd`, `scripts/andares/duelo_logica.gd`; Test `tests/test_andares_logica.gd`.

**Interfaces:** `DesafioDados.carregar() -> Dictionary` (valida e devolve `triagem`, `riscos`, `duelo`, `celulas`); `TriagemLogica.avaliar(email: Dictionary, decisao: String) -> Dictionary{certo, pistas}`; `TriagemLogica.bonus_cpu(acertos: int, total: int) -> int` (6/6 → 2, ≥ 4 → 1, senão 0); `RiscosLogica.avaliar(carta: Dictionary, destino: String) -> bool`; `RiscosLogica.tempo_restante(limite: float, usado: float, erros: int) -> float` (erro soma 5 s); `DueloLogica.novo(perguntas: Array) -> Dictionary`; `DueloLogica.responder(estado: Dictionary, escolha: int) -> Dictionary` (acerto tira 1 de paciência; erro dispara ataque); `DueloLogica.acertou_projetil(jogador: Rect2, proj: Rect2) -> bool`.

- [ ] Testes (RED): 6 e-mails com 3 de cada tipo e pistas não vazias; 6 cartas, 2 por destino; 5 perguntas com exatamente uma correta e explicação; tabela de bônus; duelo de 5 acertos vence, erro seguido de 3 acertos de projétil perdidos zera as vidas e reinicia a rodada.
- [ ] Escrever o JSON e as funções.
- [ ] Rodar `rodar_testes.sh andares_logica`; commit.

### Task 5: Controlador e triagem do andar 3

**Files:** Create `scripts/andares/andares.gd`, `scripts/andares/andares_triagem.gd`; Test `tests/test_andares_triagem.gd`; Modify (ganchos) `scripts/game.gd`, `scripts/ssf2/ssf2_andar.gd`.

**Interfaces:** `Andares.setup(game, player)`, `Andares.pede_desafio(andar: String) -> bool`, `Andares.iniciar(andar: String, ao_terminar: Callable)`, `Andares.locks_player() -> bool`, `Andares.encerrar()`; `ssf2_andar.bonus_cpu: int` aplicado em `_nova_partida`.

- [ ] Teste (RED): falar com o Meta Knight leva à triagem (estado `triagem`), responder as 6 decide o bônus, o computador começa em `nivel_cpu - bônus`, a luta começa; Esc pula sem bônus; teclas E/B/L não vazam; trocar de sala encerra limpo; após derrota o desafio não repete.
- [ ] Implementar a tela (janela de e-mail estilo Dead Cells, botões 1/2 e mouse, "AMEAÇA DETECTADA" + item que cai quando erra) e os ganchos.
- [ ] Rodar `rodar_testes.sh andares` e `ssf2_andar`; commit dos arquivos meus; ganchos em `docs/andares/ganchos_game.patch`.

### Task 6: Quadro de riscos do andar 4

**Files:** Create `scripts/andares/andares_riscos.gd`; Test `tests/test_andares_riscos.gd`; Modify `scripts/andares/andares.gd`.

- [ ] Teste (RED): fluxo no andar 4 (cartas, tempo, erro soma 5 s, bônus no nível do computador).
- [ ] Implementar a tela (três colunas, carta que voa até a coluna, relógio do prazo).
- [ ] Rodar os testes; commit.

### Task 7: Duelo do Colecionador no andar 5

**Files:** Create `scripts/andares/andares_duelo.gd`; Test `tests/test_andares_duelo.gd`; Modify `scripts/andares/andares.gd`, (gancho) `scripts/game.gd` (`_advance_dialogue`).

- [ ] Teste (RED): vencer o duelo conclui `aprovacao_diretor` pelo mesmo caminho do quiz e dispara o alarme; Esc desiste sem concluir; zerar vidas reinicia a rodada; andar já vencido não abre o duelo.
- [ ] Implementar a tela (retrato animado do Colecionador, barra de paciência, fase de desvio com pulo).
- [ ] Rodar os testes e `sacrificio`; commit.

### Task 8: Cenário vivo dos andares 3, 4 e 5

**Files:** Create `scripts/andares/andares_cenario.gd`; Test `tests/test_andares_cenario.gd`; Modify `scripts/world/dc_layouts.gd` (decoração extra, só trechos meus).

- [ ] Teste (RED): cada andar cria os adereços certos (3 câmeras no 3, 2 TVs e uma sirene no 4, retratos no 5) e a câmera de CFTV aponta para o estagiário dentro de ±35°.
- [ ] Implementar os desenhos e os adereços de layout; fotografar com `tools/capture_rooms.gd`.
- [ ] Commit.

### Task 9: Células por andar

**Files:** Create `scripts/andares/celulas_logica.gd`; Test `tests/test_celulas.gd`; Modify (ganchos) `scripts/ui/dc_overlay.gd`, `scripts/subsolo/subsolo_homenagem.gd`.

- [ ] Teste (RED): sete células, acesas conforme as missões; ordem e cores fixas por universo.
- [ ] Desenhar a fileira no HUD e a órbita na despedida.
- [ ] Commit.

### Task 10: Item de outro universo na luta do SSF2

**Files:** Create `scripts/ssf2/ssf2_perigo.gd`; Test `tests/test_ssf2_perigo.gd`; Modify `scripts/ssf2/ssf2_cena.gd`.

- [ ] Teste (RED): o item cai uma vez por luta, com sombra de aviso, e acerta quem estiver embaixo via `receber_golpe`.
- [ ] Implementar com o bloco de TNT extraído; se a API do lutador não aceitar golpes externos sem efeitos colaterais, descartar e registrar em `docs/andares/LEIAME.md`.
- [ ] Commit.

### Task 11: Elevador novo (só os trechos de animação)

**Files:** Create `scripts/world/dc_elevador_poco.gd`; Test `tests/test_elevador_poco.gd`; Modify (só meus trechos) `scripts/world/dc_world.gd`, `scripts/world/dc_elevator.gd`, `scripts/world/dc_sfx.gd`.

- [ ] Teste (RED): função pura de posição dos cabos/andares passando em função do progresso (monótona, ± vibração limitada); o jingle por universo existe para cada andar.
- [ ] Implementar o poço visível, vibração da cabine e jingles; conferir quadros da viagem.
- [ ] Commit.

### Task 12: Mundo vivo dos andares 0–2

**Files:** Create `scripts/andares/andares_props.gd`, `scripts/andares/arcade_chuva.gd`; Test `tests/test_andares_props.gd`; Modify (ganchos) `scripts/game.gd` (E nos adereços), `data/onboarding_config.json` (segredos).

- [ ] Teste (RED): impressora, bebedouro e fliperama respondem ao E perto deles; o fliperama roda 25 s e devolve pontuação; NPC dá um passo atrás quando o estagiário rola perto; segredo com página de lore conta uma vez; recorde da Célula salvo em `user://`.
- [ ] Implementar e fotografar.
- [ ] Commit.

### Task 13: Subsolo — armadilha Pit-fall e Dark Souls

**Files:** Modify `scripts/subsolo/subsolo_referencias.gd`, `data/subsolo_referencias.json`; Test `tests/test_subsolo_referencias.gd`; investigar `tools/subsolo/extrair_darksouls.py` (FSB4).

- [ ] Teste (RED): a armadilha prende o estagiário por 1,2 s e tira 8 de vida uma vez por passagem.
- [ ] Implementar com o item `pitfall` já extraído; tentar decodificar as vozes FSB4 em tempo limitado e registrar o resultado.
- [ ] Commit.

### Task 14: Fechamento

- [ ] Rodar a suite inteira (`tools/glitch/rodar_testes.sh` e os testes Python), gerar `docs/andares/LEIAME.md`, atualizar `NOTES.md`, regravar o vídeo do percurso, fotografar estrela/Pokébola/invasão, atualizar a memória do projeto.
