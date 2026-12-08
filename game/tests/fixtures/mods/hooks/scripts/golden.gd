extends RefCounted
## Test hook: golden crops give double harvests.


static func on_harvest(_ctx: SimContext, _crop: SimObject, result: Dictionary) -> void:
	result.count *= 2
