# Prompts para o ChatGPT (imagens): mapa "Área de Trabalho" e o inimigo Vírus

Use TODOS na MESMA conversa, na ordem. Cada prompt está em inglês (o gerador de imagens obedece melhor).
Regra de direitos: nada de logotipo, nome, ícone, papel de parede ou fonte reais da Microsoft/Windows. O sistema é inventado
("Janelas OS"), com ícones e estilo próprios. O personagem é original (não é o fantasma do Pac-Man nem nenhum vírus de jogo).
Fundo dos sprites sempre magenta chapado (#FF00FF) para tirar com chroma key.

## P0 (abertura, colar uma vez)

```
I am making a 2D platform-fighter (Smash Bros. style) for a college project. All art must be ORIGINAL: no real logos, brand names, icons, wallpapers or fonts from Microsoft, Windows, Apple or any game. Style: 16-bit pixel art in the look of Super Smash Flash 2 / SNES-era, crisp pixels, no anti-aliasing, no blur, no gradients that look painted, limited palette, black 1px outlines on characters. Side view, flat 2D, no perspective. I will ask for several images in this same chat; keep every image consistent with the previous ones. Reply "ready".
```

## P1 — cenário de fundo (sem plataformas, sem personagens)

```
Generate a 1536x1024 pixel-art BACKGROUND of a generic fictional computer operating-system desktop (call it "Janelas OS", invented, not Windows), seen straight-on as a flat 2D stage backdrop. Bright pastel sky-blue to lavender abstract wallpaper made of soft pixel-art hills and waves. A rows of large pixel-art desktop icons on the left edge (folder, document, trash bin, notepad, globe browser) — all invented designs, with short white labels in a blocky pixel font. A flat taskbar strip along the bottom 12% of the image with a small round start button (plain geometric, NOT the Windows logo), a few tiny app icons and a clock showing 10:30. Nothing else: NO windows, NO characters, NO platforms in the middle area — the center must stay empty and uncluttered because fighters will stand there. Wide, calm composition, no text other than the icon labels and the clock.
```

## P2 — janelas que viram plataformas (peças soltas)

```
Generate a pixel-art sprite sheet, 1536x1024, solid magenta (#FF00FF) background, of fictional OS application WINDOWS drawn flat, front view, meant to be used as fighting-game platforms (the title bar is the walkable top edge). Arrange 8 windows with generous spacing: 3 small (about 190x120 px), 3 medium (about 380x200 px), 2 large (about 640x300 px). Each window: a 24px-high title bar in a different bright color (teal, orange, purple, green) with tiny invented window buttons (minimize, maximize, close — plain squares and an X, NOT Microsoft's style) on the right, a thin 2px dark outline, a pale body with a few pixel-art content hints (a text document, a folder list, a chart, a blank page). Include a 4px dark drop shadow on the lower right of each. No characters, no real brand marks, no text longer than 3 words.
```

## P3 — ícones e peças de cenário

```
Generate a 1536x1024 pixel-art sprite sheet on solid magenta (#FF00FF) of 12 small decorative pieces for the same fictional "Janelas OS" desktop stage, each about 96x96 px, evenly spaced in a 4x3 grid: folder, document, recycle/trash bin, notepad, globe browser, mail envelope, terminal window, music note, a mouse-pointer arrow cursor, an hourglass loading cursor, a padlock, a floppy disk. Invented designs only (no real brand icons), same style as before.
```

## P4 — o Vírus: ficha de referência do personagem

```
Create a character reference sheet, 1536x1024, solid magenta (#FF00FF) background, for the ENEMY FIGHTER "Vírus.exe": an original computer-virus creature that is a bipedal humanoid fighter, about the proportions of a Smash Bros. fighter (head about 1/4 of the height, two arms, two legs, a tail-like trailing cable behind). Design: body made of corrupted glitchy purple and acid-green pixels, one big toxic-green cyclops eye with a vertical slit pupil, a jagged mouth made of binary 0s and 1s, small antenna-like plugs on the head, torn pixel pieces floating off the shoulders. Not cute, not the Pac-Man ghost, not any existing virus mascot. Show it 3 times in one row, each 420px tall: front view, side view facing right, and back view, then below them a color palette strip of the 8 colors used. Black 1px outline, no anti-aliasing.
```

## P5 — Vírus: folha de movimento (andar, correr, pular)

```
Using the exact same Vírus.exe character from the reference sheet, create a pixel-art sprite sheet, 1536x1024, solid magenta (#FF00FF) background, every frame in an equal cell of 192x192 px, side view facing RIGHT, feet on the same baseline in every cell, character about 150px tall, in a strict 8-column grid. Rows: (1) idle breathing x4 frames + crouch x2 + shield (a green hexagon barrier around it) x2; (2) walk cycle x6 + skid x2; (3) run cycle x8; (4) jump start, jump rising, jump top, falling, double jump x2 (a burst of code glyphs), land, hard land; (5) dodge roll x4, sidestep x2, air dodge x2. Keep the character identical in design in every cell. No text, no labels, no grid lines.
```

## P6 — Vírus: folha de ataques

```
Using the exact same Vírus.exe character, create a pixel-art sprite sheet, 1536x1024, solid magenta (#FF00FF) background, every frame in an equal cell of 192x192 px, side view facing RIGHT, feet on the same baseline, in a strict 8-column grid, 5 rows: (1) 3-hit jab combo: punch 1 (windup, strike), punch 2 (windup, strike), kick 3 (windup, strike), plus a pummel grab-hit x2; (2) forward tilt (windup, strike, recover), up tilt (windup, strike, recover), down tilt / crouch attack (windup, strike); (3) forward smash: crouch charge, big swing, follow-through; up smash: charge, overhead strike, recover; down smash: charge, double sweep; (4) aerials: neutral air spin x2, forward air, back air, up air, down air (stomp) — each a single hit pose with a motion arc drawn as a pixel streak; (5) specials: neutral special charge (a ball of green code in the hands, 3 stages), forward special dash tackle (2 poses with a glitch trail), up special (rise as a tornado of 0s and 1s, 2 poses), down special (slam to the floor, shockwave). Identical character design in every cell. No labels.
```

## P7 — Vírus: reações e efeitos

```
Using the exact same Vírus.exe character, create a pixel-art sprite sheet, 1536x1024, solid magenta (#FF00FF) background, equal cells of 192x192 px, side view facing RIGHT, strict 8-column grid, 3 rows: (1) hurt light x2, hurt heavy x2, launched tumble x4 (spinning); (2) dizzy/stunned x3, getting up x3, grabbed x2; (3) KO x4 (glitching out, dissolving into pixels, ending in a dead "Blue Screen"-like pale blue square — invented, not Microsoft's), win pose x2, lose pose x2, taunt x4 (it laughs and its mouth shows scrolling 0s and 1s). Also, at the bottom, 4 small effects on separate 96x96 cells: a green code projectile ball, a fake pop-up error dialog (an invented gray dialog box with a red X and the text "Error"), a glitch hit-spark, a pixel dust puff. Identical character design. No labels.
```

## Entrega

Para cada imagem gerada: baixar o PNG (botão de download), conferir se o fundo é magenta chapado e se o personagem é o
mesmo em todas as células. Se uma folha vier torta, pedir no mesmo chat: "Redo the previous sheet, same character, strict
equal-size cells in a grid, solid magenta background, no grid lines, no labels."
