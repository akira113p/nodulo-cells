extends SceneTree

const DirectorScript := preload("res://scripts/efetivado_3d_director.gd")

var failures := 0


func _initialize() -> void:
	var director: SubViewport = DirectorScript.new()
	root.add_child(director)
	await process_frame
	await process_frame

	expect(director.get("ready_to_render") == true, "director must initialize the 3D stage")
	expect(director.get("shot_count") == 31, "director must expose all 31 REA shots")
	for stage_name in ["ReferenceVault", "ReferenceControl", "GoldenArchiveCauseway", "ReferenceCables", "ReferenceEnd", "ReferenceTree"]:
		expect(director.find_child(stage_name, true, false) != null, "%s stage must exist" % stage_name)
	expect(director.find_child("EffectiveHeadset", true, false) != null, "headset must be attached to the same rig")
	expect(director.find_child("AntennaLeft", true, false) != null, "left antenna must grow from the headset")
	expect(director.find_child("AntennaRight", true, false) != null, "right antenna must grow from the headset")

	director.set_cutscene_active(true)
	director.update_shot(5, 0.5, 20.0)
	var intern := director.find_child("Hero_Intern", true, false) as MeshInstance3D
	var suit := director.find_child("Hero_Suit", true, false) as MeshInstance3D
	expect(intern != null and suit != null and intern.visible and suit.visible, "both wardrobe meshes must share the rig during dissolve")
	director.update_shot(30, 0.5, 138.8)
	expect(director.find_child("ReferenceTree", true, false).visible, "final shot must reveal the network tree")
	expect(not director.find_child("TripoCinematicHero", true, false).visible, "final tree reveal must use the wide hero-less composition")

	if failures == 0:
		print("EFETIVADO_3D_DIRECTOR PASS")
		quit(0)
	else:
		push_error("EFETIVADO_3D_DIRECTOR failed: %d assertion(s)" % failures)
		quit(1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
