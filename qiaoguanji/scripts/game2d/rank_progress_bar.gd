class_name RankProgressBar
extends Control

const ST = preload("res://scripts/game2d/scroll_theme.gd")

var ui_font: Font
var bold_font: Font
var titles: Array[String] = []
var current_index: int = 0
var next_fraction: float = 0.0

func setup(rows: Array, cur_idx: int, frac_to_next: float, regular_f: Font, bold_f: Font):
	titles.clear()
	for r in rows:
		titles.append(String(r[0]))
	current_index = clampi(cur_idx, 0, maxi(0, titles.size() - 1))
	next_fraction = clampf(frac_to_next, 0.0, 1.0)
	ui_font = regular_f
	bold_font = bold_f
	custom_minimum_size = Vector2(0, 56)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw():
	var n = titles.size()
	if n < 2 or size.x < 80.0:
		return

	var pad_x = 34.0
	var track_y = 18.0
	var track_h = 6.0
	var span_w = maxf(1.0, size.x - pad_x * 2.0)
	var seg_w = span_w / float(n - 1)

	# 1. Parchment track groove
	var groove_rect = Rect2(pad_x, track_y - track_h * 0.5, span_w, track_h)
	draw_rect(groove_rect, Color("c4b18a"), true)
	draw_rect(groove_rect, Color("8a663caa"), false, 1.0)

	# 2. Filled lacquer progress up to current rank + partial fraction toward next rank
	var total_steps = float(current_index) + (next_fraction if current_index < n - 1 else 0.0)
	var fill_w = clampf(total_steps * seg_w, 0.0, span_w)
	if fill_w > 0.5:
		var fill_rect = Rect2(pad_x, track_y - track_h * 0.5, fill_w, track_h)
		draw_rect(fill_rect, ST.CINNABAR, true)
		# Subtle top gold highlight along filled track
		draw_line(
			Vector2(pad_x, track_y - track_h * 0.5 + 1.0),
			Vector2(pad_x + fill_w, track_y - track_h * 0.5 + 1.0),
			Color("e8b95a99"),
			1.2,
			true
		)

	# 3. Live progress tip bead (when progressing between current rank and next rank)
	if current_index < n - 1 and next_fraction > 0.02 and next_fraction < 0.98:
		var tip_x = pad_x + fill_w
		draw_circle(Vector2(tip_x, track_y), 6.0, Color("d4982a55"))
		draw_circle(Vector2(tip_x, track_y), 3.6, Color("c94a29"))
		draw_arc(Vector2(tip_x, track_y), 3.8, 0.0, TAU, 18, Color("fff3d4"), 1.2, true)

	# 4. Milestone seal nodes & title labels
	for i in n:
		var cx = pad_x + float(i) * seg_w
		var center = Vector2(cx, track_y)
		var is_cur = (i == current_index)
		var is_done = (i < current_index)
		var is_next = (i == current_index + 1)

		if is_cur:
			draw_circle(center, 9.2, Color("a62b2238"))
			draw_circle(center, 6.8, ST.CINNABAR)
			draw_arc(center, 6.8, 0.0, TAU, 24, Color("f6e6be"), 1.5, true)
			draw_circle(center, 2.3, Color("f6e6be"))
		elif is_done:
			draw_circle(center, 5.4, Color("267346"))
			draw_arc(center, 5.4, 0.0, TAU, 20, Color("f6e6be"), 1.2, true)
		elif is_next:
			draw_circle(center, 5.6, Color("efe3c6"))
			draw_arc(center, 5.6, 0.0, TAU, 20, ST.CINNABAR, 1.8, true)
		else:
			draw_circle(center, 4.4, Color("dfd0ad"))
			draw_arc(center, 4.4, 0.0, TAU, 18, Color("8a663cbb"), 1.2, true)

		var font: Font = bold_font if (is_cur or is_next) else ui_font
		var fsize = 11
		var col: Color
		if is_cur:
			col = ST.CINNABAR
		elif is_done:
			col = Color("1f6f3c")
		elif is_next:
			col = ST.INK
		else:
			col = ST.INK_MUTED

		var text_str = titles[i]
		var str_sz = font.get_string_size(text_str, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var tx = clampf(cx - str_sz.x * 0.5, 2.0, size.x - str_sz.x - 2.0)
		draw_string(font, Vector2(tx, 46.0), text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
