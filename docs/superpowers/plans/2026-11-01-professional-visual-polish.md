# Professional Visual Polish Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dar acabamento visual profissional aos sete andares existentes sem remover conteúdo ou alterar gameplay.

**Architecture:** Um perfil visual declarativo por andar alimentará os renderizadores já existentes (`DcWorld`, `DcOverlay` e `DcFx`). O trabalho preserva os layouts e sistemas atuais, acrescentando regras puras e testáveis para hierarquia, profundidade, iluminação e orçamento de efeitos; ajustes específicos ficam nos dados de layout e nos módulos de cenário existentes.

**Tech Stack:** Godot 4.7.2, GDScript, CanvasItem/Node2D, shaders e assets 2D já presentes, testes headless e capturas Vulkan 1280×720.

**Spec:** `docs/superpowers/specs/2026-11-01-professional-visual-polish-design.md`

## Global Constraints

- Não remover nenhum personagem, prop, cenário, sistema, referência, missão ou efeito existente.
- Não alterar física, colisões, progressão, boss fights ou regras de gameplay.
- Preservar no mínimo as contagens de decoração: `saguao=16`, `salao=27`, `laboratorio=17`, `seguranca=11`, `crise=10`, `gabinete=13`, `datacenter=18`.
- Manter jogador, perigos, plataformas e HUD legíveis em 1280×720.
- Sem descargas elétricas horizontais atravessando a tela; efeitos longos seguem cabos verticais.
- Preservar modo reduzido e opções existentes de flashes e tremor.
- Não instalar dependências ou skills adicionais para este passe.

## Review Focus

- Salas largas em suas extremidades: câmera e paralaxe devem manter a mesma hierarquia vista no centro; coberto pela captura tripla da Task 6.
- Dois ou mais NPCs/itens/portas no mesmo raio: um prompt por vez, sem perder acesso aos demais; coberto pela Task 2.
- Títulos longos, especialmente `LABORATÓRIO DE JOGOS` e `AUDITORIA DE SEGURANÇA`: devem caber sem cortar ou dominar a ação; coberto pela Task 2.
- Modo reduzido: mantém feedback essencial e desliga apenas camadas secundárias; coberto pela Task 5.
- Conteúdo concorrente alterado pelo Claude: detectar diffs sobrepostos e preservar ambas as intenções; checado antes de cada commit e na Task 6.

---

### Task 1: Perfis visuais declarativos e contrato de preservação

**Files:**
- Create: `scripts/world/dc_visual_profile.gd`
- Create: `tests/test_dc_visual_profile.gd`
- Modify: `scripts/world/dc_layouts.gd`

**Interfaces:**
- Produces: `DcVisualProfile.profile(room_id: String) -> Dictionary`
- Produces: `DcVisualProfile.floor_material(room_id: String) -> StringName`
- Produces: `DcVisualProfile.vfx_budget(room_id: String, reduced: bool) -> Dictionary`
- Produces: cada entrada de `DcLayouts.ROOMS` continua contendo `ambient`, `lamps` e `decor`.

- [ ] **Step 1: Escrever `test_dc_visual_profile.gd` com a linha de base imutável**

O teste deve afirmar as sete chaves de sala, as contagens mínimas `16/27/17/11/10/13/18`, presença de `ambient`, `lamps` e `decor`, perfil não vazio para toda sala, material de piso conhecido e orçamentos positivos menores no modo reduzido.

- [ ] **Step 2: Rodar o teste e confirmar a falha por ausência de `dc_visual_profile.gd`**

Run: `GODOT="/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64" tools/glitch/rodar_testes.sh dc_visual_profile`

Expected: `FALHOU` por preload inexistente.

- [ ] **Step 3: Implementar `dc_visual_profile.gd`**

Definir perfis para `saguao`, `salao`, `laboratorio`, `seguranca`, `crise`, `gabinete` e `datacenter` com `background_tint: Color`, `mid_tint: Color`, `foreground_tint: Color`, `light_tint: Color`, `contact_shadow: float`, `floor_material: StringName`, `ambient_density: float` e orçamentos normal/reduzido para `particles`, `lights` e `decals`. Retornar cópia do perfil para impedir mutação acidental.

- [ ] **Step 4: Documentar em `dc_layouts.gd` que decoração pode ser adicionada ou reposicionada, nunca removida neste passe**

- [ ] **Step 5: Rodar o teste e confirmar aprovação**

Run: `tools/glitch/rodar_testes.sh dc_visual_profile`

Expected: `falhas: 0`.

- [ ] **Step 6: Commit**

```bash
git add scripts/world/dc_visual_profile.gd scripts/world/dc_layouts.gd tests/test_dc_visual_profile.gd
git commit -m "feat: add floor visual profiles"
```

### Task 2: Hierarquia profissional de HUD, banners, nomes e prompts

**Files:**
- Modify: `scripts/ui/dc_ui_regras.gd`
- Modify: `scripts/ui/dc_overlay.gd`
- Modify: `tests/test_dc_ui_regras.gd`

**Interfaces:**
- Consumes: `DcVisualProfile.profile(room_id)` da Task 1.
- Produces: `Regras.banner_metrics(title: String, viewport: Vector2, measured_width: float) -> Dictionary`
- Produces: `Regras.escolher_prompt(candidates: Array, player_x: float) -> Dictionary`

- [ ] **Step 1: Acrescentar testes falhos para banner responsivo e prompt único**

Testar que títulos nunca excedem `0.78 * viewport.x`, escala permanece entre `0.62` e `1.0`, `LABORATÓRIO DE JOGOS` cabe em 1280 px, candidato mais próximo vence, empate usa prioridade `dialogue > interaction > door > label` e lista vazia retorna `{}`.

- [ ] **Step 2: Rodar `tools/glitch/rodar_testes.sh dc_ui_regras` e confirmar falha nas novas funções**

- [ ] **Step 3: Implementar as duas funções puras em `dc_ui_regras.gd`**

- [ ] **Step 4: Refatorar `dc_overlay.gd` para reunir prompts antes de desenhar**

Preservar todos os prompts atuais como candidatos, desenhar apenas o vencedor contextual e permitir que outro apareça imediatamente quando o jogador se aproximar dele. Não mudar raios de interação em `game.gd`.

- [ ] **Step 5: Aplicar `banner_metrics` ao banner de entrada**

Manter título, subtítulo, linha dourada e duração atuais; reduzir apenas escala/posição conforme largura medida. HUD e objetivo permanecem acima do banner em prioridade.

- [ ] **Step 6: Rodar testes de UI**

Run: `tools/glitch/rodar_testes.sh dc_ui`

Expected: todos `ok`, `falhas: 0`.

- [ ] **Step 7: Commit**

```bash
git add scripts/ui/dc_ui_regras.gd scripts/ui/dc_overlay.gd tests/test_dc_ui_regras.gd
git commit -m "feat: clarify office visual hierarchy"
```

### Task 3: Profundidade, contato e iluminação global do escritório

**Files:**
- Modify: `scripts/world/dc_world.gd`
- Modify: `scripts/world/dc_layouts.gd`
- Create: `tests/test_dc_world_polish.gd`

**Interfaces:**
- Consumes: cores, sombra e densidade de `DcVisualProfile.profile(room_id)`.
- Produces: `DcWorld.visual_profile() -> Dictionary`
- Produces: `DcWorld.contact_shadow_for(rect: Rect2, layer: String) -> Dictionary`

- [ ] **Step 1: Escrever testes falhos para perfil e sombra de contato**

Testar perfil correto após `set_room`, sombra tocando a base do `Rect2`, sombra de fundo menor/mais clara que a de primeiro plano, e retorno vazio para retângulo inválido.

- [ ] **Step 2: Rodar `tools/glitch/rodar_testes.sh dc_world_polish` e confirmar falha**

- [ ] **Step 3: Integrar perfis ao desenho de fundo, meio e frente em `dc_world.gd`**

Aplicar tints por camada sem recolorir HUD ou NPCs; adicionar sombras de contato sob props de piso e uma borda de contato no chão/plataformas. Não alterar retângulos de colisão.

- [ ] **Step 4: Ajustar luminárias existentes em `dc_layouts.gd` sem removê-las**

Reposicionar ou variar tipo/cor através dos perfis para evitar cones idênticos, mantendo a quantidade de cada sala ou aumentando-a.

- [ ] **Step 5: Rodar testes de mundo e layouts**

Run: `tools/glitch/rodar_testes.sh dc_world`

Expected: `falhas: 0`.

- [ ] **Step 6: Commit**

```bash
git add scripts/world/dc_world.gd scripts/world/dc_layouts.gd tests/test_dc_world_polish.gd
git commit -m "feat: add depth and contact to office floors"
```

### Task 4: Composição individual dos seis andares de escritório

**Files:**
- Modify: `scripts/world/dc_layouts.gd`
- Modify: `scripts/andares/andares_cenario.gd`
- Modify: `tests/test_andares_cenario.gd`
- Modify: `tests/test_dc_visual_profile.gd`

**Interfaces:**
- Consumes: contrato de contagem e perfis das Tasks 1 e 3.
- Produces: layouts existentes com posições, escalas e camadas harmonizadas; conteúdo adicional opcional usa somente assets auditados já presentes.

- [ ] **Step 1: Ampliar testes de preservação por andar**

Além das contagens mínimas, afirmar coordenadas dentro de `0..largura`, escalas positivas, `z` em `back|mid|front`, props de piso sem `y` acima do teto e câmeras/TVs/células existentes preservadas em `3/2/12`.

- [ ] **Step 2: Rodar `tools/glitch/rodar_testes.sh dc_visual_profile` e registrar quaisquer dados inválidos existentes**

- [ ] **Step 3: Polir Recepção, Open Space e Laboratório**

Reorganizar somente posição/escala/camada para criar corredores visuais ao redor do jogador, separar NPCs de props e equilibrar massas. Adições são permitidas; remoções não. Manter elevadores, portas e itens acessíveis.

- [ ] **Step 4: Polir Segurança, Sala de Crise e Diretoria**

Preencher vazios com iluminação, parede e props existentes; preservar as três câmeras, duas TVs, uma sirene e doze células. Diferenciar paletas azul/âmbar, vermelho de crise e dourado executivo pelos perfis.

- [ ] **Step 5: Rodar testes dos andares e captura intermediária**

Run: `tools/glitch/rodar_testes.sh andares_cenario`

Run: `GODOT="/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64"; "$GODOT" --path . --script res://tools/capture_rooms.gd -- artifacts/visual_polish_intermediate`

Expected: testes verdes e 17 enquadramentos sem props flutuando, enterrados ou bloqueando rotas.

- [ ] **Step 6: Commit**

```bash
git add scripts/world/dc_layouts.gd scripts/andares/andares_cenario.gd tests/test_andares_cenario.gd tests/test_dc_visual_profile.gd artifacts/visual_polish_intermediate
git commit -m "feat: polish office floor compositions"
```

### Task 5: Harmonização dos VFX existentes e movimento

**Files:**
- Modify: `scripts/world/dc_fx.gd`
- Create: `tests/test_dc_fx_polish.gd`
- Modify: `tests/test_subsolo_polish.gd`

**Interfaces:**
- Consumes: `DcVisualProfile.floor_material` e `vfx_budget` da Task 1.
- Produces: `DcFx.effect_budget() -> Dictionary`
- Produces: `DcFx.floor_response(event: StringName, room_id: String, speed: float) -> Dictionary`

- [ ] **Step 1: Escrever testes falhos de orçamento e resposta de piso**

Testar eventos `run`, `jump`, `land`, `roll` e `dive`; intensidade cresce monotonicamente com velocidade, nunca supera orçamento, modo reduzido diminui partículas/luzes/decals e não remove o efeito principal. Reafirmar `Polish.deslocamento_arco(room).x == 0` para todas as áreas.

- [ ] **Step 2: Rodar `tools/glitch/rodar_testes.sh dc_fx_polish` e confirmar falha**

- [ ] **Step 3: Implementar as regras puras em `dc_fx.gd`**

Reutilizar os assets e estados públicos que `dc_fx.gd` já observa em `player.gd`; não criar outro sistema de movimento nem modificar o jogador. Aplicar material de piso, escala, alpha, camada e limite de eventos por perfil.

- [ ] **Step 4: Rodar VFX e regressões do jogador/subsolo**

Run: `tools/glitch/rodar_testes.sh dc_fx`

Run: `tools/glitch/rodar_testes.sh subsolo_polish`

Expected: todos `ok`, `falhas: 0`.

- [ ] **Step 5: Commit**

```bash
git add scripts/world/dc_fx.gd tests/test_dc_fx_polish.gd tests/test_subsolo_polish.gd
git commit -m "feat: harmonize movement and ambient vfx"
```

### Task 6: Data Center, captura comparativa e revisão final

**Files:**
- Modify: `tools/capture_rooms.gd`
- Modify: `scripts/subsolo/subsolo_polish.gd` only if capture reveals a profile mismatch
- Modify: `tests/test_subsolo_polish_integration.gd` only with a corresponding runtime adjustment
- Create: `artifacts/professional_visual_polish/`

**Interfaces:**
- Consumes: todos os perfis e renderizadores anteriores.
- Produces: `capture_rooms.gd` salva `<room>_<position>_entry.png` e `<room>_<position>_settled.png` em 1280×720.

- [ ] **Step 1: Alterar a ferramenta de captura para registrar entrada e gameplay estabilizado**

Capturar `entry` durante o banner e `settled` após `biome_banner_timer == 0`, em esquerda/centro/direita para salas acima de 1400 px. Manter jogador invulnerável e cancelar cenas automáticas apenas na ferramenta de QA.

- [ ] **Step 2: Rodar a galeria completa**

Run: `GODOT="/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64"; "$GODOT" --path . --script res://tools/capture_rooms.gd -- artifacts/professional_visual_polish`

Expected: 34 imagens — 17 enquadramentos, cada um com `entry` e `settled`.

- [ ] **Step 3: Revisar visualmente os sete andares**

Checar silhueta do jogador, hierarquia, contato, iluminação, objetos flutuando/enterrados, sobreposição com HUD, rotas e consistência do Data Center. Corrigir somente arquivos da tarefa responsável e repetir a captura afetada.

- [ ] **Step 4: Rodar a suíte completa e verificações de assets**

Run: `tools/glitch/rodar_testes.sh`

Run: `python3 -m unittest tests.test_subsolo_fx_assets -v`

Run: `git diff --check -- scripts/world scripts/ui scripts/andares scripts/player.gd scripts/subsolo tools/capture_rooms.gd tests`

Expected: `falhas: 0`, Python `OK`, nenhum erro nos arquivos do passe.

- [ ] **Step 5: Comparar inventário final com a linha de base**

Confirmar contagens de decoração iguais ou maiores, mesmos IDs de NPCs/itens/portas/plataformas e ausência de arquivos removidos no escopo.

- [ ] **Step 6: Commit**

```bash
git add tools/capture_rooms.gd scripts/subsolo/subsolo_polish.gd tests/test_subsolo_polish_integration.gd artifacts/professional_visual_polish
git commit -m "test: verify professional visual polish"
```
