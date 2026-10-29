# Motor do SSF2 portado para o GDScript

Fonte: `data/run` do `SSF2BetaLinux.v1.4.0.1.tar` (SWF v15, ABC desmontada por `tools/ssf2/avm2.py`).
Evidência do REA: `docs/rea/ssf2_luta_motor_evidence.json` (IDs em `tools/ssf2/evidencias_luta.json`).
Gerado por `tools/ssf2/luta_motor.py`; o código está em `scripts/ssf2/`.

## `Main.<cinit>`

- bytecode: 240 bytes, SHA-256 `1b1df234885c36d0e99f50315d48af1daaee703c055f098b1b0a0cc5e48b9360`
- FRAMERATE = 30; tela 640×360

## `Utils.<cinit>`

- bytecode: 206 bytes, SHA-256 `28eb4e47d849ee5ef2c4adc194fe54c89537583a5f5b80c9942fac339e9b21d3`
- VELOCITY_SCALE = 3.488; WEIGHT2_BASE = 0.051

## `Utils.calculateKnockback`

- bytecode: 296 bytes, SHA-256 `9c589789b110bb6e2e3bafc0893a28a1412fae91c96ab30ed641c03c4666f4d2`
- ((wdsk≠0 ? wdsk·10·0,05+1 : (v+a)·0,1 + a·(v+a)·0,05) · 1,4 · 200/(peso+100) + 18) · power·0,01 + kb; ×1,2 carregado; ×damageRatio; ×attackRatio; a ≤ 999; kb<0 vira |kb| no peso fixo

## `Utils.calculateHitStun`

- bytecode: 154 bytes, SHA-256 `9451fea4a90d630ec93902e9f62262710b73400fdbfdb74bb68379a0504463b8`
- h ≥ 0 ? h : ceil(cc·floor(e·(kb/3+3))/2·(−h) + 0,5); e = 1,5 elétrico; cc = 2/3 agachado

## `Utils.calculateHitlag`

- bytecode: 136 bytes, SHA-256 `52f717d44b31439640ceaf6fbd04870f1cd36a52ae28fdcede2478ba8627aed0`
- b = floor(dano·0,4·FRAMERATE/60); hitLag < 0 ? ceil(b·|hitLag|) : round(hitLag)

## `Utils.calculateVelocity`

- bytecode: 49 bytes, SHA-256 `902ddeba876797cad2a5e3b0df1f588024ba78784fbdc48fe9f927db50bc67a6`
- kb · 0,03 · VELOCITY_SCALE

## `Utils.calculateCamShake`

- bytecode: 92 bytes, SHA-256 `e49824e5a28e7432dadf973e61da1b93bcff24efb25d74c912cb47c6da4e3335`
- floor((floor(0,25·dano + 0,75·0,001·|power|·(power>0 ? kbConstant : 1) − 5) + 3)/2)

## `Utils.calculateChargeDamage`

- bytecode: 151 bytes, SHA-256 `d6ff1e9915f37e52923375cbde3b764c1317bad484070e0a26dd5147c7aa260d`
- dano · (1 + carga/carga_max·0,4) · chargeDamageMultiplier (se carga_max > 0)

## `Utils.calculateSelfHitStun`

- bytecode: 61 bytes, SHA-256 `096cdaebacd3b3e70b281c888079a8846da5c925ea88141d138e998b268f0aff`
- s ≥ 0 ? s : floor(−s·(kb/3+3)/2)

## `Character.queueMove`

- bytecode: 106 bytes, SHA-256 `37128a585665c10c88795d2c48834384192e20d22be7269c6a88e2e3df4a1f94`
- fila de 9: desloca para trás e põe o golpe na posição 0

## `Character.totalMoveDecay`

- bytecode: 198 bytes, SHA-256 `c053a46bc7f9f577a55d2b05ea688ae9be1a5de2a34ca02584533af93eb37dbd`
- soma dos descontos das posições do golpe na fila; 0 → 1,05, senão 1 − soma

## `Character.<init>`

- bytecode: 5051 bytes, SHA-256 `920e9bae2e050e84272d7fb380cea6921990a5b55d07f3035c3b048e9eaf9bda`
- m_staleMoveVals = [0,1 … 0,02]

## `AttackDamage.<init>`

- bytecode: 667 bytes, SHA-256 `efa86ecca4b3e0daa2ff34f7c4e5b3ef7230d508901e8a60773056dc8a22772c`
- valores-padrão de cada caixa de golpe
