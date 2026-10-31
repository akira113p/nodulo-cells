# Golpes do estagiário — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Cada golpe do estagiário com animação própria, J,J,J que sai apertando rápido seguido de rajada com finalizador, e especiais carregados com K segurado (parado, lado, baixo).

**Architecture:** As ferramentas de `tools/ssf2/` passam a tirar golpes de outros lutadores do `.tar` (Meta Knight, Donkey Kong, Pikachu, Ichigo) do mesmo jeito que já tiram os do Mario: números, linha do tempo, scripts, efeitos e sons, sem vozes. A esteira do `luta_estagiario.py` monta uma animação própria por golpe a partir do atlas `beheadedTerraria`. O motor (`ssf2_lutador.gd`) ganha três coisas: o aperto guardado no jab, a passagem do a3 para a rajada, e a troca toque/segurar no K. A carga usa o rótulo `charging` que o motor já trata.

**Tech Stack:** Python 3 (tools/ssf2, unittest), Godot 4.7.2 GDScript (testes `extends SceneTree`), REA (evidência).

**Spec:** `docs/superpowers/specs/2026-10-30-golpes-do-estagiario-design.md`

## Global Constraints

- **Visual do estagiário:** só a skin `estagiario` (roupa social) do atlas `beheadedTerraria`, com a mesma recoloração, cabeça e gravata. O `indices.json` deve dar 0 pixels fora da skin em todo rótulo.
- **Origem dos dados:** números, linhas do tempo, efeitos e sons saem do `SSF2BetaLinux.v1.4.0.1.tar` pelas ferramentas de `tools/ssf2/`.
  - O REA prova a identidade e o conteúdo de cada DAT novo.
  - A evidência vai para `docs/rea/ssf2_luta_<fonte>_evidence.json`.
  - Nada de imitar uma rotina que não deu para portar: ela vira pendência no ledger.
- **Vozes:** nenhum `attackVoice*` nem `playVoiceSound` de outro lutador toca no estagiário.
- **Fontes, com o `chargetime_max` de cada carregado:**

  | Golpe novo | Lutador | Arquivo | Rótulos | `chargetime_max` |
  | --- | --- | --- | --- | --- |
  | `a_rajada` | Meta Knight | DAT162 | `a` | — |
  | `b_carregado` | Donkey Kong | DAT114 | `b`, `b_air` | 60 |
  | `b_forward_carregado` | Pikachu | DAT362 | `b_forward`, `b_forward_air` | 45 |
  | `b_down_carregado` | Ichigo (no lugar do Gaia do Isaac, escolha do usuário) | DAT144 | `b_down` (o `b_down_air` dele não carrega) | 12 |

  No SWF, o símbolo do Donkey Kong é `dkong`, o do Pikachu é `pikachu` e o do Ichigo é `ichigo`.
- **Teclas:** J golpe, K especial, L escudo (sem mudança).
- **K:** um toque faz o especial de hoje; segurar faz o carregado. O toque não ganha atraso.
- **Não mexer:** MetaHealth e `scripts/game.gd`.
- **Commits:** commitar só os arquivos desta feature; nunca os de outras sessões.
- **Fluidez:** a luta continua fluida. FPS e p99 iguais aos de antes, medidos do mesmo jeito.

## Review Focus

1. **K segurado depois que a caneca já saiu.** Não pode virar carregado (nada de caneca e carga juntas).
2. **K solto exatamente no passo W.** Tem que continuar sendo toque. Erro de um passo aqui troca o golpe.
3. **Levar golpe durante a carga.** O efeito de carga e a barra somem, e a carga zera. Não pode sobrar efeito preso na tela.
4. **A rajada.** Ela termina ao soltar J, mesmo se o adversário morrer ou o estagiário sair da borda no meio dela, sem ficar em laço.
5. **Pousar no meio da carga aérea.** O estagiário não pode travar num estado.

---

### Task 1: Fontes novas do SSF2 (dados, efeitos, sons, evidência)

**Files:**
- Modify: `tools/ssf2/luta_estagiario.py` (a tabela `FONTES` e a exportação dos golpes de outros lutadores)
- Modify: `tools/ssf2/luta_extras.py` (efeitos dos scripts das fontes novas e a barra `dk_chargebar`)
- Modify: `assets/rea/ssf2/luta/estagiario/lutador.json`, `assets/rea/ssf2/luta/REA_PROVENIENCIA.json`
- Create: `docs/rea/ssf2_luta_donkey_kong_evidence.json`, `ssf2_luta_pikachu_evidence.json`, `ssf2_luta_ichigo_evidence.json`
- Test: `tests/test_ssf2_luta_assets.py`

**Interfaces:**
- Produces: `lutador.json["ataques"]` e `["animacoes"]` (a linha do tempo: `rotulos`, `scripts`, `ramos`, `rotinas`) para `a_rajada`, `b_carregado`, `b_carregado_air`, `b_forward_carregado`, `b_forward_carregado_air`, `b_down_carregado` e `b_down_carregado_air`.
  - Cada golpe guarda `"fonte": {"dat", "simbolo", "rotulo"}`.
  - O JSON ganha `"segurar_k_passos": W`. W é o menor número de passos até o primeiro quadro ativo (caixa de golpe ou criação de projétil) entre os especiais de hoje `b`, `b_forward` e `b_down`.

- [ ] **Step 1:** Escrever os testes que falham em `tests/test_ssf2_luta_assets.py`:
  - `test_golpes_carregados_do_ssf2`: os 6 carregados existem, com a fonte certa, o `chargetime_max` (60/45/70) da tabela, o rótulo `charging` na linha do tempo e nenhum `attackVoice*_id` nos dados nem `playVoiceSound` nos scripts.
  - `test_rajada_do_meta_knight`: `a_rajada` tem os rótulos `again` e `finish`, e o `jabFinishStats` foi resolvido em números.
  - `test_segurar_k_passos`: W ≥ 1 e W menor que o primeiro quadro ativo de cada um dos três especiais de hoje.
  - `test_efeitos_dos_scripts`: estende o teste que já existe para cobrir os `attachEffect` das fontes novas e a barra `dk_chargebar`.
  - `test_evidencia_das_fontes_novas`: os 3 arquivos de evidência existem e citam o SHA-256 do `.ssf` de origem.
- [ ] **Step 2:** Rodar `python3 -m unittest tests.test_ssf2_luta_assets`. Expected: os 5 testes falham (as chaves não existem).
- [ ] **Step 3:** Implementar a extração dos golpes de outros lutadores em `luta_estagiario.py`, com uma tabela `FONTES` e `exportar_fonte(tar, dat, simbolo, rotulo) -> dict`.
  - Ler com `RS.dados_de_golpe` e `LL.linha_do_tempo`.
  - Tirar as vozes.
  - Resolver as variáveis citadas pelos scripts (`jabFinishStats`) pelo `RS._executar`.
- [ ] **Step 4:** Em `luta_extras.py`:
  - Exportar os efeitos citados pelos scripts das fontes novas.
  - Exportar a barra `dk_chargebar`, como tira PNG com os quadros do símbolo.
- [ ] **Step 5:** Gerar a evidência no REA. Para cada arquivo:
  - Abrir o `.ssf` extraído em `open_binary`.
  - Usar `search_strings` para `dk_chargebar`, `ichigo_swordGroundHit`, `chargetime_max` e `jabFinishStats`.
  - Exportar com `export_evidence_bundle` para `docs/rea/` e registrar em `REA_PROVENIENCIA.json`.
- [ ] **Step 6:** Rodar as ferramentas e os testes:
  - `python3 tools/ssf2/luta_estagiario.py && python3 tools/ssf2/luta_extras.py && python3 -m unittest tests.test_ssf2_luta_assets tests.test_rea_ssf2 tests.test_rea_proveniencia`
  - Expected: OK.
- [ ] **Step 7:** Commit `feat(ssf2): golpes do DK, Pikachu, Ichigo e rajada do MK para o estagiário`.

### Task 2: Uma animação própria por golpe

**Files:**
- Modify: `tools/ssf2/luta_estagiario.py` (a tabela de rótulos → partes do atlas)
- Modify: `assets/rea/ssf2/luta/estagiario/*.png`, `indices.json`, `lutador.json`
- Test: `tests/test_ssf2_luta_assets.py`

**Interfaces:**
- Consumes: as linhas do tempo da Task 1. Nos carregados, as partes do atlas cobrem cada trecho de rótulo da fonte: preparo, `charging` (em laço), `attack` e `attack2`.
- Produces: `animacoes[<golpe>]` para todos os golpes de ataque, cada um com a sua própria animação de origem.

- [ ] **Step 1:** Escrever os testes que falham:
  - `test_animacao_propria_por_golpe`: nenhum par de golpes de ataque usa o mesmo prefixo do atlas. Golpes de ataque são `a*`, `b*`, `crouch_attack`, `getup_attack`, `ledge_attack`, `grab`, `pummel` e `throw_*`.
  - `test_carregados_cobrem_a_fonte`: em cada carregado e na rajada, o número de quadros do estagiário é igual ao da linha do tempo da fonte.
  - O `test_indices` que já existe continua valendo para os rótulos novos.
- [ ] **Step 2:** Rodar `python3 -m unittest tests.test_ssf2_luta_assets`. Expected: os 2 testes falham, porque `comboKickA`, `kick02C`, `lethalSlam`, `atkPunchB`, `kickChest` e `kick02B` se repetem.
- [ ] **Step 3:** Escolher as animações pelo movimento do corpo e conferir numa folha de contato (`docs/ssf2/evidencia/estagiario_golpes.png`).
  - Candidatas: `combAtkA–D`, `atkA–C`, `knee`, `richterMode_tackle_*`, `richterMode_upercut_*`, `AtkKingScepterLoad/Loop/Impact/End`, `BigourdinAtk*Load` e `LoadAtkKatana*`.
  - Uma animação que deixar pixel fora da skin é descartada.
- [ ] **Step 4:** Rodar a ferramenta, reimportar e testar:
  - `python3 tools/ssf2/luta_estagiario.py && godot --headless --path . --import && python3 -m unittest tests.test_ssf2_luta_assets`
  - Expected: OK, incluindo o `test_importacao_em_dia`.
- [ ] **Step 5:** Commit `feat(ssf2): animação própria para cada golpe do estagiário`.

### Task 3: J,J,J com aperto guardado, rajada e finalizador

**Files:**
- Modify: `scripts/ssf2/ssf2_lutador.gd` (o encadeamento do jab, perto de `golpe_atual in ["a", "a2"]`)
- Test: `tests/test_ssf2_golpes.gd`

**Interfaces:**
- Consumes: `a_rajada` (Task 1). Ele roda pelo runtime de scripts que já roda o jab do Meta Knight.
- Produces: o estagiário segue `a` → `a2` → `a3` → `a_rajada`.

- [ ] **Step 1:** Escrever os testes que falham em `tests/test_ssf2_golpes.gd`:
  - `_jab_apertando_rapido`: J apertado (`golpe_p`) a cada 2 passos desde o passo 0 produz `a`, `a2` e `a3`, nessa ordem.
  - `_rajada_e_finalizador`: J apertado a cada passo durante 90 passos leva a `a_rajada`, com mais de um acerto no adversário. Ao soltar J, a rajada chega ao rótulo `finish`, o adversário leva o dano do `jabFinishStats` e é lançado.
  - `_rajada_termina_com_ko`: nocautear o adversário no meio da rajada e soltar J. O estagiário volta a `IDLE` em até 60 passos (Review Focus 4).
- [ ] **Step 2:** Rodar `tools/glitch/rodar_testes.sh ssf2_golpes`. Expected: os 3 falham.
- [ ] **Step 3:** Implementar:
  - Um J apertado durante `a`, `a2` ou `a3` fica guardado e vale quando o golpe passa do quadro ativo, como no `Character.processControlsBuffer`.
  - A partir do `a3`, o J guardado ou segurado leva a `a_rajada`.
  - Chamadas de script que faltarem no runtime são portadas do `data/run`.
- [ ] **Step 4:** Rodar `tools/glitch/rodar_testes.sh ssf2`. Expected: `falhas: 0`.
- [ ] **Step 5:** Commit `feat(ssf2): mini combo do estagiário com rajada e finalizador`.

### Task 4: K segurado → especiais carregados, chamadas novas do runtime e barra de carga

**Files:**
- Modify: `scripts/ssf2/ssf2_lutador.gd` (a troca toque/segurar e as chamadas novas em `_rodar_script`)
- Modify: `scripts/ssf2/ssf2_cena.gd` (desenhar a barra de carga)
- Test: `tests/test_ssf2_golpes.gd`, `tests/test_ssf2_lutador.gd`, `tests/test_ssf2_cena.gd`

**Interfaces:**
- Consumes: `segurar_k_passos` e os 6 carregados (Task 1), e as animações (Task 2).
- Produces: `lutador.golpe_atual` assume os nomes `*_carregado` e `*_carregado_air`. Durante a carga, `lutador._atk["carga"]` e `["carga_max"]` ficam visíveis para a cena.

- [ ] **Step 1:** Escrever os testes que falham.
  - Em `test_ssf2_golpes.gd`:
    - `_toque_no_k_faz_o_de_hoje`: K apertado num passo e solto cria uma caneca e nunca entra em `b_carregado`. O caso do K solto no passo W−1 também continua sendo toque (Review Focus 2).
    - `_segurar_k_carrega`: para cada direção (parado, `direita`, `baixo`), segurar K por W passos troca para `*_carregado`. A carga sobe enquanto K está segurado e, ao soltar, o golpe vai para `attack`. O dano no adversário é igual a `SSF2Motor.dano_carregado(dano, carga, chargetime_max, mult)`.
    - `_carga_cheia_vai_para_attack2`: no `b_carregado`, segurar até o `chargetime_max` leva ao rótulo `attack2`.
    - `_k_segurado_depois_da_caneca`: se a caneca já saiu, segurar K não vira carregado (Review Focus 1).
    - `_carregado_no_ar_e_pouso`: no ar, segurar K vira `*_carregado_air`. Pousar no meio da carga não trava: em até 90 passos o estagiário está livre (Review Focus 5).
    - `_golpe_durante_a_carga_limpa`: levar golpe durante a carga remove os efeitos de carga e zera a carga (Review Focus 3).
  - Em `test_ssf2_lutador.gd`, `_chamadas_novas_do_runtime` testa cada chamada nova com o comportamento do `data/run`: `checkPressed`, `print`, `removeChargeEffect`, `addEffectToList`, `clearEffectsOnStateChange`, `removeAllEffects`, `setAttackEnabled` e `stopSound`.
  - Em `test_ssf2_cena.gd`, `_barra_de_carga`: durante a carga do `b_carregado`, a cena desenha a barra no quadro proporcional a `carga/carga_max`. Fora da carga, a barra não aparece.
- [ ] **Step 2:** Rodar `tools/glitch/rodar_testes.sh ssf2`. Expected: os testes novos falham e os antigos passam.
- [ ] **Step 3:** Implementar:
  - A troca no passo W enquanto o especial de hoje ainda não chegou ao primeiro quadro ativo.
  - As chamadas novas no `match nome` de `_rodar_script`, com a semântica lida do `data/run`. A leitura é registrada em `docs/ssf2/motor.md`.
  - O desenho da barra (`useChargeBar`).
- [ ] **Step 4:** Rodar `tools/glitch/rodar_testes.sh ssf2`. Expected: `falhas: 0`.
- [ ] **Step 5:** Commit `feat(ssf2): especiais carregados do estagiário com K segurado`.

### Task 5: Vídeo, leia-me, FPS e suíte

**Files:**
- Modify: `tools/ssf2/capturar_luta.gd` (`--demo-golpes`: entradas roteirizadas do estagiário)
- Modify: `docs/ssf2/LEIAME.md` (teclas e golpes), `NOTES.md`
- Create: `docs/ssf2/captures/golpes_estagiario.webm`

- [ ] **Step 1:** Escrever o teste que falha em `tests/test_ssf2_cena.gd`: `_demo_golpes_roteiro`. O roteiro do `--demo-golpes` passa por `a`, `a2`, `a3`, `a_rajada`, `b_carregado`, `b_forward_carregado` e `b_down_carregado`.
- [ ] **Step 2:** Rodar o teste e ver falhar. Depois implementar o modo `--demo-golpes` e ver passar.
- [ ] **Step 3:** Gravar o vídeo e revisar numa folha de contato (quadros a cada 1 s).
  - Gravar: `godot --path . --script res://tools/ssf2/capturar_luta.gd -- --chefe=meta_knight --demo-golpes --gravar=docs/ssf2/captures/golpes_estagiario.webm`
  - Na revisão, conferir que cada golpe tem uma animação diferente, que o estagiário está sempre de roupa social e que a barra e os efeitos aparecem.
- [ ] **Step 4:** Medir o FPS como na feature anterior (luta sozinha e 3º andar) e registrar os números no NOTES.md.
- [ ] **Step 5:** Atualizar o LEIAME: J,J,J, segurar ou apertar J para a rajada, toque e segurar no K.
- [ ] **Step 6:** Rodar a suíte completa:
  - `tools/glitch/rodar_testes.sh && python3 -m unittest tests.test_ssf2_luta_assets tests.test_rea_ssf2 tests.test_rea_proveniencia`
  - Expected: `falhas: 0`, `OK`.
- [ ] **Step 7:** Commit `docs(ssf2): golpes novos do estagiário — vídeo e leia-me`.
