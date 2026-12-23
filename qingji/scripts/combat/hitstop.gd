class_name Hitstop
extends RefCounted

static var frames_left: int = 0


static func request(seconds: float) -> void:
	var frames := roundi(seconds * 60.0)
	if frames <= 0:
		return
	frames_left = maxi(frames_left, frames)


static func tick() -> bool:
	if frames_left <= 0:
		return false
	frames_left -= 1
	return true


static func frozen() -> bool:
	return frames_left > 0
