class_name InspectOverlay2D
extends Control

signal closed

const ST = preload("res://scripts/game2d/scroll_theme.gd")
const PUI = preload("res://scripts/game2d/prismatic_ui.gd")

var app: Node
var item_wear: int = 1
var is_prismatic_item: bool = false
var pulse_time: float = 0.0
var tilt_target: Vector2 = Vector2.ZERO
var tilt_current: Vector2 = Vector2.ZERO
var artwork: TextureRect
var stage_box: Control

class AuraCanvas extends Control:
	func _draw():
		var center = size * 0.5
		var radius = minf(size.x, size.y) * 0.45
		for step in 12:
			var ratio = 1.0 - float(step) / 14.0
			draw_circle(center, radius * ratio, Color(0.08, 0.16, 0.13, 0.075), true, -1, true)


func setup_loot(owner: Node, item_kind: int, wear: int, actions: Array = [], milestone: String = ""):
	app = owner
	item_wear = wear
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var st: ShopState = app.state
	var tier = st.level_for(item_kind)
	var rarity = st.rarity_for(item_kind)
	var item_set = st.set_for_item(item_kind)
	is_prismatic_item = st.is_prismatic(item_kind)
	var unsellable = st.is_unsellable(item_kind)
	var paper_col = ST.paper_rarity_color(tier)
	var price = st.loot_price(item_kind, wear)
	var base_val = int(st.data.items[item_kind].v)
	var sell_bonus = float(st.synergy_bonuses().sell_bonus)

	var dim = ColorRect.new()
	dim.color = Color("050b16dc" if is_prismatic_item else "06130ed4")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if actions.is_empty():
				closed.emit())
	add_child(dim)

	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var frame = PanelContainer.new()
	frame.custom_minimum_size = Vector2(748, 452)
	frame.add_theme_stylebox_override("panel", ST.scroll_panel(42, 26))
	center.add_child(frame)

	var root_col = app.column(14)
	frame.add_child(root_col)

	var top_bar = app.row(12)
	var eyebrow_text = milestone if not milestone.is_empty() else "古玩鉴赏"
	var eyebrow: Control
	if is_prismatic_item:
		eyebrow = PUI.make_label(eyebrow_text, app.bold_font, 15, true, false, 1.15)
	else:
		eyebrow = app.label(eyebrow_text, 15 if not milestone.is_empty() else 13, ST.CINNABAR if not milestone.is_empty() else ST.INK_MUTED)
	eyebrow.name = "DiscoveryMilestone" if not milestone.is_empty() else "InspectionHeading"
	eyebrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(eyebrow)
	if actions.is_empty():
		top_bar.add_child(app.button("收起 [Esc]", func(): closed.emit(), true))
	root_col.add_child(top_bar)

	var split = app.row(24)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_child(split)

	stage_box = Control.new()
	stage_box.custom_minimum_size = Vector2(280, 280)
	stage_box.mouse_filter = Control.MOUSE_FILTER_PASS
	split.add_child(stage_box)

	var aura = AuraCanvas.new()
	aura.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_box.add_child(aura)

	artwork = TextureRect.new()
	artwork.texture = app.highres_texture("loot", item_kind)
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	artwork.custom_minimum_size = Vector2(214, 214)
	artwork.size = Vector2(214, 214)
	artwork.position = Vector2(33, 33)
	artwork.pivot_offset = Vector2(107, 107)
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var halo = RelicHalo2D.for_relic(tier, String(item_set.get("id", "")), true)
	if halo:
		stage_box.add_child(halo)
		halo.layout_at(artwork.position + artwork.pivot_offset, 276.0 if is_prismatic_item else 258.0)
	stage_box.add_child(artwork)

	if wear == 0 or is_prismatic_item:
		artwork.material = StageFX2D.relic_glint_material(is_prismatic_item)

	var info = app.column(10)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	split.add_child(info)

	# Title + Stamps (pure radiant rainbow calligraphy & light parchment pills — ZERO black boxes, ZERO red!)
	var title_row = app.row(10)
	if is_prismatic_item:
		var ptitle = PUI.make_label(st.data.items[item_kind].n, app.title_font, 40, true, false, 1.35)
		ptitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_row.add_child(ptitle)
		var ps1 = PUI.make_pill("✦ 炫彩孤品", app.bold_font, 13, 9.0, 4.0, true)
		ps1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_row.add_child(ps1)
		var ps2 = PUI.make_pill("天成完美", app.bold_font, 13, 9.0, 4.0, true)
		ps2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_row.add_child(ps2)
	else:
		var title = app.label(st.data.items[item_kind].n, 38, paper_col)
		title.add_theme_font_override("font", app.title_font)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_row.add_child(title)
		if wear == 0:
			var stamp = PanelContainer.new()
			stamp.add_theme_stylebox_override("panel", app.style(ST.CINNABAR, Color("f0cf96"), 4, 5))
			var sl = app.label("完美", 14, ST.CREAM)
			sl.add_theme_font_override("font", app.bold_font)
			stamp.add_child(sl)
			stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			title_row.add_child(stamp)
	info.add_child(title_row)

	# Subtitle Badge
	if is_prismatic_item:
		info.add_child(PUI.make_pill("炫彩 · 天成完美  ｜  绝世孤品 · 独立镇店特效 · 永久珍藏", app.bold_font, 12, 12.0, 6.0, true))
	else:
		var wear_note = "可入展柜凑套装特效" if wear == 0 else "仅完美品相可入展柜（可卖出或存珍藏簿）"
		var badge_lbl = app.label("%s · %s品相  ｜  %s" % [rarity.name, st.wear_name(wear), wear_note], 13, ST.CINNABAR if wear == 0 else paper_col)
		badge_lbl.add_theme_font_override("font", app.bold_font)
		var badge = PanelContainer.new()
		badge.add_theme_stylebox_override("panel", app.style(Color("d8c59e"), ST.CINNABAR if wear == 0 else paper_col, 5, 8))
		badge.add_child(badge_lbl)
		info.add_child(badge)

	# Stats & Set Info Card
	var stats_box = app.column(7)
	if unsellable:
		var r1 = app.row(12)
		var c1 = app.label("藏品估值", 14, ST.INK_MUTED)
		c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r1.add_child(c1)
		r1.add_child(PUI.make_label("无价之宝 · 不可售卖", app.bold_font, 18, true, false, 1.2))
		stats_box.add_child(r1)

		var r2 = app.row(12)
		var c2 = app.label("入柜独立特效", 14, ST.INK_MUTED)
		c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r2.add_child(c2)
		r2.add_child(PUI.make_label("【%s】独立生效" % String(item_set.get("bonus_name", "镇店特效")), app.bold_font, 14, true, false, 1.0))
		stats_box.add_child(r2)
		if not item_set.is_empty():
			stats_box.add_child(app.label(String(item_set.desc), 12, ST.INK, true))
	else:
		var r1 = app.row(12)
		var c1 = app.label("当前可售价格" + ("（含展柜 +%d%%）" % roundi(sell_bonus * 100.0) if sell_bonus > 0.0 else ""), 14, ST.INK_MUTED)
		c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r1.add_child(c1)
		var p1 = app.label(str(price), 21, ST.CINNABAR)
		p1.add_theme_font_override("font", app.bold_font)
		r1.add_child(app.coins_row(p1, 19))
		stats_box.add_child(r1)

		var r2 = app.row(12)
		var c2 = app.label("完美基准估值", 14, ST.INK_MUTED)
		c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r2.add_child(c2)
		r2.add_child(app.coins_row(app.label(str(base_val), 15, ST.INK), 15))
		stats_box.add_child(r2)

		if not item_set.is_empty():
			var set_line = "所属套装：【%s】（%s · 集齐 %d 件完美入柜激活：%s）" % [
				item_set.name,
				String(item_set.get("theme", "")),
				item_set.items.size(),
				item_set.desc,
			]
			stats_box.add_child(app.label(set_line, 12, ST.CINNABAR if wear == 0 else ST.INK_MUTED, true))
	stats_box.add_child(app.label("账簿累计开出：%d 件" % int(st.s.found[item_kind]), 12, ST.INK_MUTED))

	if is_prismatic_item:
		var spanel = PanelContainer.new()
		var sb = StyleBoxEmpty.new()
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 11
		sb.content_margin_bottom = 11
		spanel.add_theme_stylebox_override("panel", sb)
		var sframe = PUI.PrismaticGlowFrame.new()
		sframe.setup(Color("e6dcc4d8"), 5.0, 2.0, false)
		sframe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		spanel.add_child(sframe)
		spanel.add_child(stats_box)
		info.add_child(spanel)
	else:
		info.add_child(app.panel(stats_box, Color("b48c58"), Color("d9c7a1"), 11))

	if not actions.is_empty():
		var act_row = app.row(10)
		for a in actions:
			var is_sec = bool(a.get("secondary", false))
			var b: Button
			if is_prismatic_item and not is_sec:
				b = PUI.make_button(a.label, app.bold_font, 15, a.cb)
			else:
				b = app.button(a.label, a.cb, is_sec)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			act_row.add_child(b)
		info.add_child(act_row)

	frame.scale = Vector2(0.92, 0.92)
	frame.modulate.a = 0.0
	var tw = create_tween()
	tw.set_parallel(true)
	tw.tween_property(frame, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(frame, "modulate:a", 1.0, 0.15)

func _process(delta):
	pulse_time += delta
	if is_instance_valid(artwork) and is_instance_valid(stage_box):
		var local_mouse = stage_box.get_local_mouse_position()
		var rect = Rect2(Vector2.ZERO, stage_box.size)
		if rect.has_point(local_mouse):
			tilt_target = (local_mouse / stage_box.size) * 2.0 - Vector2.ONE
		else:
			tilt_target = Vector2(sin(pulse_time * 1.1) * 0.22, cos(pulse_time * 0.9) * 0.18)
		tilt_current = tilt_current.lerp(tilt_target, minf(1.0, delta * 7.0))
		artwork.rotation = tilt_current.x * 0.12
		var wobble_x = sin(pulse_time * 18.0) * 1.5 if item_wear == 2 and pulse_time < 0.6 else 0.0
		artwork.position = Vector2(33 + wobble_x, 33) + Vector2(tilt_current.x * 7.0, tilt_current.y * 5.0 + sin(pulse_time * 2.2) * 4.0)
		var breathe = 1.0 + sin(pulse_time * 2.0) * 0.02
		artwork.scale = Vector2(breathe, breathe)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		closed.emit()
		get_viewport().set_input_as_handled()
