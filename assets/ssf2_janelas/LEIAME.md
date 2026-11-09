# Palco "janelas" (Area de Trabalho)

Arte original, gerada pelo script `tools/ssf2/luta_palco_janelas.py`. Nao vem do REA: nenhum arquivo do REA foi usado.
Papel de parede, barra de tarefas, icones e janelas sao desenhos proprios, sem logos, nomes ou icones reais de sistemas.

## Arquivos

- `fundo.png` (3800x2800): papel de parede pixel-art e barra de tarefas (chao). Sem icones no desktop.
- `janelas.png` (3800x2800, fundo transparente): as 3 janelas que sao plataformas.
- `solido.png` (3800x2800, 2 px por unidade): mascara do chao solido (vermelho = solido).
- `previa.png` (1900x1400): conferencia. Linhas verdes = plataformas, vermelha = chao, retangulo ciano = camera.
- `palco_janelas.json`: superficies, camera, entradas e camadas (mesmo formato do `palco_desk.json`).

## Regenerar

    python tools/ssf2/luta_palco_janelas.py

Requer Python 3, Pillow e numpy. A saida e deterministica (semente fixa).
