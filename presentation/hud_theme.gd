class_name HudTheme
extends RefCounted

## Dark slate + electric cyan/amber/crimson UI theme with CJK-safe SystemFont.

const BG_SLATE: Color = Color(0.055, 0.094, 0.125, 0.92)
const PANEL_BG: Color = Color(0.068, 0.112, 0.152, 0.90)
const PANEL_BORDER: Color = Color(0.0, 0.72, 0.88, 0.55)
const CYAN: Color = Color(0.0, 0.83, 1.0, 1.0)
const EMERALD: Color = Color(0.06, 0.73, 0.51, 1.0)
const AMBER: Color = Color(0.96, 0.62, 0.04, 1.0)
const CRIMSON: Color = Color(0.94, 0.27, 0.27, 1.0)
const TEXT_LIGHT: Color = Color(0.92, 0.96, 0.99, 1.0)
const TEXT_MUTED: Color = Color(0.64, 0.76, 0.84, 1.0)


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


static func make_panel_style(
	bg_color: Color = PANEL_BG,
	border_color: Color = PANEL_BORDER,
	radius: int = 8,
	border_w: int = 1
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


static func make_button_style(bg_color: Color, border_color: Color, radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


static func make_progress_fill(color: Color, radius: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	return sb


static func build_theme() -> Dictionary:
	var font: SystemFont = create_cjk_font()
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 13

	theme.set_color("font_color", "Label", TEXT_LIGHT)
	theme.set_color("font_color", "Button", TEXT_LIGHT)
	theme.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0))
	theme.set_color("font_disabled_color", "Button", Color(0.45, 0.52, 0.58))

	theme.set_stylebox("panel", "PanelContainer", make_panel_style())
	theme.set_stylebox("normal", "Button", make_button_style(Color(0.09, 0.16, 0.22, 0.95), Color(0.0, 0.72, 0.88, 0.55)))
	theme.set_stylebox("hover", "Button", make_button_style(Color(0.12, 0.25, 0.34, 0.98), Color(0.0, 0.90, 1.0, 0.90)))
	theme.set_stylebox("pressed", "Button", make_button_style(Color(0.05, 0.32, 0.42, 1.0), Color(0.25, 0.96, 1.0, 1.0)))
	theme.set_stylebox("disabled", "Button", make_button_style(Color(0.08, 0.10, 0.13, 0.65), Color(0.26, 0.32, 0.38, 0.45)))

	theme.set_stylebox("background", "ProgressBar", make_progress_fill(Color(0.04, 0.07, 0.10, 0.95), 4))
	theme.set_stylebox("fill", "ProgressBar", make_progress_fill(CYAN, 4))

	return {
		"theme": theme,
		"font": font,
	}
