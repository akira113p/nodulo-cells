# Música por andar, menu/save/pausa/opções, transições e exportação — design

Segunda rodada do brainstorm de 2026-11-01. As escolhas do Samuel na caixinha: música por andar (ideias 9–14), menu, salvar, pausa e opções (1–8), troca de gênero e abertura (15–18) e, no download, "sim, baixar e exportar um executável" (ideia 20). A poda de assets, o robô de ponta a ponta, a limpeza e o FPS (19, 21, 23–25) não foram escolhidos e ficam fora. O plano está em `docs/superpowers/plans/2026-11-01-musica-sistema-transicoes.md`.

## Intenção

O prédio é mudo: os andares 0–5 só têm ambiência. O jogo não salva, não pausa, não tem opções nem "Continuar", e cada troca de universo é um corte seco. E ainda não existe um executável para entregar.

## Escopo

- **Música:** trilha por andar vinda do `res.pak` do Dead Cells (o mesmo arquivo dos efeitos; `music/` tem 302 faixas, entre elas `cv/bank_loop`, `cv/bank_shop` e `cv/boss_collector1_intro/loop`), com intro+loop sem emenda, crossfade, abafamento no elevador, ducking nos diálogos e nos desafios, buses (Geral, Música, Efeitos) e vozes do SSF2 nos balões.
- **Sistema:** menu com Continuar/Novo jogo/Opções/Créditos/Sair, save automático por andar em `user://save.cfg`, pausa, opções em `user://opcoes.cfg`, tutorial jogável e certificado em PNG.
- **Transições:** troca de gênero com assinatura de cada universo, abertura 3D→2D em mosaico, relógio do Dia 1 e a célula voando para o HUD.
- **Entrega:** baixar os templates de exportação do Godot 4.7.2, criar o preset Linux e gerar um executável com `.pck`, mais um `LEIAME_ENTREGA.md`.

## Anti-objetivos

- Nada de música desenhada ou sintetizada para parecer de outro jogo: só as faixas do `res.pak` (proveniência no mesmo padrão REA).
- O save nunca guarda o meio do final (Subsolo, despedida, cena 3D): carregar volta ao alarme ou ao andar.
- Nenhuma tecla nova rouba as teclas dos desafios e das lutas (Esc continua sendo "sair" dentro deles).
- Efeitos de tela cheia das transições passam pelo governador de flashes (≤ 3/s).

## Abordagens

1. **Camada de sistema com nós próprios (escolhida).** `scripts/sistema/` com Musica, Barramentos, Salvar, Opcoes, Pausa e TransicaoGenero; lógica pura testável; ganchos mínimos no `game.gd` e no menu (que não estão no git: ficam em patch).
2. Autoloads no `project.godot`: global e simples, mas mexe num arquivo que a outra sessão também edita.
3. Reescrever o menu e o `game.gd`: resolveria o acoplamento, mas é grande e arriscado com outra sessão no mesmo repositório.

## Decisões

- D1. Música: `tools/extrair_dc_musica.py` copia as faixas escolhidas do `res.pak` para `assets/audio/dc_musica/` (Ogg por dentro, como os efeitos) com `REA_PROVENIENCIA.json` (origem, SHA-256 do pak, evidência `docs/rea/deadcells_zip_evidence.json`). O mapa andar→faixa fica em `data/musica_andares.json`.
- D2. Buses criados em tempo de execução (`Barramentos.garantir()`): Música e Efeitos sob o Master, com limiter no Master; as opções ajustam Geral, Música e Efeitos.
- D3. Save: `Salvar` serializa um dicionário puro (andar, missões, itens, pergunta de pergaminhos, nível do computador e bônus nas lutas, desafios feitos, andares visitados) para `user://save.cfg`; autosave ao concluir missão e ao chegar num andar; carregar põe o estagiário no elevador do andar.
- D4. Pausa em `P` ou `Esc` quando não há diálogo, desafio, luta, notebook, elevador nem cena aberta; `get_tree().paused` com o painel em `PROCESS_MODE_ALWAYS`.
- D5. A troca de gênero reusa o `glitch_master.gdshader` quando possível; senão um shader próprio de tela inteira, com pico de duração ≤ 0,8 s.
- D6. A exportação gera `build/` (ignorado pelo git); se o download falhar, o pacote cai no zip com o Godot e o cache.
