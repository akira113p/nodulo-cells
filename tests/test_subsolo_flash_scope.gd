extends SceneTree

const Vfx := preload("res://scripts/subsolo/subsolo_vfx.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var v: Node2D = Vfx.new()
	root.add_child(v)
	await process_frame
	var flashes := [0]
	v.flash.connect(func(_forca): flashes[0] += 1)
	v.explosao(Vector2(100.0, 100.0), 0.8, false)
	expect(flashes[0] == 0, "explosão pequena não pisca a tela")
	v.explosao(Vector2(100.0, 100.0), 1.4, true)
	expect(flashes[0] == 1, "explosão importante pode piscar")
	v.queue_free()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("SUBSOLO_FLASH_SCOPE falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_FLASH_SCOPE ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
