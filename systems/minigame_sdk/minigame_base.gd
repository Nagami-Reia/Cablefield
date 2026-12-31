class_name MiniGameBase
extends Control

## Abstract base class for embedded playable mini-games inside the Laptop and Smartphone frames.

signal score_earned(points: int, cash: int, energy: float)
signal status_changed(text: String)

var device_id: String = "laptop"
var font: Font = null
var game_score: int = 0
var best_score: int = 0
var is_focused: bool = false
var is_hidden: bool = false
var is_powered: bool = true
var perf_scale: float = 1.0
var ping_ms: float = 45.0
var packet_loss: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	if font == null:
		font = ThemeDB.fallback_font


func setup(dev_id: String) -> void:
	device_id = dev_id
	restart_game()


func set_font(custom_font: Font) -> void:
	if custom_font != null:
		font = custom_font
	queue_redraw()


func set_focused(flag: bool) -> void:
	is_focused = flag
	queue_redraw()


func set_hidden(flag: bool) -> void:
	is_hidden = flag
	queue_redraw()


func sync_environment(powered: bool, p_scale: float, ping: float, loss: float) -> void:
	is_powered = powered
	perf_scale = clampf(p_scale, 0.0, 1.0)
	ping_ms = maxf(0.0, ping)
	packet_loss = clampf(loss, 0.0, 1.0)
	queue_redraw()


func handle_key_input(_event: InputEventKey) -> bool:
	return false


func step_game(_dt: float) -> void:
	pass


func restart_game() -> void:
	game_score = 0
	queue_redraw()


func _award_score(points: int, cash_gain: int, energy_gain: float) -> void:
	game_score += points
	if game_score > best_score:
		best_score = game_score
	score_earned.emit(points, cash_gain, energy_gain)
	queue_redraw()


func _draw_text_safe(
	pos: Vector2,
	text: String,
	size_px: int,
	color: Color,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	width: float = -1.0
) -> void:
	var use_font: Font = font if font != null else ThemeDB.fallback_font
	draw_string(use_font, pos, text, align, width, size_px, color)
