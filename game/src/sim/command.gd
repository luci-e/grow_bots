class_name Command
extends RefCounted
## A request to perform an action: plain data, so it can travel over the network.
## Example: Command.make("core:water", Vector3(3, 0, 4), {"amount": 10.0}, player_id)

## The action definition's ID, e.g. "core:water".
var action_id: String = ""
## A world position (Vector3) for "point" actions, an object ID (int) for
## "object:..." actions, null for "none".
var target: Variant = null
var params: Dictionary = {}
## Who sent it. 0 = the server itself (console, scripts, tests).
var player_id: int = 0


static func make(p_action_id: String, p_target: Variant = null, p_params: Dictionary = {}, p_player_id: int = 0) -> Command:
	var command := Command.new()
	command.action_id = p_action_id
	command.target = p_target
	command.params = p_params
	command.player_id = p_player_id
	return command
