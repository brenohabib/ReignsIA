extends Control

# — Referências de nós —
@onready var card_pivot: Control = $CardPivot
@onready var card_panel: Panel = $CardPivot/CardPanel
@onready var icon_texture: TextureRect = $CardPivot/CardPanel/MarginContainer/CardContent/IconTexture
@onready var narrative_label: Label = $CardPivot/CardPanel/MarginContainer/CardContent/NarrativeLabel
@onready var left_choice_label: Label = $LeftChoiceLabel
@onready var right_choice_label: Label = $RightChoiceLabel
@onready var turn_label: Label = $TurnLabel
@onready var loading_label: Label = $LoadingLabel
@onready var tint_overlay: ColorRect = $CardPivot/CardPanel/TintOverlay

# — Constantes de drag —
const DRAG_THRESHOLD: float = 110.0
const CARD_ROTATION_FACTOR: float = 0.0025
const CHOICE_FADE_DISTANCE: float = 60.0
const SPRING_SPEED: float = 12.0

# — Estado de drag —
var is_dragging: bool = false
var drag_start_x: float = 0.0
var card_base_position: Vector2 = Vector2.ZERO
var current_offset: float = 0.0
var returning: bool = false

# — Estado do jogo —
var can_interact: bool = false

func _ready() -> void:
	GameManager.turn_updated.connect(_on_turn_updated)
	GameManager.children_ready.connect(_on_children_ready)
	GameManager.game_over.connect(_on_game_over)
	AIManager.ai_error_received.connect(_on_ai_error)
	
	# Centralizar o card manualmente (layout_mode = 0, sem âncoras)
	await get_tree().process_frame
	var vp = get_viewport_rect().size
	card_base_position = vp / 2.0 - card_pivot.pivot_offset
	card_pivot.position = card_base_position
	
	tint_overlay.modulate.a = 0.0
	
	# Inicia o jogo
	GameManager.reset_game()

func _on_turn_updated(node: Dictionary) -> void:
	turn_label.text = "Turno " + str(node["turn_number"]) + " / 10"
	narrative_label.text = node["narrative"]
	left_choice_label.text = "← " + node["left_choice"]
	right_choice_label.text = node["right_choice"] + " →"
	
	# Carregar ícone
	_load_icon(node.get("icon", "card"))
	
	# Garantir que o card entra sem interferência do estado de loading:
	# resetar visualmente antes da animação
	can_interact = false
	loading_label.visible = false
	card_panel.modulate.a = 1.0
	
	# 1º: animação de entrada (completa antes de continuar)
	await _animate_card_entrance()
	
	# 2º: só então aplica o estado de loading / pronto
	if node["is_generated"]:
		_set_loading(false)
	else:
		_set_loading(true)

func _load_icon(icon_name: String) -> void:
	var path = "res://Default (64px)/" + icon_name + ".png"
	var tex = load(path) if ResourceLoader.exists(path) else load("res://Default (64px)/card.png")
	icon_texture.texture = tex
	
	# Fade-in do ícone
	icon_texture.modulate.a = 0.0
	var tween = create_tween()
	tween.tween_property(icon_texture, "modulate:a", 1.0, 0.4).set_ease(Tween.EASE_OUT)

func _set_loading(loading: bool) -> void:
	can_interact = not loading
	loading_label.visible = loading
	if loading:
		card_panel.modulate.a = 1.0
	else:
		var tween = create_tween()
		tween.tween_property(card_panel, "modulate:a", 1.0, 0.3)

func _animate_card_entrance() -> void:
	card_pivot.position = card_base_position + Vector2(0, 40)
	card_pivot.modulate.a = 0.0
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(card_pivot, "position", card_base_position, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(card_pivot, "modulate:a", 1.0, 0.3)
	await tween.finished

func _input(event: InputEvent) -> void:
	# Teclado como fallback
	if event.is_action_pressed("ui_left"):
		_try_choose("left")
	elif event.is_action_pressed("ui_right"):
		_try_choose("right")
	elif event.is_action_pressed("ui_up"):
		GameManager.backtrack()
	
	# Mouse drag
	if event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _is_mouse_over_card(mb.global_position):
					is_dragging = true
					returning = false
					drag_start_x = mb.global_position.x
			else:
				if is_dragging:
					is_dragging = false
					_on_drag_released()
	
	if event is InputEventMouseMotion and is_dragging:
		var motion = event as InputEventMouseMotion
		current_offset = motion.global_position.x - drag_start_x
		_update_card_drag(current_offset)

func _is_mouse_over_card(mouse_pos: Vector2) -> bool:
	var rect = card_panel.get_global_rect()
	return rect.has_point(mouse_pos)

func _update_card_drag(offset: float) -> void:
	# Posição e rotação do card
	card_pivot.position = card_base_position + Vector2(offset, abs(offset) * 0.05)
	card_pivot.rotation = offset * CARD_ROTATION_FACTOR
	
	# Fade das labels de escolha
	var t = clamp(abs(offset) / DRAG_THRESHOLD, 0.0, 1.0)
	var ease_t = t * t
	
	# Tint de cor no overlay
	if offset < -10:
		tint_overlay.color = Color(0.8, 0.1, 0.1, 0.4)
		tint_overlay.modulate.a = ease_t
	elif offset > 10:
		tint_overlay.color = Color(0.1, 0.7, 0.3, 0.4)
		tint_overlay.modulate.a = ease_t
	else:
		tint_overlay.modulate.a = 0.0

func _on_drag_released() -> void:
	if current_offset < -DRAG_THRESHOLD:
		_try_choose("left")
	elif current_offset > DRAG_THRESHOLD:
		_try_choose("right")
	else:
		# Spring de retorno
		_spring_return()

func _spring_return() -> void:
	returning = true
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(card_pivot, "position", card_base_position, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	tween.tween_property(card_pivot, "rotation", 0.0, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SPRING)
	tween.tween_property(tint_overlay, "modulate:a", 0.0, 0.25)
	current_offset = 0.0

func _try_choose(direction: String) -> void:
	if not can_interact:
		_flash_loading()
		if current_offset != 0.0:
			_spring_return()
		return
	
	can_interact = false # Bloqueia novas interações imediatamente
	
	# Animar saída do card
	var tween = create_tween()
	tween.set_parallel(true)
	var exit_x = -600.0 if direction == "left" else 600.0
	tween.tween_property(card_pivot, "position", card_base_position + Vector2(exit_x, -30), 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.tween_property(card_pivot, "modulate:a", 0.0, 0.3)
	tween.tween_property(tint_overlay, "modulate:a", 0.0, 0.2)
	
	# Resetar rotação
	card_pivot.rotation = 0.0
	current_offset = 0.0
	
	await tween.finished
	GameManager.advance_turn(direction)

func _flash_loading() -> void:
	var tween = create_tween()
	tween.tween_property(loading_label, "modulate", Color(1, 0.3, 0.3), 0.15)
	tween.tween_property(loading_label, "modulate", Color(1, 1, 1), 0.3)

func _on_children_ready() -> void:
	_set_loading(false)

func _on_ai_error(error_msg: String) -> void:
	narrative_label.text = "Erro da IA: " + error_msg
	_set_loading(false)

func _on_game_over() -> void:
	get_tree().change_scene_to_file("res://scenes/EndScreen.tscn")
