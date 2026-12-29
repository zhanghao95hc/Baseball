## B2. Countdown uses unscaled elapsed time. A hold may not span pitches.
extends RefCounted
const DURATION := .35
const RATE := .65
var unlimited := true
var remaining := 2
var used := false
var active := 0.0

func next_pitch() -> void:
	used = false
	active = 0

func start() -> bool:
	if used or (not unlimited and remaining == 0):
		return false
	used = true
	if not unlimited:
		remaining -= 1
	active = DURATION
	return true

func stop() -> void:
	active = 0

func advance(real_seconds: float, rate: float) -> float:
	var held := minf(real_seconds,active)
	active -= held
	if active < .000001:
		stop()
	return held*RATE + (real_seconds-held)*rate
