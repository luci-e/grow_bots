extends SimObject
## Test object: harvestable but not a crop. Uses the default yield
## (harvest_count from its JSON) and stays in the world after harvest.

var has_mushrooms := true


func harvest_problem(_ctx: SimContext) -> String:
	return "" if has_mushrooms else "no mushrooms yet"


func after_harvest(_ctx: SimContext) -> void:
	has_mushrooms = false
