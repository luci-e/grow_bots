extends FieldLayer
## Test layer: a fixed value; records the requests it receives.

var value := 0.0
var received: Array = []


func value_at(_ctx: SimContext, _pos: Vector3, _tick: int) -> float:
	return value


func receive_add(_ctx: SimContext, _pos: Vector3, amount: float) -> void:
	received.append(["add", amount])


func receive_take(_ctx: SimContext, _pos: Vector3, amount: float, _requester: int) -> void:
	received.append(["take", amount])
