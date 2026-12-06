extends Node

const ST = preload("res://scripts/game2d/scroll_theme.gd")
const PUI = preload("res://scripts/game2d/prismatic_ui.gd")
const PAPER = Color("efe3c6")
const MUTED = Color("6e563b")
const GOLD = Color("a62b22")
const BG = Color("e4d3af")
const LINE = Color("8a663c")
const Sound = preload("res://scripts/audio.gd")
const Fireworks = preload("res://scripts/fireworks.gd")
const State = preload("res://scripts/game2d/shop_state.gd")
const Views = preload("res://scripts/game2d/two_page_views.gd")
const StageFX = preload("res://scripts/game2d/fx_stage_2d.gd")
const HoverCard = preload("res://scripts/game2d/jar_hover_card.gd")
const InspectOverlay = preload("res://scripts/game2d/inspect_overlay.gd")
const RankProgressBar = preload("res://scripts/game2d/rank_progress_bar.gd")
const COIN_PATH = "res://assets/release/coin.png"

const PAGES = [
	{"id": "main", "label": "开物敲罐", "key": "F1"},
	{"id": "gallery", "label": "藏品展柜", "key": "F2"},
]

var state: ShopState
var audio: JarAudio
var fx: JarFireworks
var stage_fx: StageFX
var views: Views
var hover_card: HoverCard
var test_mode: bool = false
var root_ui: Control
var hud: Control
var top_bar: PanelContainer
var ui_font: Font
var title_font: Font
var bold_font: Font
var coin_texture: Texture2D
var money_label: Label
var rank_label: Label
var nav_buttons: Dictionary = {}
var prompt_panel: PanelContainer
var prompt_label: Label
var prompt_gain: HBoxContainer
var prompt_gain_amount: Label
var modal: Control
var modal_panel: PanelContainer
var modal_scroll: ScrollContainer
var modal_body: VBoxContainer
var modal_kind: String = ""
var inspect_overlay: InspectOverlay
var pending_loot: Dictionary = {}
var striking: bool = false
var message_time: float = 0.0

func _ready():
	test_mode = "--shop-test" in OS.get_cmdline_user_args() or "--package-check" in OS.get_cmdline_user_args()
	state = State.new(not test_mode)
	audio = Sound.new()
	add_child(audio)
	prepare_fonts()
	build_ui()
	get_viewport().size_changed.connect(layout_ui)
	refresh_all()
	if "--package-check" in OS.get_cmdline_user_args():
		audio.muted = true
		call_deferred("package_check")
	elif "--shop-test" in OS.get_cmdline_user_args():
		audio.muted = true
		call_deferred("run_tests")
	else:
		call_deferred("check_bankruptcy")

func build_ui():
	root_ui = $Root
	coin_texture = load(COIN_PATH)
	var th = Theme.new()
	th.default_font = ui_font
	th.default_font_size = 15
	root_ui.theme = th

	views = Views.new()
	views.name = "TwoPageViews"
	root_ui.add_child(views)
	views.setup(self)

	stage_fx = StageFX.new()
	stage_fx.name = "StageFX"
	root_ui.add_child(stage_fx)
	stage_fx.setup(bold_font, views, title_font)

	hud = Control.new()
	hud.name = "HUD"
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(hud)

	top_bar = PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", ST.top_scroll())
	hud.add_child(top_bar)

	var top_row = row(16)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(top_row)

	var brand = row(12)
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	var title = label("敲罐记  旧物铺", 26, ST.INK)
	title.add_theme_font_override("font", title_font)
	brand.add_child(title)
	rank_label = label("", 13, ST.INK_MUTED)
	brand.add_child(rank_label)
	top_row.add_child(brand)

	var nav_row = row(10)
	nav_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_row.alignment = BoxContainer.ALIGNMENT_CENTER
	for p in PAGES:
		var tb = Button.new()
		tb.add_theme_font_override("font", bold_font)
		tb.add_theme_font_size_override("font_size", 15)
		tb.focus_mode = Control.FOCUS_NONE
		tb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tb.pressed.connect(func(): switch_page(p.id))
		nav_row.add_child(tb)
		nav_buttons[p.id] = tb
	top_row.add_child(nav_row)

	var right_row = row(10)
	right_row.alignment = BoxContainer.ALIGNMENT_END
	money_label = label("", 22, ST.CINNABAR)
	money_label.add_theme_font_override("font", bold_font)
	right_row.add_child(coins_row(money_label, 22))
	right_row.add_child(_hud_pill("图鉴", func(): compendium_menu()))
	right_row.add_child(_hud_pill("结算", func(): confirm_early_finish_menu()))
	right_row.add_child(_hud_pill("菜单", func(): pause_menu()))
	top_row.add_child(right_row)

	var prompt_row = row(8)
	prompt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_label = label("", 14, ST.INK)
	prompt_label.add_theme_font_override("font", bold_font)
	prompt_row.add_child(prompt_label)
	prompt_gain_amount = label("", 15, ST.CINNABAR)
	prompt_gain_amount.add_theme_font_override("font", bold_font)
	prompt_gain = coins_row(prompt_gain_amount, 17)
	prompt_row.add_child(prompt_gain)
	prompt_gain.hide()
	prompt_panel = PanelContainer.new()
	prompt_panel.add_theme_stylebox_override("panel", ST.paper_slip())
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_panel.add_child(prompt_row)
	hud.add_child(prompt_panel)
	prompt_panel.hide()

	hover_card = HoverCard.new()
	hover_card.name = "JarHoverCard"
	hud.add_child(hover_card)
	hover_card.setup(self)

	fx = Fireworks.new()
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.add_child(fx)
	layout_ui()

func _hud_pill(text: String, action: Callable) -> Button:
	var b = Button.new()
	b.text = text
	b.add_theme_font_override("font", bold_font)
	b.add_theme_font_size_override("font_size", 13)
	ST.apply_silk_button(b, 12, 5)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	return b

func layout_ui():
	if not hud:
		return
	var sz = get_viewport().get_visible_rect().size
	top_bar.position = Vector2(18, 6)
	top_bar.size = Vector2(sz.x - 36, 56)
	if prompt_panel.visible:
		prompt_panel.reset_size()
		prompt_panel.position = Vector2((sz.x - prompt_panel.size.x) * 0.5, 68)
	if modal_panel:
		var desired_w = 1040 if modal_kind == "compendium" else (780 if modal_kind in ["synergy", "bankruptcy", "early_confirm"] else (720 if modal_kind == "pause" else 580))
		var w = minf(desired_w, sz.x - 48)
		var h = minf(modal_body.get_combined_minimum_size().y + 64, sz.y - 64)
		modal_scroll.custom_minimum_size = Vector2(w - 72, h - 54)
		modal_panel.size = Vector2(w, h)
		modal_panel.position = (sz - modal_panel.size) * 0.5

func _process(delta):
	if message_time > 0.0:
		message_time = maxf(0.0, message_time - delta)
		if message_time <= 0.0:
			prompt_panel.hide()

func _input(event):
	if striking or not pending_loot.is_empty():
		return
	if modal_kind == "bankruptcy":
		return
	if is_instance_valid(inspect_overlay):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F11:
				var w = get_window()
				w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				if modal_kind != "":
					close_modal()
				else:
					pause_menu()
				get_viewport().set_input_as_handled()
			KEY_F1:
				if modal_kind == "":
					switch_page("main")
					get_viewport().set_input_as_handled()
			KEY_F2:
				if modal_kind == "":
					switch_page("gallery")
					get_viewport().set_input_as_handled()
			KEY_1, KEY_2, KEY_3, KEY_4:
				if modal_kind == "" and current_page_id() == "main":
					select_hammer_tier(event.keycode - KEY_1)
					get_viewport().set_input_as_handled()

# ==============================================================================
# PAGE SWITCHING & CORE ACTIONS
# ==============================================================================
func current_page_id() -> String:
	return views.current_page if is_instance_valid(views) else "main"

func switch_page(page_id: String):
	if striking or modal_kind != "" or not pending_loot.is_empty():
		return
	close_inspect()
	hover_card.hide_card()
	stage_fx.clear_transient()
	views.switch_to(page_id, true)
	audio.play_sound("door")
	update_hud()

func refresh_all():
	if is_instance_valid(views):
		views.rebuild()
	update_hud()

func update_hud():
	money_label.text = str(int(state.s.money))
	var syn_n = state.active_synergies().size()
	rank_label.text = "·  %s（已破 %d 罐%s）" % [state.current_title(), int(state.s.opened), " · %d组雅集" % syn_n if syn_n > 0 else ""]
	var cur = current_page_id()
	for p in PAGES:
		var tb: Button = nav_buttons[p.id]
		var suffix = " (%d)" % state.total_jars() if p.id == "main" else " (%d/%d)" % [state.displayed_count(), state.cabinet_capacity()]
		tb.text = p.label + suffix
		if p.id == cur:
			ST.apply_seal_button(tb, 18, 6)
		else:
			ST.apply_silk_button(tb, 18, 6)
	layout_ui()

func set_message(text: String, duration: float = 2.6, coins: int = -1):
	message_time = duration
	prompt_label.text = text
	prompt_gain.visible = coins >= 0
	if coins >= 0:
		prompt_gain_amount.text = "+%d" % coins
	prompt_panel.visible = not text.is_empty()
	layout_ui()

func do_restock(count: int) -> bool:
	if striking or not pending_loot.is_empty():
		return false
	var res = state.purchase_stock(count)
	if not res.ok:
		set_message(res.reason)
		check_bankruptcy()
		return false
	audio.play_sound("buy")
	refresh_all()
	var parts = []
	for kind in 5:
		var n = int(res.added[kind])
		if n > 0:
			var jar = state.data.jars[kind]
			parts.append("%s +%d" % [jar.n, n])
			var pt = views.jar_global_center(kind)
			stage_fx.spawn_bubble(pt + Vector2(0, -64), "+%d" % n, Color(jar.glow))
			stage_fx.spawn_impact_ring(pt, Color(jar.glow), 76.0)
	var bonus_n = int(res.get("bonus_jars", 0))
	if bonus_n > 0:
		audio.play_sound("wear_perfect")
		set_message("进货入库（✦套装额外赠 +%d 罐）· " % bonus_n + "　".join(parts), 3.6)
	else:
		set_message("进货入库 · " + "　".join(parts), 3.0)
	check_bankruptcy()
	return true

func select_hammer_tier(q: int):
	if striking:
		return
	if state.select_hammer(q):
		audio.play_sound("buy")
		var hov_k = hover_card.current_jar
		refresh_all()
		if hov_k >= 0 and hov_k < views.jar_slots.size():
			on_jar_hovered(hov_k, views.jar_slots[hov_k])

func buy_hammer_tier(q: int):
	if striking:
		return
	if state.buy_hammer(q):
		audio.play_sound("buy")
		set_message("已购入并装备【%s】" % state.data.hammers[q].n, 2.4)
		refresh_all()
		check_bankruptcy()
	else:
		set_message("金币不足，无法购买该锤。")
		check_bankruptcy()

func on_jar_hovered(jar_kind: int, slot_ctrl: Control):
	if striking or modal_kind != "" or not pending_loot.is_empty():
		return
	hover_card.show_for_jar(jar_kind, slot_ctrl.get_global_rect(), get_viewport().get_visible_rect().size)

func on_jar_unhovered(jar_kind: int):
	if hover_card.current_jar == jar_kind:
		hover_card.hide_card()

# ==============================================================================
# PHASED HAMMER STRIKE CADENCE + 7-TIER / 3-WEAR REVEAL SPECTACLE!
# ==============================================================================
func on_jar_clicked(jar_kind: int, slot_ctrl: Control):
	if striking or modal_kind != "" or not pending_loot.is_empty():
		return
	var hq = state.active_hammer()
	var error = state.strike_error(jar_kind, hq)
	if not error.is_empty():
		var fallback = state.usable_hammer_for_jar(jar_kind)
		if fallback >= 0:
			select_hammer_tier(fallback)
			set_message("已换上%s，再点一次敲%s。" % [state.data.hammers[fallback].n, state.data.jars[jar_kind].n], 2.8)
		else:
			set_message(error, 2.2)
			check_bankruptcy()
		return

	striking = true
	hover_card.hide_card()
	var impact_pos = slot_ctrl.get_global_rect().get_center()
	slot_ctrl.play_windup_brace()
	audio.play_sound("swing")

	# Play wind-up -> smash impact -> resolve hit on impact frame!
	stage_fx.play_phased_hammer(impact_pos, highres_texture("hammer", hq), func():
		_resolve_strike_impact(jar_kind, slot_ctrl, impact_pos))

func _resolve_strike_impact(jar_kind: int, slot_ctrl: Control, impact_pos: Vector2):
	var previous_rank = state.current_rank_index()
	var res = state.strike_jar(jar_kind)
	if not res.ok:
		striking = false
		set_message(res.reason, 2.4)
		check_bankruptcy()
		return

	var jar_col = Color(state.data.jars[jar_kind].glow)
	audio.play_sound("hit_crystal" if jar_kind >= 3 else "hit")
	if res.get("dur_saved", false):
		audio.play_sound("hit_save")
		stage_fx.spawn_bubble(impact_pos + Vector2(0, -76), "✦ 套装护器 · 不耗耐久!", Color("d8b263"))
	elif int(res.dur_cost) > 1:
		stage_fx.spawn_bubble(impact_pos + Vector2(0, -76), "跨级 · 锤子耐久 −%d" % int(res.dur_cost), jar_col)

	if res.hammer_broke:
		audio.play_sound("break")
		stage_fx.spawn_shards(impact_pos + Vector2(36, -24), Color(state.data.hammers[int(res.hammer)].css), 10)
		set_message("【%s】耐久耗尽碎裂" % state.data.hammers[int(res.hammer)].n, 2.8)

	if not res.broken:
		stage_fx.trigger_shake(6.5)
		stage_fx.spawn_impact_ring(impact_pos, jar_col, 72.0)
		stage_fx.spawn_shards(impact_pos, jar_col, 6)
		if is_instance_valid(slot_ctrl):
			slot_ctrl.play_hit_wobble()
		# Recoil cadence cooldown before unlocking next strike
		await get_tree().create_timer(0.18).timeout
		refresh_all()
		striking = false
		check_bankruptcy()
		return

	# JAR BROKEN -> Dramatic Tier-Differentiated & Wear-Differentiated Reveal Spectacle!
	var item_kind = int(res.item_kind)
	var wear = int(res.wear)
	var tier = state.level_for(item_kind)
	var rinfo = state.rarity_for(item_kind)
	var rcol = Color(rinfo.color)
	var reveal_theme = StageFX.theme_for_reveal(tier, String(state.data.items[item_kind].get("set", "")))
	var milestones = PackedStringArray()
	if int(state.s.found[item_kind]) == 1:
		milestones.append("图鉴首次收录")
	if state.current_rank_index() > previous_rank:
		milestones.append("新称号 · %s" % state.current_title())

	var is_pris = state.is_prismatic(item_kind)
	audio.play_sound("break")
	if is_pris:
		audio.play_sound("prismatic_rift")
	if reveal_theme == StageFX.RevealTheme.ABYSS:
		audio.play_sound("abyss_reveal")
	else:
		audio.play_sound("rare", tier)
	stage_fx.trigger_shake(11.0 if is_pris else (6.0 + float(tier)))
	stage_fx.spawn_shards(impact_pos, jar_col, 12 if tier >= 3 else 8 + tier * 2)

	if res.has("bonus_item_kind"):
		var bname = String(res.get("bonus_item_name", ""))
		var bgold = int(res.get("bonus_gold", 0))
		audio.play_sound("coin")
		stage_fx.spawn_coins(impact_pos, coin_texture, 7)
		stage_fx.spawn_bubble(impact_pos + Vector2(0, -112), "✦ 双倍出宝：%s +%d金" % [bname, bgold], Color("f2d58a"))

	refresh_all()
	var dur = stage_fx.play_reveal_spectacle(
		impact_pos, tier, wear,
		highres_texture("loot", item_kind),
		state.data.items[item_kind].n,
		rcol, reveal_theme
	)
	fx.play_treasure_reveal(reveal_theme, impact_pos)

	# Trigger wear-specific sound mid-reveal
	if wear == 0:
		get_tree().create_timer(minf(0.24, dur * 0.4)).timeout.connect(func(): audio.play_sound("wear_perfect"))
	elif wear == 2:
		get_tree().create_timer(minf(0.20, dur * 0.4)).timeout.connect(func(): audio.play_sound("wear_damaged"))

	await get_tree().create_timer(dur).timeout
	striking = false
	_open_loot_choice(item_kind, wear, impact_pos, "  ｜  ".join(milestones))

func _open_loot_choice(item_kind: int, wear: int, origin: Vector2, milestone: String):
	pending_loot = {"kind": item_kind, "wear": wear, "origin": origin}
	close_inspect()
	var unsellable = state.is_unsellable(item_kind)
	var price = state.loot_price(item_kind, wear)
	var can_show = wear == 0 and state.displayed_count() < state.cabinet_capacity()
	var actions: Array = []
	if unsellable:
		var keep_label = "收归镇店珍藏（上架展柜）" if can_show else "收归镇店珍藏（存入珍藏簿）"
		actions.append({"label": keep_label, "cb": _choose_keep_loot, "secondary": false})
	else:
		var keep_label = "留着（上架展柜）" if can_show else ("留着（存入珍藏簿）" if wear == 0 else "暂存珍藏簿")
		actions.append({"label": "直接卖出 · +%d 金" % price, "cb": _choose_sell_loot, "secondary": false})
		actions.append({"label": keep_label, "cb": _choose_keep_loot, "secondary": true})
	inspect_overlay = InspectOverlay.new()
	root_ui.add_child(inspect_overlay)
	inspect_overlay.setup_loot(self, item_kind, wear, actions, milestone)
	inspect_overlay.modulate.a = 0.0
	inspect_overlay.create_tween().tween_property(inspect_overlay, "modulate:a", 1.0, 0.18)

func _choose_sell_loot():
	if pending_loot.is_empty():
		return
	var kind = int(pending_loot.kind)
	if state.is_unsellable(kind):
		set_message("【%s】乃绝世无价珍藏，不可售卖！" % state.data.items[kind].n, 2.8)
		return
	var wear = int(pending_loot.wear)
	var origin: Vector2 = pending_loot.origin
	pending_loot = {}
	close_inspect()
	var earned = state.sell_unclaimed(kind, wear)
	audio.play_sound("coin")
	stage_fx.spawn_coins(origin, coin_texture, 9)
	set_message("已卖出 %s" % state.data.items[kind].n, 2.8, earned)
	refresh_all()
	check_bankruptcy()

func _choose_keep_loot():
	if pending_loot.is_empty():
		return
	var kind = int(pending_loot.kind)
	var wear = int(pending_loot.wear)
	pending_loot = {}
	close_inspect()
	var res = state.keep_unclaimed(kind, wear)
	audio.play_sound("buy")
	var where = "已陈列至展柜第 %d 位" % [int(res.mounted_slot) + 1] if int(res.mounted_slot) >= 0 else ("仅完美品可入展柜，已暂存珍藏簿" if wear != 0 else "展柜已满，已暂存珍藏簿")
	set_message("留存 %s · %s" % [state.data.items[kind].n, where], 3.2)
	_announce_new_synergies(res.new_synergies)
	refresh_all()
	check_bankruptcy()

func _announce_new_synergies(new_syns: Array):
	if new_syns.is_empty():
		return
	audio.play_sound("synergy")
	var names = []
	for syn in new_syns:
		if bool(syn.get("prismatic", false)):
			names.append("【%s】%s" % [syn.get("bonus_name", syn.name), syn.desc])
			fx.prismatic_burst(5)
		else:
			names.append("【%s】%s" % [syn.name, syn.desc])
			if int(syn.tier) >= 3:
				fx.burst(3, Color(syn.color))
	set_message("✦ 展柜套装特效激活：" + "  ".join(names), 4.5)

func inspect_kept_item(item_id: String):
	if not state.s.kept_items.has(item_id):
		return
	close_inspect()
	var obj = state.s.kept_items[item_id]
	var kind = int(obj.kind)
	var wear = int(obj.wear)
	var price = state.loot_price(kind, wear)
	var slot = state.slot_of_item(item_id)
	var actions: Array = []
	if slot >= 0:
		actions.append({"label": "撤下至珍藏簿", "cb": func():
			state.unmount_slot(slot)
			close_inspect()
			audio.play_sound("buy")
			refresh_all()
			check_bankruptcy(), "secondary": true})
	elif wear == 0 and state.displayed_count() < state.cabinet_capacity():
		actions.append({"label": "上架到展柜", "cb": func():
			var res = state.mount_first_open_slot(item_id)
			close_inspect()
			audio.play_sound("buy")
			_announce_new_synergies(res.new_synergies)
			refresh_all()
			check_bankruptcy(), "secondary": false})
	if not state.is_unsellable(kind):
		actions.append({"label": "卖出 · +%d 金" % price, "cb": func():
			var earned = state.sell_kept_item(item_id)
			close_inspect()
			if earned >= 0:
				audio.play_sound("coin")
				set_message("已卖出 %s" % state.data.items[kind].n, 2.8, earned)
				refresh_all()
				check_bankruptcy(), "secondary": slot < 0 and wear == 0 and state.displayed_count() < state.cabinet_capacity()})
	actions.append({"label": "收起珍藏" if state.is_unsellable(kind) else "关闭", "cb": close_inspect, "secondary": true})

	inspect_overlay = InspectOverlay.new()
	root_ui.add_child(inspect_overlay)
	inspect_overlay.setup_loot(self, kind, wear, actions)
	inspect_overlay.closed.connect(close_inspect)

func _build_rank_progress_card(rows: Array, idx: int) -> PanelContainer:
	var req_col = column(8)
	var is_max = idx >= rows.size() - 1
	var next_frac = 1.0
	if not is_max:
		var reqs: Array = rows[idx + 1][2]
		var sum_f = 0.0
		for req in reqs:
			sum_f += clampf(float(req[1]) / maxf(1.0, float(req[2])), 0.0, 1.0)
		next_frac = sum_f / maxf(1.0, float(reqs.size()))

	var head_row = row(8)
	head_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var head_txt = "✦ 已臻最高称号【%s】· 垂名千古" % rows[idx][0] if is_max else "距下一称号【%s】晋阶进度" % rows[idx + 1][0]
	var req_head = label(head_txt, 14, ST.CINNABAR)
	req_head.add_theme_font_override("font", bold_font)
	req_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(req_head)

	var pct_txt = "第 %d / %d 阶 · 100%%" % [rows.size(), rows.size()] if is_max else "第 %d / %d 阶 · 本阶进度 %d%%" % [idx + 1, rows.size(), roundi(next_frac * 100.0)]
	var pct_lbl = label(pct_txt, 12, Color("1f6f3c") if is_max else ST.INK_MUTED)
	pct_lbl.add_theme_font_override("font", bold_font)
	head_row.add_child(pct_lbl)
	req_col.add_child(head_row)

	# 8-rank milestone progress rail
	var ladder_bar = RankProgressBar.new()
	ladder_bar.name = "RankLadderBar"
	ladder_bar.setup(rows, idx, next_frac, ui_font, bold_font)
	req_col.add_child(ladder_bar)

	if not is_max:
		var rule = ColorRect.new()
		rule.color = Color("b69c72aa")
		rule.custom_minimum_size = Vector2(0, 1)
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		req_col.add_child(rule)

		var nxt = rows[idx + 1]
		for req in nxt[2]:
			var cur_v = int(req[1])
			var tgt_v = maxi(1, int(req[2]))
			var left = maxi(0, tgt_v - cur_v)
			var done = left == 0
			var line = row(10)
			line.alignment = BoxContainer.ALIGNMENT_CENTER

			var name_l = label("· %s" % req[0], 13, Color("1f6f3c") if done else ST.INK)
			name_l.add_theme_font_override("font", bold_font if done else ui_font)
			name_l.custom_minimum_size.x = 128
			line.add_child(name_l)

			var bar = ProgressBar.new()
			bar.name = "RankReqBar"
			bar.min_value = 0
			bar.max_value = tgt_v
			bar.value = mini(cur_v, tgt_v)
			bar.show_percentage = false
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.custom_minimum_size = Vector2(140, 10)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var bg_sb = style(Color("cbb994"), Color("8a663caa"), 4, 0)
			var fill_sb = style(Color("267346") if done else ST.CINNABAR, Color.TRANSPARENT, 4, 0)
			bar.add_theme_stylebox_override("background", bg_sb)
			bar.add_theme_stylebox_override("fill", fill_sb)
			line.add_child(bar)

			var val_txt = "%d / %d ✓ 已达成" % [cur_v, tgt_v] if done else "%d / %d · 还差 %d" % [cur_v, tgt_v, left]
			var val_l = label(val_txt, 12, Color("1f6f3c") if done else ST.CINNABAR)
			val_l.add_theme_font_override("font", bold_font)
			val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			val_l.custom_minimum_size.x = 136
			line.add_child(val_l)
			req_col.add_child(line)

	return panel(req_col, Color("b48c58"), Color("dfd0ad"), 12)

func close_inspect():
	if is_instance_valid(inspect_overlay):
		inspect_overlay.queue_free()
		inspect_overlay = null

# ==============================================================================
# BANKRUPTCY GAME OVER + TITLE SETTLEMENT SCROLL
# ==============================================================================
func check_bankruptcy():
	if striking or not pending_loot.is_empty() or modal_kind == "bankruptcy":
		return
	if state.can_continue_without_selling():
		return
	if state.has_sellable_kept_item():
		set_message("请在藏品展柜卖出可出售的藏品，筹钱继续开罐。", 4.0)
		return
	audio.play_sound("gameover")
	bankruptcy_menu()

func confirm_early_finish_menu():
	if striking or not pending_loot.is_empty():
		return
	hover_card.hide_card()
	close_inspect()
	var rep = state.campaign_report()
	var body = open_modal("early_confirm", "提前结算  封账确认")
	body.add_child(centered_text("确定要提前结束本局并按当前进度封账结算吗？", 16, ST.INK))
	body.add_child(centered_text("当前称号：【%s】 · 累计开罐 %d 只 · 现有盘缠 %d 金" % [rep.title, rep.opened, rep.money], 14, ST.CINNABAR))
	body.add_child(_build_rank_progress_card(rep.rows, int(rep.rank_index)))
	var btn_row = row(12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var b_yes = button("确认提前结算", func():
		audio.play_sound("gameover")
		bankruptcy_menu(true), false)
	var b_no = button("返回继续游玩", close_modal, true)
	btn_row.add_child(b_yes)
	btn_row.add_child(b_no)
	body.add_child(btn_row)

func bankruptcy_menu(early: bool = false):
	hover_card.hide_card()
	close_inspect()
	var body = open_modal("bankruptcy", "提前结业结算卷" if early else "歇业结算卷")
	var rep = state.campaign_report()

	body.add_child(centered_text("掌柜选择见好就收，就此封账结业。" if early else "盘缠不足，已无法继续开罐，铺中也无可售珍藏。", 14, ST.INK_MUTED))

	# Ceremonial Title Seal Box
	var title_box = column(6)
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var rk = centered_text(rep.title, 40, ST.CINNABAR)
	rk.add_theme_font_override("font", title_font)
	title_box.add_child(rk)
	title_box.add_child(centered_text("「%s」" % rep.subtitle, 15, ST.INK))
	body.add_child(panel(title_box, ST.CINNABAR, Color("d8c59e"), 14))

	# 8-Rank Ladder & Next Title Progress Bars
	body.add_child(_build_rank_progress_card(rep.rows, int(rep.rank_index)))

	# Stats 3x2 Grid
	var tiles = GridContainer.new()
	tiles.columns = 3
	tiles.add_theme_constant_override("h_separation", 8)
	tiles.add_theme_constant_override("v_separation", 8)
	for entry in [
		["累计开罐", "%d 只" % rep.opened],
		["有效敲击", "%d 次" % rep.hits],
		["图鉴收集", "%d / %d 种" % [rep.kinds, rep.total_items]],
		["累计收入", "%d 金" % rep.income],
		["本局代表藏品", rep.highlight],
		["最高雅集组合", "%d 组" % rep.peak_synergies],
	]:
		var box = column(2)
		var v = centered_text(entry[1], 18, ST.CINNABAR)
		v.add_theme_font_override("font", bold_font)
		box.add_child(v)
		box.add_child(centered_text(entry[0], 12, ST.INK_MUTED))
		var tile = panel(box, Color("b48c58"), Color("dfd0ad"), 8)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tiles.add_child(tile)
	body.add_child(tiles)

	body.add_child(button("重振旗鼓 · 开启新局", func():
		state.s = state.fresh()
		state.save()
		fx.clear()
		stage_fx.clear_transient()
		close_modal()
		views.switch_to("main", false)
		refresh_all()
		set_message("新局已开，祝掌柜旗开得胜！", 2.8), false))

# ==============================================================================
# MODALS (Cabinet Upgrade, Synergy Compendium, Relic Compendium, Pause Menu)
# ==============================================================================
func synergy_menu():
	var body = open_modal("synergy", "展柜套装特效谱")
	body.add_child(centered_text("摆满同一套装的全部「完美品相」激活特效；摆入未成套完美藏品也会触发【同源寻珍】，大幅提高同品质下该套装缺件与完美品相出率！炫彩孤品上柜即单独生效。", 13, ST.INK_MUTED))
	var displayed_map = state.displayed_kind_to_slots()
	var active_ids = state.active_synergies().map(func(x): return x.id)

	var ordered_sets: Array = state.all_sets().duplicate()
	ordered_sets.sort_custom(func(a, b):
		if int(a.tier) != int(b.tier):
			return int(a.tier) > int(b.tier)
		return String(a.id) < String(b.id))

	for syn in ordered_sets:
		var is_on = syn.id in active_ids
		var is_pris = bool(syn.get("prismatic", false))
		var tier_idx = int(syn.tier)
		var rname: String = state.data.rarities[tier_idx].name
		var req_items: Array = syn.items
		var have_count = 0
		for raw_k in req_items:
			if displayed_map.has(int(raw_k)):
				have_count += 1

		var col = column(5)
		var head = row(10)
		if is_pris:
			head.add_child(PUI.make_label("✦ [%s·独立特效] %s · %s" % [rname, syn.name, syn.get("bonus_name", "")], bold_font, 15, true, false, 1.15))
			var pstatus = PUI.make_label("✦ 已激活" if is_on else "单件完美入柜即生效", bold_font, 13, true, false, 1.05)
			pstatus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head.add_child(pstatus)
			col.add_child(head)
			col.add_child(label(String(syn.desc), 12, ST.INK, true))
		else:
			var nm = label("[%s] 【%s】" % [rname, syn.name], 15, ST.paper_rarity_color(tier_idx))
			nm.add_theme_font_override("font", bold_font)
			head.add_child(nm)
			var status_txt = "✦ 已集齐激活 · %s" % syn.desc if is_on else "进度 %d / %d 件完美入柜 · %s" % [have_count, req_items.size(), syn.desc]
			var status_l = label(status_txt, 13, Color("1f6f3c") if is_on else ST.INK_MUTED, true)
			status_l.add_theme_font_override("font", bold_font if is_on else ui_font)
			status_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head.add_child(status_l)
			col.add_child(head)

		var items_row = row(10)
		for raw_k in req_items:
			var k = int(raw_k)
			var has_it = displayed_map.has(k)
			var chip = row(4)
			var pic = TextureRect.new()
			pic.texture = item_texture("loot", k)
			pic.custom_minimum_size = Vector2(26, 26)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.modulate = Color.WHITE if has_it else Color(0.42, 0.38, 0.34, 0.62)
			chip.add_child(pic)
			if is_pris:
				chip.add_child(PUI.make_label(state.data.items[k].n + (" ✓" if has_it else ""), bold_font, 12, true, false, 1.05))
			else:
				var il = label(state.data.items[k].n + (" ✓" if has_it else ""), 12, Color("1f6f3c") if has_it else ST.INK_MUTED)
				il.add_theme_font_override("font", bold_font if has_it else ui_font)
				chip.add_child(il)
			items_row.add_child(chip)
		col.add_child(items_row)

		var card = PanelContainer.new()
		card.add_theme_stylebox_override("panel", ST.hammer_slot(is_on or is_pris))
		if is_pris:
			var pf = PUI.PrismaticGlowFrame.new()
			pf.setup(Color(0, 0, 0, 0), 3.0, 2.0, false)
			pf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			card.add_child(pf)
		card.add_child(col)
		body.add_child(card)

	body.add_child(button("返回展柜", close_modal, true))

func cabinet_menu():
	var lvl = int(state.s.cabinet_level)
	var max_lvl = state.cabinet_max_level()
	var body = open_modal("cabinet", "藏品展柜扩建")
	body.add_child(centered_text("%s · 当前 %d / %d 个完美展位（每次解锁 1 格）" % [state.cabinet_grade_name(lvl), state.cabinet_capacity(), ShopState.MAX_CABINET_SLOTS], 18, ST.INK))
	if lvl < max_lvl:
		var next_cap = int(state.data.cabinet_capacity[lvl + 1])
		var cost = int(state.data.cabinet_prices[lvl])
		if next_cap >= 9:
			body.add_child(centered_text("提示：第 9 格起属于高阶珍宝位，扩建费用将大幅攀升！", 13, ST.CINNABAR))
		var b = price_button("解锁第 %d 个展位（+1 格）" % next_cap, cost, func():
			if state.upgrade_cabinet():
				audio.play_sound("buy")
				refresh_all()
				check_bankruptcy()
				if modal_kind == "bankruptcy":
					return
			cabinet_menu())
		b.disabled = int(state.s.money) < cost
		body.add_child(b)
	else:
		body.add_child(centered_text("已是最高鎏金展柜 · 全部 14 展位开放", 16, ST.CINNABAR))
	body.add_child(button("返回展柜", close_modal, true))

func compendium_menu():
	var body = open_modal("compendium", "古玩图鉴谱")
	var disc = state.discovery_metrics()
	body.add_child(centered_text("已开出 %d / %d 种古玩（共 %d 套主题套装）· 累计挖出基准价值 %d 金币" % [disc.kinds, state.data.items.size(), state.all_sets().size(), disc.value], 15, ST.INK))
	var grid = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for i in state.data.items.size():
		var item = state.data.items[i]
		var found_n = int(state.s.found[i])
		var is_pris = state.is_prismatic(i)
		var item_set = state.set_for_item(i)
		var set_tag = String(item_set.get("name", ""))
		var rcol = ST.paper_rarity_color(state.level_for(i))
		var cell = column(3)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		var pic = TextureRect.new()
		pic.texture = item_texture("loot", i)
		pic.custom_minimum_size = Vector2(56, 56)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.modulate = Color.WHITE if found_n > 0 else Color(0.28, 0.24, 0.19, 0.35)
		cell.add_child(pic)
		if is_pris:
			var pl = PUI.make_label(item.n if found_n > 0 else "？？？", bold_font, 14, true, true, 1.1)
			pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_child(pl)
			var ps = PUI.make_label("炫彩 · 无价珍藏" + (" · ×%d" % found_n if found_n > 0 else ""), bold_font, 10, true, true, 0.95)
			ps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_child(ps)
		else:
			var nlbl = centered_text(item.n if found_n > 0 else "？？？", 13, rcol if found_n > 0 else ST.INK_MUTED)
			nlbl.add_theme_font_override("font", bold_font)
			cell.add_child(nlbl)
			var sub = "%s · %d · ×%d" % [set_tag, int(item.v), found_n] if found_n > 0 else "%s · %s" % [state.rarity_for(i).name, set_tag]
			cell.add_child(centered_text(sub, 10, ST.INK_MUTED))
		var card = PanelContainer.new()
		card.add_theme_stylebox_override("panel", ST.hammer_slot(found_n > 0))
		if is_pris:
			var pf = PUI.PrismaticGlowFrame.new()
			pf.setup(Color(0, 0, 0, 0), 2.5, 1.8, false)
			pf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			card.add_child(pf)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(cell)
		grid.add_child(card)
	body.add_child(grid)
	body.add_child(button("合上图鉴", close_modal, true))

func pause_menu():
	hover_card.hide_card()
	if modal_kind != "":
		close_modal()
		return
	var body = open_modal("pause", "敲罐记  菜单")
	body.add_child(centered_text("%s · 累计开罐 %d 只 · 收入 %d 金币" % [state.current_title(), int(state.s.opened), int(state.s.income)], 15, ST.INK))
	var rep = state.campaign_report()
	body.add_child(_build_rank_progress_card(rep.rows, int(rep.rank_index)))
	body.add_child(button("继续游玩", close_modal))
	body.add_child(button("提前结算 · 结束本局", func(): confirm_early_finish_menu(), true))
	body.add_child(button("音效：" + ("关" if audio.muted else "开"), func(): audio.muted = not audio.muted; modal_kind = ""; pause_menu(), true))
	body.add_child(button("重新开局", func():
		state.s = state.fresh()
		state.save()
		fx.clear()
		stage_fx.clear_transient()
		close_modal()
		views.switch_to("main", false)
		refresh_all()
		set_message("已开启新局", 2.2), true))
	body.add_child(button("保存并退出", func(): state.save(); get_tree().quit(), true))

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST and state:
		state.save()

# ==============================================================================
# SHARED ASSETS & SCROLL UI FACTORY
# ==============================================================================
func item_texture(type: String, kind: int) -> Texture2D:
	var p = "res://assets/release/%s_%02d.png" % [type, kind]
	return load(p) if ResourceLoader.exists(p) else null

func highres_texture(type: String, kind: int) -> Texture2D:
	var hi = "res://assets/art2d/items/%s_%02d.png" % [type, kind]
	return load(hi) if ResourceLoader.exists(hi) else item_texture(type, kind)

func prepare_fonts():
	var file = load("res://assets/fonts/NotoSerifSC.ttf")
	var regular = FontVariation.new()
	regular.base_font = file
	regular.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500.0}
	ui_font = regular
	var bold = FontVariation.new()
	bold.base_font = file
	bold.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700.0}
	bold_font = bold
	title_font = load("res://assets/fonts/MaShanZheng-Regular.ttf")

func style(bg: Color = BG, border: Color = LINE, radius: int = 8, padding: int = 10) -> StyleBoxFlat:
	var st = StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(1)
	st.set_corner_radius_all(radius)
	st.content_margin_left = padding
	st.content_margin_right = padding
	st.content_margin_top = padding
	st.content_margin_bottom = padding
	return st

func label(value: String, pixels: int = 15, color: Color = ST.INK, wrap: bool = false) -> Label:
	var l = Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", pixels)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func column(separation: int = 12) -> VBoxContainer:
	var n = VBoxContainer.new()
	n.add_theme_constant_override("separation", separation)
	return n

func row(separation: int = 10) -> HBoxContainer:
	var n = HBoxContainer.new()
	n.add_theme_constant_override("separation", separation)
	return n

func coins_row(amount: Label, dimensions: int) -> HBoxContainer:
	var line = row(6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var coin = TextureRect.new()
	coin.texture = coin_texture
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.custom_minimum_size = Vector2(dimensions, dimensions)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(coin)
	line.add_child(amount)
	return line

func panel(child: Control, border: Color = LINE, bg: Color = BG, pad: int = 12) -> PanelContainer:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(bg, border, 8, pad))
	p.add_child(child)
	return p

func button(value: String, action: Callable, secondary: bool = false) -> Button:
	var b = Button.new()
	b.text = value
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_font_override("font", bold_font)
	if secondary:
		ST.apply_silk_button(b, 16, 8)
	else:
		ST.apply_seal_button(b, 16, 8)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	b.focus_mode = Control.FOCUS_NONE
	return b

func price_button(value: String, cost: int, action: Callable) -> Button:
	var control = button("%s · %d" % [value, cost], action, false)
	control.icon = coin_texture
	control.expand_icon = true
	control.add_theme_constant_override("icon_max_width", 18)
	return control

func open_modal(kind: String, title_text: String) -> VBoxContainer:
	hover_card.hide_card()
	close_inspect()
	clear_modal()
	modal_kind = kind
	modal = Control.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.add_child(modal)
	var dark = ColorRect.new()
	dark.color = Color("06130ec9")
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(dark)
	modal_panel = PanelContainer.new()
	modal_panel.add_theme_stylebox_override("panel", ST.scroll_panel(38, 24))
	modal.add_child(modal_panel)
	modal_scroll = ScrollContainer.new()
	modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal_panel.add_child(modal_scroll)
	modal_body = column(14)
	modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_scroll.add_child(modal_body)
	var heading = label(title_text, 36, ST.CINNABAR)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", title_font)
	modal_body.add_child(heading)
	modal_body.minimum_size_changed.connect(func(): call_deferred("layout_ui"))
	call_deferred("layout_ui")
	return modal_body

func clear_modal():
	if modal:
		root_ui.remove_child(modal)
		modal.queue_free()
	modal = null
	modal_panel = null
	modal_body = null
	modal_scroll = null

func close_modal():
	clear_modal()
	modal_kind = ""

func centered_text(text: String, size_px: int = 15, color: Color = ST.INK_MUTED) -> Label:
	var node = label(text, size_px, color, true)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return node

# ==============================================================================
# AUTOMATED VERIFICATION
# ==============================================================================
func run_tests():
	var tests = load("res://tests/test_2d_shop.gd").new()
	add_child(tests)
	await tests.run(self)

func package_check():
	var ok = state.valid(state.s)
	var art_ok = true
	for bg in Views.BG_PATHS.values():
		if not ResourceLoader.exists(bg):
			art_ok = false
	for i in state.data.items.size():
		art_ok = _check_texture("res://assets/art2d/items/loot_%02d.png" % i, Vector2i(384, 384)) and art_ok
		art_ok = _check_texture("res://assets/release/loot_%02d.png" % i, Vector2i(256, 256)) and art_ok
	for name in ["auspicious_cloud_ring", "celestial_seal", "kintsugi_rift"]:
		art_ok = _check_texture("res://assets/art2d/vfx/vfx_%s.png" % name, Vector2i(1024, 1024)) and art_ok
	for name in ["gold_petal", "soft_spark"]:
		art_ok = _check_texture("res://assets/art2d/vfx/vfx_%s.png" % name, Vector2i(128, 128)) and art_ok
	art_ok = _check_texture("res://assets/art2d/vfx/vfx_divine_silk_pillar.png", Vector2i(512, 1024)) and art_ok
	art_ok = _check_texture("res://assets/art2d/vfx/vfx_imperial_plaque.png", Vector2i(1024, 256)) and art_ok
	for motif in StageFX.THEME_TEXTURES.values():
		art_ok = _check_texture(motif.resource_path, Vector2i(512, 512)) and art_ok
	for i in state.data.jars.size():
		if not ResourceLoader.exists("res://assets/art2d/items/jar_%02d.png" % i):
			art_ok = false
	for i in state.data.hammers.size():
		if not ResourceLoader.exists("res://assets/art2d/items/hammer_%02d.png" % i):
			art_ok = false
	for u in ["ui_scroll_panel", "ui_top_scroll", "ui_ledger_panel", "ui_paper_slip", "ui_seal_normal", "ui_silk_normal"]:
		if not ResourceLoader.exists("res://assets/art2d/ui/%s.png" % u):
			art_ok = false
	var no_3d = find_children("*", "Node3D", true, false).is_empty()
	ok = ok and art_ok and no_3d
	print("2D SCROLL UI PACKAGE CHECK: state=%s art=%s no_3d=%s -> %s" % [state.valid(state.s), art_ok, no_3d, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)

func _check_texture(path: String, expected: Vector2i) -> bool:
	var texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if texture == null or Vector2i(texture.get_size()) != expected:
		push_error("Missing texture or incorrect dimensions: %s (%s)" % [path, expected])
		return false
	return true
