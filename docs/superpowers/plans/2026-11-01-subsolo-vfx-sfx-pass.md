# Data Center VFX/SFX Implementation Plan

**Goal:** finalizar o passe visual e sonoro original do Data Center sem alterar gameplay ou boss fights.

**Spec:** `docs/superpowers/specs/2026-11-01-subsolo-vfx-sfx-pass-design.md`

## Task 1 — referências e fronteira de escopo

- catalogar CATHODE, PLUME, PYRECAST, SCORCH e HARDEDGE somente como referências;
- proibir carregamento runtime dos derivados no compositor final;
- congelar os itens omitidos: terminais, vapor, sprinklers, sirenes, música e boss fights.

## Task 2 — compositor procedural original

- testar primeiro determinismo, culling 2D, teto de eventos e autoridade da parede;
- desenhar energia, glitches decorativos, fumaça, brasas, queimaduras e detritos com primitivas pixel-art;
- adicionar distorção de calor original por screen texture;
- classificar explosões em pequenas e importantes;
- calcular tremor por distância e limitar flash às importantes;
- alternar somente a cor das luminárias existentes entre vermelho e âmbar.

## Task 3 — paisagem sonora local e reativa

- montar camas apenas com áudio já existente no projeto;
- variar máquina, eletricidade e fogo por área/perigo;
- usar pool limitado para curto, impacto, detritos e explosão;
- atualizar o fade antes do retorno da área final;
- rejeitar cues omitidos por teste.

## Task 4 — integração segura

- integrar o compositor como módulo novo para reduzir conflito com trabalho concorrente;
- desligar o passe experimental de samplers sem apagar arquivos de terceiros;
- preservar `fuga.fogo_x(t)`, colisões, dano, geometria e progressão;
- revisar arquivos imediatamente antes de cada patch porque outro agente edita o mesmo worktree.

## Task 5 — validação

- rodar testes focados e a suíte `test_subsolo_*` serialmente no Godot 4.7.2;
- capturar antecâmara, racks, hub, fuga e poço B em 1280×720;
- revisar legibilidade, escala, repetição, intensidade e efeitos fora da câmera;
- registrar separadamente qualquer vazamento ou falha preexistente/concorrente.
