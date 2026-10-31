# Lutas do Super Smash Flash 2 nos andares 3 e 4

Os andares 3 (Auditoria de Segurança, **Meta Knight**) e 4 (Sala de Crise, **Ganondorf**) viraram lutas
no modo de jogo do próprio SSF2: palco **Desk**, **2 vidas cada**, dano em %, KO saindo do limite do
palco. O estagiário luta com a skin social dele (quadros do Dead Cells) e os números do Mario do SSF2;
os chefes, o palco, os efeitos, os sons, o placar e as regras vêm do `SSF2BetaLinux.v1.4.0.1.tar`
(motor `data/run` e os `DAT*.ssf`), extraídos pelo REA e pelas ferramentas de `tools/ssf2/`.

## Como jogar

1. Pegue o elevador para o 3º andar e fale com o Meta Knight (**E**). Ele diz as falas 1 e 2.
2. No fim da conversa ele faz a provocação dele, o escritório corta para o preto e o Desk aparece.
   "3, 2, 1, GO!" — a luta começa.
3. **Vitória:** "GAME!", a tela de resultado, a volta ao escritório com a fala 3 e a missão concluída
   (o elevador libera o próximo andar).
4. **Derrota:** o cartão com a lição do especial que mais te acertou e **Tentar de novo** (o computador
   fica um nível mais fácil a cada derrota, até o nível 1).
5. O 4º andar é igual, com o Ganondorf.

### Teclas

| Tecla | Na luta |
| --- | --- |
| A/D ou ←/→ | andar (dois toques: correr) |
| W/↑/Espaço | pular (no ar, pulo duplo) |
| S/↓ | agachar; no ar, queda rápida; dois toques numa plataforma: descer por ela |
| J | golpe (com direção: tilt; direção rápida + J: smash, segure para carregar). **J,J,J**: combo de 3; continue apertando ou segure J: **rajada**, e solte para o **finalizador** |
| K | especial (parado, para o lado, para cima, para baixo). **Segure K** (parado, para o lado, para baixo): especial **carregado**, que sai ao soltar. Parado: Soco Gigante do Donkey Kong. Para o lado: Skull Bash do Pikachu. Para baixo: o golpe do Ichigo, só no chão |
| L | escudo (com direção: rolar; parado: esquiva; no ar: esquiva aérea) |
| L + J | agarrar (depois: direção arremessa, J bate) |
| Esc | pausa: **Continuar** / **Sair da luta** (volta ao andar sem concluir) |

Durante a luta nenhuma tecla chega ao escritório (menu admin, glitches, CJ, Pokémon, troca de skin).

## Onde está cada coisa

| Caminho | O que é |
| --- | --- |
| `scripts/ssf2/ssf2_motor.gd` | fórmulas do `Utils`/`Character` (recuo, hitstun, hitlag, stale, escudo, agarrão) |
| `scripts/ssf2/ssf2_palco.gd` | o Desk: superfícies, máscara sólida, borda, limites, entradas |
| `scripts/ssf2/ssf2_lutador.gd` | o `Character.PERFORMALL` portado (estados, física, golpes, escudo, borda, KO) |
| `scripts/ssf2/ssf2_golpes.gd` | as rotinas dos especiais que o script do SWF calcula |
| `scripts/ssf2/ssf2_partida.gd` | acertos, agarrões, projéteis, KOs, fases 3-2-1/GO/luta/GAME |
| `scripts/ssf2/ssf2_cpu.gd` | o computador (nível 1–9) |
| `scripts/ssf2/ssf2_entrada.gd` | teclado → entrada de um passo |
| `scripts/ssf2/ssf2_cena.gd` | a cena: desenho, câmera (Vcam), efeitos, sons, música, 30 passos/s |
| `scripts/ssf2/ssf2_hud.gd` | placar (DamageCounter), contagem, legenda, pausa, resultado, cartão |
| `scripts/ssf2/ssf2_andar.gd` | os andares 3 e 4: falas, provocação, luta, vitória/derrota/sair |
| `data/ssf2_lutas.json` | chefe, missão, nível do computador, falas e lições de cada andar |
| `assets/rea/ssf2/luta/` | dados e imagens extraídos (`motor.json`, `palco_desk.json`, `desk/`, lutadores, `comum/`) |
| `tools/ssf2/luta_*.py` | as ferramentas que extraem tudo do `.tar` |
| `docs/ssf2/especiais.md`, `motor.md` | de onde vem cada especial e cada fórmula |
| `docs/ssf2/ganchos_game.patch` | os ganchos no `scripts/game.gd` |
| `docs/ssf2/captures/` | vídeos das duas lutas e do fluxo do 3º andar |

### Os ganchos no `game.gd`

O `scripts/game.gd` tinha mudanças de outras sessões ainda não salvas no git, então ele **não entrou nos
commits** desta feature. Os ganchos (criar o nó `SSF2Andar`, avisar a troca de sala, falas do chefe, fim
do diálogo, teclas e trava do jogador) estão aplicados na cópia de trabalho e guardados em
`docs/ssf2/ganchos_game.patch`. Se o `game.gd` for restaurado, reaplique com:

```bash
git apply docs/ssf2/ganchos_game.patch
```

## Como testar

```bash
tools/glitch/rodar_testes.sh ssf2
```

```bash
python3 -m unittest tests.test_ssf2_luta_assets tests.test_rea_ssf2 tests.test_rea_proveniencia
```

Uma luta sozinha, medindo o FPS (precisa de janela):

```bash
godot --path . --script res://tools/ssf2/capturar_luta.gd -- --chefe=meta_knight --cpu-vs-cpu --segundos=30
```

Gravar (determinístico, 30 quadros/s; `.webm` em VP9):

```bash
godot --path . --script res://tools/ssf2/capturar_luta.gd -- --chefe=ganondorf --cpu-vs-cpu --segundos=40 --gravar=/tmp/luta.webm
```

```bash
godot --path . --script res://tools/ssf2/capturar_andar.gd -- --andar=seguranca --gravar=/tmp/andar3.webm
```

Os golpes novos do estagiário, gravados (o estagiário segue um roteiro e o chefe fica parado):

```bash
godot --path . --script res://tools/ssf2/capturar_luta.gd -- --chefe=meta_knight --demo-golpes --segundos=24 --gravar=/tmp/golpes.webm
```

### Refazer os assets

Tudo sai do `.tar` do jogo (`~/Downloads/SSF2BetaLinux.v1.4.0.1.tar`):

```bash
python3 tools/ssf2/luta_motor.py && python3 tools/ssf2/luta_palco.py && python3 tools/ssf2/luta_lutadores.py && python3 tools/ssf2/luta_estagiario.py && python3 tools/ssf2/luta_extras.py
```

Depois reimporte no Godot (rodar o jogo direto não reimporta PNG alterado; o teste
`test_importacao_em_dia` avisa):

```bash
godot --headless --path . --import
```
