# Estudo com REA: o fogo do GTA San Andreas

Alvo: `gta_sa.exe` da cópia do autor (PE32 x86, SHA-256
`a559aa772fd136379155efa71f00c47aad34bbfeae6196b0fe1047d0645cbd26`), aberto com o REA
(provedor Ghidra 12.1.4). Objetivo: descobrir como o jogo escolhe o efeito de fogo, para a
participação do CJ usar o fogo original em vez de um fogo inventado.

## O que foi observado

| Pergunta | Ferramenta do REA | Resultado | Evidência |
| --- | --- | --- | --- |
| Os nomes dos sistemas de fogo estão no executável? | `search_strings` (regex) | `fire_med` em `0x85aa80`, `fire_large` em `0x85aa74`, `fire_car` em `0x85aa68`, `molotov_flame` em `0x85aa44`, `sprint_panic` em `0x86a3f4` | `ev_c82be96b…` |
| Quem usa `fire_large` e `fire_med`? | `xrefs` | `0x4aacaf`, `0x5393c4`, `0x6a7533` e `0x4aaca3`, `0x5393b3`, `0x6cc97d` | `ev_e578c8ab…`, `ev_c6c8172b…` |
| Que função escolhe o fogo? | `resolve_containing_procedure` | `FUN_00539376` (`0x539376`–`0x5393e4`) | `ev_f7ce966e…` |
| Como ela escolhe? | `procedure_pseudo_code` | lê a força do fogo (campo `+0x1c`) e escolhe `"fire"`, `"fire_med"` ou `"fire_large"`; cria o sistema com `FUN_004a9be0(nome, …)` e guarda em `+0x24` | `ev_184cb836…` |
| Qual é o limite do fogo grande? | `read_bytes` em `0x858ca0` | `00 00 00 40` = 2.0 (float) | `ev_324c44e3…` |
| Quem chama a função? | `procedure_callers` | `0x405b72` | `ev_93f87994…` |

Pseudocódigo do Ghidra (trecho):

```c
if (strength < 1.0 == (strength == 1.0)) {        /* força > 1 */
    if (strength < 2.0 == (strength == 2.0))      /* força > 2 */
        name = "fire_large";
    else
        name = "fire_med";
} else {
    name = "fire";                                 /* força <= 1 */
}
fx = FUN_004a9be0(name, pos, matrix, 1);           /* cria o sistema de efeitos */
```

## Como isso foi usado no jogo

- `scripts/gta_sa_fx.gd` (`system_for_strength`) usa exatamente essa escala: até 1 é
  `fire`, até 2 é `fire_med`, acima disso é `fire_large`, e só um sistema fica ligado por vez.
- A cena do CJ (`scripts/gta_fire_cameo_timeline.gd`) começa em `fire_med`, sobe para
  `fire_large` no mergulho, cai para `fire` no deslize e apaga, sobrando a fumaça do
  `fire_large`.
- Os sistemas em si (texturas, mistura, taxa, vida, velocidade, força, tamanho e cor de cada
  emissor) vêm do `models/effects.fxp`, e as texturas (`wjet6`, `bullethitsmoke`,
  `sphere_CJ`...) do `models/effectsPC.txd`, lidos por `tools/extract_gta_fx.py`.

## Formatos lidos (sem ferramentas de terceiros)

- **TXD** (RenderWare): blocos `0x16` (dicionário) e `0x15` (textura); rasters D3D8/D3D9 em
  DXT1/DXT3/DXT5, paleta de 8 bits ou 8888. Decodificador em `tools/extract_gta_fx.py`.
- **FXP**: texto; sistemas → emissores (`FX_PRIM_EMITTER_DATA`) → informações
  (`FX_INFO_*`) → curvas por tempo (`FX_INTERP_DATA`/`FX_KEYFLOAT_DATA`).
- **IFP** (ANP3): 294 animações no `ped.ifp`; as usadas na cena são `sprint_panic`,
  `EV_dive`, `getup_front`, `IDLE_tired` e `run_player` (`tools/convert_gta_cj_blender.py`).
- **Bancos de som**: `audio/CONFIG/PakFiles.dat` + `BankLkup.dat` + cabeçalho de 4804
  bytes por banco; PCM de 16 bits. O banco 0 do pak `FEET` são os passos do CJ
  (`tools/extract_gta_audio.py`).

## Limites

- Análise estática: nada do jogo foi executado. A função de áudio do fogo não foi
  localizada (o Ghidra passou do prazo de 330 s numa segunda abertura); por isso o som do
  fogo vem da gravação fornecida pelo autor, e não de um banco identificado pelo código.
- Os IDs de evidência são do registro da sessão do REA; a sessão foi fechada depois da
  análise.

GTA San Andreas © Rockstar Games — uso acadêmico, sem fins lucrativos.
