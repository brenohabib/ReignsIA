extends Node

func _ready() -> void:
	var dir = DirAccess.open("user://")
	if not dir.dir_exists("stories"):
		dir.make_dir("stories")

func log_full_path(history_stack: Array) -> void:
	var timestamp = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path = "user://stories/story_run_" + timestamp + ".txt"
	var file = FileAccess.open(path, FileAccess.WRITE)
	
	if file:
		file.store_string("=== Final Story Path ===\n\n")
		
		for state in history_stack:
			var node = state["node"]
			var dir = state["direction"]
			file.store_string("Turno %d:\n%s\n" % [node["turn_number"], node["narrative"]])
			if dir == "left":
				file.store_string("Escolha do Jogador: %s\n\n" % node["left_choice"])
			else:
				file.store_string("Escolha do Jogador: %s\n\n" % node["right_choice"])
		
		# Add the final state (Turn 10)
		if GameManager.current_node:
			var last_node = GameManager.current_node
			file.store_string("Turno %d (Final):\n%s\n\n" % [last_node["turn_number"], last_node["narrative"]])
			
		file.close()
