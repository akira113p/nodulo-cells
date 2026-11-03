# Nódulo Cells – Onboarding de Estagiários

Jogo 2D em Godot 4.7.2 (trabalho de faculdade), pasta de trabalho `/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells`, branch `main` (a única no GitHub privado `Samu0990/the-office-cells`; não crie outras, o usuário não quer bagunça de branches). O Godot fica em `/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64`. O usuário joga pelo atalho da área de trabalho, que roda o `jogar.sh` (Godot de depuração direto desta pasta), então o que está no disco aparece na hora.

## Como o usuário quer trabalhar

- Fale em português do Brasil, com frases curtas e sem enfeite (ele quer economizar tokens e o limite semanal). Em perguntas, em texto que fica gravado (commits, documentação, memória, comentários) e em avisos importantes, use frases completas.
- Se o pedido tem ponto ambíguo, investigue, pergunte (com a ferramenta de perguntas) só o que muda o que você constrói e mostre o plano. Com o plano aprovado, construa sem parar e mostre o resultado. Ele disse: "não faça nada sem saber, me pergunte, não tome a decisão totalmente sozinho".
- Prove as mudanças com vídeos gravados de verdade (`tools/sistema/gravar_rodada.gd`, com áudio) e mande para ele; ele pediu isso porque desconfiou de mudanças só afirmadas.
- Artes e sons de outros jogos só entram pelo REA ou se forem CC0. Download pede permissão. Nada destrutivo.
- Há outra sessão do Claude editando esta mesma pasta, com mudanças ainda não commitadas (SSF2, Efetivado novo, skins, `game.gd`, `dc_world.gd`, `player.gd` e outros). Nunca reverta nem commite as mudanças dela; para arquivos compartilhados, commite só os seus trechos (`git diff HEAD -U0`, filtre os trechos e `git apply --cached --unidiff-zero`).
- Commits e documentos em prosa simples. Confira o limite semanal com `get_usage` antes de trabalhos grandes; em 2026-11-02 ele estava em 91% e pediu para sobrar ao menos 3%.

## Comandos

- Testes: `GODOT="<caminho do Godot>" bash tools/glitch/rodar_testes.sh [padrão]` (o padrão é um glob único sem o prefixo `test_`, por exemplo `realidade`; sem padrão roda os 84 testes). Todos devem passar.
- Gravar trechos reais (precisa de janela): `DISPLAY=:0 <Godot> --path . --write-movie x.avi --fixed-fps 30 --resolution 1280x720 --script res://tools/sistema/gravar_rodada.gd -- <elevador|subsolo|personagem|slots|realidade|duelo|labirinto>`; converta com `ffmpeg` para mp4.
- Não use `pkill -f` (mata o próprio shell).

## Onde está o resto

`docs/sistema/LEIAME.md` descreve o que foi feito em cada rodada (a sétima e a oitava são o glitch em espaço de mundo, o duelo da Diretoria, o gerador do Subsolo e o labirinto). A memória do projeto, as conversas anteriores, os vídeos e as imagens estão salvos em `~/Área de trabalho/Nodulo_Cells_progresso/` (veja o `PASSAGEM_DE_CONTA.md` lá).
