class_name HudTheme
extends RefCounted

## Cold Precision German Instrument Theme (Leica M11-P / NX2000) + iOS 27 Liquid Glass helpers.

const C_BLACK: Color = Color("000000")
const C_TILE_BG: Color = Color("050608")
const C_CARD_BG: Color = Color("0C0F14")
const C_SLATE: Color = Color("4C5E6C")
const C_SLATE_EDGE: Color = Color("A2B3C0")
const C_TILE_EDGE: Color = Color("7D868F")
const C_HAIRLINE: Color = Color("282B30")
const C_WHITE: Color = Color("F4F6F8")
const C_GRAY: Color = Color("D0D6DC")
const C_DIM: Color = Color("767D85")
const C_RED: Color = Color("E2001A")
const C_GREEN: Color = Color("45D882")
const C_CAL_GREEN: Color = Color("7CB898")
const C_AMBER: Color = Color("FFB41E")

# Legacy aliases kept for any existing references
const PANEL_BG: Color = Color(0.047, 0.059, 0.078, 0.72)
const PANEL_BORDER: Color = Color(0.490, 0.525, 0.561, 0.55)
const CYAN: Color = C_SLATE_EDGE
const EMERALD: Color = C_GREEN
const AMBER: Color = C_AMBER
const CRIMSON: Color = C_RED
const TEXT_LIGHT: Color = C_WHITE
const TEXT_MUTED: Color = C_DIM

const LIQUID_GLASS_SHADER_PATH: String = "res://presentation/shaders/liquid_glass.gdshader"
const COLD_DESAT_SHADER_PATH: String = "res://presentation/shaders/cold_desat.gdshader"

static var _tex_cache: Dictionary = {}
static var _glass_shader: Shader = null
static var _desat_shader: Shader = null


static func create_cjk_font() -> SystemFont:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei",
		"PingFang SC",
		"Noto Sans CJK SC",
		"Segoe UI",
		"SimHei",
		"Sans-Serif",
	])
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return sf


static func load_icon_tex(filename: String) -> Texture2D:
	if _tex_cache.has(filename):
		return _tex_cache[filename] as Texture2D

	var res_path: String = "res://assets/icons/" + filename
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_tex_cache[filename] = tex
			return tex

	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is Texture2D:
			_tex_cache[filename] = loaded
			return loaded as Texture2D
	return null


static func get_liquid_glass_shader() -> Shader:
	if _glass_shader == null and ResourceLoader.exists(LIQUID_GLASS_SHADER_PATH):
		var res: Resource = load(LIQUID_GLASS_SHADER_PATH)
		if res is Shader:
			_glass_shader = res as Shader
	return _glass_shader


static func get_cold_desat_shader() -> Shader:
	if _desat_shader == null and ResourceLoader.exists(COLD_DESAT_SHADER_PATH):
		var res: Resource = load(COLD_DESAT_SHADER_PATH)
		if res is Shader:
			_desat_shader = res as Shader
	return _desat_shader


static func make_glass_panel(
	rect_pos: Vector2,
	rect_size: Vector2,
	corner_radius: float = 16.0,
	blur_radius: float = 5.5,
	tint: Color = Color(0.047, 0.059, 0.078, 0.68),
	refract: float = 0.008
) -> ColorRect:
	var cr := ColorRect.new()
	cr.position = rect_pos
	cr.size = rect_size
	cr.color = tint
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: Shader = get_liquid_glass_shader()
	if sh != null:
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("panel_size", rect_size)
		mat.set_shader_parameter("corner_radius", corner_radius)
		mat.set_shader_parameter("blur_radius", blur_radius)
		mat.set_shader_parameter("refract_strength", refract)
		mat.set_shader_parameter("tint_color", tint)
		cr.material = mat
	return cr


static func make_desat_material(desat_amount: float = 0.65, brightness: float = 0.72) -> ShaderMaterial:
	var sh: Shader = get_cold_desat_shader()
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("desat", desat_amount)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("cool_tint", Vector3(0.84, 0.90, 0.98))
	return mat


static func make_panel_style(
	bg_color: Color = PANEL_BG,
	border_color: Color = C_HAIRLINE,
	radius: int = 12,
	border_w: int = 1
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func make_button_style(bg_color: Color, border_color: Color, radius: int = 8, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


static func make_progress_fill(color: Color, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	return sb


static func build_theme() -> Dictionary:
	var font: SystemFont = create_cjk_font()
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 12

	theme.set_color("font_color", "Label", C_WHITE)
	theme.set_color("font_color", "Button", C_WHITE)
	theme.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0))
	theme.set_color("font_disabled_color", "Button", Color(0.42, 0.45, 0.49))

	theme.set_stylebox("panel", "PanelContainer", make_panel_style(Color(0.047, 0.059, 0.078, 0.80), C_HAIRLINE, 10, 1))
	theme.set_stylebox("normal", "Button", make_button_style(Color(0.05, 0.06, 0.08, 0.82), C_HAIRLINE, 8, 1))
	theme.set_stylebox("hover", "Button", make_button_style(Color(0.18, 0.23, 0.28, 0.92), C_SLATE_EDGE, 8, 1))
	theme.set_stylebox("pressed", "Button", make_button_style(C_SLATE, C_WHITE, 8, 1))
	theme.set_stylebox("disabled", "Button", make_button_style(Color(0.04, 0.05, 0.06, 0.55), Color(0.16, 0.17, 0.19, 0.55), 8, 1))

	theme.set_stylebox("background", "ProgressBar", make_progress_fill(Color(0.03, 0.04, 0.05, 0.95), 2))
	theme.set_stylebox("fill", "ProgressBar", make_progress_fill(C_SLATE_EDGE, 2))

	return {
		"theme": theme,
		"font": font,
	}
