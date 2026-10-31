extends Node
## O som de cada mundo da fusão: blocos (Minecraft), cidade (GTA) e plateia (Smash), cada um em
## laço, com o volume seguindo a distância do estagiário à zona. Cai a uma fração quando alguém fala.

const Regras := preload("res://scripts/glitch/fusao_regras.gd")
const SONS := "res://assets/audio/fusao/"
const NOMES := ["blocos", "cidade", "plateia"]
const ARQUIVOS := {"blocos": "amb_blocos.wav", "cidade": "amb_cidade.wav", "plateia": "amb_plateia.wav"}
const FALANDO := 0.398  # -8 dB
const TROCA_S := 0.5
const GANHO := 0.35

var borda := 200.0
var reduzido := false
var _zonas := {}
var _vol := {}
var _players := {}
var _headless := DisplayServer.get_name() == "headless"


func _ready() -> void:
	for n in NOMES:
		_zonas[n] = {"x0": 0.0, "x1": 0.0, "ligada": false}
		_vol[n] = 0.0
		var p := AudioStreamPlayer.new()
		p.name = "amb_" + n
		var s = load(SONS + String(ARQUIVOS[n]))
		if s is AudioStream:
			p.stream = _em_laco(s)
		add_child(p)
		_players[n] = p


## Cópia do stream em laço (o recurso importado é compartilhado: não se mexe nele).
static func _em_laco(s: AudioStream) -> AudioStream:
	var d: AudioStream = s.duplicate()
	if d is AudioStreamWAV:
		var w := d as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		# QOA (compress/mode=2): data.size() não é o tamanho em PCM; o comprimento do stream é
		w.loop_end = int(w.get_length() * w.mix_rate)
	return d


func zona(nome: String, x0: float, x1: float, ligada: bool) -> void:
	if not _zonas.has(nome):
		return
	var z: Dictionary = _zonas[nome]
	if ligada and bool(z.ligada) and nome != "blocos":
		z.x0 = minf(float(z.x0), x0)
		z.x1 = maxf(float(z.x1), x1)
	elif ligada and bool(z.ligada):
		# os dois chãos de blocos são separados: vale o mais largo, não a união (não cobre a rua do GTA)
		if x1 - x0 > float(z.x1) - float(z.x0):
			z.x0 = x0
			z.x1 = x1
	else:
		z.x0 = x0
		z.x1 = x1
	z.ligada = ligada


func estabiliza() -> void:
	for n in NOMES:
		_zonas[n].ligada = false


## Desliga tudo na hora (reinício da fusão).
func reseta() -> void:
	for n in NOMES:
		_zonas[n].ligada = false
		_vol[n] = 0.0
		var p: AudioStreamPlayer = _players.get(n)
		if p != null and is_instance_valid(p):
			p.stop()


func volumes() -> Dictionary:
	return _vol.duplicate()


func tick(dt: float, x: float, falando: bool) -> void:
	var passo := dt / TROCA_S
	for n in NOMES:
		var z: Dictionary = _zonas[n]
		var alvo := 0.0
		if bool(z.ligada):
			alvo = Regras.volume_zona(x, float(z.x0), float(z.x1), borda)
			if falando:
				alvo *= FALANDO
		var v := float(_vol[n])
		v = move_toward(v, alvo, passo)
		_vol[n] = v
		var p: AudioStreamPlayer = _players.get(n)
		if p == null or p.stream == null or _headless:
			continue
		if v < 0.002:
			if p.playing:
				p.stop()
			continue
		p.volume_db = linear_to_db(v * GANHO) - (4.0 if reduzido else 0.0)
		if not p.playing:
			p.play()
