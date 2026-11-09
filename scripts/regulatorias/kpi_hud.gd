extends CanvasLayer
## O painel da jornada de 90 dias: uma pílula no canto com o dia, os treinamentos regulatórios feitos e a ofensiva; [H] abre o painel
## com os quatro indicadores (conclusão, nota de utilidade, rampagem, risco de evasão), as medalhas e o próximo ponto de contato.

const Assets := preload("res://scripts/world/dc_assets.gd")
const Kpis := preload("res://scripts/regulatorias/kpis.gd")
const Chaves := preload("res://scripts/regulatorias/chaves.gd")

const OURO := Color(1.0, 0.82, 0.38)
const CIANO := Color(0.45, 0.92, 0.95)
const VERDE := Color(0.45, 0.9, 0.6)
const VERMELHO := Color(1.0, 0.45, 0.42)

var sistema: Node
var aberto := false
var ui: Control


func _init() -> void:
	layer = 18
	name = "PainelJornada"


func _ready() -> void:
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.draw.connect(_desenhar)
	add_child(ui)


func _oculto() -> bool:
	if sistema == null or sistema.game == null:
		return true
	var e: Dictionary = sistema.estado()
	return bool(e["abertura"]) or bool(e["final"]) or bool(e["cena"]) or bool(e["luta"]) or bool(e["notebook"]) or String(e["desafio"]) != "fora" \
		or (sistema.regulatorias != null and sistema.regulatorias.ativa)


## Pílula, dica e selo saem de cena enquanto há diálogo, quiz, aviso do jogo (toast) ou a Central de Chamados, para não cobrir nada.
func _ocupado() -> bool:
	var g: Node = sistema.game
	return bool(g.dialogue_active) or bool(g.quiz_active) or float(g.toast_timer) > 0.0 or (sistema.conflito != null and sistema.conflito.ativa)


func _process(_d: float) -> void:
	var oculto := _oculto()
	if oculto and aberto:
		aberto = false
	visible = not oculto
	if visible:
		ui.queue_redraw()


func alternar() -> void:
	if not _oculto():
		aberto = not aberto


func _desenhar() -> void:
	var k: RefCounted = sistema.kpis
	var cfg: Dictionary = sistema.game.config
	var feitas: Dictionary = sistema.game.completed_missions
	if not aberto and _ocupado():
		return
	var f := Assets.font("dosis_18")
	var s := Assets.font_size("dosis_18")
	var vp := ui.size
	var dia: int = maxi(k.dia_virtual(cfg, feitas), 1)
	var total_reg: int = k.total_regulatorias(cfg)
	var reg: int = k.treinos.size()
	var ch: Dictionary = Chaves.estado(k, cfg, feitas)
	var pill: String = "DIA %d DE 90    REG %d DE %d    CHAVES %d DE 3    OFENSIVA %d" % [dia, reg, total_reg, Chaves.total(ch), k.streak]
	var w := f.get_string_size(pill, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + 28.0
	var r := Rect2(vp.x - w - 16.0, vp.y - 44.0, w, 30.0)
	ui.draw_rect(r, Color(0.05, 0.06, 0.12, 0.82))
	ui.draw_rect(r, CIANO.darkened(0.4), false, 1.5)
	ui.draw_rect(Rect2(r.position + Vector2(0, 26), Vector2(r.size.x * float(dia) / Kpis.DIAS_TOTAL, 4)), OURO)
	ui.draw_string(f, r.position + Vector2(14, 20), pill, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(1, 1, 1))
	if not aberto:
		var j: RefCounted = sistema.jornada
		var n: int = j.nao_lidas() if j != null else 0
		var dica := "[H] jornada   [M] celular   [G] Mesa do RH"
		var dw := f.get_string_size(dica, HORIZONTAL_ALIGNMENT_LEFT, -1, s - 3).x
		ui.draw_string(f, Vector2(r.end.x - dw, r.position.y - 6.0), dica, HORIZONTAL_ALIGNMENT_LEFT, -1, s - 3, Color(0.7, 0.72, 0.8, 0.7))
		if n > 0:  # selo de mensagem não lida do RH
			var c := Vector2(r.position.x - 14.0, r.position.y + 15.0)
			ui.draw_circle(c, 13.0, VERMELHO)
			ui.draw_string(f, c + Vector2(-6.0, 6.0), str(n), HORIZONTAL_ALIGNMENT_CENTER, 12.0, s - 1, Color(1, 1, 1))
			ui.draw_string(f, c + Vector2(-124.0, 6.0), "RH: %d nova%s [M]" % [n, "" if n == 1 else "s"], HORIZONTAL_ALIGNMENT_RIGHT, 104.0, s - 2, OURO)
		return
	var p := Rect2(vp.x - 470.0, vp.y - 520.0, 454.0, 462.0)
	ui.draw_rect(p, Color(0.05, 0.06, 0.12, 0.94))
	ui.draw_rect(p, CIANO.darkened(0.4), false, 2.0)
	var x := p.position.x + 20.0
	var y := p.position.y + 34.0
	ui.draw_string(f, Vector2(x, y), "SUA JORNADA NO NÓDULO-VERSO", HORIZONTAL_ALIGNMENT_LEFT, -1, s + 2, OURO)
	y += 34.0
	_indicador(f, s, x, y, "Conclusão regulatória", "%d%%" % int(round(k.conclusao(total_reg) * 100.0)), "meta 100% (auditoria)", k.conclusao(total_reg) >= 1.0)
	y += 52.0
	var nts: float = k.nts_medio()
	_indicador(f, s, x, y, "Utilidade do treinamento (NTS)", "%.1f / 5" % nts if nts > 0.0 else "sem nota", "o que você achou útil e aplicável", nts >= 4.0)
	y += 52.0
	_indicador(f, s, x, y, "Rampagem (capacitação específica)", "%d%%" % int(round(k.rampagem(cfg, feitas) * 100.0)), "meta: executar uma tarefa real do início ao fim", k.rampagem(cfg, feitas) >= 1.0)
	y += 52.0
	var risco: int = k.risco(cfg, feitas)
	_indicador(f, s, x, y, "Risco de evasão antes do dia 90", Kpis.nome_risco(risco), "sinal: pesquisas, utilidade e ofensiva", risco == 0)
	y += 56.0
	ui.draw_string(f, Vector2(x, y), "Treinamentos regulatórios", HORIZONTAL_ALIGNMENT_LEFT, -1, s, CIANO)
	y += 8.0
	var t: Dictionary = sistema.dados_treinos
	for id in t:
		y += 24.0
		var feito: bool = k.treinos.has(id)
		var med: String = String(k.treinos[id]["medalha"]) if feito else ""
		var cor := VERDE if feito else Color(0.6, 0.62, 0.7)
		ui.draw_circle(Vector2(x + 7, y - 6), 6.0, OURO if med == "ouro" else (Color(0.8, 0.85, 0.95) if med == "prata" else (Color(0.85, 0.55, 0.3) if med == "bronze" else Color(0.25, 0.27, 0.34))))
		var rev: bool = sistema.jornada != null and sistema.jornada.revisar.has(id) and not feito
		ui.draw_string(f, Vector2(x + 22, y), "%s  ·  %s" % [String(t[id]["titulo"]), ("medalha de " + med) if feito else ("REVISAR: " if rev else "fale com ") + String(t[id]["npc"])], HORIZONTAL_ALIGNMENT_LEFT, 410, s - 2, VERMELHO if rev else cor)
	y += 34.0
	var prox := 0
	for c in Kpis.CONTATOS:
		if c > dia:
			prox = c
			break
	ui.draw_string(f, Vector2(x, y), "Ofensiva: %d  ·  próximo contato: %s" % [k.streak, ("dia %d" % prox) if prox > 0 else "nenhum"], HORIZONTAL_ALIGNMENT_LEFT, 420, s - 2, Color(0.8, 0.82, 0.9))
	_radar(f, s, p)
	_chaves(f, s, p, cfg, feitas)


const NOMES_HAB := {"comunicacao": "Comunicação", "pensamento_critico": "Pensamento crítico", "resolucao": "Resolução independente",
	"agenda": "Gestão de agenda", "resiliencia": "Resiliência", "flexibilidade": "Flexibilidade"}


## O radar hexagonal das seis soft skills da Central de Chamados e a medalha Resolução (painel à esquerda do principal).
func _radar(f: Font, s: int, p: Rect2) -> void:
	var k: RefCounted = sistema.kpis
	var q := Rect2(p.position.x - 336.0, p.position.y + 70.0, 322.0, 392.0)
	ui.draw_rect(q, Color(0.05, 0.06, 0.12, 0.94))
	ui.draw_rect(q, CIANO.darkened(0.4), false, 2.0)
	var x := q.position.x + 20.0
	ui.draw_string(f, Vector2(x, q.position.y + 30.0), "SOFT SKILLS (CHAMADOS)", HORIZONTAL_ALIGNMENT_LEFT, -1, s - 1, OURO)
	var radar: Dictionary = k.radar()
	var c := Vector2(q.position.x + q.size.x * 0.5, q.position.y + 124.0)
	var raio := 72.0
	var pts: Array = []
	for i in Kpis.HABILIDADES.size():
		var dir := Vector2.from_angle(-PI * 0.5 + i * TAU / 6.0)
		ui.draw_line(c, c + dir * raio, Color(0.3, 0.33, 0.42), 1.0)
		var v = radar[Kpis.HABILIDADES[i]]
		pts.append(c + dir * raio * (float(v) / 100.0 if v != null else 0.0))
	for anel in [0.5, 1.0]:
		var ring := PackedVector2Array()
		for i in 7:
			ring.append(c + Vector2.from_angle(-PI * 0.5 + i * TAU / 6.0) * raio * anel)
		ui.draw_polyline(ring, Color(0.35, 0.4, 0.5), 1.0)
	for i in 6:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % 6]
		if absf((a - c).cross(b - c)) > 1.0:
			ui.draw_colored_polygon(PackedVector2Array([c, a, b]), Color(OURO.r, OURO.g, OURO.b, 0.35))
		ui.draw_line(a, b, OURO, 2.0)
		ui.draw_circle(a, 3.0, OURO)
	var y := q.position.y + 226.0
	for h in Kpis.HABILIDADES:
		var v = radar[h]
		ui.draw_string(f, Vector2(x, y), String(NOMES_HAB[h]), HORIZONTAL_ALIGNMENT_LEFT, 220, s - 3, Color(0.8, 0.82, 0.9))
		ui.draw_string(f, Vector2(x + 236.0, y), "%d" % int(round(float(v))) if v != null else "sem dado", HORIZONTAL_ALIGNMENT_LEFT, -1, s - 3, VERDE if v != null and float(v) >= 70.0 else (OURO if v != null else Color(0.55, 0.58, 0.68)))
		y += 20.0
	var med: String = k.medalha_resolucao()
	var cm := OURO if med == "ouro" else (Color(0.8, 0.85, 0.95) if med == "prata" else (Color(0.85, 0.55, 0.3) if med == "bronze" else Color(0.25, 0.27, 0.34)))
	ui.draw_circle(Vector2(x + 8.0, y + 12.0), 8.0, cm)
	ui.draw_string(f, Vector2(x + 24.0, y + 17.0), "Resolução: %s  ·  %d de 5 chamados" % [med if med != "" else "sem medalha", k.chamados_resolvidos()], HORIZONTAL_ALIGNMENT_LEFT, 290, s - 3, Color(0.8, 0.82, 0.9))


func _indicador(f: Font, s: int, x: float, y: float, nome: String, valor: String, nota: String, bom: bool) -> void:
	ui.draw_string(f, Vector2(x, y), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, s - 1, Color(0.8, 0.82, 0.9))
	ui.draw_string(f, Vector2(x + 300, y), valor, HORIZONTAL_ALIGNMENT_LEFT, -1, s + 2, VERDE if bom else OURO)
	ui.draw_string(f, Vector2(x, y + 20), nota, HORIZONTAL_ALIGNMENT_LEFT, 420, s - 4, Color(0.55, 0.58, 0.68))


## O objetivo de Jogador Nº 1: as três Chaves, o Ovo dourado e o Atalho de Onboarding (o vilão perde quando as três abrem).
func _chaves(f: Font, s: int, p: Rect2, cfg: Dictionary, feitas: Dictionary) -> void:
	var e: Dictionary = Chaves.estado(sistema.kpis, cfg, feitas)
	var q := Rect2(p.position.x - 336.0 - 312.0, p.position.y + 70.0, 300.0, 392.0)
	ui.draw_rect(q, Color(0.05, 0.06, 0.12, 0.94))
	ui.draw_rect(q, CIANO.darkened(0.4), false, 2.0)
	var x := q.position.x + 20.0
	var y := q.position.y + 30.0
	ui.draw_string(f, Vector2(x, y), "AS TRÊS CHAVES", HORIZONTAL_ALIGNMENT_LEFT, -1, s - 1, OURO)
	y += 14.0
	for k in Chaves.LISTA + [Chaves.OVO]:
		y += 44.0
		var feita: bool = bool(e[String(k["id"])])
		var c := Vector2(x + 10.0, y - 14.0)
		var cor := OURO if feita else Color(0.25, 0.27, 0.34)
		ui.draw_circle(c, 9.0, cor)
		ui.draw_circle(c, 4.0, Color(0.05, 0.06, 0.12))
		ui.draw_rect(Rect2(c.x + 7.0, c.y - 2.0, 18.0, 4.0), cor)
		ui.draw_rect(Rect2(c.x + 19.0, c.y + 2.0, 4.0, 7.0), cor)
		ui.draw_string(f, Vector2(x + 38.0, y - 14.0), String(k["nome"]), HORIZONTAL_ALIGNMENT_LEFT, 240, s - 2, VERDE if feita else Color(1, 1, 1))
		ui.draw_string(f, Vector2(x + 38.0, y + 4.0), "ok" if feita else String(k["como"]), HORIZONTAL_ALIGNMENT_LEFT, 250, s - 5, Color(0.55, 0.58, 0.68))
	y += 52.0
	var n := Chaves.total(e)
	ui.draw_string(f, Vector2(x, y), "Atalho de Onboarding", HORIZONTAL_ALIGNMENT_LEFT, -1, s - 2, VERMELHO)
	ui.draw_rect(Rect2(x, y + 8.0, 260.0, 10.0), Color(0.15, 0.16, 0.22))
	ui.draw_rect(Rect2(x, y + 8.0, 260.0 * (1.0 - float(n) / 3.0), 10.0), VERMELHO)
	ui.draw_string(f, Vector2(x, y + 36.0), "Perdeu: portal aberto" if n == 3 else "A empresa da planilha e do PDF", HORIZONTAL_ALIGNMENT_LEFT, 260, s - 5, Color(0.55, 0.58, 0.68))
