# Golpes do estagiário: animação própria, mini combo e especiais carregados — design

Data: 2026-10-30. Continua as lutas do SSF2 nos andares 3 e 4
(`docs/superpowers/specs/2026-10-29-lutas-ssf2-andares-3-4-design.md`).

## Intenção

O usuário jogou as lutas e sentiu que o estagiário tem poucos ataques. Os ~30 golpes do SSF2 já
existem, mas repetem animações do Dead Cells:
- `kick02C` aparece em 3 golpes, `lethalSlam` em 4, `comboKickA` em 3, `atkPunchB` em 3;
- `kickChest` e `kick02B` aparecem em 2 golpes cada.

Além disso, o J,J,J se perde quando se aperta rápido.

Ele quer três coisas:
1. Cada golpe com uma animação própria.
2. Um mini combo que saia fácil e termine forte.
3. Habilidades carregadas no K.

## Metas

1. **Animação própria.** Cada golpe de ataque do estagiário ganha uma animação própria do atlas
   `beheadedTerraria` (skin `estagiario`). Nenhuma animação de origem se repete entre golpes de ataque.
2. **Mini combo.**
   - J,J,J faz a → a2 → a3, com o aperto guardado pelo buffer do SSF2
     (`Character.processControlsBuffer`), para que apertar rápido funcione.
   - Continuar apertando ou segurando J depois do a3 leva à rajada e depois ao finalizador. A rajada é o
     laço `again` do jab do Meta Knight (DAT162, scripts `checkControls`/`pressed1`/`pressed2`). O
     finalizador usa o `jabFinishStats` do Meta Knight e lança o adversário.
3. **Especiais carregados** com K segurado, além dos especiais de hoje:

   | Direção | Golpe do SSF2 | Arquivo | Ataques | `chargetime_max` |
   | --- | --- | --- | --- | --- |
   | K parado | Soco Gigante do Donkey Kong | DAT114 | `b` / `b_air` (`useChargeBar`) | 60 |
   | K para o lado | Skull Bash do Pikachu | DAT362 | `b_forward` / `b_forward_air` | 45 |
   | K para baixo | Golpe para baixo do Ichigo (carrega, salta e crava no chão) | DAT144 | `b_down` (o `b_down_air` dele não carrega) | 12 |

   Do SWF de cada um vêm os números e a linha do tempo com os scripts de quadro, do mesmo jeito que os
   especiais de hoje seguem o Mario. Os números são as caixas de ataque, o `chargetime_max`, o
   `charge_damageMultiplier` e as velocidades. Os efeitos e os sons desses golpes vêm junto; as vozes
   (`attackVoice*`) de outros lutadores ficam de fora.
4. **Tecla K** (escolha do usuário): um toque faz o especial de hoje (a caneca e os outros); segurar
   carrega o especial novo, que sai ao soltar.

## Não-metas

- Mudar o visual do estagiário: skin, cabeça, gravata e cores ficam iguais; só entram animações novas
  da mesma skin.
- Mudar as teclas: continua J golpe, K especial, L escudo.
- Especial para cima carregado (não foi pedido).
- Golpes novos para os chefes.
- A CPU usar os golpes novos.
- As pendências da feature anterior (retrato, DI/SDI etc.).

## Anti-metas

- Números, efeitos ou rotinas feitos de cabeça. Tudo sai do `.tar` via REA e `tools/ssf2`, como antes.
- Animação com arma, escudo ou outra roupa no estagiário: o `indices.json` tem que dar 0 fora da skin.
- O estagiário falar com a voz de outro lutador.
- O toque no K ganhar atraso.
- A luta perder fluidez (FPS).

## Restrições

- **Fontes:**
  - `SSF2BetaLinux.v1.4.0.1.tar`: DAT114, DAT362 e DAT144 são novos; o DAT162 já foi extraído.
  - O `res.pak` do Dead Cells, atlas `beheadedTerraria`.
  - O REA prova a identidade e o conteúdo de cada arquivo novo, com evidência em
    `docs/rea/ssf2_luta_<fonte>_evidence.json` e proveniência em `REA_PROVENIENCIA.json`.
- **O motor já tem, e deve ser reaproveitado:**
  - a carga genérica (`Character.m_charAttack`: rótulo `charging`, `SSF2Motor.dano_carregado`);
  - o buffer de comandos;
  - o runtime de scripts dos especiais.
- **Não mexer:** MetaHealth e `scripts/game.gd`, que só tem os ganchos.
- **Commits:** só os arquivos desta feature. Outras sessões usam a mesma branch e a mesma pasta.

## Abordagens

O usuário escolheu entre estas opções:

- **"Mais ataques":**
  - *Animação própria por golpe* (escolhida).
  - Golpes novos além dos 30.
  - As duas coisas.
- **Combo:**
  - *J,J,J fácil* e *rajada com finalizador* (as duas escolhidas).
  - Descartada: um terceiro golpe que muda com a direção.
- **Carregados:**
  - *Parado, lado e baixo* (escolhidos).
  - Os smashes já carregam.
- **K:**
  - *Toque = atual, segurar = carregado* (escolhida).
  - Descartada: o carregado substituir o atual.

**Fontes dos números (escolha minha).** Varri os 45 lutadores do `.tar` atrás de especiais com
`chargetime_max`:

| Direção | Escolhido | Por quê | Descartados |
| --- | --- | --- | --- |
| Parado | Donkey Kong | é um soco | Samus e Naruto são tiro; Marth é espada |
| Lado | Pikachu | é uma investida | Zelda é magia; Ichigo é espada |
| Baixo | Isaac, Gaia | é um golpe no chão | Black Mage e Ichigo são espada; Chibi pega a tomada; Fox e Falco são refletor |

**Mudança em 2026-10-31 (escolha do usuário):** o Gaia do Isaac é um projétil controlado, com a carga guardada em
variáveis globais, e portar isso custa caro. O K para baixo passou a usar o golpe para baixo do Ichigo. No ar, o K
para baixo segurado não vira carregado, porque o `b_down_air` do Ichigo não carrega.

A rajada vem do Meta Knight: é o único jab com laço e finalizador entre os lutadores já extraídos e com
evidência.

**Correção:** na pergunta citei o F.L.U.D.D. do Mario, mas o especial para baixo do Mario na v1.4 não
tem carga.

## Como (decidido)

- **Toque ou segurar.** O especial de hoje começa na hora. Se o K ainda estiver apertado no passo W,
  ele vira a fase de carga do especial carregado.
  - W é o menor número de passos antes do primeiro quadro ativo (caixa de golpe ou projétil) entre os
    especiais de hoje `b`, `b_forward` e `b_down` do estagiário. Assim o toque não ganha atraso.
  - A carga dura enquanto o K estiver segurado, até o `chargetime_max`. Soltar dispara o golpe com a
    carga acumulada.
  - No ar vale a mesma regra, com as variantes `_air` de cada fonte.
- **Detalhes de cada golpe.** A carga usa o mecanismo genérico do motor. O que é próprio de cada golpe
  vem dos scripts de quadro do SWF de cada um, rodados pelo runtime de scripts: a barra de carga
  (`useChargeBar`), o alcance do Skull Bash e as colunas de terra do Gaia. Uma rotina que não der para
  portar vira pendência registrada; nada de imitar.
- **Escolha das animações.**
  - Cada golpe recebe uma animação do `beheadedTerraria` escolhida pelo movimento do corpo: direção do
    golpe, chão ou ar, duração.
  - O caminho é o mesmo do `tools/ssf2/luta_estagiario.py`: mesma recoloração, cabeça e gravata.
  - Candidatas: para a carga, as animações `Load`/`Loop` do atlas (`AtkKingScepterLoad/Loop/Impact`,
    `BigourdinAtk*Load`, `LoadAtkKatana*`); para a investida, `richterMode_tackle_start/loop/end`; para o
    finalizador, `richterMode_upercut_*`; para os golpes que hoje se repetem, `combAtkA–D`, `atkA–C`,
    `knee` e outras.
- **Estados.** Estados que não são ataque (stand/defend, fall/helpless/falling, rolling…) podem
  continuar compartilhando animação.
- **Testes.**
  - Nenhum par de golpes de ataque com a mesma animação de origem.
  - `indices.json` = 0 fora da skin.
  - O J,J,J apertado rápido sai inteiro.
  - Rajada e finalizador funcionam.
  - Toque e segurar funcionam nas três direções.
  - A carga escala o dano como o motor manda.
  - Nenhuma voz de outro lutador.
  - A importação está em dia.
- **Documentação.** O `docs/ssf2/LEIAME.md` (teclas e golpes) é atualizado.

## Para o executor

- O valor exato de W, calculado dos dados.
- A escolha final de cada animação, conferida em folha de contato.
- Como o a3 passa para a rajada, seguindo o `checkControls` do jab do Meta Knight.
- O desenho do sinal de carga, conforme o que o SWF tiver.

## Pronto quando

- A suíte do Godot e a do Python estão verdes.
- Um vídeo da luta mostra a sequência J,J,J, a rajada com o finalizador e os três carregados.
- O FPS fica igual ao de antes.
