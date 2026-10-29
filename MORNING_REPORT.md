# MORNING_REPORT — cena dos glitches v2

## TL;DR

1. A corrupção do banco de dados (o final "alguém tem que ficar") ganhou um arco inteiro de
   glitches A0→A7 encaixado nos beats que já existiam: alarme, elevador, Data Center, despedida.
2. Um GlitchManager central (intensidade, orçamento, seed, segurança) comanda ~70 efeitos, 8 tipos
   de rasgo de realidade com mundos reais (Dead Cells, SSF2, Minecraft, GTA), 9 formas de mistura
   de realidades com física segura e 33 coisas caindo do céu (de Pokémon a cofre).
3. O SOCO: o Ganondorf do Super Smash Flash 2 atravessa um rasgo e dá o Warlock Punch na tela —
   quadros, sons e faísca extraídos do próprio jogo pelo pipeline REA; punho cai em P (erro 0 px),
   hitstop, câmera lenta, rachaduras, cacos do quadro congelado, "32%" na fonte do SSF2.
4. Seguro: no máx. 3 flashes/s (governado + FlashAnalyzer), "Reduzir efeitos" (F10, salvo),
   a despedida e a quebra para o 3D ficaram intactas; V1 continua disponível (F11 / `--glitch-v1`).
5. Custo: ~1–2 ms de CPU por quadro e o passe de pós quando há efeito de tela; na UHD 620 o
   corredor fica ~5–10 FPS abaixo da cena original (detalhes em Números).

## Como ver em 60 segundos

```bash
cd /home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells && ./jogar.sh
```

- No jogo: **L** começa o final na hora (alarme → elevador → Data Center). Ande para a direita.
- Teclas de debug (build de debug): **F1** painel · **F6** o soco agora · **F7** rasgo
  (Shift+F7 fecha) · **F8** mistura · **F9** chuva · **F2/F3** intensidade · **F4** pausa o roteiro
  · **PageUp/PageDown** ato · **F10** reduzir efeitos · **F11** V1×V2 · **F12** captura ·
  com o painel aberto **1–9/0** disparam efeitos da página (**,** e **.** trocam a página) ·
  **[ ]** time scale · **\\** esconde o HUD.
- Direto no corredor: `"$GODOT" --path . -- --preview-sacrificio` e aperte **F6**.
- A cena inteira gravada sozinha (vídeo): `docs/glitch/captures/cena_v2.webm`.

## O que ficou pronto (com evidência)

| Marco | O quê | Evidência |
|---|---|---|
| M0 | mapa do projeto, baseline (vídeo + FPS), plano, decisões | `NOTES.md`, `docs/glitch/PLAN.md`, `docs/glitch/baseline/` |
| M1/M2 | GlitchManager, diretor, SafetyGovernor, QualityScaler, shader mestre (20 efeitos de tela), painel | `docs/glitch/evidence/tela_contato.jpg`, `painel_debug.jpg` |
| M5 | rasgos: slash, crack, portal, zíper vertical, fenda horizontal, buraco estilhaçado, dissolver em pixels, fenda entre scanlines | `docs/glitch/evidence/rasgos_contato.jpg` |
| M8 | o soco (B1–B18) | `docs/glitch/evidence/soco_contato.jpg`, `soco_contato_quadros.png` |
| M3 | interface, sprites e mundo | `evidence/ui_contato.jpg`, `sprites_contato.jpg`, `mundo_contato.jpg` |
| M4 | áudio (passa-baixa, lo-fi, stutter, dropout, limitador, sons sintetizados, câmera lenta no tom) | log de eventos |
| M6 | mistura de realidades + zonas de física | `evidence/mistura_contato.jpg` |
| M7 | chuva do céu (33 itens) | `evidence/chuva_contato.jpg` |
| M9 | roteiro completo A0→A7 com gags em todos os atos | `docs/glitch/captures/ato-*.jpg`, `docs/glitch/runlog-1337.jsonl` |
| M11 | FlashAnalyzer, fuzz, soak, dispose | `docs/glitch/evidence/flash-report.md`, `tests/test_glitch_robustez.gd` |

Testes: `tools/glitch/rodar_testes.sh` (todos os `tests/test_*.gd`, reprova SCRIPT ERROR/ERROR)
e `python3 -m unittest tests.test_flash_analyzer tests.test_rea_ssf2 tests.test_rea_proveniencia tests.test_rea_gta`.

## O que ficou pela metade ou pendente

- 60 FPS no corredor na UHD 620 (o corredor original já fica abaixo disso).
- Golden frames por pixel (o resto do jogo não usa seed); determinismo verificado pelo log.
- Partículas em GPU (hoje são desenhadas pela CPU, ~700 no pico).
- Menu de opções: o jogo não tem; "Reduzir efeitos" é a tecla F10 (salva em `user://glitch.cfg`).
- Pedidos colados na mesma mensagem (luta Dead Cells, luta Smash, intro do menu com o vídeo de
  referência do Homem-Aranha 2, funcionários no Banco de Dados): não executados — ver NOTES.md.

## Números

Hardware de referência: notebook com Intel UHD 620, janela 1280×720, vsync. FPS médio / p1 por
trecho, medidos com `tools/glitch/rodar_cena.gd` (percurso de um jogador correndo).

| Trecho | V1 (original) | V2 (glitches) | CPU do glitch por quadro |
|---|---|---|---|
| alarme (21,5 s) | 59,9 / 60,0 | 59,7 / 55,4 | 0,9 ms |
| descer | 60,0 / 60,0 | 59,1 / 34,3 | 1,6 ms |
| elevador | 53,4 / 19,0 | 51,3 / 19,6 | 1,6 ms |
| corredor (caos + soco) | 56,7 / 31,5 | 47,0 / 30,0 | 1,8 ms |
| despedida | 57,1 / 37,6 | 54,5 / 38,9 | — |
| cena inteira | 57,7 / 32,3 | 54,4 / 30,0 | — |

- Passe de pós: ~2 ms de GPU quando ligado; desligado sem efeito de tela.
- QualityScaler: chega ao tier 3 no pico do corredor (piso de 45 FPS).
- Partículas no pico: ~700 (faíscas, poeira, pixels), desenhadas pela CPU.
- Memória: estável em 20 rodadas da cena (soak).
- Flashes (FlashAnalyzer, WCAG 2.3.1, grade 32×18): 0 flash de tela inteira por segundo no modo
  normal e no reduzido; 0 flash vermelho — `docs/glitch/evidence/flash-report.md`.
- Erro do punho no impacto: 0,0 px.

## Decisões importantes

`DECISIONS.md` (escopo, cena, gatilhos, branch, personagem do soco, pós na GPU integrada, relógio,
segurança, arquivos não versionados).

## Riscos e bugs conhecidos

- `scripts/world/dc_sacrificio.gd` (o final) não está no git — é trabalho de outra sessão; os
  ganchos estão nele e em `docs/glitch/ganchos_dc_sacrificio.patch`. Commitar o final junto.
- Testes antigos às vezes avisam "ObjectDB leaked" ao sair (áudio tocando); acontece sem os glitches.

## Como desligar tudo

- Em jogo: **F11** (V1 = cena original). Linha de comando: `-- --glitch-v1`.
- No código: `git apply -R docs/glitch/ganchos_dc_sacrificio.patch` tira os ganchos.
- Git: tag `glitch-baseline` é o estado antes de tudo.

## Próximos passos sugeridos (por impacto)

1. Commitar o final (`dc_sacrificio.gd`, `game.gd`…) que está fora do git.
2. GPUParticles2D para faíscas/poeira/pixels (tira ~0,5 ms de CPU no pico).
3. Passe de pós em meia resolução quando o QualityScaler sobe de tier.
4. O "screenko" do SSF2 (o personagem batendo e escorregando no vidro) como gag do A6.

## Origem dos assets

Tabela completa em `NOTES.md` → ASSETS. Tudo de outros jogos saiu dos arquivos originais pelo
REA (proveniência com SHA-256 em `assets/rea/*/REA_PROVENIENCIA.json`); sons novos são sintetizados.
