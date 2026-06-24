extends Node

signal turn_updated(node: Dictionary)
signal children_ready
signal game_over

const MAX_TURNS = 10

var root_node: Dictionary
var current_node: Dictionary
var history_stack: Array = []

func _ready() -> void:
	reset_game()

func reset_game() -> void:
	history_stack.clear()
	
	root_node = {
		"narrative": "Você foi amaldiçoado e possui 10 dias para conseguir retirar a maldição, escolha com sabedoria seu caminho.",
		"left_choice": "Procurar uma bruxa na floresta",
		"right_choice": "Rezar no templo sagrado",
		"left_child": null,
		"right_child": null,
		"is_generating": false,
		"is_generated": false,
		"turn_number": 1,
		"icon": "skull",
		"context_path": "Turn 1: Você foi amaldiçoado e possui 10 dias para conseguir retirar a maldição."
	}
	
	current_node = root_node
	emit_signal("turn_updated", current_node)
	
	# Immediately request children for the root node
	_request_children_if_needed(current_node)

func advance_turn(direction: String) -> void:
	if current_node["turn_number"] >= MAX_TURNS:
		# Finalize game
		history_stack.push_back({"node": current_node, "direction": direction})
		StoryLogger.log_full_path(history_stack)
		emit_signal("game_over")
		return
		
	var next_node = null
	if direction == "left":
		next_node = current_node["left_child"]
	else:
		next_node = current_node["right_child"]
		
	if next_node != null:
		history_stack.push_back({"node": current_node, "direction": direction})
		current_node = next_node
		emit_signal("turn_updated", current_node)
		_request_children_if_needed(current_node)
	else:
		# Should not normally happen if AI is fast enough, but if player is too fast, next_node is null.
		# The UI should show "Loading..." in this case. We just wait.
		pass

func backtrack() -> void:
	if history_stack.size() > 0:
		var prev_state = history_stack.pop_back()
		current_node = prev_state["node"]
		emit_signal("turn_updated", current_node)
		# We don't need to request children, they are already generated!

func _request_children_if_needed(node: Dictionary) -> void:
	if node["is_generated"] or node["is_generating"]:
		return
		
	node["is_generating"] = true
	var context = node["context_path"]
	AIManager.request_children(node, context)

func attach_children(parent_node: Dictionary, left_data: Dictionary, right_data: Dictionary) -> void:
	parent_node["is_generating"] = false
	parent_node["is_generated"] = true
	
	var next_turn = parent_node["turn_number"] + 1
	
	parent_node["left_child"] = {
		"narrative": left_data.get("narrative", "Error"),
		"left_choice": left_data.get("left_choice", "Error"),
		"right_choice": left_data.get("right_choice", "Error"),
		"left_child": null,
		"right_child": null,
		"is_generating": false,
		"is_generated": false,
		"turn_number": next_turn,
		"icon": left_data.get("icon", "card"),
		"context_path": parent_node["context_path"] + "\nChoice: " + parent_node["left_choice"] + "\nTurn " + str(next_turn) + ": " + left_data.get("narrative", "")
	}
	
	parent_node["right_child"] = {
		"narrative": right_data.get("narrative", "Error"),
		"left_choice": right_data.get("left_choice", "Error"),
		"right_choice": right_data.get("right_choice", "Error"),
		"left_child": null,
		"right_child": null,
		"is_generating": false,
		"is_generated": false,
		"turn_number": next_turn,
		"icon": right_data.get("icon", "card"),
		"context_path": parent_node["context_path"] + "\nChoice: " + parent_node["right_choice"] + "\nTurn " + str(next_turn) + ": " + right_data.get("narrative", "")
	}
	
	# Se o jogador estava esperando os filhos serem gerados, notifica só o estado de loading
	if current_node == parent_node:
		emit_signal("children_ready")

func get_full_story() -> String:
	var story = ""
	for state in history_stack:
		var node = state["node"]
		var dir = state["direction"]
		story += "Turn " + str(node["turn_number"]) + ":\n" + node["narrative"] + "\n"
		if dir == "left":
			story += "Player Choice: " + node["left_choice"] + "\n\n"
		else:
			story += "Player Choice: " + node["right_choice"] + "\n\n"
	
	# Add the final node
	if current_node:
		story += "Turn " + str(current_node["turn_number"]) + ":\n" + current_node["narrative"] + "\n"
	return story
