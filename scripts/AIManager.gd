extends Node
signal children_generated(parent_node: Dictionary, left_data: Dictionary, right_data: Dictionary)
signal ai_error_received(error_message: String)
const API_URL_BASE = "https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-lite-latest:generateContent?key="
var api_key: String = "AIzaSyCmBy-lqgb7ZPHLeolWFTy0W8LaIR4IuSU"
var pending_requests: Dictionary = {}

# Lista de ícones disponíveis para a IA escolher
const AVAILABLE_ICONS = [
	"skull", "sword", "shield", "bow", "fire", "campfire", "award",
	"crown_a", "crown_b", "character", "character_lift", "character_place", "character_remove",
	"pawn", "pawn_left", "pawn_right", "pawn_up", "pawn_down",
	"book_open", "book_closed", "lock_open", "lock_closed",
	"flask_full", "flask_half", "flask_empty", "dollar", "pouch", "pouch_add", "pouch_remove",
	"hourglass", "hourglass_top", "hourglass_bottom",
	"structure_church", "structure_tower", "structure_house", "structure_gate",
	"structure_farm", "structure_wall", "structure_watchtower",
	"chess_king", "chess_queen", "chess_knight", "chess_bishop", "chess_rook", "chess_pawn",
	"flag_triangle", "flag_square",
	"dice_skull", "dice_sword", "dice_shield", "dice_question",
	"notepad_write", "notepad",
	"hand", "hand_cross", "hand_card",
	"suit_hearts", "suit_hearts_broken", "suit_spades", "suit_clubs", "suit_diamonds",
	"resource_apple", "resource_wheat", "resource_lumber", "resource_iron", "resource_wood",
	"puzzle", "spinner", "token", "card", "cards_fan",
	"direction_n", "direction_s", "direction_e", "direction_w",
	"exploding", "hexagon_question", "d20", "dice"
]

func _ready() -> void:
	pass

func _build_response_schema() -> Dictionary:
	var result_schema = {
		"type": "OBJECT",
		"properties": {
			"narrative": {"type": "STRING"},
			"left_choice": {"type": "STRING"},
			"right_choice": {"type": "STRING"},
			"icon": {"type": "STRING", "enum": AVAILABLE_ICONS}
		},
		"required": ["narrative", "left_choice", "right_choice", "icon"]
	}
	return {
		"type": "OBJECT",
		"properties": {
			"left_result": result_schema,
			"right_result": result_schema
		},
		"required": ["left_result", "right_result"]
	}

func request_children(parent_node: Dictionary, context: String) -> void:
	print("request")
	if api_key.is_empty():
		emit_signal("ai_error_received", "API Key is empty. Please set it in AIManager.gd.")
		return
		
	var http_request = HTTPRequest.new()
	add_child(http_request)
	http_request.request_completed.connect(self._on_request_completed.bind(http_request, parent_node))
	
	var url = API_URL_BASE + api_key
	
	var headers = [
		"Content-Type: application/json"
	]
	
	var system_prompt = "Você é o mestre de um jogo puramente narrativo. O jogo tem exatamente 10 turnos. " + \
		"Gere o 'left_result' (continuação da história se o jogador escolher a opção esquerda) e o 'right_result' " + \
		"(continuação se escolher a opção direita). Para cada um, escreva uma 'narrative' (máximo 250 caracteres), " + \
		"duas novas opções de ação simples ('left_choice' e 'right_choice', máximo 32 caracteres cada) e escolha o " + \
		"'icon' que melhor represente visualmente a cena narrada."
	
	var user_prompt = system_prompt + "\n\n" + \
		"Aqui está a história até o momento e a última decisão que o jogador precisa tomar:\n\n" + \
		context + "\n\n" + \
		"Opção Esquerda: " + parent_node["left_choice"] + "\n" + \
		"Opção Direita: " + parent_node["right_choice"] + "\n\n" + \
		"Gere o resultado (narrativa, 2 novas opções e ícone adequado) para caso ele escolha a Esquerda, e o resultado caso ele escolha a Direita."
		
	var body = {
		"contents": [
			{
				"role": "user",
				"parts": [
					{"text": user_prompt}
				]
			}
		],
		"generationConfig": {
			"responseMimeType": "application/json",
			"responseSchema": _build_response_schema(),
			"temperature": 0.7
		}
	}
	
	var json_body = JSON.stringify(body)
	var error = http_request.request(url, headers, HTTPClient.METHOD_POST, json_body)
	
	if error != OK:
		emit_signal("ai_error_received", "Failed to make HTTP request to Gemma.")

func _on_request_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http_request: HTTPRequest, parent_node: Dictionary) -> void:
	print("done")
	http_request.queue_free()
	
	if response_code != 200:
		emit_signal("ai_error_received", "API Error (Code " + str(response_code) + "): " + body.get_string_from_utf8())
		return
		
	var response_text = body.get_string_from_utf8()
	var json = JSON.parse_string(response_text)
	
	if json and json.has("candidates") and json["candidates"].size() > 0:
		var candidate = json["candidates"][0]
		if candidate.has("content") and candidate["content"].has("parts") and candidate["content"]["parts"].size() > 0:
			var text = candidate["content"]["parts"][0]["text"]
			
			# Gemma às vezes ignora o comando de não usar blocos markdown
			text = text.strip_edges()
			if text.begins_with("```json"):
				text = text.substr(7)
			if text.begins_with("```"):
				text = text.substr(3)
			if text.ends_with("```"):
				text = text.substr(0, text.length() - 3)
			text = text.strip_edges()
			
			var parsed_content = JSON.parse_string(text)
			
			if parsed_content and parsed_content.has("left_result") and parsed_content.has("right_result"):
				var left_data = parsed_content["left_result"]
				var right_data = parsed_content["right_result"]
				
				# Validar ícone — fallback para "card" se não reconhecido
				if not AVAILABLE_ICONS.has(left_data.get("icon", "")):
					left_data["icon"] = "card"
				if not AVAILABLE_ICONS.has(right_data.get("icon", "")):
					right_data["icon"] = "card"
				
				# Call GameManager to attach these
				GameManager.attach_children(parent_node, left_data, right_data)
				return
			
	emit_signal("ai_error_received", "Failed to parse JSON response correctly: " + response_text)
