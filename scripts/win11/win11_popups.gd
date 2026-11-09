extends Node
## Pop-ups de humor do Windows: antivírus, licença do Office, Teams e o Paint negado.

const Janela := preload("res://scripts/win11/win11_janela.gd")

const TEXTOS := {
	"antivirus": ["Windows Defender", "Ameaça detectada em Downloads: selfie_com_o_chefe.jpg\n\nNível de ameaça: constrangimento.", "Ignorar", "exclamation"],
	"office": ["Microsoft Office", "Sua avaliação gratuita do Office expira em 3 dias.\n\nSerá que dá tempo de terminar o onboarding?", "Lembrar depois", "popup-blocked"],
	"teams": ["Microsoft Teams", "Reunião de alinhamento em 5 minutos.\n\nVocê pode ignorar. Todo mundo ignora.", "Ignorar", "notify"],
	"pergaminhos": ["Onboarding", "Notebook configurado!\n\nFalta coletar os 3 pergaminhos no Open Space para o elevador liberar o próximo andar.", "Ok", "notify"],
	"pasta_errada": ["Pasta errada", "", "Entendi", "error"],
	"paint": ["Paint", "Acesso negado: estagiários não têm permissão para diversão.", "Entendi", "error"],
}
const ESPERA := {"explorador": [25.0, "antivirus"], "email": [40.0, "office"]}

var agendado := false
var _desktop: Control
var _vistos := {}
var _abertos := {}


func ligar(desktop: Control) -> void:
	_desktop = desktop


func agendar(desktop: Control) -> void:
	ligar(desktop)
	agendado = true
	desktop.app_aberto.connect(_app_aberto)
	_depois(60.0, "teams")


func _app_aberto(id: String) -> void:
	if ESPERA.has(id):
		_depois(ESPERA[id][0], ESPERA[id][1])


func _depois(segundos: float, id: String) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = segundos
	t.timeout.connect(func():
		disparar(id)
		t.queue_free())
	add_child(t)
	t.start()


func disparar(id: String, mensagem := "") -> Control:
	if _desktop == null or not TEXTOS.has(id):
		return null
	if _abertos.has(id) and is_instance_valid(_abertos[id]):
		if id != "pasta_errada":
			return _abertos[id]
		_abertos[id].queue_free()  # o aviso mais novo substitui o anterior
	if id != "paint" and id != "pasta_errada" and _vistos.get(id, false):
		return null
	_vistos[id] = true
	var dados: Array = TEXTOS[id]
	var j := Janela.new()
	j.titulo = dados[0]
	j.size = Vector2(380, 190)
	j.position = (Vector2(1280, 720 - 44) - j.size) / 2.0 + Vector2(randf_range(-60, 60), randf_range(-40, 40))
	_desktop.camada_janelas.add_child(j)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	var msg := Label.new()
	msg.text = mensagem if mensagem != "" else dados[1]
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_color_override("font_color", Color("1c1c1c"))
	msg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(msg)
	var ok := Button.new()
	ok.text = dados[2]
	ok.pressed.connect(func():
		_desktop.sons.tocar("default")
		j.fechar())
	v.add_child(ok)
	j.conteudo.add_child(v)
	j.abrir()
	_abertos[id] = j
	_desktop.sons.tocar(dados[3])
	return j


func pasta_errada(arquivo: String, pasta: String) -> Control:
	return disparar("pasta_errada", "\"%s\" não vai na pasta \"%s\".

Dica: dê dois cliques no arquivo para ver o que ele é." % [arquivo, pasta])


func abrir_paint_negado() -> Control:
	return disparar("paint")
