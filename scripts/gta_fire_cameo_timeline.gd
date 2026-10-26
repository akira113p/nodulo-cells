class_name GtaFireCameoTimeline
extends RefCounted

const ENTRY_START := 0.5
const CROSSING_START := 1.0
const EXIT_START := 4.0
const DURATION := 5.0
const DOOR_OPEN_START := 3.6
const DOOR_OPEN_END := 4.7
const NPC_REACTION_START := 1.0
const NPC_REACTION_END := 4.45


class State extends RefCounted:
	var time := 0.0
	var phase: StringName = &"offscreen_audio"
	var actor_x := -0.18
	var offscreen_audio := true
	var entry_flash := false
	var door_open := false
	var npc_reacting := false
	var complete := false
	var just_completed := false


var elapsed := 0.0
var _completion_reported := false


func reset() -> void:
	elapsed = 0.0
	_completion_reported = false


func advance(delta: float) -> State:
	var was_complete := is_complete()
	elapsed = clampf(elapsed + maxf(delta, 0.0), 0.0, DURATION)
	var state := sample(elapsed)
	state.just_completed = not was_complete and state.complete and not _completion_reported
	if state.just_completed:
		_completion_reported = true
	return state


func sample(time_seconds: float) -> State:
	var state := State.new()
	state.time = clampf(time_seconds, 0.0, DURATION)
	state.phase = _phase_at(state.time)
	state.actor_x = _actor_x_at(state.time)
	state.offscreen_audio = state.time < CROSSING_START
	state.entry_flash = state.time >= ENTRY_START and state.time < CROSSING_START
	state.door_open = state.time >= DOOR_OPEN_START and state.time < DOOR_OPEN_END
	state.npc_reacting = state.time >= NPC_REACTION_START and state.time < NPC_REACTION_END
	state.complete = state.time >= DURATION
	return state


func is_complete() -> bool:
	return elapsed >= DURATION


func _phase_at(time_seconds: float) -> StringName:
	if time_seconds < ENTRY_START:
		return &"offscreen_audio"
	if time_seconds < CROSSING_START:
		return &"entry"
	if time_seconds < EXIT_START:
		return &"crossing"
	if time_seconds < DURATION:
		return &"exit"
	return &"complete"


func _actor_x_at(time_seconds: float) -> float:
	if time_seconds <= ENTRY_START:
		return -0.18
	if time_seconds < CROSSING_START:
		return lerpf(-0.18, 0.0, inverse_lerp(ENTRY_START, CROSSING_START, time_seconds))
	if time_seconds < EXIT_START:
		return inverse_lerp(CROSSING_START, EXIT_START, time_seconds)
	if time_seconds < DURATION:
		return lerpf(1.0, 1.18, inverse_lerp(EXIT_START, DURATION, time_seconds))
	return 1.18
