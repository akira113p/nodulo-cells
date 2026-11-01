extends RefCounted
## Regras puras da interface do escritório (sem nós, testáveis sem janela): quando os atalhos de desenvolvedor
## aparecem, como empilhar rótulos de NPC que se cobririam e onde fica a sombra de contato sob os pés de um NPC.


## Os atalhos de debug ([B] chefe, [L] final) só aparecem no HUD quando o jogo começa com `--debug`.
static func atalhos_visiveis(args: PackedStringArray) -> bool:
	return args.has("--debug")


## `rects`: os retângulos dos rótulos no mundo. Devolve, na mesma ordem, quanto cada um sobe (<= 0) para não cobrir
## os outros. Quem está mais à esquerda fica no lugar; os seguintes sobem até caber acima de quem já foi posto.
static func empilhar_rotulos(rects: Array, folga := 4.0) -> Array:
	var n := rects.size()
	var saida: Array = []
	saida.resize(n)
	for i in n:
		saida[i] = 0.0
	var ordem: Array = range(n)
	ordem.sort_custom(func(a, b): return (rects[a] as Rect2).position.x < (rects[b] as Rect2).position.x)
	var postos: Array[Rect2] = []
	for i in ordem:
		var r: Rect2 = rects[i]
		var desl := 0.0
		var voltas := 0
		var mudou := true
		while mudou and voltas <= n:
			mudou = false
			voltas += 1
			var teste := Rect2(r.position + Vector2(0.0, desl - folga), r.size + Vector2(0.0, folga * 2.0))
			for p in postos:
				if teste.intersects(p):
					desl = p.position.y - folga - r.size.y - r.position.y
					mudou = true
					break
		postos.append(Rect2(r.position + Vector2(0.0, desl), r.size))
		saida[i] = desl
	return saida


## A sombra de contato de um NPC: elipse nos pés, com cerca de dois terços da largura do sprite.
static func sombra_npc(rect: Rect2) -> Dictionary:
	return {
		"centro": Vector2(rect.position.x + rect.size.x * 0.5, rect.end.y - 3.0),
		"rx": rect.size.x * 0.32,
	}


## De que lado (-1 esquerda, +1 direita, 0 nenhum) vem a luz da luminária mais próxima de `x`. As luminárias são as
## entradas `[x, y, tipo]` do layout da sala; o lado diz onde fica o brilho quente do contorno do NPC.
static func lado_da_luz(x: float, lampadas: Array) -> float:
	var melhor := INF
	var lado := 0.0
	for l in lampadas:
		var d: float = float(l[0]) - x
		if absf(d) < melhor:
			melhor = absf(d)
			lado = signf(d)
	return lado
