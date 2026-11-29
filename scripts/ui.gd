class_name UI
extends RefCounted
## Small helpers to build a consistent UI in code.

const BG_TOP := Color("#1b2a6b")
const BG_BOTTOM := Color("#0e7c86")
const ACCENT := Color("#ffc93c")


static func background() -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, BG_TOP)
	g.set_color(1, BG_BOTTOM)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 8
	tex.height = 256
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r


static func button(text: String, color: Color = ACCENT, font_size: int = 40, min_size := Vector2(120, 100)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color("#2b1d00") if color.get_luminance() > 0.55 else Color.WHITE)
	b.add_theme_color_override("font_hover_color", b.get_theme_color("font_color"))
	b.add_theme_color_override("font_pressed_color", b.get_theme_color("font_color"))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		if state == "hover":
			sb.bg_color = color.lightened(0.08)
		elif state == "pressed":
			sb.bg_color = color.darkened(0.12)
		elif state == "disabled":
			sb.bg_color = Color(color.darkened(0.4), 0.5)
		elif state == "focus":
			sb.draw_center = false
		sb.set_corner_radius_all(28)
		sb.border_width_bottom = 0 if state == "focus" or state == "pressed" else 8
		sb.border_color = color.darkened(0.35)
		sb.content_margin_left = 24
		sb.content_margin_right = 24
		sb.anti_aliasing = true
		b.add_theme_stylebox_override(state, sb)
	b.pressed.connect(func(): Sfx.play("click"))
	return b


static func label(text: String, font_size: int, color: Color = Color.WHITE, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color("#10153a"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
