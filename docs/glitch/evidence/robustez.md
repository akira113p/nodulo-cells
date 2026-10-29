# Robustez — fuzz, soak e dispose

Teste: `tests/test_glitch_robustez.gd` (headless, ~5 s). Resultado na noite de 2026-10-28/29:
`GLITCH_ROBUSTEZ ok`.

## Fuzz
8 seeds × 2.500 pedidos aleatórios de efeito (qualquer id do catálogo), intensidade aleatória,
modo reduzido ligando e desligando, passos de tempo de 0 a 50 ms.
- orçamento nunca passou de 100;
- nunca mais de 3 flashes no último segundo;
- nunca dois efeitos do mesmo grupo exclusivo ativos ao mesmo tempo;
- nenhuma exceção (seção termina; erro de script reprova).

## Soak
A linha do tempo inteira (alarme → descer → elevador → corredor → despedida, 2.400 quadros a 30 fps,
falas ligando e desligando) 20 vezes seguidas, seeds 1337..1356.
- pool de instâncias estável em todas as rodadas;
- tudo liberado no fim (nenhum efeito ativo, orçamento 0);
- memória estática não cresce (≤ 5% + 64 KB entre a 3ª e a 20ª rodada).

## Dispose
Jogo falso + cena falsa no corredor, o soco no meio da câmera lenta, e a cena acaba ("corte"):
- `Engine.time_scale` volta a 1; `AudioServer.playback_speed_scale` volta a 1;
- gravidade do jogador volta à original; a câmera volta a ignorar rotação;
- nenhum efeito preso, intensidade devolvida ao roteiro.

## Testes do resto do jogo
`tools/glitch/rodar_testes.sh`: 0 falhas. Avisos intermitentes de "ObjectDB leaked" em testes
antigos (efetivado, gta_fire_cameo, intro_quarto, ssf2_characters) também aparecem com os glitches
desligados — áudio do jogo ainda tocando quando o teste sai.
