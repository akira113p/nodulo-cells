class_name EfetivadoTimeline
extends RefCounted

const SOURCE_START := 2.7
const SOURCE_END := 146.5
const DURATION := SOURCE_END - SOURCE_START

const SOURCE_CUTS := [
	2.7, 5.7, 9.8, 12.0, 15.4, 18.9, 28.8, 31.0,
	34.4, 37.3, 41.9, 43.0, 43.4, 48.3, 52.0, 54.0,
	62.0, 69.5, 77.0, 83.0, 86.5, 89.5, 93.0, 96.5,
	102.2, 112.0, 114.4, 118.4, 122.0, 131.0, 136.5, 146.5
]

const SETS := [
	"vault", "vault", "control", "gold", "gold", "gold", "gold", "gold",
	"gold", "gold", "gold", "gold", "cable", "cable", "cable", "cable",
	"cable", "cable", "cable", "cable", "cable", "cable", "cable", "cable",
	"end", "end", "end", "end", "end", "tree", "tree"
]

var elapsed := 0.0


func reset() -> void:
	elapsed = 0.0


func advance(delta: float) -> void:
	elapsed = clampf(elapsed + maxf(delta, 0.0), 0.0, DURATION)


func video_time(time := elapsed) -> float:
	return clampf(time, 0.0, DURATION) + SOURCE_START


func shot_at(time := elapsed) -> int:
	var source_time := video_time(time)
	for index in range(SOURCE_CUTS.size() - 1):
		if source_time >= SOURCE_CUTS[index] and source_time < SOURCE_CUTS[index + 1]:
			return index
	return SOURCE_CUTS.size() - 2


func shot_progress(time := elapsed) -> float:
	var shot := shot_at(time)
	var source_time := video_time(time)
	return clampf(
		(source_time - SOURCE_CUTS[shot]) / maxf(SOURCE_CUTS[shot + 1] - SOURCE_CUTS[shot], 0.001),
		0.0,
		1.0
	)


func set_name(time := elapsed) -> StringName:
	return StringName(SETS[shot_at(time)])


func outfit_progress(time := elapsed) -> float:
	return _linear_track(video_time(time), [18.3, 19.5, 21.0, 22.5, 24.0, 25.5, 27.0, 28.4], [0.0, 0.12, 0.32, 0.5, 0.66, 0.8, 0.92, 1.0])


func headset_progress(time := elapsed) -> float:
	return _smooth_track(video_time(time), [27.4, 28.8, 29.6], [0.0, 0.75, 1.0])


func antenna_progress(time := elapsed) -> float:
	return _smooth_track(video_time(time), [28.0, 28.8, 30.4, 31.4], [0.0, 0.22, 0.25, 1.0])


func is_complete() -> bool:
	return elapsed >= DURATION


func _linear_track(time: float, keys: Array, values: Array) -> float:
	if time <= float(keys[0]):
		return float(values[0])
	for index in range(keys.size() - 1):
		var a := float(keys[index])
		var b := float(keys[index + 1])
		if time <= b:
			return lerpf(float(values[index]), float(values[index + 1]), inverse_lerp(a, b, time))
	return float(values[-1])


func _smooth_track(time: float, keys: Array, values: Array) -> float:
	if time <= float(keys[0]):
		return float(values[0])
	for index in range(keys.size() - 1):
		var a := float(keys[index])
		var b := float(keys[index + 1])
		if time <= b:
			var weight := smoothstep(a, b, time)
			return lerpf(float(values[index]), float(values[index + 1]), weight)
	return float(values[-1])
