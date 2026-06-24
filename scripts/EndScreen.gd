extends Control

@onready var summary_label: RichTextLabel = $VBoxContainer/ScrollContainer/SummaryLabel

func _ready() -> void:
	var final_node = GameManager.current_node
	var final_msg = ""
	
	if final_node:
		final_msg = "[b]MENSAGEM FINAL (Turno 10):[/b]\n" + final_node["narrative"] + "\n\n"
		final_msg += "[color=#7a6a50]━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━[/color]\n"
		final_msg += "[b]RESUMO DO CAMINHO ESCOLHIDO:[/b]\n"
		final_msg += "[color=#7a6a50]━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━[/color]\n\n"
	
	# Ativando bbcode para usar formatação rica
	summary_label.bbcode_enabled = true
	summary_label.text = final_msg + _format_story()
	
	# Animação de fade-in
	modulate.a = 0.0
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.6).set_ease(Tween.EASE_OUT)

func _format_story() -> String:
	var story = ""
	for state in GameManager.history_stack:
		var node = state["node"]
		var dir = state["direction"]
		story += "[color=#c8a87a][b]Turno " + str(node["turn_number"]) + ":[/b][/color]\n"
		story += node["narrative"] + "\n"
		if dir == "left":
			story += "[color=#f05535]↙ " + node["left_choice"] + "[/color]\n\n"
		else:
			story += "[color=#40cc66]↘ " + node["right_choice"] + "[/color]\n\n"
	
	# Nó final
	if GameManager.current_node:
		var node = GameManager.current_node
		story += "[color=#c8a87a][b]Turno " + str(node["turn_number"]) + " (Final):[/b][/color]\n"
		story += node["narrative"] + "\n"
	return story

func _on_restart_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
