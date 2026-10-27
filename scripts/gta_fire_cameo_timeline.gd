class_name GtaFireCameoTimeline
extends RefCounted

const ENTRY_START := 0.5
const CROSSING_START := 1.0
const EXIT_START := 5.4
const ACTOR_EXIT_END := 6.4
const DURATION := 10.37
const DOOR_OPEN_START := 0.5
const DOOR_OPEN_END := 1.8
const NPC_REACTION_START := 1.0
const NPC_REACTION_END := 6.0
const LETTERBOX_FULL_TIME := 1.4
const STEP_IMPACT_PERIOD := 0.22


class State extends RefCounted:
	var time := 0.0
	var phase: StringName = &"offscreen_audio"
	var actor_x := -0.18
	var closeup_amount := 0.0
	var letterbox_amount := 0.0
	var step_impact := 0.0
	var actor_tilt := 0.0
	var actor_lift := 0.0
	var fire_accent := 0.0
	var camera_focus_x := 0.5
	var camera_zoom := 0.0
	var camera_impulse := 0.0
	var pam_reaction := 0.0
	var erin_reaction := 0.0
	var reaction_hold := 0.0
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
	state.closeup_amount = _closeup_at(state.time)
	state.letterbox_amount = _letterbox_at(state.time)
	state.step_impact = _step_impact_at(state.time)
	state.actor_tilt = _actor_tilt_at(state.time)
	state.actor_lift = _actor_lift_at(state.time)
	state.fire_accent = _fire_accent_at(state.time)
	state.camera_focus_x = _camera_focus_x_at(state.time, state.actor_x)
	state.camera_zoom = _camera_zoom_at(state.time)
	state.camera_impulse = _camera_impulse_at(state.time)
	state.reaction_hold = _reaction_hold_at(state.time)
	state.pam_reaction = _pam_reaction_at(state.time, state.reaction_hold)
	state.erin_reaction = _erin_reaction_at(state.time, state.reaction_hold)
	state.offscreen_audio = state.time < ENTRY_START or state.time >= ACTOR_EXIT_END
	state.entry_flash = state.time >= ENTRY_START and state.time < CROSSING_START
	state.door_open = state.time >= DOOR_OPEN_START and state.time < DOOR_OPEN_END
	state.npc_reacting = state.time >= NPC_REACTION_START and state.time < 8.15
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
	if time_seconds < ACTOR_EXIT_END:
		return &"exit"
	if time_seconds < DURATION:
		return &"offscreen_audio"
	return &"complete"


func _actor_x_at(time_seconds: float) -> float:
	if time_seconds <= ENTRY_START:
		return 1.18
	if time_seconds < CROSSING_START:
		return lerpf(1.18, 1.0, smoothstep(ENTRY_START, CROSSING_START, time_seconds))
	if time_seconds < EXIT_START:
		return _sample_keys(
			time_seconds,
			PackedFloat32Array([1.0, 2.70, 2.95, 3.20, 3.45, 4.40, 5.40]),
			PackedFloat32Array([1.0, 0.58, 0.53, 0.50, 0.40, 0.18, 0.0])
		)
	if time_seconds < ACTOR_EXIT_END:
		return lerpf(0.0, -0.18, smoothstep(EXIT_START, ACTOR_EXIT_END, time_seconds))
	return -0.18


func _sample_keys(time_seconds: float, times: PackedFloat32Array, values: PackedFloat32Array) -> float:
	for index in range(times.size() - 1):
		if time_seconds <= times[index + 1]:
			return lerpf(values[index], values[index + 1], inverse_lerp(times[index], times[index + 1], time_seconds))
	return values[values.size() - 1]


func _closeup_at(time_seconds: float) -> float:
	if time_seconds < 1.4:
		return 0.0
	if time_seconds < 2.4:
		return smoothstep(1.4, 2.4, time_seconds)
	if time_seconds < 4.4:
		return 1.0
	if time_seconds < 5.6:
		return 1.0 - smoothstep(4.4, 5.6, time_seconds)
	return 0.0


func _letterbox_at(time_seconds: float) -> float:
	if time_seconds < ENTRY_START:
		return 0.0
	if time_seconds < LETTERBOX_FULL_TIME:
		return smoothstep(ENTRY_START, LETTERBOX_FULL_TIME, time_seconds)
	if time_seconds < EXIT_START:
		return 1.0
	if time_seconds < 5.95:
		return 1.0 - smoothstep(EXIT_START, 5.95, time_seconds) * 0.35
	if time_seconds < 7.45:
		return 0.65
	if time_seconds < 8.15:
		return 0.65 * (1.0 - smoothstep(7.45, 8.15, time_seconds))
	return 0.0


func _step_impact_at(time_seconds: float) -> float:
	if time_seconds < CROSSING_START or time_seconds >= EXIT_START:
		return 0.0
	var phase := (time_seconds - CROSSING_START) / STEP_IMPACT_PERIOD
	return pow(maxf(0.0, cos(phase * TAU)), 12.0)


func _pulse(time_seconds: float, start_time: float, peak_time: float, end_time: float) -> float:
	if time_seconds <= start_time or time_seconds >= end_time:
		return 0.0
	if time_seconds <= peak_time:
		return smoothstep(start_time, peak_time, time_seconds)
	return 1.0 - smoothstep(peak_time, end_time, time_seconds)


func _actor_tilt_at(time_seconds: float) -> float:
	var trip_forward := -0.14 * _pulse(time_seconds, 2.70, 3.05, 3.30)
	var catch_backward := 0.07 * _pulse(time_seconds, 3.16, 3.40, 3.68)
	return clampf(trip_forward + catch_backward, -0.14, 0.07)


func _actor_lift_at(time_seconds: float) -> float:
	return 0.10 * _pulse(time_seconds, 3.12, 3.45, 3.72)


func _fire_accent_at(time_seconds: float) -> float:
	var entry_burst := 0.62 * _pulse(time_seconds, 0.50, 0.72, 1.08)
	var stumble_flare := 1.0 * _pulse(time_seconds, 2.72, 3.05, 3.52)
	var recovery_trail := 0.48 * _pulse(time_seconds, 3.32, 3.58, 4.12)
	return clampf(maxf(entry_burst, maxf(stumble_flare, recovery_trail)), 0.0, 1.0)


func _camera_focus_x_at(time_seconds: float, actor_x: float) -> float:
	if time_seconds < 0.75:
		return 0.50
	if time_seconds < 1.15:
		return lerpf(0.50, 1.05, smoothstep(0.75, 1.15, time_seconds))
	if time_seconds < 1.55:
		var overshoot_target := _actor_x_at(1.55) - 0.08
		return lerpf(1.05, overshoot_target, smoothstep(1.15, 1.55, time_seconds))
	if time_seconds < 2.15:
		return actor_x - 0.08 * (1.0 - smoothstep(1.55, 2.15, time_seconds))
	if time_seconds < 4.45:
		return actor_x
	if time_seconds < 6.15:
		return actor_x + 0.10 * _pulse(time_seconds, 4.45, 5.45, 6.15)
	return 0.50


func _camera_zoom_at(time_seconds: float) -> float:
	if time_seconds < 1.0:
		return 0.0
	if time_seconds < 1.60:
		return 0.82 * smoothstep(1.0, 1.60, time_seconds)
	if time_seconds < 2.35:
		return lerpf(0.82, 1.0, smoothstep(1.60, 2.35, time_seconds))
	if time_seconds < 4.40:
		return 1.0
	if time_seconds < 5.85:
		return lerpf(1.0, 0.25, smoothstep(4.40, 5.85, time_seconds))
	if time_seconds < 7.45:
		return 0.25
	if time_seconds < 8.15:
		return 0.25 * (1.0 - smoothstep(7.45, 8.15, time_seconds))
	return 0.0


func _camera_impulse_at(time_seconds: float) -> float:
	var door_hit := -0.32 * _pulse(time_seconds, 0.52, 0.66, 0.90)
	var stumble_hit := 0.82 * _pulse(time_seconds, 2.88, 3.05, 3.28)
	var recovery_hit := -0.28 * _pulse(time_seconds, 3.28, 3.45, 3.64)
	return clampf(door_hit + stumble_hit + recovery_hit, -1.0, 1.0)


func _reaction_hold_at(time_seconds: float) -> float:
	if time_seconds < 6.18:
		return 0.0
	if time_seconds < 6.55:
		return smoothstep(6.18, 6.55, time_seconds)
	if time_seconds < 7.45:
		return 1.0
	if time_seconds < 8.15:
		return 1.0 - smoothstep(7.45, 8.15, time_seconds)
	return 0.0


func _pam_reaction_at(time_seconds: float, hold_amount: float) -> float:
	var recoil := _pulse(time_seconds, 0.82, 1.00, 1.72)
	return clampf(maxf(recoil, hold_amount * 0.24), 0.0, 1.0)


func _erin_reaction_at(time_seconds: float, hold_amount: float) -> float:
	var delayed_recoil := 0.92 * _pulse(time_seconds, 1.12, 1.38, 2.05)
	var double_take := 0.46 * _pulse(time_seconds, 6.45, 6.78, 7.20)
	return clampf(maxf(delayed_recoil, maxf(hold_amount * 0.18, double_take)), 0.0, 1.0)
