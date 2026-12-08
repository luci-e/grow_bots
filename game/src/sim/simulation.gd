class_name Simulation
extends Node
## Drives a SimCore in real time: 4 ticks per second, times `speed`.
## Only exists on the server.

## Never run more ticks than this in one frame, so a slow frame can't snowball.
const MAX_TICKS_PER_FRAME := 200

var core: SimCore
var running := false
## 1.0 = normal speed. Higher values fast-forward (debug viewer, tests).
var speed := 1.0

var _accumulator := 0.0


func start(p_core: SimCore) -> void:
	core = p_core
	_accumulator = 0.0
	running = true


func _process(delta: float) -> void:
	if not running or core == null:
		return
	_accumulator += delta * speed
	var ticks := 0
	while _accumulator >= SimCore.SECONDS_PER_TICK and ticks < MAX_TICKS_PER_FRAME:
		core.step()
		_accumulator -= SimCore.SECONDS_PER_TICK
		ticks += 1
	if ticks == MAX_TICKS_PER_FRAME:
		_accumulator = 0.0
