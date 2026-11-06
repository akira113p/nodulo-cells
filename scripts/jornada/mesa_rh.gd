extends CanvasLayer
## A Mesa do RH (tecla [G]): o lado do RH da "Promessa Jogável". Quatro abas: placar de cada promessa da vaga por área, coorte com risco e
## motivo por extenso (visão agregada por padrão; o perfil individual fica atrás do aviso de dado sensível), gatilhos que empurram mensagem
## para o celular e o pacote da empresa (Brasil/Portugal e "Publicar atualização"). Embaixo, sempre, a linha "Você (real)".
## A coorte de 24 estagiários é SIMULADA (data/demo_coorte.json) e o cabeçalho diz isso o tempo todo; só a linha "Você (real)" vem do jogo.
## O risco é regra aberta (Kpis.motivos_risco), não previsão. As funções estáticas abaixo são puras e os testes usam.

const Assets := preload("res://scripts/world/dc_assets.gd")
const Pacote := preload("res://scripts/jornada/pacote.gd")
const Kpis := preload("res://scripts/regulatorias/kpis.gd")
const Celular := preload("res://scripts/jornada/celular_hud.gd")

const COORTE := "res://data/demo_coorte.json"
const ROTULO := "DEMONSTRAÇÃO"
const OURO := Color(1.0, 0.82, 0.38)
const VERDE := Color(0.45, 0.9, 0.6)
const VERMELHO := Color(1.0, 0.45, 0.42)
const CIANO := Color(0.45, 0.92, 0.95)
const CINZA := Color(0.62, 0.65, 0.74)
const ABAS := ["Placar da promessa", "Coorte e risco", "Gatilhos", "Pacote da empresa"]
const PAINEL := Rect2(50.0, 14.0, 1180.0, 692.0)

var sistema: Node = null
var jornada: RefCounted = null
var aberta := false
var aba := 0
var area_sel := ""        # "" = todas as áreas
var modo := "agregado"    # coorte: agregado | aviso | lista
var sel := 0
var topo := 0
var aviso := ""
var coorte: Array = []
var avaliacao: Array = []
var quadros := 0
var ui: Control
var _zonas: Array = []
var _trava := false


# ------------------------------------------------------------------ funções puras (os testes usam)

static func carregar_coorte() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(COORTE))
	return d if typeof(d) == TYPE_DICTIONARY else {}


static func areas(coorte_: Array) -> Array:
	var l: Array = []
	for e in coorte_:
		if not (String(e["area"]) in l):
			l.append(String(e["area"]))
	return l


## Por promessa: quantos estagiários da área (ou de todas, com area_ vazia) têm cada resposta, e o percentual de "acontece".
static func agregar(coorte_: Array, area_ := "") -> Dictionary:
	var r := {}
	for p in Pacote.promessas():
		r[String(p["id"])] = {"acontece": 0, "nao_acontece": 0, "ninguem_falou": 0, "total": 0, "pct": 0.0}
	for e in coorte_:
		if area_ != "" and String(e["area"]) != area_:
			continue
		for pid in r:
			var v := String((e["promessas"] as Dictionary).get(pid, ""))
			if v in Kpis.CHECAGENS:
				r[pid][v] += 1
				r[pid]["total"] += 1
	for pid in r:
		var t: int = r[pid]["total"]
		r[pid]["pct"] = float(r[pid]["acontece"]) / float(t) if t > 0 else 0.0
	return r


static func sinais_de(e: Dictionary) -> Dictionary:
	return {"promessas": e["promessas"], "donos": Pacote.donos(), "textos": Pacote.textos(), "pulso_min": int(e.get("pulso_min", 0)),
		"nts": float(e.get("nts", 0.0)), "ofensiva_quebrou": false, "dia": int(e.get("dia", 0)), "conclusao": float(e.get("conclusao", 0.0))}


## Cada estagiário com o risco e os motivos: [{e, pontos, nivel, motivos}], do mais arriscado para o menos (depois pelo número).
static func avaliar(coorte_: Array) -> Array:
	var l: Array = []
	for e in coorte_:
		var r := Kpis.motivos_risco(sinais_de(e))
		l.append({"e": e, "pontos": int(r["pontos"]), "nivel": int(r["nivel"]), "motivos": r["motivos"]})
	l.sort_custom(func(a, b): return int(a["pontos"]) > int(b["pontos"]) or (int(a["pontos"]) == int(b["pontos"]) and String(a["e"]["id"]) < String(b["e"]["id"])))
	return l


static func contagem_risco(av: Array) -> Array:
	var c := [0, 0, 0]
	for a in av:
		c[int(a["nivel"])] += 1
	return c


## Os motivos que mais aparecem na coorte: [[texto, quantos]], do mais frequente para o menos.
static func motivos_frequentes(av: Array, n := 5) -> Array:
	var cont := {}
	for a in av:
		for m in a["motivos"]:
			if String(m).begins_with("Nenhum sinal"):
				continue
			var k := String(m)
			var corte := k.find(" (")
			if corte > 0 and (k.begins_with("Promessa") or k.begins_with("Pesquisa")):
				k = k.substr(0, corte)
			cont[k] = int(cont.get(k, 0)) + 1
	var l: Array = []
	for k in cont:
		l.append([k, cont[k]])
	l.sort_custom(func(a, b): return int(a[1]) > int(b[1]) or (int(a[1]) == int(b[1]) and String(a[0]) < String(b[0])))
	return l.slice(0, n)


static func nome_estagiario(e: Dictionary) -> String:
	return "Estagiário %s · %s · dia %d" % [String(e["id"]), String(e["area"]), int(e["dia"])]


## Quantos da coorte (simulada) acionariam este gatilho.
static func quantos_acionam(coorte_: Array, g: Dictionary) -> int:
	var n := 0
	for e in coorte_:
		if String((e["promessas"] as Dictionary).get(String(g["promessa"]), "")) == String(g["quando"]):
			n += 1
	return n


# ------------------------------------------------------------------ ciclo

func _init() -> void:
	layer = 77
	name = "MesaRh"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.draw.connect(_desenhar)
	add_child(ui)
	visible = false


func alternar() -> void:
	if aberta:
		fechar()
	elif Celular.pode_abrir(sistema):
		abrir()


func abrir() -> bool:
	if aberta:
		return false
	var d := carregar_coorte()
	coorte = d.get("coorte", [])
	avaliacao = avaliar(coorte)
	aberta = true
	visible = true
	aba = 0
	area_sel = ""
	modo = "agregado"
	sel = 0
	topo = 0
	aviso = ""
	_travar(true)
	return true


func fechar() -> void:
	if not aberta:
		return
	aberta = false
	visible = false
	_travar(false)


func _travar(sim: bool) -> void:
	if sim == _trava:
		return
	_trava = sim
	if sistema != null and sistema.regulatorias != null:
		sistema.regulatorias.ativa = sim


func _process(_d: float) -> void:
	if aberta:
		ui.queue_redraw()


func ir_para_aba(i: int) -> void:
	aba = posmod(i, ABAS.size())
	sel = 0
	topo = 0
	modo = "agregado"


func _cfg() -> Dictionary:
	return sistema.game.config if sistema != null and sistema.game != null else {}


func _feitas() -> Dictionary:
	return sistema.game.completed_missions if sistema != null and sistema.game != null else {}


## O que cada aba tem de selecionável (linhas ou botões).
func _qtd() -> int:
	match aba:
		1:
			return avaliacao.size() if modo == "lista" else 1
		2:
			return Pacote.gatilhos().size()
		3:
			return 3
	return 1


func acionar(acao: String, arg: Variant = null) -> void:
	match acao:
		"aba":
			ir_para_aba(int(arg))
		"area":
			area_sel = String(arg)
		"ver_lista":
			modo = "aviso"
		"continuar":
			modo = "lista"
			sel = 0
			topo = 0
		"voltar":
			modo = "agregado"
		"linha":
			sel = int(arg)
		"enviar":
			enviar(int(arg))
		"pacote":
			trocar_pacote(String(arg))
		"publicar":
			publicar()


func enviar(i: int) -> bool:
	var gs := Pacote.gatilhos()
	if jornada == null or i < 0 or i >= gs.size():
		return false
	var ok: bool = jornada.enviar_gatilho(gs[i])
	aviso = "Mensagem enviada para o celular do estagiário." if ok else "Esta mensagem já foi enviada."
	return ok


func trocar_pacote(id: String) -> bool:
	if jornada == null or id == Pacote.ativo_id:
		return false
	var ok: bool = jornada.trocar_pacote(id)
	if ok:
		if sistema != null:
			sistema.pacote_trocou()
		aviso = "Pacote %s ativo: o treinamento de dados agora é %s." % [Pacote.nome(), Pacote.lei()]
	return ok


func publicar() -> Dictionary:
	if jornada == null:
		return {}
	var r: Dictionary = jornada.publicar_atualizacao()
	if r.is_empty():
		aviso = "Não há atualização pendente neste pacote."
	else:
		aviso = "Versão %s publicada: só o item alterado voltou ao estagiário e o aviso foi para o celular." % String(r["versao"])
	return r


func _input(event: InputEvent) -> void:
	if not aberta:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for z in _zonas:
			if (z["r"] as Rect2).has_point(event.position):
				acionar(String(z["acao"]), z["arg"])
				return
		if not PAINEL.has_point(event.position):
			fechar()
		return
	if event is InputEventMouseButton and event.pressed and aba == 1 and modo == "lista":
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			sel = maxi(sel - 1, 0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			sel = mini(sel + 1, avaliacao.size() - 1)
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if k == KEY_G:
		fechar()
	elif k == KEY_ESCAPE:
		if aba == 1 and modo != "agregado":
			modo = "agregado"
		else:
			fechar()
	elif k >= KEY_1 and k <= KEY_4:
		ir_para_aba(k - KEY_1)
	elif k == KEY_RIGHT:
		ir_para_aba(aba + 1)
	elif k == KEY_LEFT:
		ir_para_aba(aba - 1)
	elif k == KEY_TAB and aba == 0:
		var l := [""] + areas(coorte)
		area_sel = String(l[(l.find(area_sel) + 1) % l.size()])
	elif k == KEY_UP or k == KEY_W:
		sel = posmod(sel - 1, _qtd())
	elif k == KEY_DOWN or k == KEY_S:
		sel = posmod(sel + 1, _qtd())
	elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]:
		_confirmar()


func _confirmar() -> void:
	match aba:
		1:
			if modo == "agregado":
				acionar("ver_lista")
			elif modo == "aviso":
				acionar("continuar")
		2:
			enviar(sel)
		3:
			if sel == 0:
				trocar_pacote("nodulo_br")
			elif sel == 1:
				trocar_pacote("nodulo_pt")
			else:
				publicar()


# ------------------------------------------------------------------ desenho

func _z(r: Rect2, acao: String, arg: Variant = null) -> void:
	_zonas.append({"r": r, "acao": acao, "arg": arg})


func _txt(x: float, y: float, t: String, tam: int, cor: Color, larg := -1.0, alinh := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	ui.draw_string(Assets.font("dosis_18"), Vector2(x, y), t, alinh, larg, tam, cor)


func _par(x: float, y: float, t: String, larg: float, tam: int, cor: Color, linhas := -1) -> void:
	Celular.desenhar_texto(ui, Assets.font("dosis_18"), tam, Vector2(x, y), t, larg, cor, linhas)


func _botao(r: Rect2, t: String, tam: int, ativo: bool, destaque: bool, acao: String, arg: Variant = null) -> void:
	var cor := Color(0.12, 0.3, 0.32) if ativo else Color(0.14, 0.16, 0.24)
	ui.draw_rect(r, cor)
	ui.draw_rect(r, OURO if destaque else CIANO.darkened(0.55), false, 2.0 if destaque else 1.0)
	_txt(r.position.x, r.position.y + r.size.y * 0.5 + float(tam) * 0.35, t, tam, Color(1, 1, 1) if ativo else Color(0.82, 0.85, 0.92), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_z(r, acao, arg)


static func cor_risco(n: int) -> Color:
	return [VERDE, OURO, VERMELHO][clampi(n, 0, 2)]


func _desenhar() -> void:
	quadros += 1
	_zonas.clear()
	var s := Assets.font_size("dosis_18")
	var ft := Assets.font("adys_27")
	var st := Assets.font_size("adys_27")
	ui.draw_rect(Rect2(Vector2.ZERO, ui.size), Color(0.02, 0.02, 0.05, 0.86))
	ui.draw_rect(PAINEL, Color(0.07, 0.08, 0.14, 0.98))
	ui.draw_rect(PAINEL, CIANO.darkened(0.4), false, 2.0)
	var x := PAINEL.position.x + 30.0
	var w := PAINEL.size.x - 60.0
	# cabeçalho fixo: a coorte é simulada
	ui.draw_string(ft, Vector2(x, 62.0), "MESA DO RH · %s" % ROTULO, HORIZONTAL_ALIGNMENT_LEFT, -1, st, OURO)
	var tag := Rect2(x + w - 420.0, 34.0, 420.0, 34.0)
	ui.draw_rect(tag, Color(0.38, 0.2, 0.06))
	ui.draw_rect(tag, OURO, false, 2.0)
	_txt(tag.position.x, tag.position.y + 23.0, "Coorte de 24 estagiários SIMULADA, não é gente real", s - 2, Color(1, 0.92, 0.75), tag.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(x, 90.0, "Pacote: %s v%s  ·  lei de dados: %s  ·  área da vaga: %s  ·  [G] ou Esc fecha  ·  Tab/setas navegam, Enter confirma" % [Pacote.nome(), Pacote.versao_publicada(), Pacote.lei(), Pacote.area()], s - 4, CINZA)
	for i in ABAS.size():
		var r := Rect2(x + float(i) * 276.0, 102.0, 268.0, 34.0)
		_botao(r, "%d  %s" % [i + 1, ABAS[i]], s, i == aba, i == aba, "aba", i)
	match aba:
		0:
			_aba_placar(s, x, w)
		1:
			_aba_coorte(s, x, w)
		2:
			_aba_gatilhos(s, x, w)
		3:
			_aba_pacote(s, x, w)
	_rodape(s, x, w)


func _aba_placar(s: int, x: float, w: float) -> void:
	var y := 168.0
	_txt(x, y, "Em quantos estagiários a promessa da vaga acontece de verdade?", s + 1, Color(1, 1, 1))
	var chips := [""] + areas(coorte)
	var cx := x
	for a in chips:
		var rot: String = "Todas as áreas" if a == "" else String(a)
		var cw := 40.0 + float(rot.length()) * 8.5
		_botao(Rect2(cx, y + 14.0, cw, 28.0), rot, s - 2, a == area_sel, false, "area", a)
		cx += cw + 10.0
	var ag := agregar(coorte, area_sel)
	var real := _sinais_reais().get("promessas", {}) as Dictionary
	var ly := y + 96.0
	for p in Pacote.promessas():
		var pid := String(p["id"])
		var d: Dictionary = ag[pid]
		var tot := maxi(int(d["total"]), 1)
		_txt(x, ly, String(p["texto"]), s + 1, Color(1, 1, 1))
		_txt(x + 330.0, ly, "dono: %s" % String(p["dono"]), s - 3, OURO if String(p["dono"]) == "gestor" else CINZA)
		var br := Rect2(x + 440.0, ly - 18.0, 440.0, 26.0)
		ui.draw_rect(br, Color(0.14, 0.16, 0.22))
		var bx := br.position.x
		for par in [["acontece", VERDE], ["ninguem_falou", OURO], ["nao_acontece", VERMELHO]]:
			var bw := br.size.x * float(d[par[0]]) / float(tot)
			ui.draw_rect(Rect2(bx, br.position.y, bw, br.size.y), par[1])
			bx += bw
		_txt(x + 900.0, ly + 2.0, "%d%%" % int(round(float(d["pct"]) * 100.0)), s + 8, VERDE if float(d["pct"]) >= 0.7 else (OURO if float(d["pct"]) >= 0.5 else VERMELHO))
		_txt(x + 975.0, ly, "%d de %d acontecem" % [int(d["acontece"]), int(d["total"])], s - 4, CINZA)
		if real.has(pid):
			var v := String(real[pid])
			_txt(x, ly + 20.0, "Você (real): %s" % String(Pacote.NOMES_QUANDO.get(v, "Acontece")), s - 4, VERDE if v == "acontece" else VERMELHO)
		ly += 66.0
	var ay := ly - 10.0
	var lx := x + 440.0
	for par in [["acontece", VERDE], ["ninguém me falou", OURO], ["não acontece", VERMELHO]]:
		ui.draw_rect(Rect2(lx, ay - 12.0, 14.0, 14.0), par[1])
		_txt(lx + 20.0, ay, String(par[0]), s - 3, CINZA)
		lx += 36.0 + float(String(par[0]).length()) * 8.0 + 20.0


func _aba_coorte(s: int, x: float, w: float) -> void:
	var y := 168.0
	if modo == "aviso":
		var r := Rect2(x + 120.0, y + 30.0, w - 240.0, 250.0)
		ui.draw_rect(r, Color(0.22, 0.1, 0.1))
		ui.draw_rect(r, VERMELHO, false, 2.0)
		_txt(r.position.x + 24.0, r.position.y + 42.0, "Dado sensível: %s" % Pacote.lei(), s + 6, VERMELHO)
		_par(r.position.x + 24.0, r.position.y + 82.0, "O perfil individual de risco de saída é dado pessoal sensível. Use só para apoiar a pessoa, com acesso restrito e finalidade clara, nunca para punir. Por padrão a Mesa mostra só o agregado por promessa. Os 24 nomes aqui são simulados.", r.size.x - 48.0, s, Color(1, 1, 1), 6)
		_botao(Rect2(r.position.x + 24.0, r.end.y - 60.0, 260.0, 38.0), "Continuar (Enter)", s, true, true, "continuar")
		_botao(Rect2(r.position.x + 304.0, r.end.y - 60.0, 260.0, 38.0), "Voltar ao agregado (Esc)", s, false, false, "voltar")
		return
	if modo == "lista":
		_lista_individual(s, x, w, y)
		return
	_txt(x, y, "Visão agregada por promessa: ninguém é identificado", s + 1, Color(1, 1, 1))
	var cnt := contagem_risco(avaliacao)
	_txt(x, y + 40.0, "Risco de saída antes do dia 90 (regra aberta, não é previsão)", s - 1, CINZA)
	var nomes := ["baixo", "médio", "alto"]
	for i in 3:
		var by := y + 66.0 + float(i) * 40.0
		_txt(x, by + 18.0, "%s" % String(nomes[i]), s, cor_risco(i))
		var bw := 380.0 * float(cnt[i]) / float(maxi(coorte.size(), 1))
		ui.draw_rect(Rect2(x + 80.0, by, bw, 24.0), cor_risco(i))
		_txt(x + 90.0 + bw, by + 18.0, "%d de %d" % [cnt[i], coorte.size()], s - 2, Color(1, 1, 1))
	var mx := x + 600.0
	_txt(mx, y + 40.0, "Motivos que mais aparecem", s - 1, CINZA)
	var my := y + 72.0
	for m in motivos_frequentes(avaliacao, 5):
		_par(mx, my, "%d  ·  %s" % [int(m[1]), String(m[0])], w - 600.0, s - 2, Color(1, 1, 1), 2)
		my += 46.0
	_botao(Rect2(x, y + 232.0, 470.0, 40.0), "Ver lista individual (dado sensível: %s)" % Pacote.lei(), s - 1, sel == 0, true, "ver_lista")
	_par(x, y + 336.0, "Regra do risco: promessa que não acontece vale 1 ponto, e 2 quando o dono é o gestor (pouca liderança por perto). Pulso 2 ou menos vale 2, utilidade abaixo de 3 vale 1, e conclusão abaixo de 40% depois do dia 15 vale 1. De 2 a 4 pontos é médio, 5 ou mais é alto.", w, s - 2, CINZA, 4)


func _lista_individual(s: int, x: float, w: float, y: float) -> void:
	_txt(x, y, "Lista individual simulada (dado sensível: %s)" % Pacote.lei(), s + 1, VERMELHO)
	_botao(Rect2(x + w - 250.0, y - 22.0, 250.0, 30.0), "Voltar ao agregado (Esc)", s - 2, false, false, "voltar")
	var linhas := 8
	if sel < topo:
		topo = sel
	if sel >= topo + linhas:
		topo = sel - linhas + 1
	for i in linhas:
		var idx := topo + i
		if idx >= avaliacao.size():
			break
		var a: Dictionary = avaliacao[idx]
		var r := Rect2(x, y + 20.0 + float(i) * 34.0, w, 30.0)
		ui.draw_rect(r, Color(0.14, 0.2, 0.28) if idx == sel else Color(0.1, 0.11, 0.18))
		_z(r, "linha", idx)
		ui.draw_rect(Rect2(r.position, Vector2(6.0, r.size.y)), cor_risco(int(a["nivel"])))
		_txt(r.position.x + 16.0, r.position.y + 21.0, nome_estagiario(a["e"]), s - 1, Color(1, 1, 1))
		_txt(r.position.x + 400.0, r.position.y + 21.0, "risco %s" % Kpis.nome_risco(int(a["nivel"])), s - 1, cor_risco(int(a["nivel"])))
		_txt(r.position.x + 520.0, r.position.y + 21.0, "%d pts" % int(a["pontos"]), s - 3, CINZA)
		var curto := String(a["motivos"][0])
		if curto.find(" (") > 0:
			curto = curto.substr(0, curto.find(" ("))
		_txt(r.position.x + 590.0, r.position.y + 21.0, curto, s - 3, CINZA, r.size.x - 600.0)
	var det: Dictionary = avaliacao[sel]
	var py := y + 20.0 + float(linhas) * 34.0 + 14.0
	_txt(x, py, "Por que: %s" % nome_estagiario(det["e"]), s - 1, OURO)
	var ms := ""
	for m in det["motivos"]:
		ms += "- %s\n" % String(m)
	_par(x, py + 24.0, ms.strip_edges(), w, s - 2, Color(1, 1, 1), 3)


func _aba_gatilhos(s: int, x: float, w: float) -> void:
	var y := 168.0
	_txt(x, y, "Gatilhos do pacote: quando a checagem de realidade aponta que a promessa quebrou", s + 1, Color(1, 1, 1))
	var gs := Pacote.gatilhos()
	for i in gs.size():
		var g: Dictionary = gs[i]
		var r := Rect2(x, y + 14.0 + float(i) * 62.0, w, 56.0)
		ui.draw_rect(r, Color(0.14, 0.2, 0.28) if i == sel else Color(0.1, 0.11, 0.18))
		_z(r, "linha", i)
		var txt := String(Pacote.promessa(String(g["promessa"])).get("texto", ""))
		var para := String(g["para"])
		var real: bool = jornada != null and jornada.disparou(g)
		_txt(r.position.x + 12.0, r.position.y + 20.0, "%s  ·  %s  ·  para o %s" % [txt, String(Pacote.NOMES_QUANDO[String(g["quando"])]), "gestor" if para == "gestor" else "estagiário"], s - 1, Color(1, 1, 1))
		_par(r.position.x + 12.0, r.position.y + 42.0, "\"%s\"" % String(g["mensagem"]), 680.0, s - 4, CINZA, 1)
		_txt(r.position.x + 700.0, r.position.y + 20.0, "coorte simulada: %d" % quantos_acionam(coorte, g), s - 3, CINZA)
		_txt(r.position.x + 700.0, r.position.y + 42.0, "você (real): %s" % ("disparado" if real else "não"), s - 3, VERMELHO if real else CINZA)
		var enviado: bool = jornada != null and jornada.foi_enviado(g)
		_botao(Rect2(r.end.x - 230.0, r.position.y + 10.0, 218.0, 36.0), "Enviado" if enviado else ("Enviar ao gestor" if para == "gestor" else "Enviar ao estagiário"), s - 1, enviado, not enviado and i == sel, "enviar", i)
	var ry := y + 14.0 + float(gs.size()) * 62.0 + 16.0
	_txt(x, ry, "Respostas do estagiário (real) voltando para a Mesa", s, CIANO)
	var resp: Array = jornada.respostas if jornada != null else []
	if resp.is_empty():
		_txt(x, ry + 26.0, "Nenhuma resposta ainda.", s - 2, CINZA)
	for k in mini(resp.size(), 3):
		var r2: Dictionary = resp[resp.size() - 1 - k]
		var pr := String(Pacote.promessa(String(r2["promessa"])).get("texto", "mensagem geral"))
		_txt(x, ry + 26.0 + float(k) * 22.0, "dia %d  ·  %s  ·  respondeu \"%s\"" % [int(r2["dia"]), pr, String(r2["resposta"])], s - 2, Color(1, 1, 1), w)


func _aba_pacote(s: int, x: float, w: float) -> void:
	var y := 168.0
	var d := Pacote.ativo()
	var emp: Dictionary = d.get("empresa", {})
	_txt(x, y, "Pacote da empresa: o que muda no jogo sem programar", s + 1, Color(1, 1, 1))
	var linhas := [["Empresa", String(emp.get("nome", ""))], ["País e idioma", "%s (%s)" % [String(emp.get("pais", "")), String(emp.get("idioma", ""))]],
		["Lei de dados", Pacote.lei()], ["Canal de ética", String(d.get("regulacao", {}).get("canal_etica", ""))],
		["Área da vaga", Pacote.area()], ["Vigência", String(emp.get("vigencia", ""))], ["Versão publicada", Pacote.versao_publicada()]]
	var ly := y + 40.0
	for l in linhas:
		_txt(x, ly, String(l[0]), s - 1, CINZA)
		_par(x + 170.0, ly, String(l[1]), 560.0, s - 1, Color(1, 1, 1), 2)
		ly += 30.0 if String(l[0]) != "Canal de ética" else 48.0
	var tr: Dictionary = titulo_dados()
	_txt(x, ly + 10.0, "Treinamento de dados no jogo agora", s - 1, CINZA)
	_txt(x, ly + 40.0, String(tr.get("titulo", "")), s + 4, OURO)
	var rev: Dictionary = jornada.revisar if jornada != null else {}
	if rev.is_empty():
		_txt(x, ly + 76.0, "Nenhum item devolvido para revisão.", s - 2, CINZA)
	else:
		_txt(x, ly + 76.0, "Devolvido ao estagiário para revisar: %s" % ", ".join(rev.keys()), s - 2, VERMELHO, 740.0)
	# botões
	var bx := x + 780.0
	_txt(bx, y + 40.0, "Escolha o pacote", s - 1, CINZA)
	_botao(Rect2(bx, y + 54.0, 340.0, 44.0), "Brasil  (LGPD)", s + 2, Pacote.ativo_id == "nodulo_br", sel == 0, "pacote", "nodulo_br")
	_botao(Rect2(bx, y + 106.0, 340.0, 44.0), "Portugal  (RGPD)", s + 2, Pacote.ativo_id == "nodulo_pt", sel == 1, "pacote", "nodulo_pt")
	var m := Pacote.mudanca_pendente()
	_txt(bx, y + 188.0, "Atualização", s - 1, CINZA)
	if m.is_empty():
		_botao(Rect2(bx, y + 202.0, 340.0, 44.0), "Sem atualização pendente", s, false, sel == 2, "publicar")
	else:
		_botao(Rect2(bx, y + 202.0, 340.0, 44.0), "Publicar atualização v%s" % String(m["versao"]), s + 1, true, true, "publicar")
		_par(bx, y + 270.0, "Motivo: %s. Volta ao estagiário só: %s." % [String(m["motivo"]), ", ".join(m["itens"])], 340.0, s - 3, CINZA, 5)


## O treinamento de dados com o override do pacote ativo (o mesmo que o jogo abre).
func titulo_dados() -> Dictionary:
	var base := Pacote.aplicar_override(JSON.parse_string(FileAccess.get_file_as_string("res://data/regulatorias.json")))
	return (base.get("treinamentos", {}) as Dictionary).get("reg_lgpd", {})


func _sinais_reais() -> Dictionary:
	if jornada == null:
		return {}
	return jornada.sinais_reais(_cfg(), _feitas())


func _rodape(s: int, x: float, w: float) -> void:
	var r := Rect2(x, 604.0, w, 84.0)
	ui.draw_rect(r, Color(0.1, 0.14, 0.12))
	ui.draw_rect(r, VERDE.darkened(0.3), false, 2.0)
	if aviso != "":
		_txt(x + 14.0, 596.0, aviso, s - 2, OURO, w - 20.0)
	var si := _sinais_reais()
	if si.is_empty():
		_txt(x + 14.0, 640.0, "VOCÊ (REAL): sem dados", s, VERDE)
		return
	var rr := Kpis.motivos_risco(si)
	var k: RefCounted = sistema.kpis if sistema != null else null
	var extra := ""
	if k != null:
		var rh: Dictionary = k.para_rh()
		extra = "  ·  chamados resolvidos %d de 5  ·  medalha %s" % [int(rh["resolvidos"]), String(rh["medalha_resolucao"]) if String(rh["medalha_resolucao"]) != "" else "nenhuma"]
	_txt(x + 14.0, 628.0, "VOCÊ (REAL)  ·  dia %d  ·  risco %s (%d pontos)%s" % [maxi(int(si["dia"]), 1), Kpis.nome_risco(int(rr["nivel"])), int(rr["pontos"]), extra], s, VERDE, w - 28.0)
	var ms: Array = rr["motivos"]
	_txt(x + 14.0, 654.0, "Motivo: %s%s" % [String(ms[0]), ("  (e mais %d)" % (ms.size() - 1)) if ms.size() > 1 else ""], s - 2, Color(1, 1, 1), w - 28.0)
	_txt(x + 14.0, 678.0, "Só esta linha vem do jogo de verdade; a coorte acima é demonstração.", s - 4, CINZA, w - 28.0)
