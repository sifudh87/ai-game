class_name JarHoverCard
extends PanelContainer

const ST = preload("res://scripts/game2d/scroll_theme.gd")
const PUI = preload("res://scripts/game2d/prismatic_ui.gd")

var app: Node
var body: VBoxContainer
var current_jar: int = -1

func setup(owner: Node):
	app = owner
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_theme_stylebox_override("panel", ST.scroll_panel(38, 25))

	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)

func show_for_jar(jar_kind: int, jar_rect: Rect2, viewport_size: Vector2):
	current_jar = jar_kind
	_rebuild(jar_kind)
	visible = true
	reset_size()
	var card_sz = get_combined_minimum_size()
	size = card_sz
	var jar_cx = jar_rect.position.x + jar_rect.size.x * 0.5
	var top_clearance = jar_rect.position.y - 68.0
	if top_clearance >= card_sz.y + 8.0:
		var x = clampf(jar_cx - card_sz.x * 0.5, 16.0, viewport_size.x - card_sz.x - 16.0)
		var y = jar_rect.position.y - card_sz.y - 10.0
		position = Vector2(x, y)
	else:
		var place_right = jar_cx < viewport_size.x * 0.5
		var x = (jar_rect.end.x + 26.0) if place_right else (jar_rect.position.x - card_sz.x - 18.0)
		x = clampf(x, 16.0, viewport_size.x - card_sz.x - 16.0)
		var y = clampf(68.0, 68.0, viewport_size.y - card_sz.y - 16.0)
		position = Vector2(x, y)

func hide_card():
	current_jar = -1
	visible = false

func _rebuild(jar_kind: int):
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()

	var st: ShopState = app.state
	var jar = st.data.jars[jar_kind]
	var count = int(st.s.jar_counts[jar_kind])
	var active_h = st.active_hammer()
	var bonuses = st.synergy_bonuses()

	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title = Label.new()
	title.text = "%s  鉴宝谱" % jar.n
	title.add_theme_font_override("font", app.title_font)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", ST.CINNABAR)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(title)
	head.add_child(_lbl("库存 %d 只 · 进货率 %s" % [count, ShopState.format_percent(st.stock_probability(jar_kind))], 12, ST.INK if count > 0 else ST.INK_MUTED, true))
	body.add_child(head)

	var rule1 = ColorRect.new()
	rule1.color = ST.RULE_RED
	rule1.custom_minimum_size = Vector2(0, 1)
	rule1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(rule1)

	var active_row = HBoxContainer.new()
	active_row.add_theme_constant_override("separation", 8)
	active_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if active_h >= 0:
		var h_icon = TextureRect.new()
		h_icon.texture = app.item_texture("hammer", active_h)
		h_icon.custom_minimum_size = Vector2(20, 20)
		h_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		active_row.add_child(h_icon)
		var hname: String = st.data.hammers[active_h].n
		var status = "%s · 超出等级" % hname
		if st.hammer_matches_jar(jar_kind, active_h):
			var cost = st.strike_wear(jar_kind, active_h)
			status = "%s · 每击耗 %d 耐久" % [hname, cost]
			if not st.has_strike_durability(jar_kind, active_h):
				status += "（不足）"
		active_row.add_child(_lbl(status, 13, ST.CINNABAR, true))
	else:
		active_row.add_child(_lbl("暂无可用锤子 — 请在下方锤架购置新锤", 13, ST.CINNABAR, true))

	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active_row.add_child(spacer)

	for q in 4:
		var hname: String = st.data.hammers[q].n
		var chance = st.break_probability(jar_kind, q)
		var rate_text = "%s · 跨级" % ShopState.format_percent(chance) if chance > 0.0 and jar_kind > q else ShopState.format_percent(chance)
		if chance == 0.0:
			rate_text = "不可敲"
		active_row.add_child(_lbl("%s %s" % [hname.left(1), rate_text], 11, ST.CINNABAR if q == active_h else ST.INK_MUTED, q == active_h))
	body.add_child(active_row)
	var fallback = st.usable_hammer_for_jar(jar_kind)
	if fallback >= 0 and not st.strike_error(jar_kind, active_h).is_empty():
		body.add_child(_lbl("点击罐子可换成%s" % st.data.hammers[fallback].n, 12, ST.CINNABAR, true))

	# Rarity tier summary bar (Prismatic renders as pure glowing rainbow text on parchment — NO black box!)
	var tier_row = HBoxContainer.new()
	tier_row.add_theme_constant_override("separation", 10)
	tier_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for tinfo in st.jar_tier_probabilities(jar_kind):
		var tier_idx = int(tinfo.tier)
		var is_pris = bool(st.data.rarities[tier_idx].get("prismatic", false))
		if is_pris:
			tier_row.add_child(PUI.make_label("%s %s" % [tinfo.name, ShopState.format_percent(tinfo.prob)], app.bold_font, 11, true, false, 1.15))
		else:
			tier_row.add_child(_lbl("%s %s" % [tinfo.name, ShopState.format_percent(tinfo.prob)], 11, ST.paper_rarity_color(tier_idx), true))
	body.add_child(tier_row)

	var rule2 = ColorRect.new()
	rule2.color = Color("b69c72aa")
	rule2.custom_minimum_size = Vector2(0, 1)
	rule2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(rule2)

	# SET PROBABILITY TABLE ONLY (no cluttered per-item probabilities, no black boxes!)
	var set_entries = st.jar_set_probabilities(jar_kind)
	var cols = 2 if set_entries.size() <= 6 else 3
	var grid = GridContainer.new()
	var prismatic_name = ""
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for e in set_entries:
		var is_pris = bool(e.prismatic)
		var tier_idx = int(e.tier)
		var rname: String = st.data.rarities[tier_idx].name
		var cell = HBoxContainer.new()
		cell.add_theme_constant_override("separation", 5)
		cell.custom_minimum_size.x = 246 if cols == 2 else 188
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if is_pris:
			prismatic_name = String(e.name)
			cell.add_child(PUI.make_dot())
			var pnl = PUI.make_label("[%s]%s(独立)" % [rname, e.name], app.bold_font, 11, true, false, 1.15)
			pnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_child(pnl)
			cell.add_child(PUI.make_label(ShopState.format_percent(e.prob), app.bold_font, 11, true, false, 1.05))
		else:
			var rcol = ST.paper_rarity_color(tier_idx)
			var dot = ColorRect.new()
			dot.color = rcol
			dot.custom_minimum_size = Vector2(6, 6)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(dot)
			var nm = _lbl("[%s]%s(%d件)" % [rname, e.name, int(e.item_count)], 11, rcol, true)
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_child(nm)
			cell.add_child(_lbl(ShopState.format_percent(e.prob), 11, ST.INK, true))
		grid.add_child(cell)
	body.add_child(grid)

	if not prismatic_name.is_empty():
		body.add_child(PUI.make_label("✦ 黑曜罐专属炫彩孤品【%s】· 不可售卖 · 必出完美 · 展柜独立镇店特效" % prismatic_name, app.bold_font, 11, true, false, 1.05))

	var wp = st.jar_wear_probabilities(jar_kind)
	var bonus_note = " · 套装完美加成中" if float(bonuses.perfect_boost) > 0.0 else ""
	body.add_child(_lbl("%s综合品相：完美 %s · 微瑕 %s · 破损 %s（越珍稀越难得完美%s）" % [
		jar.n,
		ShopState.format_percent(wp[0]),
		ShopState.format_percent(wp[1]),
		ShopState.format_percent(wp[2]),
		bonus_note,
	], 11, ST.CINNABAR if jar_kind >= 3 or float(bonuses.perfect_boost) > 0.0 else ST.INK_MUTED, jar_kind >= 3))

func _lbl(text: String, px: int, color: Color, bold: bool = false) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_override("font", app.bold_font if bold else app.ui_font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
