extends Node
## O som da Central de Chamados: dez efeitos curtos (.wav) e uma trilha em três camadas (base, arpejo, percussão; .ogg, mesmo tamanho,
## tocam juntas e em laço). A tensão do problema liga o arpejo (a partir de 30) e a percussão (a partir de 60); o tom muda por chamado
## com `pitch_scale`. Tudo é criação própria (tools/audio/gerar_conflito_audio.py). Sem os arquivos, fica mudo sem dar erro.

const Barramentos := preload("res://scripts/sistema/barramentos.gd")
const RAIZ := "res://assets/audio/conflito/"
const SFX := ["escolher", "confirmar", "erro", "pista", "hit", "aviso", "tensao", "texto", "resolvido", "esgotado"]
const CAMADAS := ["base", "arp", "perc"]
const VOLUME_SFX := {"escolher": -12.0, "confirmar": -8.0, "erro": -8.0, "pista": -9.0, "hit": -6.0, "aviso": -12.0, "tensao": -10.0,
	"texto": -16.0, "resolvido": -5.0, "esgotado": -6.0}
const DB_MUDO := -60.0

var tensao_alvo := 0.0
var tocando := false
var _vozes: Array[AudioStreamPlayer] = []
var _camadas := {}
var _db := {"base": DB_MUDO, "arp": DB_MUDO, "perc": DB_MUDO}
var _cache := {}


func _ready() -> void:
	Barramentos.garantir()
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = Barramentos.EFEITOS
		add_child(p)
		_vozes.append(p)
	for c in CAMADAS:
		var p := AudioStreamPlayer.new()
		p.bus = Barramentos.MUSICA
		p.volume_db = DB_MUDO
		add_child(p)
		_camadas[c] = p


func tem(nome: String) -> bool:
	return ResourceLoader.exists(RAIZ + nome + ".wav")


func _carregar(caminho: String) -> AudioStream:
	if _cache.has(caminho):
		return _cache[caminho]
	var s: AudioStream = load(caminho) if ResourceLoader.exists(caminho) else null
	_cache[caminho] = s
	return s


func tocar(nome: String, pitch := 1.0, db := 0.0) -> void:
	var s := _carregar(RAIZ + nome + ".wav")
	if s == null:
		return
	for p in _vozes:
		if not p.playing:
			p.stream = s
			p.pitch_scale = pitch
			p.volume_db = float(VOLUME_SFX.get(nome, -10.0)) + db
			p.play()
			return


## Liga a trilha no tom do chamado (`tom` = pitch_scale) ou desliga.
func musica(ligar: bool, tom := 1.0) -> void:
	tocando = ligar
	for c in CAMADAS:
		var p: AudioStreamPlayer = _camadas[c]
		if not ligar:
			p.stop()
			continue
		var s := _carregar(RAIZ + "tema_%s.ogg" % c)
		if s == null:
			continue
		if "loop" in s:
			s.loop = true
		p.stream = s
		p.pitch_scale = tom
		p.volume_db = DB_MUDO
		_db[c] = DB_MUDO
		p.play()


## Volume alvo de cada camada pela tensão (0..100).
static func db_camada(camada: String, tensao: float) -> float:
	match camada:
		"base":
			return -10.0
		"arp":
			return -10.0 if tensao >= 30.0 else DB_MUDO
		"perc":
			return -11.0 if tensao >= 60.0 else DB_MUDO
	return DB_MUDO


func _process(delta: float) -> void:
	if not tocando:
		return
	for c in CAMADAS:
		_db[c] = move_toward(float(_db[c]), db_camada(c, tensao_alvo), delta * 60.0)
		(_camadas[c] as AudioStreamPlayer).volume_db = float(_db[c])
