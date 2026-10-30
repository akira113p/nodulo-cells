# Especiais nas lutas do SSF2 — de onde vem cada comportamento

Os especiais rodam com a linha do tempo extraída do SWF de cada personagem
(`tools/ssf2/luta_scripts.py` → `animacoes.<rótulo>.scripts` e `rotinas` nos `lutador.json`):
os comandos literais dos scripts de quadro (`setXSpeed`/`setYSpeed`, `updateAttackStats`,
`updateAttackBoxStats`, `refreshAttackID`, `setIntangibility`, `toHelpless`, `toHeavyLand`,
`createTimer`, `addEventListener`, `fireProjectile`…) e os dois caminhos de condições que o
motor avalia na hora (`["se", ["call", "isOnGround"], …]`). Variáveis do clipe gravadas pelos
scripts (`["set", "speed", 16]`) resolvem os `["get", …]` das rotinas.

O que o script **calcula** (contas com variáveis e teclas) está portado à mão em
`scripts/ssf2/ssf2_golpes.gd`, citando o método do clipe. Os números abaixo são os dos scripts.

## Meta Knight (`DAT162`)

| Especial | Clipe | Literal (script) | Portado à mão |
|---|---|---|---|
| Mach Tornado (`b`) | `NeutralSpecial_82` | `setYSpeed(-4)` no quadro 2; timers `tornadoCheck` e `effects`; ouvinte `toGround` (`xSpeedCap 3`); caixas e refreshRate dos dados | `tornadoCheck`: cada toque novo no especial `setYSpeed(-5.9)`; mais de 5 quadros sem toque depois de 2 voltas → `end`/`end3` |
| Drill Rush (`b_forward`) | `SideSpecial_88` | variáveis `speed 15`, `accel 2`, `decel 0.45`, `angle 90`, `maxVar 40`; timer `steer` no quadro 21 | `steer`: `speed −= decel` (mínimo 3), ângulo ± `accel` com cima/baixo em 90 ± `maxVar`, no chão não desce; `xSpeed = speed·sin(a)` relativo, `ySpeed = speed·cos(a)` |
| Shuttle Loop (`b_up`) | `UpSpecial_83` | `setYSpeed`/`setXSpeed` quadro a quadro (−56, −24, 15, 0, −9, −28…); quadro 16: no chão `toHeavyLand`, no ar ouvinte de pouso; quadro 22: no chão `endAttack`, no ar `toHelpless` | — |
| Dimensional Cape (`b_down`) | `DownSpecial_89` | o que o script tem de literal (intangibilidade, caixas, `slash`) | — (o teleporte com direção depende de teclas; segue o script) |

## Ganondorf (`DAT230`)

| Especial | Clipe | Literal (script) | Portado à mão |
|---|---|---|---|
| Warlock Punch (`b`) | `NeutralSpecial_89` | `superArmor` de 5 a 32; `setXSpeed(10)`/`(24)`/`(0)`; `endAttack` no 50; versão invertida (`reversed`, quadro 60) | super armadura no `takeDamage`: só o dano entra (Power, KBConstant e HasEffect zerados) |
| Flame Choke (`b_forward`) | `SideSpecial_Ground__113` | `speed 16`; timer `move` (`setXSpeed(speed)` relativo) por 9 quadros; ouvinte `CHAR_GRAB` → `gotoGrab` (para e vai ao rótulo `grab`); `superArmor` 32–48 | o agarrão do especial usa a `grabBox` dos quadros 8–15 |
| Gerudo Hawk (`b_up`) | `USpecial_112` | `horiz 7`; `setXSpeed(horiz)`, `setYSpeed(-23)`; `allowControl`, `air_ease`; `toHelpless` no 28; ouvinte `CHAR_GRAB` | — |
| Wizard's Dropkick (`b_down`) | `DSpecial_116` | o que é literal; rotinas `physics`/`crash`/`toFrame` | — (as velocidades da rotina `physics` são calculadas; ficam as do script) |

## Estagiário (números do Mario, `DAT357`)

Os especiais do estagiário seguem a linha do tempo do Mario no golpe equivalente (`b` → `b`,
`b_up` → `b_up`, `b_down` → `b_down`, `b_forward` → `a_forward`, a investida); o desenho e as
caixas de golpe são os quadros dele (skin social, Dead Cells) no tempo.

| Especial | Clipe do Mario | Literal (script) | Portado à mão |
|---|---|---|---|
| Caneca (`b`) | `NSpecial_32` | `endAttack` no 17 | `frame9`: `fireProjectile("mario_fireball", 22, -20)` (condição `curFrame != currentFrame`, sempre verdadeira numa jogada nova); a caneca usa `getProjectileStats` da bola de fogo: `xspeed 8`, `gravity 1.1`, `maxgravity 7`, `bounce 9`, `bounce_decay 0.95`, `time_max 40`, caixa `attack_idle` (5 de dano, 45°) |
| Soco subindo (`b_up`) | `USpecial_34` | `speed 25`, `angleAlt 5.5`; intangível no 1; timer `moveIt` do 3 ao 9; ouvintes `CHAR_ATTACK_COMPLETE → toHelpless` e `GROUND_TOUCH → toHeavyLand` | `frame1`/`frame4`: ângulo `atan(26/18)`, ± `angleAlt` com a direção, mínimo 45°; `moveIt`: `xSpeed = speed·cos(a)` relativo, `ySpeed = −speed·sin(a)` |
| Descida forte (`b_down`) | `DSpecial_38` | variáveis `riseAmt −6`, `riseAmtMax −12`, `riseAmtIncr −2`; caixas do golpe final (`attackBox2`, 5 de dano, 65°) | — (a subida por toques usa as variáveis do script) |
| Investida (`b_forward`) | `DashAttack_24` | `setXSpeed(14, false)` no quadro 0; caixa (7 de dano, 45°, `brawl_kick_m`) no 4; `endAttack` no 19 | — |

## Projéteis

A partida move cada projétil como o `SSF2Projectile`: anda `xspeed`, cai com `gravity` até
`maxgravity`, quica no chão com `bounce × bounce_decayⁿ`, some no `time_max`, na parede, fora do
limite de KO ou no primeiro acerto. O dano usa o stale do golpe que o soltou, e o golpe entra na
fila de golpes repetidos do dono no acerto (`Projectile.handleHit`).

Nomes dos especiais do Ganondorf como o SSF2 os chama (wiki McLeodGaming): Gerudo Hawk (para cima) e Wizard's Dropkick (para baixo); os dados do jogo não trazem nomes de golpes.
