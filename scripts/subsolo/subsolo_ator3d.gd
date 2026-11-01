extends Node3D
## Um personagem do elenco na cena 3D: modelo extraído (ULTRAKILL, GTA SA) tocando as animações do próprio jogo, ou a tira
## 2D (Dead Cells, Smash, Minecraft) como billboard. Faz o gesto do seu jogo ao aparecer na cena e volta para a parada.

var id := ""
var atraso := 0.0
var _anim: AnimationPlayer
var _idle := ""
var _gesto := ""
var _sprite: Sprite3D
var _tiras := {}  # "idle"/"gesto" -> {frames, fps}
var _tipo := "idle"
var _tempo := 0.0
var _espera := -1.0
var _gestando := false
var _corpo: Node3D
var _corpo_pos0 := Vector3.ZERO
var _corpo_esc0 := Vector3.ONE
var _corpo_rot0 := Vector3.ZERO


func configurar_modelo(ap: AnimationPlayer, idle: String, gesto: String) -> void:
	_anim = ap
	_idle = idle
	_gesto = gesto
	if get_child_count() > 0 and get_child(0) is Node3D:
		_corpo = get_child(0) as Node3D
		_corpo_pos0 = _corpo.position
		_corpo_esc0 = _corpo.scale
		_corpo_rot0 = _corpo.rotation
	if _anim == null:
		return
	for nome in [_idle, _gesto]:
		if nome != "" and _anim.has_animation(nome):
			_anim.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	if _idle != "" and _anim.has_animation(_idle):
		_anim.play(_idle)


func configurar_sprite(s: Sprite3D, tiras: Dictionary) -> void:
	_sprite = s
	_tiras = tiras
	_aplicar_tira("idle")


func _aplicar_tira(tipo: String) -> void:
	_tipo = tipo
	_tempo = 0.0
	var t: Dictionary = _tiras[tipo]
	_sprite.texture = t["tex"]
	_sprite.hframes = int(t["frames"])
	_sprite.frame = 0


func _ready() -> void:
	_espera = atraso


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and is_visible_in_tree():
		_espera = atraso


func gesto() -> void:
	_gestando = true
	_tempo = 0.0
	if _sprite != null:
		_aplicar_tira("gesto")
	elif _anim != null and _gesto != "" and _anim.has_animation(_gesto) and _gesto != _idle:
		_anim.get_animation(_gesto).loop_mode = Animation.LOOP_NONE
		_anim.play(_gesto)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if _espera >= 0.0:
		_espera -= dt
		if _espera < 0.0:
			gesto()
	_tempo += dt
	if _sprite != null:
		var t: Dictionary = _tiras[_tipo]
		var n := int(t["frames"])
		var q := int(_tempo * float(t["fps"]))
		if _tipo == "gesto":
			if q >= n:
				_gestando = false
				_aplicar_tira("idle")
			else:
				_sprite.frame = q
		else:
			_sprite.frame = q % n
	elif _anim != null:
		if _gestando and not _anim.is_playing():
			_gestando = false
			if _idle != "" and _anim.has_animation(_idle):
				_anim.play(_idle)
	elif _corpo != null:
		# Modelos 3D com pose assada (ULTRAKILL): respiração contínua e reverência ao gestar.
		var fase := _tempo * TAU * 0.85 + atraso * 3.1
		var resp := sin(fase) * 0.022
		var reverencia := 0.0
		if _gestando:
			var dur_gesto := 1.25
			if _tempo >= dur_gesto:
				_gestando = false
			else:
				var u := _tempo / dur_gesto
				reverencia = sin(u * PI) * deg_to_rad(18.0)
		_corpo.scale = Vector3(_corpo_esc0.x * (1.0 - resp * 0.4), _corpo_esc0.y * (1.0 + resp), _corpo_esc0.z * (1.0 - resp * 0.4))
		_corpo.rotation = _corpo_rot0 + Vector3(reverencia, sin(fase * 0.5) * 0.035, 0.0)
