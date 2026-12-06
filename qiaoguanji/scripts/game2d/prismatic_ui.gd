class_name PrismaticUI
extends RefCounted

const PAPER_INK = [Color("6c5140"), Color("355548"), Color("744e58"), Color("725627"), Color("61506b")]
const PEARL_LIGHT = [Color("efdcb3"), Color("c4ded3"), Color("e5bbb4"), Color("deb778"), Color("c7bbd8")]

static func nacre(phase: float, on_paper: bool = false) -> Color:
	var palette = PAPER_INK if on_paper else PEARL_LIGHT
	var position = fposmod(phase, 1.0) * palette.size()
	var step = floori(position)
	return palette[step].lerp(palette[(step + 1) % palette.size()], smoothstep(0.0, 1.0, position - step))

class PrismaticLabel extends Control:
	var text: String
	var font: Font
	var font_size: int
	var on_paper: bool
	var align_center: bool
	var glow_strength: float
	var time: float

	func setup(value: String, typeface: Font, px: int, paper: bool, centered: bool, glow: float):
		text = value
		font = typeface
		font_size = px
		on_paper = paper
		align_center = centered
		glow_strength = glow
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var measured = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		custom_minimum_size = measured + Vector2(4, 4)

	func _process(delta: float):
		time += delta
		queue_redraw()

	func _draw():
		if font == null or text.is_empty():
			return
		var measured = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var x = (size.x - measured.x) * 0.5 if align_center else 2.0
		var y = (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		for i in text.length():
			var glyph = text.substr(i, 1)
			var phase = time * 0.09 + float(i) / maxf(8.0, text.length())
			var color = PrismaticUI.nacre(phase, on_paper)
			if not on_paper:
				draw_string(font, Vector2(x, y + 1.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("14291f").lerp(Color(color, 0.2), glow_strength * 0.2))
			draw_string(font, Vector2(x, y), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
			x += font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x

class PrismaticDot extends Control:
	var time: float

	func _init():
		custom_minimum_size = Vector2(7, 7)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float):
		time += delta
		queue_redraw()

	func _draw():
		draw_circle(size * 0.5, 2.85, PrismaticUI.nacre(time * 0.12, true), true, -1, true)

class PrismaticGlowFrame extends Control:
	var time: float
	var frame: StyleBoxFlat
	var ornate: bool

	func setup(bg: Color = Color.TRANSPARENT, halo: float = 6.0, border: float = 2.0, sparkles: bool = true):
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		ornate = sparkles
		frame = StyleBoxFlat.new()
		frame.bg_color = bg
		frame.draw_center = bg.a > 0.01
		frame.set_corner_radius_all(4)
		frame.set_border_width_all(1 if border < 3.0 else 2)
		frame.shadow_color = Color(0.35, 0.27, 0.14, 0.10)
		frame.shadow_size = roundi(minf(3.0, halo))

	func _process(delta: float):
		time += delta
		queue_redraw()

	func _draw():
		if frame == null:
			return
		var tint = PrismaticUI.nacre(time * 0.11).lerp(Color("a6854f"), 0.62)
		frame.border_color = Color(tint, 0.75)
		draw_style_box(frame, Rect2(Vector2.ZERO, size))
		if ornate:
			for corner in [Vector2(4, 4), size - Vector2(4, 4)]:
				draw_circle(corner, 1.9, Color(tint, 0.87), true, -1, true)

class PrismaticButton extends Button:
	func setup(value: String, typeface: Font, px: int, callback: Callable):
		text = value
		set_meta("display_label", value)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		add_theme_font_override("font", typeface)
		add_theme_font_size_override("font_size", px)
		add_theme_color_override("font_color", Color("ebdab4"))
		add_theme_color_override("font_hover_color", Color("faf0d5"))
		add_theme_color_override("font_pressed_color", Color("ebdab4"))
		add_theme_stylebox_override("normal", _lacquer(Color("294739")))
		add_theme_stylebox_override("hover", _lacquer(Color("365545")))
		add_theme_stylebox_override("pressed", _lacquer(Color("1d3529")))
		pressed.connect(callback)

	func _lacquer(fill: Color) -> StyleBoxFlat:
		var style = StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = Color("af935b")
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		style.content_margin_left = 20
		style.content_margin_right = 20
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		return style

static func make_label(text: String, font: Font, px: int, on_paper: bool = true, center: bool = false, glow: float = 1.0) -> PrismaticLabel:
	var label = PrismaticLabel.new()
	label.setup(text, font, px, on_paper, center, glow)
	return label

static func make_dot() -> PrismaticDot:
	return PrismaticDot.new()

static func make_pill(text: String, font: Font, px: int, pad_x: float = 9.0, pad_y: float = 3.0, on_paper: bool = true) -> PanelContainer:
	var wrap = PanelContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var padding = StyleBoxEmpty.new()
	padding.content_margin_left = pad_x
	padding.content_margin_right = pad_x
	padding.content_margin_top = pad_y
	padding.content_margin_bottom = pad_y
	wrap.add_theme_stylebox_override("panel", padding)
	var frame = PrismaticGlowFrame.new()
	frame.setup(Color("efe4c8cc") if on_paper else Color("12281fe8"), 2.0, 1.0, false)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(frame)
	wrap.add_child(make_label(text, font, px, on_paper, true))
	return wrap

static func make_button(text: String, font: Font, px: int, callback: Callable) -> PrismaticButton:
	var button = PrismaticButton.new()
	button.setup(text, font, px, callback)
	return button

