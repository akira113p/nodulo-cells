extends RefCounted
## Teclado → entrada de um passo da luta do SSF2. A/D ou ←/→ andam (o toque duplo que corre é o do motor,
## Character.checkDoubleTap, com o x_toque daqui); W/↑/Espaço pulam; S/↓ agacham e caem rápido; J golpe;
## K especial; L escudo (com direção rola/esquiva, no ar esquiva aérea); L+J agarra; Esc pausa.
## Prioridades no mesmo passo (Review Focus 1): especial ganha do golpe; com o escudo, J agarra e o pulo sai do
## escudo. "smash" = a direção saiu do neutro até 3 passos antes do golpe (o m_smashTimer do motor também conta).

const SSF2Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const JANELA_SMASH := 3

var _antes := {}
var _desde_direcao := 99  # passos desde que uma direção saiu do neutro


## `teclas`: {"esquerda", "direita", "cima", "baixo", "pulo", "ataque", "especial", "escudo", "pausa"} seguradas
## neste passo, mais "<nome>_p" para apertos que a cena viu entre dois passos (soltos antes do passo).
func ler(teclas: Dictionary) -> Dictionary:
	var e: Dictionary = SSF2Dados.entrada_vazia()
	var seg := func(k: String) -> bool: return bool(teclas.get(k, false))
	var apertou := func(k: String) -> bool:
		return bool(teclas.get(k + "_p", false)) or (bool(teclas.get(k, false)) and not bool(_antes.get(k, false)))
	var esq: bool = seg.call("esquerda")
	var dir: bool = seg.call("direita")
	var cima: bool = seg.call("cima")
	var baixo: bool = seg.call("baixo")
	e["x"] = (1 if dir else 0) - (1 if esq else 0)
	e["y"] = (1 if baixo else 0) - (1 if cima else 0)
	e["x_toque"] = (dir and apertou.call("direita")) or (esq and apertou.call("esquerda")) \
		or (int(e["x"]) == 0 and (apertou.call("direita") or apertou.call("esquerda")))
	e["y_toque"] = (baixo and apertou.call("baixo")) or (cima and apertou.call("cima"))
	var neutro_antes := not bool(_antes.get("direita", false)) and not bool(_antes.get("esquerda", false)) \
		and not bool(_antes.get("cima", false)) and not bool(_antes.get("baixo", false))
	if (int(e["x"]) != 0 or int(e["y"]) != 0) and (neutro_antes or bool(e["x_toque"]) or bool(e["y_toque"])):
		_desde_direcao = 0
	elif int(e["x"]) != 0 or int(e["y"]) != 0:
		_desde_direcao += 1
	else:
		_desde_direcao = 99
	var escudo: bool = seg.call("escudo")
	e["escudo"] = escudo
	e["escudo_p"] = apertou.call("escudo")
	e["pulo"] = seg.call("pulo")
	e["pulo_p"] = apertou.call("pulo")
	e["ataque"] = seg.call("ataque")
	e["especial"] = seg.call("especial")
	var golpe: bool = apertou.call("ataque")
	var especial: bool = apertou.call("especial")
	if especial:
		golpe = false  # especial ganha do golpe no mesmo passo
	if golpe and escudo:
		e["agarrar_p"] = true  # L+J agarra (no escudo o SSF2 também agarra com o golpe)
		golpe = false
	e["ataque_p"] = golpe
	e["especial_p"] = especial
	e["smash"] = golpe and _desde_direcao <= JANELA_SMASH and (int(e["x"]) != 0 or int(e["y"]) != 0)
	e["pausa_p"] = apertou.call("pausa")
	_antes = {}
	for k in ["esquerda", "direita", "cima", "baixo", "pulo", "ataque", "especial", "escudo", "pausa"]:
		_antes[k] = seg.call(k)
	return e
