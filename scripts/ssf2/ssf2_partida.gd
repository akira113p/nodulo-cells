extends RefCounted
## Partida do SSF2: os lutadores no palco, os acertos entre eles e os eventos de cada passo. A cada passo
## cada lutador roda o próprio Character.PERFORMALL (ssf2_lutador.gd) e depois as caixas de golpe de cada
## um são testadas contra as caixas de dano dos outros, como o Character.attackCollisionTest →
## reactionHit (takeDamage na vítima, handleHit no atacante). Lutador 0 é o estagiário; 1 é o chefe.

const SSF2Lutador := preload("res://scripts/ssf2/ssf2_lutador.gd")
const SSF2Dados := preload("res://scripts/ssf2/ssf2_dados.gd")

var palco: RefCounted
var lutadores: Array = []
var tick := 0
var fase := "pronto"
var eventos: Array = []
var acertos: Array = []  # por vítima: {rótulo do golpe: quantas vezes acertou}


func _init(p: RefCounted, ids: Array, vidas: int = 2) -> void:
	palco = p
	for i in ids.size():
		var l = SSF2Lutador.new(SSF2Dados.lutador(String(ids[i])), p, i, 1 if i == 0 else -1)
		l.vidas = vidas
		var chave := "p%d" % (i + 1)
		var e: Vector2 = p.entradas.get(chave, Vector2(400.0 + 200.0 * i, 300.0))
		l.posicionar(e)
		lutadores.append(l)
		acertos.append({})


func passo(entradas: Array) -> void:
	eventos.clear()
	tick += 1
	for i in lutadores.size():
		var e: Dictionary = entradas[i] if i < entradas.size() and entradas[i] is Dictionary else SSF2Dados.entrada_vazia()
		lutadores[i].passo(e)
	_segurar_agarrados()
	_agarroes()
	_arremessos()
	_acertos()
	for l in lutadores:
		eventos.append_array(l.eventos)


# Character.repositionGrabbedCharacter: o agarrado fica no touchBox de quem agarra
func _segurar_agarrados() -> void:
	for a in lutadores:
		if a.agarrando != null and a.agarrando.cs == SSF2Lutador.CAUGHT:
			a.agarrando.pos = a.ponto_de_agarre()


# Character.attackCollisionTest: GRAB × HIT → reactionGrab
func _agarroes() -> void:
	for a in lutadores:
		var garras: Array = a.caixas_agarre()
		if garras.is_empty():
			continue
		for v in lutadores:
			if v == a:
				continue
			var pegou := false
			for gr in garras:
				for c in v.caixas_dano():
					if (gr as Rect2).intersects(c):
						pegou = a.prender(v)
						break
				if pegou:
					break
			if pegou:
				_segurar_agarrados()
				break


# o golpe do arremesso acerta quem está agarrado (o SSF2 posiciona o agarrado dentro da caixa do arremesso)
func _arremessos() -> void:
	for a in lutadores:
		var golpes: Array = a.golpe_de_arremesso()
		if golpes.is_empty():
			continue
		var v = a.agarrando
		if v == null or v.ja_recebeu(a.id_do_golpe()):
			continue
		var g: Dictionary = golpes[0]
		var golpe := String(a.golpe_atual)
		a.agarrando = null
		var area := Rect2(v.pos - Vector2(4, 30), Vector2(8, 8))
		var r: Dictionary = v.receber_golpe(g["dados"], a, area)
		if not r.is_empty():
			a.acertou(v, g["dados"])
			var conta: Dictionary = acertos[v.indice]
			conta[golpe] = int(conta.get(golpe, 0)) + 1
			eventos.append({"t": "acerto", "atacante": a.indice, "vitima": v.indice, "golpe": golpe, "caixa": g["caixa"],
				"dano": r["dano"], "kb": r["kb"], "angulo": r["angulo"], "velocidade": r["velocidade"],
				"hitstun": r["hitstun"], "hitlag": r["hitlag"], "pos": area.get_center()})


# Character.attackCollisionTest / reactionHit: cada golpe acerta cada vítima uma vez por instância (AttackID);
# o refreshRate e o refreshAttackID dos scripts criam instâncias novas
func _acertos() -> void:
	for a in lutadores:
		var golpes: Array = a.caixas_ataque()
		if golpes.is_empty():
			continue
		for v in lutadores:
			if v == a or not v.pode_ser_atingido() or v.ja_recebeu(a.id_do_golpe()):
				continue
			var corpo: Array = v.caixas_dano()
			var feito := false
			for g in golpes:
				var r_golpe: Rect2 = g["rect"]
				for c in corpo:
					if not r_golpe.intersects(c):
						continue
					var area := r_golpe.intersection(c)
					var golpe := String(a.golpe_atual)
					if v.no_escudo():
						# ATTACK × SHIELD (Character.reactionShield → takeShieldDamage)
						v.receber_no_escudo(g["dados"], a)
						feito = true
						break
					var r: Dictionary = v.receber_golpe(g["dados"], a, area)
					if not r.is_empty():
						a.acertou(v, g["dados"])
						var conta: Dictionary = acertos[v.indice]
						conta[golpe] = int(conta.get(golpe, 0)) + 1
						eventos.append({"t": "acerto", "atacante": a.indice, "vitima": v.indice, "golpe": golpe,
							"caixa": g["caixa"], "dano": r["dano"], "kb": r["kb"], "angulo": r["angulo"],
							"velocidade": r["velocidade"], "hitstun": r["hitstun"], "hitlag": r["hitlag"],
							"pos": area.get_center()})
					feito = true
					break
				if feito:
					break
