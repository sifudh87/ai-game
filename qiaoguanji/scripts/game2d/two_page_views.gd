class_name TwoPageViews
extends Control

const ST = preload("res://scripts/game2d/scroll_theme.gd")
const PUI = preload("res://scripts/game2d/prismatic_ui.gd")

const BG_PATHS = {
	"main": "res://assets/art2d/backgrounds/bg_main_5jars.png",
	"gallery": "res://assets/art2d/backgrounds/bg_gallery.png",
}

const JAR_XS = [0.236, 0.368, 0.500, 0.632, 0.764]
const JAR_BASE_Y = 0.654

class GroundedJarSlot extends Control:
	signal jar_clicked(jar_kind: int, slot_ctrl: Control)
	signal jar_hovered(jar_kind: int, slot_ctrl: Control)
	signal jar_unhovered(jar_kind: int)

	var jar_kind: int = 0
	var count: int = 0
	var jar_color: Color = Color("e0ba6c")
	var jar_tex: Texture2D
	var hammer_tex: Texture2D
	var hovered: bool = false
	var sprite_node: TextureRect
	var hammer_preview: TextureRect
	var hover_tween: Tween
	var wobble_tween: Tween
	var base_sprite_pos: Vector2 = Vector2.ZERO
	var pulse_t: float = 0.0

	func init_jar(kind: int, cnt: int, col: Color, tex: Texture2D, h_tex: Texture2D):
		jar_kind = kind
		count = cnt
		jar_color = col
		jar_tex = tex
		hammer_tex = h_tex
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		sprite_node = TextureRect.new()
		sprite_node.texture = tex
		sprite_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(sprite_node)

		hammer_preview = TextureRect.new()
		hammer_preview.texture = h_tex
		hammer_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hammer_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hammer_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hammer_preview.visible = false
		add_child(hammer_preview)

		_apply_visual_state()
		mouse_entered.connect(_on_enter)
		mouse_exited.connect(_on_exit)
		resized.connect(_layout)
		set_process(true)
		call_deferred("_layout")

	func _layout():
		var w = size.x
		var h = size.y
		var sp_sz = minf(w * 0.90, h * 0.86)
		sprite_node.size = Vector2(sp_sz, sp_sz)
		base_sprite_pos = Vector2((w - sp_sz) * 0.5, h - sp_sz - h * 0.08)
		sprite_node.position = base_sprite_pos
		sprite_node.pivot_offset = Vector2(sp_sz * 0.5, sp_sz * 0.85)

		var h_sz = sp_sz * 0.56
		hammer_preview.size = Vector2(h_sz, h_sz)
		hammer_preview.pivot_offset = Vector2(h_sz * 0.25, h_sz * 0.80)
		hammer_preview.position = Vector2(w * 0.60, base_sprite_pos.y + sp_sz * 0.16)
		hammer_preview.rotation = 0.26
		hammer_preview.modulate = Color(1.12, 1.07, 0.98, 1.0)

	func _apply_visual_state():
		if count > 0:
			sprite_node.modulate = Color(0.97, 0.93, 0.86, 1.0)
		else:
			sprite_node.modulate = Color(0.55, 0.62, 0.58, 0.30)

	func _process(delta):
		if hovered:
			pulse_t += delta
			if hammer_preview.visible:
				hammer_preview.rotation = 0.26 + sin(pulse_t * 5.0) * 0.09
			queue_redraw()

	func _draw():
		var w = size.x
		var h = size.y
		var cx = w * 0.5
		var base_y = h * 0.90
		var shadow_alpha = 1.0 if count > 0 else 0.28

		if hovered and count > 0:
			var cone = PackedVector2Array([
				Vector2(cx - w * 0.24, 0.0),
				Vector2(cx + w * 0.24, 0.0),
				Vector2(cx + w * 0.46, base_y + 10.0),
				Vector2(cx - w * 0.46, base_y + 10.0),
			])
			draw_colored_polygon(cone, Color(0.96, 0.82, 0.52, 0.075))

		for step in 5:
			var frac = 1.0 - float(step) * 0.16
			var a = (0.10 + float(step) * 0.085) * shadow_alpha
			_draw_ellipse(Vector2(cx, base_y + 3.5 - float(step) * 0.8), w * 0.43 * frac, h * 0.072 * frac, Color(0.02, 0.03, 0.02, a))

		if count > 0:
			var refl_a = 0.14 if hovered else 0.06
			_draw_ellipse(Vector2(cx, base_y + 5.0), w * 0.34, h * 0.048, Color(jar_color.r, jar_color.g, jar_color.b, refl_a))

	func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color):
		var pts = PackedVector2Array()
		for i in 32:
			var a = TAU * float(i) / 32.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col)

	func _on_enter():
		hovered = true
		if count > 0 and hammer_tex != null:
			hammer_preview.visible = true
		if hover_tween and hover_tween.is_running():
			hover_tween.kill()
		hover_tween = create_tween().bind_node(self)
		var target_scale = Vector2(1.045, 1.045) if count > 0 else Vector2(1.02, 1.02)
		hover_tween.tween_property(sprite_node, "scale", target_scale, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if count > 0:
			hover_tween.parallel().tween_property(sprite_node, "modulate", Color(1.05, 1.00, 0.92, 1.0), 0.12)
		queue_redraw()
		jar_hovered.emit(jar_kind, self)

	func _on_exit():
		hovered = false
		hammer_preview.visible = false
		if hover_tween and hover_tween.is_running():
			hover_tween.kill()
		hover_tween = create_tween().bind_node(self)
		hover_tween.tween_property(sprite_node, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if count > 0:
			hover_tween.parallel().tween_property(sprite_node, "modulate", Color(0.97, 0.93, 0.86, 1.0), 0.12)
		queue_redraw()
		jar_unhovered.emit(jar_kind)

	func play_windup_brace():
		if wobble_tween and wobble_tween.is_running():
			wobble_tween.kill()
		wobble_tween = create_tween().bind_node(self)
		wobble_tween.tween_property(sprite_node, "scale", Vector2(1.03, 0.97), 0.10)

	func play_hit_wobble():
		if wobble_tween and wobble_tween.is_running():
			wobble_tween.kill()
		wobble_tween = create_tween().bind_node(self)
		wobble_tween.tween_property(sprite_node, "scale", Vector2(1.12, 0.88), 0.045)
		wobble_tween.parallel().tween_property(sprite_node, "rotation", 0.13, 0.045)
		wobble_tween.tween_property(sprite_node, "scale", Vector2(0.95, 1.06), 0.065)
		wobble_tween.parallel().tween_property(sprite_node, "rotation", -0.10, 0.065)
		wobble_tween.tween_property(sprite_node, "scale", Vector2.ONE, 0.08)
		wobble_tween.parallel().tween_property(sprite_node, "rotation", 0.0, 0.08)

	func _gui_input(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			jar_clicked.emit(jar_kind, self)
			accept_event()

class GroundedExhibit extends Control:
	signal clicked
	var tex: Texture2D
	var glow_col: Color
	var synergy_col: Color = Color.TRANSPARENT
	var is_prismatic: bool = false
	var sprite_node: TextureRect
	var relic_halo: RelicHalo2D
	var hovered: bool = false
	var t: float = 0.0

	func init_exhibit(texture: Texture2D, col: Color, syn_col: Color, prismatic: bool, tier: int, set_id: String):
		tex = texture
		glow_col = col
		synergy_col = syn_col
		is_prismatic = prismatic
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		relic_halo = RelicHalo2D.for_relic(tier, set_id)
		if relic_halo:
			add_child(relic_halo)
		sprite_node = TextureRect.new()
		sprite_node.material = StageFX2D.relic_glint_material(is_prismatic)
		sprite_node.texture = tex
		sprite_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite_node.modulate = Color(1.08, 1.04, 0.96, 1.0)
		sprite_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(sprite_node)
		mouse_entered.connect(func():
			hovered = true
			sprite_node.modulate = Color(1.16, 1.12, 1.04, 1.0)
			var tw = create_tween().bind_node(self)
			tw.tween_property(sprite_node, "scale", Vector2(1.07, 1.07), 0.12)
			queue_redraw())
		mouse_exited.connect(func():
			hovered = false
			sprite_node.modulate = Color(1.08, 1.04, 0.96, 1.0)
			var tw = create_tween().bind_node(self)
			tw.tween_property(sprite_node, "scale", Vector2.ONE, 0.12)
			queue_redraw())
		resized.connect(_layout)
		set_process(true)
		call_deferred("_layout")

	func _process(delta):
		if synergy_col.a > 0.01 or hovered:
			t += delta
			queue_redraw()

	func _layout():
		var s = minf(size.x, size.y) * 0.84
		sprite_node.size = Vector2(s, s)
		sprite_node.position = Vector2((size.x - s) * 0.5, (size.y - s) * 0.44)
		sprite_node.pivot_offset = Vector2(s * 0.5, s * 0.75)
		if relic_halo:
			var diameter = minf(size.x, size.y) * (1.13 if is_prismatic else 1.02)
			relic_halo.layout_at(sprite_node.position + sprite_node.size * 0.5, diameter)

	func _draw():
		var cx = size.x * 0.5
		var base_y = size.y * 0.84
		var rx = size.x * 0.34
		var ry = size.y * 0.08
		var pts = PackedVector2Array()
		for i in 28:
			var a = TAU * float(i) / 28.0
			pts.append(Vector2(cx + cos(a) * rx, base_y + sin(a) * ry))
		draw_colored_polygon(pts, Color(0.02, 0.04, 0.03, 0.55))
		if relic_halo == null and synergy_col.a > 0.01:
			var pulse = 0.65 + 0.35 * sin(t * 2.8)
			draw_circle(Vector2(cx, size.y * 0.48), minf(size.x, size.y) * 0.40, Color(synergy_col.r, synergy_col.g, synergy_col.b, 0.14 * pulse))
			draw_arc(Vector2(cx, size.y * 0.48), minf(size.x, size.y) * 0.41, t * 0.7, t * 0.7 + TAU * 0.72, 36, Color(synergy_col.r, synergy_col.g, synergy_col.b, 0.55 * pulse), 1.6, true)
		elif hovered:
			draw_circle(Vector2(cx, size.y * 0.48), minf(size.x, size.y) * 0.36, Color(glow_col.r, glow_col.g, glow_col.b, 0.14))

	func _gui_input(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()
			accept_event()

var app: Node
var current_page: String = "main"
var bg_node: TextureRect
var stage_layer: Control
var fade_overlay: ColorRect
var bg_textures: Dictionary = {}
var jar_slots: Array[GroundedJarSlot] = []
var cabinet_slot_nodes: Dictionary = {}

func setup(owner: Node):
	app = owner
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS

	for k in BG_PATHS:
		bg_textures[k] = load(BG_PATHS[k])

	bg_node = TextureRect.new()
	bg_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg_node)

	stage_layer = Control.new()
	stage_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(stage_layer)

	fade_overlay = ColorRect.new()
	fade_overlay.color = Color("08151000")
	fade_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade_overlay)

	resized.connect(rebuild)
	switch_to("main", false)

func stage_rect() -> Rect2:
	var vp = size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return Rect2(Vector2.ZERO, Vector2(1280, 800))
	var sc = maxf(vp.x / 1600.0, vp.y / 900.0)
	var draw_sz = Vector2(1600.0 * sc, 900.0 * sc)
	return Rect2((vp - draw_sz) * 0.5, draw_sz)

func norm_to_pos(norm: Vector2) -> Vector2:
	var r = stage_rect()
	return r.position + Vector2(norm.x * r.size.x, norm.y * r.size.y)

func stage_scale() -> float:
	return stage_rect().size.y / 900.0

func _place_centered(node: Control, norm_center: Vector2, px_size: Vector2):
	var sz = px_size * stage_scale()
	node.size = sz
	node.position = norm_to_pos(norm_center) - sz * 0.5

func switch_to(page: String, animated: bool = true):
	if not BG_PATHS.has(page):
		return
	var changed = page != current_page
	current_page = page
	bg_node.texture = bg_textures[page]
	if animated and changed:
		fade_overlay.color = Color("081510d4")
		var tw = create_tween()
		tw.tween_property(fade_overlay, "color:a", 0.0, 0.20).set_trans(Tween.TRANS_SINE)
	rebuild()

func rebuild():
	if not is_instance_valid(stage_layer):
		return
	jar_slots.clear()
	cabinet_slot_nodes.clear()
	for c in stage_layer.get_children():
		stage_layer.remove_child(c)
		c.queue_free()
	if current_page == "main":
		_build_main_page()
		if is_instance_valid(app.stage_fx):
			app.stage_fx.set_synergy_links([])
	else:
		_build_gallery_page()
		call_deferred("_refresh_gallery_synergy_links")

func _refresh_gallery_synergy_links():
	if current_page != "gallery" or not is_instance_valid(app.stage_fx):
		return
	var links: Array = []
	for syn in app.state.active_synergies():
		var slots: Array = syn.matched_slots
		var col = Color(syn.color)
		for i in range(slots.size() - 1):
			var na: Control = cabinet_slot_nodes.get(int(slots[i]))
			var nb: Control = cabinet_slot_nodes.get(int(slots[i + 1]))
			if is_instance_valid(na) and is_instance_valid(nb):
				links.append({
					"a": na.get_global_rect().get_center(),
					"b": nb.get_global_rect().get_center(),
					"col": col,
					"name": syn.name,
				})
	app.stage_fx.set_synergy_links(links)

func jar_global_center(jar_kind: int) -> Vector2:
	if jar_kind >= 0 and jar_kind < jar_slots.size() and is_instance_valid(jar_slots[jar_kind]):
		return jar_slots[jar_kind].get_global_rect().get_center()
	return norm_to_pos(Vector2(JAR_XS[clampi(jar_kind, 0, 4)], JAR_BASE_Y - 0.08))

# ==============================================================================
# PAGE 1: 开物敲罐主页面（宣纸古卷 × 朱砂印章风）
# ==============================================================================
func _build_main_page():
	var st: ShopState = app.state
	var active_h = st.active_hammer()
	var h_tex: Texture2D = app.highres_texture("hammer", active_h) if active_h >= 0 else null

	# 1. Five Grounded Jars + Pinned Rice-Paper Slips
	for kind in 5:
		var jar_data = st.data.jars[kind]
		var count = int(st.s.jar_counts[kind])
		var jar_col = Color(jar_data.glow)

		var slot = GroundedJarSlot.new()
		var preview: Texture2D = h_tex if st.hammer_matches_jar(kind, active_h) and st.has_strike_durability(kind, active_h) else null
		slot.init_jar(kind, count, jar_col, app.highres_texture("jar", kind), preview)
		var slot_sz = Vector2(182, 206)
		slot.size = slot_sz * stage_scale()
		var base_pt = norm_to_pos(Vector2(JAR_XS[kind], JAR_BASE_Y))
		slot.position = Vector2(base_pt.x - slot.size.x * 0.5, base_pt.y - slot.size.y * 0.90)
		slot.jar_clicked.connect(func(k, ctrl): app.on_jar_clicked(k, ctrl))
		slot.jar_hovered.connect(func(k, ctrl): app.on_jar_hovered(k, ctrl))
		slot.jar_unhovered.connect(func(k): app.on_jar_unhovered(k))
		stage_layer.add_child(slot)
		jar_slots.append(slot)

		var plate = PanelContainer.new()
		plate.add_theme_stylebox_override("panel", ST.paper_slip())
		plate.modulate = Color(1.0, 1.0, 1.0, 1.0) if count > 0 else Color(0.84, 0.80, 0.72, 0.72)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var pr = HBoxContainer.new()
		pr.alignment = BoxContainer.ALIGNMENT_CENTER
		pr.add_theme_constant_override("separation", 6)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var name_l = app.label(jar_data.n, 13, ST.INK if count > 0 else ST.INK_MUTED)
		name_l.add_theme_font_override("font", app.bold_font)
		pr.add_child(name_l)
		var qty_l = app.label("×%d" % count, 14, ST.CINNABAR if count > 0 else ST.INK_MUTED)
		qty_l.add_theme_font_override("font", app.bold_font)
		pr.add_child(qty_l)
		plate.add_child(pr)
		_place_centered(plate, Vector2(JAR_XS[kind], 0.706), Vector2(128, 40))
		stage_layer.add_child(plate)

	# 2. Lower Left: Thread-Bound Restock Ledger
	var restock_box = VBoxContainer.new()
	restock_box.alignment = BoxContainer.ALIGNMENT_CENTER
	restock_box.add_theme_constant_override("separation", 6)

	var r_head = HBoxContainer.new()
	r_head.alignment = BoxContainer.ALIGNMENT_CENTER
	r_head.add_theme_constant_override("separation", 8)
	var rh_lbl = app.label("进货账簿", 20, ST.CINNABAR)
	rh_lbl.add_theme_font_override("font", app.title_font)
	r_head.add_child(rh_lbl)
	var rem = st.stock_remaining_in_phase()
	var disc_pct = roundi(float(st.synergy_bonuses().stock_discount) * 100.0)
	var market_note = "本档余 %d 只 · 满档涨价" % rem
	if disc_pct > 0:
		market_note += " · 立减 %d%%" % disc_pct
	r_head.add_child(app.label(market_note, 11, ST.CINNABAR if disc_pct > 0 else ST.INK_MUTED))
	restock_box.add_child(r_head)

	var c1 = st.effective_stock_price(1)
	var c10 = st.effective_stock_price(10)
	var btn_row = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	var b1 = app.price_button("进货 ×1", c1, func(): app.do_restock(1))
	b1.disabled = int(st.s.money) < c1
	var b10 = app.price_button("进货 ×10", c10, func(): app.do_restock(10))
	b10.disabled = int(st.s.money) < c10
	btn_row.add_child(b1)
	btn_row.add_child(b10)
	restock_box.add_child(btn_row)

	var foot_txt = "铜 %s · 银 %s · 金 %s · 晶 %s · 曜 %s" % [
		ShopState.format_percent(st.stock_probability(0)),
		ShopState.format_percent(st.stock_probability(1)),
		ShopState.format_percent(st.stock_probability(2)),
		ShopState.format_percent(st.stock_probability(3)),
		ShopState.format_percent(st.stock_probability(4)),
	]
	var probs = app.label(foot_txt, 11, ST.INK_MUTED)
	probs.tooltip_text = "下一只罐子的进货概率"
	probs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	restock_box.add_child(probs)

	var restock_panel = PanelContainer.new()
	restock_panel.add_theme_stylebox_override("panel", ST.ledger_panel(32, 16))
	restock_panel.add_child(restock_box)
	_place_centered(restock_panel, Vector2(0.242, 0.854), Vector2(368, 142))
	stage_layer.add_child(restock_panel)

	# 3. Lower Right: Thread-Bound Craftsman Hammer Rack
	var h_wrap = VBoxContainer.new()
	h_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	h_wrap.add_theme_constant_override("separation", 4)

	var h_title_row = HBoxContainer.new()
	h_title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	h_title_row.add_theme_constant_override("separation", 12)
	var ht = app.label("匠作锤架", 20, ST.CINNABAR)
	ht.add_theme_font_override("font", app.title_font)
	h_title_row.add_child(ht)
	h_title_row.add_child(app.label("点选换锤 · 悬停案上罐子阅鉴宝谱", 12, ST.INK_MUTED))
	h_wrap.add_child(h_title_row)

	var h_row = HBoxContainer.new()
	h_row.alignment = BoxContainer.ALIGNMENT_CENTER
	h_row.add_theme_constant_override("separation", 9)
	for q in 4:
		h_row.add_child(_build_hammer_card(q, active_h))
	h_wrap.add_child(h_row)

	var hammer_panel = PanelContainer.new()
	hammer_panel.add_theme_stylebox_override("panel", ST.ledger_panel(32, 16))
	hammer_panel.add_child(h_wrap)
	_place_centered(hammer_panel, Vector2(0.642, 0.854), Vector2(704, 142))
	stage_layer.add_child(hammer_panel)

func _build_hammer_card(q: int, active_h: int) -> PanelContainer:
	var st: ShopState = app.state
	var hdata = st.data.hammers[q]
	var dur = int(st.s.hammer_dur[q])
	var spare = int(st.s.hammer_spare[q])
	var owned = dur > 0
	var is_active = q == active_h
	var cost = st.effective_hammer_price(q)
	var max_dur = st.hammer_max_durability(q)
	var max_jar = st.hammer_max_jar(q)
	var reach_b = int(st.synergy_bonuses().hammer_reach_bonus)

	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(154, 86)
	card.add_theme_stylebox_override("panel", ST.hammer_slot(is_active))
	var reach_note = "（含跨阶+%d）" % reach_b if reach_b > 0 else ""
	card.tooltip_text = "最高可敲%s%s · 跨级每击耗 %d 耐久" % [st.data.jars[max_jar].n, reach_note, st.strike_wear(mini(4, q + 1), q)]
	if owned:
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				app.select_hammer_tier(q))

	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)

	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic = TextureRect.new()
	pic.texture = app.item_texture("hammer", q)
	pic.custom_minimum_size = Vector2(30, 30)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.modulate = Color.WHITE if owned else Color(0.68, 0.64, 0.58, 0.65)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(pic)

	var info = VBoxContainer.new()
	info.add_theme_constant_override("separation", 1)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm = app.label(hdata.n + (" [用]" if is_active else ""), 13, ST.CINNABAR if is_active else (ST.INK if owned else ST.INK_MUTED))
	nm.add_theme_font_override("font", app.bold_font)
	info.add_child(nm)
	var dur_txt = "耐久 %d/%d" % [dur, max_dur] if owned else "耐久 %d" % max_dur
	if spare > 0:
		dur_txt += " +%d把" % spare
	info.add_child(app.label(dur_txt, 11, ST.INK if owned else ST.INK_MUTED))
	top.add_child(info)
	col.add_child(top)

	var bot = HBoxContainer.new()
	bot.add_theme_constant_override("separation", 6)
	if owned:
		var bar = ProgressBar.new()
		bar.max_value = max_dur
		bar.value = dur
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size.y = 5
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wcol = ST.CINNABAR if dur <= 6 else Color("5c3a1e")
		bar.add_theme_stylebox_override("background", app.style(Color("bda982"), Color.TRANSPARENT, 2, 0))
		bar.add_theme_stylebox_override("fill", app.style(wcol, Color.TRANSPARENT, 2, 0))
		bot.add_child(bar)

	var buy_b = Button.new()
	buy_b.text = "购 %d" % cost
	buy_b.add_theme_font_override("font", app.bold_font)
	buy_b.add_theme_font_size_override("font_size", 11)
	if not owned:
		ST.apply_seal_button(buy_b, 8, 3)
		buy_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		ST.apply_silk_button(buy_b, 7, 3)
	buy_b.focus_mode = Control.FOCUS_NONE
	buy_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	buy_b.disabled = int(st.s.money) < cost
	buy_b.pressed.connect(func(): app.buy_hammer_tier(q))
	bot.add_child(buy_b)
	col.add_child(bot)
	return card

# ==============================================================================
# PAGE 2: 藏品展柜（仅完美品相可展 + 雅集组合流光特效）
# ==============================================================================
func _build_gallery_page():
	var st: ShopState = app.state
	var level = int(st.s.cabinet_level)
	var max_lvl = st.cabinet_max_level()
	var cap = st.cabinet_capacity()
	var grade_idx = st.cabinet_grade_index(level)
	var grade_name = st.cabinet_grade_name(level)
	var active_syns = st.active_synergies()

	# Map each cabinet slot participating in an active synergy to its synergy glow color
	var slot_syn_color: Dictionary = {}
	for syn in active_syns:
		var scol = Color(syn.color)
		for sidx in syn.matched_slots:
			slot_syn_color[int(sidx)] = scol

	# Active Set & Standalone Prismatic Effect Banner strip along top of velvet alcove
	if not active_syns.is_empty():
		var syn_row = HBoxContainer.new()
		syn_row.alignment = BoxContainer.ALIGNMENT_CENTER
		syn_row.add_theme_constant_override("separation", 10)
		for syn in active_syns:
			if bool(syn.get("prismatic", false)):
				var ptag = PUI.make_pill("✦ %s · 独立炫彩特效" % String(syn.get("bonus_name", syn.name)), app.bold_font, 12, 10.0, 4.0, false)
				ptag.tooltip_text = String(syn.desc)
				syn_row.add_child(ptag)
			else:
				var tag = PanelContainer.new()
				tag.add_theme_stylebox_override("panel", app.style(Color("12281fe8"), Color(syn.color), 6, 5))
				var tl = app.label("✦ %s · %s" % [syn.name, syn.desc], 12, Color(syn.color))
				tl.add_theme_font_override("font", app.bold_font)
				tag.add_child(tl)
				syn_row.add_child(tag)
		_place_centered(syn_row, Vector2(0.50, 0.218), Vector2(820, 34))
		stage_layer.add_child(syn_row)

	var cols = 3 if cap <= 6 else (4 if cap <= 8 else (3 if cap == 9 else (4 if cap <= 12 else 5)))
	var rows = ceili(float(cap) / float(cols))
	var area_w = 0.44 if cols <= 3 else (0.50 if cols == 4 else 0.54)
	var area_h = 0.44 if rows <= 2 else 0.46
	var cell_w = area_w / float(cols)
	var cell_h = area_h / float(rows)
	var center_x = 0.475 if cols >= 5 else (0.485 if cols == 4 else 0.50)
	var start_x = center_x - cell_w * float(cols - 1) * 0.5
	var start_y = 0.495 - cell_h * float(rows - 1) * 0.5
	var card_px: Vector2
	if cap <= 3:
		card_px = Vector2(166, 166)
	elif cap <= 6:
		card_px = Vector2(148, 138)
	elif cap <= 8:
		card_px = Vector2(130, 134)
	elif cap == 9:
		card_px = Vector2(138, 114)
	elif cap <= 12:
		card_px = Vector2(124, 108)
	else:
		card_px = Vector2(114, 108)

	for slot in cap:
		@warning_ignore("integer_division")
		var r = slot / cols
		var c = slot % cols
		var center = Vector2(start_x + float(c) * cell_w, start_y + float(r) * cell_h)

		var ped = PanelContainer.new()
		ped.add_theme_stylebox_override("panel", ST.gallery_niche(grade_idx))
		_place_centered(ped, center, card_px)
		stage_layer.add_child(ped)
		cabinet_slot_nodes[slot] = ped

		var vbox = VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 3)
		ped.add_child(vbox)

		var item_id = String(st.s.cabinet_slots[slot])
		if not item_id.is_empty() and st.s.kept_items.has(item_id):
			var obj: Dictionary = st.s.kept_items[item_id]
			var kind = int(obj.kind)
			var is_pris = st.is_prismatic(kind)
			var unsellable = st.is_unsellable(kind)
			var tier = st.level_for(kind)
			var rcol = ST.dark_rarity_color(tier)
			var scol: Color = slot_syn_color.get(slot, Color.TRANSPARENT)

			var ex = GroundedExhibit.new()
			ex.init_exhibit(app.highres_texture("loot", kind), rcol, scol, is_pris, tier, String(st.data.items[kind].get("set", "")))
			ex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ex.size_flags_vertical = Control.SIZE_EXPAND_FILL
			ex.tooltip_text = "%s（%s · 完美 · 无价珍藏）\n点击鉴赏或撤下（不可售卖）" % [st.data.items[kind].n, st.rarity_for(kind).name] if unsellable else "%s（%s · 完美）\n点击鉴赏、撤下或卖出" % [st.data.items[kind].n, st.rarity_for(kind).name]
			ex.clicked.connect(func(): app.inspect_kept_item(item_id))
			vbox.add_child(ex)

			var lbl_sz = 10 if cap >= 13 else (11 if cap >= 10 else 12)
			if is_pris:
				var pframe = PUI.PrismaticGlowFrame.new()
				pframe.setup(Color.TRANSPARENT, 7.0, 3.2, true)
				pframe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				ped.add_child(pframe)
				var plbl = PUI.make_label("%s · 炫彩" % st.data.items[kind].n, app.bold_font, mini(lbl_sz, 11), false, true, 1.0)
				plbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				vbox.add_child(plbl)
			else:
				var lbl = app.label("%s · 完美" % st.data.items[kind].n, lbl_sz, rcol)
				lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				vbox.add_child(lbl)
		else:
			var empty_l = app.label("空展位 %d\n（仅完美品相可展）" % [slot + 1], 12, Color("9cb0a0"), true)
			empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vbox.add_child(empty_l)

	# Right Pillar: Upgrade Cabinet + Set Effects Compendium + Relic Compendium
	var up_sub = "解锁第 %d 格 · %d 金" % [int(st.data.cabinet_capacity[level + 1]), int(st.data.cabinet_prices[level])] if level < max_lvl else "已满级 · 14 展位"
	_add_silk_plaque("扩建展柜（%s）" % grade_name, up_sub, Vector2(0.864, 0.31), Vector2(204, 62), func(): app.cabinet_menu(), level < max_lvl)

	_add_silk_plaque("套装特效谱", "已激活 %d / %d 项" % [active_syns.size(), st.all_sets().size()], Vector2(0.864, 0.43), Vector2(204, 62), func(): app.synergy_menu(), not active_syns.is_empty())

	var disc = st.discovery_metrics()
	_add_silk_plaque("古玩图鉴", "已收录 %d / %d 种" % [disc.kinds, st.data.items.size()], Vector2(0.864, 0.55), Vector2(204, 62), func(): app.compendium_menu(), false)

	# Bottom Thread-Bound Parchment Vault Ledger
	var vault_ids = st.vault_item_ids()
	var vault_col = VBoxContainer.new()
	vault_col.add_theme_constant_override("separation", 5)
	var vhead = app.label("珍藏账簿（未上架 %d 件 · 完美品上展柜触发【同源寻珍】吸引同套缺件，其余可卖出）" % vault_ids.size(), 13, ST.CINNABAR if vault_ids.size() > 0 else ST.INK_MUTED)
	vhead.add_theme_font_override("font", app.bold_font)
	vault_col.add_child(vhead)

	var scroll = ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var strip = HBoxContainer.new()
	strip.add_theme_constant_override("separation", 8)
	scroll.add_child(strip)
	vault_col.add_child(scroll)

	if vault_ids.is_empty():
		strip.add_child(app.label("暂无候补藏品。开出完美珍品选「留着」将自动上架展柜，微瑕/破损或满位品将暂存于此。", 12, ST.INK_MUTED))
	else:
		for vid in vault_ids:
			var vobj = st.s.kept_items[vid]
			var vkind = int(vobj.kind)
			var vwear = int(vobj.wear)
			var vrcol = ST.paper_rarity_color(st.level_for(vkind))
			var v_pris = st.is_prismatic(vkind)
			var chip = PanelContainer.new()
			chip.custom_minimum_size = Vector2(182, 56)
			chip.add_theme_stylebox_override("panel", ST.hammer_slot(vwear == 0))
			if v_pris:
				var cf = PUI.PrismaticGlowFrame.new()
				cf.setup(Color(0, 0, 0, 0), 3.0, 1.8, false)
				cf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				chip.add_child(cf)
			chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			chip.gui_input.connect(func(ev):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
					app.inspect_kept_item(vid))
			var cr = HBoxContainer.new()
			cr.add_theme_constant_override("separation", 8)
			cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pic = TextureRect.new()
			pic.texture = app.item_texture("loot", vkind)
			pic.custom_minimum_size = Vector2(40, 40)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cr.add_child(pic)
			var txt_col = VBoxContainer.new()
			txt_col.alignment = BoxContainer.ALIGNMENT_CENTER
			txt_col.add_theme_constant_override("separation", 1)
			txt_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if v_pris:
				txt_col.add_child(PUI.make_label("✦" + st.data.items[vkind].n, app.bold_font, 13, true, false, 1.05))
				txt_col.add_child(PUI.make_label("完美 · 无价珍藏", app.bold_font, 11, true, false, 0.95))
			else:
				var tag_p = "【完】" if vwear == 0 else ""
				var nl = app.label(tag_p + st.data.items[vkind].n, 13, ST.CINNABAR if vwear == 0 else vrcol)
				nl.add_theme_font_override("font", app.bold_font)
				txt_col.add_child(nl)
				var vsub = "%s · 无价珍藏" % st.wear_name(vwear) if st.is_unsellable(vkind) else "%s · %d金" % [st.wear_name(vwear), st.loot_price(vkind, vwear)]
				txt_col.add_child(app.label(vsub, 11, ST.INK))
			cr.add_child(txt_col)
			chip.add_child(cr)
			strip.add_child(chip)

	var vault_panel = PanelContainer.new()
	vault_panel.add_theme_stylebox_override("panel", ST.ledger_panel(34, 16))
	vault_panel.add_child(vault_col)
	_place_centered(vault_panel, Vector2(0.50, 0.884), Vector2(968, 122))
	stage_layer.add_child(vault_panel)

func _add_silk_plaque(text: String, sub: String, norm_pos: Vector2, px_size: Vector2, action: Callable, is_seal: bool):
	var b = Button.new()
	b.text = "%s\n%s" % [text, sub]
	b.add_theme_font_override("font", app.bold_font)
	b.add_theme_font_size_override("font_size", 13)
	if is_seal:
		ST.apply_seal_button(b, 14, 7)
	else:
		ST.apply_silk_button(b, 14, 7)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	_place_centered(b, norm_pos, px_size)
	stage_layer.add_child(b)
