extends SceneTree

const ACTOR_SCENE := preload("res://scenes/gta_fire_actor_3d.tscn")
const REQUIRED_SOCKETS := [
	"FireSocket_Torso",
	"FireSocket_Back",
	"FireSocket_ShoulderL",
	"FireSocket_ShoulderR",
	"FireSocket_ArmL",
	"FireSocket_ArmR",
	"FireSocket_LegL",
	"FireSocket_LegR",
]

var failures := 0


func _initialize() -> void:
	var actor := ACTOR_SCENE.instantiate()
	root.add_child(actor)
	await process_frame

	expect(actor.has_method("play_panic"), "actor must expose play_panic")
	expect(actor.has_method("reset_actor"), "actor must expose reset_actor")
	expect(actor.has_method("set_effect_strength"), "actor must expose set_effect_strength")
	expect(actor.get("ready_to_play") == true, "actor contract must initialize")
	expect(actor.find_child("CJ_Rig", true, false) != null, "CJ rig must be present")
	expect(actor.find_child("EmberTrail", true, false) is GPUParticles3D, "ember trail must exist")
	expect(actor.find_child("FireLight", true, false) is OmniLight3D, "fire light must exist")
	expect(actor.find_child("HeatHaze", true, false) is MeshInstance3D, "bounded heat haze must exist")

	for socket_name in REQUIRED_SOCKETS:
		var socket := actor.find_child(socket_name, true, false)
		expect(socket is BoneAttachment3D, "%s must be a BoneAttachment3D" % socket_name)
		if socket is BoneAttachment3D:
			expect(socket.get_child_count() > 0, "%s must own VFX" % socket_name)

	actor.play_panic()
	await process_frame
	var animation_player := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	expect(animation_player != null, "AnimationPlayer must be present")
	if animation_player != null:
		expect(animation_player.current_animation == "sprint_panic", "play_panic must play sprint_panic")

	if failures == 0:
		print("GTA_FIRE_ACTOR_3D PASS")
		quit(0)
	else:
		push_error("GTA_FIRE_ACTOR_3D failed: %d assertion(s)" % failures)
		quit(1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
