extends SceneTree

# O labirinto dos racks (scripts/subsolo/subsolo_gerador.gd): para 40 sementes todas as salas se alcançam pelas portas e poços a partir do começo,
# a saída também, as passagens do meio da fileira de baixo são paredes (não dá para ir reto), há laços além da árvore, os degraus sobem 120 px, as paredes
# têm porta onde há ligação, e o empurrão das paredes só age no corpo que está na altura delas.

const Gerador := preload("res://scripts/subsolo/subsolo_gerador.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var falhas := 0


func _initialize() -> void:
	var base: Dictionary = Mapa.area("corredor_racks")
	for sem in range(1, 41):
		var liga := Gerador.ligacoes(sem)
		expect(liga == Gerador.ligacoes(sem), "mesma semente, mesmo labirinto (%d)" % sem)
		expect(not liga.has("1,2|2,2") and not liga.has("2,2|3,2"), "as passagens do meio da fileira de baixo são paredes (%d)" % sem)
		expect(liga.size() >= 14, "a árvore tem 14 ligações e os laços somam (%d: %d)" % [sem, liga.size()])
		var dist := _bfs(liga)
		expect(dist.size() == 15, "todas as 15 salas se alcançam (%d: %d)" % [sem, dist.size()])
		expect(int(dist.get(Vector2i(4, 2), 0)) >= 6, "a saída fica a 6 salas ou mais do começo (%d: %d)" % [sem, int(dist.get(Vector2i(4, 2), 0))])
		var area := Gerador.labirinto(sem, base)
		expect(int(area["largura"]) == 6000 and int(area["altura"]) == 2160 and int(area["ground_y"]) == 2070, "tamanho da área")
		var degraus := {}
		for p in area["plataformas"]:
			expect(float(p["x"]) - float(p["half_w"]) >= -1.0 and float(p["x"]) + float(p["half_w"]) <= 6001.0 and float(p["top_y"]) > 0.0 and float(p["top_y"]) < 2070.0, "plataforma dentro da área (%d)" % sem)
			if int(p["half_w"]) == 100:
				degraus[Vector2i(int(float(p["x"]) / 1200.0), int(p["top_y"]))] = true
		var sobem := 0
		for k in liga.keys():
			var partes: Array = String(k).split("|")
			var a: PackedStringArray = String(partes[0]).split(",")
			var b: PackedStringArray = String(partes[1]).split(",")
			if a[0] == b[0]:
				sobem += 1
		var contados := 0
		for d in degraus:
			contados += 1
		expect(contados == sobem * Gerador.DEGRAUS, "cada poço tem os seus %d degraus (%d: %d de %d)" % [Gerador.DEGRAUS, sem, contados, sobem * Gerador.DEGRAUS])
		var inteiras := 0
		var portas := 0
		for s in area["solidos"]:
			expect(float(s["h"]) == 630.0 or float(s["h"]) == 400.0, "parede inteira ou com porta de 230 px (%d)" % sem)
			if float(s["h"]) == 630.0:
				inteiras += 1
			else:
				portas += 1
		var horizontais := 0
		for k in liga.keys():
			var partes2: Array = String(k).split("|")
			if String(partes2[0]).split(",")[1] == String(partes2[1]).split(",")[1]:
				horizontais += 1
		expect(portas == horizontais and inteiras + portas == 12, "uma porta por ligação horizontal e 12 paredes no total (%d: %d portas, %d inteiras)" % [sem, portas, inteiras])
		expect(int(area["saida"]["x"]) < int(area["largura"]) and int(area["saida"]["y_min"]) < int(area["ground_y"]) and String(area["saida"]["para"]) == "poco_a", "a saída leva ao poço A")
	# o empurrão
	var parede := [{"x": 1180.0, "y": 100.0, "w": 40.0, "h": 400.0}]
	expect(Gerador.empurrar(Vector2(1170.0, 500.0), parede).x < 1170.0 and Gerador.empurrar(Vector2(1230.0, 500.0), parede).x > 1230.0 - 0.1, "o corpo na altura da parede é empurrado para o lado de onde veio")
	expect(Gerador.empurrar(Vector2(1190.0, 100.0), parede) == Vector2(1190.0, 100.0) and Gerador.empurrar(Vector2(1190.0, 700.0), parede) == Vector2(1190.0, 700.0), "por cima e pela porta (abaixo da parede) passa")
	expect(Gerador.empurrar(Vector2(500.0, 300.0), parede) == Vector2(500.0, 300.0), "longe da parede nada muda")
	# o mapa
	expect(int(Mapa.area("corredor_racks")["largura"]) == 3200, "sem janela o mapa fica com o corredor do JSON")
	Mapa.gerar = true
	Mapa.semente = 5
	expect(Mapa.area("corredor_racks").has("solidos") and int(Mapa.area("corredor_racks")["largura"]) == 6000, "com `gerar` o mapa devolve o labirinto")
	Mapa.gerar = false
	Mapa.esvaziar_cache()
	if falhas > 0:
		push_error("SUBSOLO_LABIRINTO falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_LABIRINTO ok")
	quit(0)


func _bfs(liga: Dictionary) -> Dictionary:
	var dist := {Vector2i(0, 2): 0}
	var fila: Array = [Vector2i(0, 2)]
	while not fila.is_empty():
		var a: Vector2i = fila.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var b: Vector2i = a + d
			if b.x >= 0 and b.x < 5 and b.y >= 0 and b.y < 3 and not dist.has(b) and liga.has(Gerador._chave(a, b)):
				dist[b] = int(dist[a]) + 1
				fila.append(b)
	return dist


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
