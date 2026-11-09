extends SceneTree

# Os apps que caem do palco "janelas" (scripts/ssf2/ssf2_apps_caindo.gd): determinismo pela semente, nascem só depois do
# intervalo inicial, avisam `aviso` passos antes de cair, param na primeira superfície, acertam só o estagiário (e o
# escudo bloqueia), contam em acertos[0]["app_caindo"], respeitam max_simultaneos e o intervalo acelera até o mínimo.

const Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const Partida := preload("res://scripts/ssf2/ssf2_partida.gd")
const Apps := preload("res://scripts/ssf2/ssf2_apps_caindo.gd")

const PARAMS := {"tipo": "apps_caindo", "intervalo_inicial": 150, "intervalo_minimo": 55, "acelera_a_cada": 300, "aviso": 30,
	"gravidade": 0.55, "vel_max": 14.0, "dano": 7.0, "no_chao": 25, "max_simultaneos": 3}

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for secao in ["_determinismo", "_nasce_depois_do_intervalo", "_aviso_exato", "_para_na_superficie", "_acerta_so_o_estagiario",
			"_escudo_bloqueia", "_max_simultaneos", "_intervalo_acelera"]:
		if call(secao) != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	if falhas > 0:
		push_error("SSF2_APPS_CAINDO falhou: %d" % falhas)
		quit(1)
		return
	print("SSF2_APPS_CAINDO ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)


## Partida no palco janelas já na fase "luta", com os apps ligados e os dois lutadores assentados no chão.
func _partida(params: Dictionary, semente: int) -> Array:
	var p = Partida.new(Dados.palco_por_nome("janelas"), ["estagiario", "meta_knight"], 2)
	var a = Apps.new(params, p.palco, semente)
	p.perigos = a
	p.fase = "luta"
	for i in 90:
		p.passo([])
	return [p, a]


func _sem_nascer() -> Dictionary:
	var d := PARAMS.duplicate()
	d["intervalo_inicial"] = 999999
	return d


func _rastro(semente: int) -> String:
	var a = Apps.new(PARAMS, Dados.palco_por_nome("janelas"), semente)
	var p = Partida.new(Dados.palco_por_nome("janelas"), ["estagiario", "meta_knight"], 2)
	var rastro := ""
	for i in 900:
		a.passo(p)
		for app in a.apps:
			rastro += "%d:%s:%.2f:%.2f:%s;" % [app["id"], app["icone"], app["pos"].x, app["pos"].y, app["estado"]]
	return rastro


func _determinismo() -> bool:
	var um := _rastro(7)
	expect(um != "" and um == _rastro(7), "mesma semente, mesma sequência")
	expect(um != _rastro(8), "outra semente, outra sequência")
	return true


func _nasce_depois_do_intervalo() -> bool:
	var a = Apps.new(PARAMS, Dados.palco_por_nome("janelas"), 1)
	var p = Partida.new(Dados.palco_por_nome("janelas"), ["estagiario", "meta_knight"], 2)
	for i in 149:
		a.passo(p)
	expect(a.apps.is_empty(), "nenhum app antes de intervalo_inicial")
	var ev: Array = a.passo(p)
	expect(a.apps.size() == 1, "o primeiro app nasce no passo 150 (%d)" % a.apps.size())
	expect(ev.size() == 1 and String(ev[0]["t"]) == "app_aviso", "nascer solta app_aviso (%s)" % str(ev))
	var app: Dictionary = a.apps[0]
	expect(app["pos"].y < a.palco.limite_camera.position.y, "nasce acima da câmera (%f)" % app["pos"].y)
	expect(app["pos"].x >= 80.0 and app["pos"].x <= 1000.0, "x dentro do palco (%f)" % app["pos"].x)
	expect(Apps.ICONES.has(String(app["icone"])), "ícone da lista (%s)" % String(app["icone"]))
	return true


func _aviso_exato() -> bool:
	var a = Apps.new(PARAMS, Dados.palco_por_nome("janelas"), 3)
	var p = Partida.new(Dados.palco_por_nome("janelas"), ["estagiario", "meta_knight"], 2)
	for i in 150:
		a.passo(p)
	var y0: float = a.apps[0]["pos"].y
	var em_aviso := 0
	while String(a.apps[0]["estado"]) == "aviso" and em_aviso < 100:
		em_aviso += 1
		expect(a.apps[0]["pos"].y == y0, "parado no alto durante o aviso")
		a.passo(p)
	expect(em_aviso == 30, "fica %d passos em aviso (esperado 30)" % em_aviso)
	expect(String(a.apps[0]["estado"]) == "caindo", "depois do aviso cai")
	return true


func _para_na_superficie() -> bool:
	for caso in [[500.0, 300.0, "janela do meio"], [950.0, 560.0, "barra de tarefas"]]:
		var r := _partida(_sem_nascer(), 1)
		var p = r[0]
		var a = r[1]
		a.apps.append({"id": 99, "icone": "pasta", "pos": Vector2(caso[0], 100.0), "vel": 0.0, "estado": "caindo", "t": 0})
		var n := 0
		while String(a.apps[0]["estado"]) == "caindo" and n < 300:
			p.passo([])
			n += 1
		expect(String(a.apps[0]["estado"]) == "no_chao", "%s: o app para" % caso[2])
		expect(is_equal_approx(a.apps[0]["pos"].y, caso[1]), "%s: em cima da superfície (%f)" % [caso[2], a.apps[0]["pos"].y])
		var quebrou := false
		for i in 40:
			p.passo([])
			for ev in p.eventos:
				if String(ev["t"]) == "app_quebra":
					quebrou = true
		expect(quebrou and a.apps.is_empty(), "%s: some depois de no_chao passos, com app_quebra" % caso[2])
	return true


func _acerta_so_o_estagiario() -> bool:
	var r := _partida(_sem_nascer(), 1)
	var p = r[0]
	var a = r[1]
	var l0 = p.lutadores[0]
	var l1 = p.lutadores[1]
	var dano1: float = l1.dano
	# em cima do chefe: não acerta ninguém (o app passa por ele)
	a.apps.append({"id": 50, "icone": "email", "pos": Vector2(l1.pos.x, l1.pos.y - 120.0), "vel": 0.0, "estado": "caindo", "t": 0})
	for i in 60:
		p.passo([])
	expect(l1.dano == dano1 and (p.acertos[1] as Dictionary).is_empty(), "o chefe não é acertado")
	expect((p.acertos[0] as Dictionary).is_empty(), "nenhum acerto no estagiário ainda")
	var dano0: float = l0.dano
	a.apps.append({"id": 51, "icone": "email", "pos": Vector2(l0.pos.x, l0.pos.y - 120.0), "vel": 0.0, "estado": "caindo", "t": 0})
	var visto := false
	var quebra := false
	for i in 60:
		p.passo([])
		for ev in p.eventos:
			if String(ev["t"]) == "acerto" and String(ev["golpe"]) == "app_caindo":
				visto = true
				expect(int(ev["vitima"]) == 0, "o acerto é no estagiário")
			if String(ev["t"]) == "app_quebra":
				quebra = true
	expect(visto, "evento acerto com golpe app_caindo")
	expect(quebra and a.apps.is_empty(), "o app que acerta quebra")
	expect(int((p.acertos[0] as Dictionary).get("app_caindo", 0)) == 1, "acertos[0][app_caindo] = 1 (%s)" % str(p.acertos[0]))
	expect(l0.dano > dano0, "o dano entra (%f → %f)" % [dano0, l0.dano])
	return true


func _escudo_bloqueia() -> bool:
	var r := _partida(_sem_nascer(), 1)
	var p = r[0]
	var a = r[1]
	var l0 = p.lutadores[0]
	var e := Dados.entrada_vazia()
	e["escudo"] = true
	e["escudo_p"] = true
	for i in 12:
		p.passo([e, Dados.entrada_vazia()])
		e["escudo_p"] = false
	expect(l0.no_escudo(), "o estagiário está de escudo (estado %s)" % str(l0.cs))
	var dano0: float = l0.dano
	a.apps.append({"id": 52, "icone": "lixeira", "pos": Vector2(l0.pos.x, l0.pos.y - 100.0), "vel": 0.0, "estado": "caindo", "t": 0})
	var quebra := false
	for i in 40:
		p.passo([e, Dados.entrada_vazia()])
		for ev in p.eventos:
			if String(ev["t"]) == "app_quebra":
				quebra = true
	expect(l0.dano == dano0, "o escudo bloqueia o dano")
	expect((p.acertos[0] as Dictionary).is_empty(), "não conta acerto")
	expect(quebra, "o app quebra no escudo")
	return true


func _max_simultaneos() -> bool:
	var params := PARAMS.duplicate()
	params["intervalo_inicial"] = 1
	params["intervalo_minimo"] = 1
	params["aviso"] = 100000
	var a = Apps.new(params, Dados.palco_por_nome("janelas"), 5)
	var p = Partida.new(Dados.palco_por_nome("janelas"), ["estagiario", "meta_knight"], 2)
	var maior := 0
	for i in 200:
		a.passo(p)
		maior = maxi(maior, a.apps.size())
	expect(maior == 3, "no máximo max_simultaneos (3) ao mesmo tempo (%d)" % maior)
	return true


func _intervalo_acelera() -> bool:
	var a = Apps.new(PARAMS, Dados.palco_por_nome("janelas"), 1)
	expect(a.intervalo() == 150, "começa em 150 (%d)" % a.intervalo())
	a._t = 300
	expect(a.intervalo() == 140, "cai 10 a cada 300 passos (%d)" % a.intervalo())
	a._t = 600
	expect(a.intervalo() == 130, "130 aos 600 (%d)" % a.intervalo())
	a._t = 1000000
	expect(a.intervalo() == 55, "para no mínimo (%d)" % a.intervalo())
	return true
