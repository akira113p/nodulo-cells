extends SceneTree
## Renderiza as criaturas do Dark Souls (extraídas por extrair_darksouls.py) em um quadro com fundo transparente cada (precisa de
## janela). Uso: godot --path . --script res://tools/subsolo/baker_ds.gd
const BASE := "res://assets/rea/subsolo_darksouls/"
const LARGURA := 768
const ALTURA := 768
## de que lado do eixo Z a câmera vê o rosto (o c2232 olha para -Z; o c3421 para +Z)
const LADO := {"c2232": -1.0, "c3421": 1.0}
const GIRO := {"c2232": 22.0, "c3421": -18.0}


func _initialize() -> void:
	call_deferred("_run")


func _caixa(n: Node, acc: Array) -> void:
	if n is MeshInstance3D:
		var a: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
		acc[0] = a if acc[0] == null else (acc[0] as AABB).merge(a)
	for c in n.get_children():
		_caixa(c, acc)


func _run() -> void:
	var cat := {}
	for id in LADO:
		var cena := load(BASE + "%s/%s.glb" % [id, id]) as PackedScene
		var vp := SubViewport.new()
		vp.size = Vector2i(LARGURA, ALTURA)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var raiz := Node3D.new()
		raiz.rotation_degrees.y = float(GIRO[id])
		vp.add_child(raiz)
		var no: Node3D = cena.instantiate()
		raiz.add_child(no)
		var luz := DirectionalLight3D.new()
		luz.rotation_degrees = Vector3(-32.0, 28.0 * float(LADO[id]), 0.0)
		vp.add_child(luz)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_CLEAR_COLOR
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.62, 0.62, 0.68)
		vp.add_child(env)
		await process_frame
		var acc := [null]
		_caixa(no, acc)
		var b: AABB = (raiz.global_transform * (acc[0] as AABB))
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		# a figura inteira cabe no quadro: o lado maior (altura ou largura) manda
		cam.size = maxf(b.size.y * 1.1, b.size.x * 1.1 * float(ALTURA) / float(LARGURA))
		vp.add_child(cam)
		var c := b.position + b.size * 0.5
		cam.position = c + Vector3(0.0, 0.0, 40.0 * float(LADO[id]))
		cam.look_at(c)
		await process_frame
		await process_frame
		var img := vp.get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE + id))
		img.save_png(ProjectSettings.globalize_path(BASE + "%s/idle.png" % id))
		cat[id] = {"arquivo": "%s/idle.png" % id, "w": LARGURA, "h": ALTURA, "altura_m": snappedf(b.size.y, 0.01), "largura_m": snappedf(b.size.x, 0.01),
			"conteudo_h": float(ALTURA) / cam.size * b.size.y, "pe_y": float(ALTURA) * 0.5 + (float(ALTURA) / cam.size) * b.size.y * 0.5}
		print(id, " ", b.size, " ", cat[id])
		vp.queue_free()
	var f := FileAccess.open(ProjectSettings.globalize_path(BASE + "catalogo_billboards.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(cat, " ", true) + "\n")
	f.close()
	quit(0)
