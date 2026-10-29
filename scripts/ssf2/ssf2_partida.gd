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
	_acertos()
	for l in lutadores:
		eventos.append_array(l.eventos)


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
