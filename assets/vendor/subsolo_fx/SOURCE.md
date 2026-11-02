# Fontes do passe de VFX/SFX do Data Center

Os dois arquivos foram obtidos das páginas oficiais registradas em `LOCK.json` em 2026-11-01. Os ZIPs brutos não
são distribuídos neste repositório. `tools/subsolo/build_fx_assets.py` exige os arquivos originais em
`~/Downloads`, confere o SHA-256 antes de abrir qualquer ZIP e produz somente os seis derivados usados no jogo.

Uso escolhido:

- PLUME: fumaça dos racks, faíscas de falha, fragmentos metálicos e lascas de mobiliário;
- PYRECAST: camada animada da parede de fogo e detonações importantes.

Os assets foram integrados por função e não como decoração aleatória: fumaça acompanha emissores de racks,
faíscas e detritos nascem apenas de eventos de máquina, e a parede PYRECAST usa o mesmo X autoritativo do perigo.
