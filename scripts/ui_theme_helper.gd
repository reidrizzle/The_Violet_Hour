class_name VioletUITheme
extends RefCounted
## Shared Cozy-Folk Horror StyleBox & accessibility helper for 800x450 viewport.

const THAI_FONT: Font = preload("res://assets/ui/thai_font.tres")

const COL_BG_DARK: Color = Color(0.075, 0.055, 0.075, 0.94)
const COL_BG_CARD: Color = Color(0.115, 0.088, 0.112, 0.94)
const COL_BG_SLOT: Color = Color(0.095, 0.075, 0.095, 0.90)
const COL_BG_HOVER: Color = Color(0.18, 0.135, 0.165, 0.96)
const COL_BG_ACTIVE: Color = Color(0.24, 0.165, 0.195, 0.98)

const COL_BORDER_BRASS: Color = Color(0.82, 0.70, 0.52, 0.75)
const COL_BORDER_DIM: Color = Color(0.55, 0.46, 0.38, 0.45)
const COL_BORDER_FOCUS: Color = Color(0.96, 0.85, 0.62, 1.0)
const COL_ACCENT_VIOLET: Color = Color(0.68, 0.44, 0.66, 1.0)
const COL_ACCENT_RED_DARKROOM: Color = Color(0.76, 0.24, 0.24, 1.0)
const COL_TEXT_MAIN: Color = Color(0.95, 0.91, 0.84, 1.0)
const COL_TEXT_MUTED: Color = Color(0.76, 0.70, 0.64, 0.92)
const COL_TEXT_GOLD: Color = Color(0.94, 0.80, 0.52, 1.0)
const COL_TEXT_OK: Color = Color(0.58, 0.84, 0.62, 1.0)
const COL_TEXT_WARN: Color = Color(0.94, 0.62, 0.36, 1.0)


static func make_panel_style(bg: Color = COL_BG_DARK, border: Color = COL_BORDER_BRASS, border_w: int = 1, radius: int = 2, shadow: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.02, 0.01, 0.02, 0.55)
	sb.shadow_size = shadow
	sb.shadow_offset = Vector2(2, 3)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func apply_button_styles(btn: Button, bg: Color = COL_BG_SLOT, border: Color = COL_BORDER_DIM) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", make_panel_style(bg, border, 1, 2, 2))
	btn.add_theme_stylebox_override("hover", make_panel_style(COL_BG_HOVER, COL_BORDER_BRASS, 1, 2, 3))
	btn.add_theme_stylebox_override("focus", make_panel_style(COL_BG_HOVER, COL_BORDER_FOCUS, 2, 2, 3))
	btn.add_theme_stylebox_override("pressed", make_panel_style(COL_BG_ACTIVE, COL_BORDER_FOCUS, 2, 2, 1))
	btn.add_theme_stylebox_override("disabled", make_panel_style(Color(0.06, 0.05, 0.06, 0.55), Color(0.35, 0.30, 0.28, 0.3), 1, 2, 0))
	btn.add_theme_font_override("font", THAI_FONT)
	btn.add_theme_color_override("font_color", COL_TEXT_MAIN)
	btn.add_theme_color_override("font_hover_color", COL_TEXT_GOLD)
	btn.add_theme_color_override("font_focus_color", COL_TEXT_GOLD)


static func style_label(lbl: Label, size_px: int = 13, color: Color = COL_TEXT_MAIN, text_scale: float = 1.0) -> void:
	if lbl == null:
		return
	lbl.add_theme_font_override("font", THAI_FONT)
	lbl.add_theme_font_size_override("font_size", maxi(10, int(round(float(size_px) * text_scale))))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.015, 0.02, 0.9))
	lbl.add_theme_constant_override("outline_size", 1)


static func style_richtext(rtl: RichTextLabel, size_px: int = 12, color: Color = COL_TEXT_MAIN, text_scale: float = 1.0) -> void:
	if rtl == null:
		return
	rtl.add_theme_font_override("normal_font", THAI_FONT)
	rtl.add_theme_font_size_override("normal_font_size", maxi(10, int(round(float(size_px) * text_scale))))
	rtl.add_theme_color_override("default_color", color)


static func get_anim_duration(base_sec: float, game_state: Node) -> float:
	if game_state != null and "reduce_motion" in game_state and bool(game_state.reduce_motion):
		return 0.04
	return base_sec
