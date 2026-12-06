extends Node

var app: Node
var failures: Array[String] = []
var checks: int = 0
var output: String = "D:/codex_work/after-the-signoff-T002/qa_v3"

func check(condition: bool, description: String):
	checks += 1
	if not condition:
		failures.append(description)
		push_error("2D V3 TEST FAIL: " + description)

func frames(count: int = 3):
	for i in count:
		await get_tree().process_frame

func wait_for_strike():
	var deadline = Time.get_ticks_msec() + 4000
	while app.striking and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(0.02).timeout

func next_roll(st: ShopState, chance: float, success: bool):
	while true:
		var saved_state = st.rng.state
		if (st.rng.randf() < chance) == success:
			st.rng.state = saved_state
			return

func shot(name_str: String):
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	app.get_viewport().get_texture().get_image().save_png(output + "/" + name_str + ".png")

func preview_reveal(kind: int, center: Vector2) -> float:
	var st: ShopState = app.state
	var tier = st.level_for(kind)
	var theme = StageFX2D.theme_for_reveal(tier, String(st.data.items[kind].get("set", "")))
	var duration = app.stage_fx.play_reveal_spectacle(center, tier, 0, app.highres_texture("loot", kind), st.data.items[kind].n, Color(st.rarity_for(kind).color), theme)
	app.fx.play_treasure_reveal(theme, center)
	return duration

func run(main: Node):
	app = main
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--qa-dir="):
			output = arg.trim_prefix("--qa-dir=")
	DirAccess.make_dir_recursive_absolute(output)

	var st: ShopState = app.state
	check(app.find_children("*", "Node3D", true, false).is_empty(), "zero Node3D nodes")
	check(app.PAGES.size() == 2, "two pages: main and gallery")

	# 1. Verify 100 items, strictly decreasing tier counts, Genesis Godstone in Mythic, 4/5-piece-only sets & Tier 6 Prismatic!
	check(st.data.items.size() == 100, "exact total of 100 items")
	check(st.data.rarities.size() == 7, "7 rarities: Common..Mythic + Prismatic")
	check(st.level_for(22) == 5 and st.rarity_for(22).name == "神话", "Genesis Godstone is categorized under Mythic")
	check(st.level_for(29) == 6 and st.is_prismatic(29) and st.is_unsellable(29) and st.loot_price(29, 0) == 0, "Prismatic heirloom is Tier 6 unsellable with 0 gold sell value")
	check(st.sell_unclaimed(29, 0) == -1, "sell_unclaimed refuses selling the unsellable prismatic heirloom")

	var tier_counts = [0, 0, 0, 0, 0, 0, 0]
	for i in st.data.items.size():
		tier_counts[st.level_for(i)] += 1
	var strictly_dec = true
	for ti in range(tier_counts.size() - 1):
		if tier_counts[ti] <= tier_counts[ti + 1]:
			strictly_dec = false
	check(strictly_dec and tier_counts == [28, 24, 18, 14, 10, 5, 1], "item counts strictly decrease per tier: 28>24>18>14>10>5>1")

	var common_sets = 0
	var sets_uniform = true
	var only_4_or_5 = true
	var covered_items: Dictionary = {}
	for st_def in st.all_sets():
		if int(st_def.tier) == 0:
			common_sets += 1
		if not bool(st_def.get("standalone", false)) and st_def.items.size() not in [4, 5]:
			only_4_or_5 = false
		for raw_k in st_def.items:
			var k = int(raw_k)
			covered_items[k] = true
			if st.level_for(k) != int(st_def.tier):
				sets_uniform = false
	check(sets_uniform and only_4_or_5 and covered_items.size() == 100 and common_sets == 6, "all 100 items belong to uniform-rarity 4/5-piece sets (no 3-piece sets) with 6 Common sets")

	var copper_max = 0
	for e in st.jar_drop_entries(0): copper_max = maxi(copper_max, int(e.tier))
	var obs_min = 99; var obs_max = 0
	var obs_has_prismatic = false
	for e in st.jar_drop_entries(4):
		obs_min = mini(obs_min, int(e.tier))
		obs_max = maxi(obs_max, int(e.tier))
		if int(e.kind) == 29:
			obs_has_prismatic = is_equal_approx(float(e.prob), 0.004)
	var other_has_prismatic = false
	for jk in 4:
		for e in st.jar_drop_entries(jk):
			if int(e.kind) == 29:
				other_has_prismatic = true
	check(copper_max <= 2 and obs_min >= 3 and obs_max == 6, "jar tiers strictly separated with tier 6 prismatic in obsidian")
	check(obs_has_prismatic and not other_has_prismatic, "prismatic heirloom (0.40%) is strictly exclusive to obsidian jar")
	var obs_sets = st.jar_set_probabilities(4)
	var obs_set_sum = 0.0
	for se in obs_sets: obs_set_sum += float(se.prob)
	check(obs_sets.size() == 7 and is_equal_approx(obs_set_sum, 1.0), "obsidian hover set probabilities sum to 100%")

	var bulk_shop = ShopState.new(false)
	var single_shop = ShopState.new(false)
	check(bulk_shop.s.jar_counts == [3, 2, 1, 0, 0] and bulk_shop.cabinet_capacity() == 3, "new run starts with 3 copper, 2 silver, 1 gold and 3 cabinet slots")
	check(bulk_shop.effective_stock_price(1) == 49 and bulk_shop.effective_stock_price(10) == 490, "first phase stock unit costs 49 gold")
	bulk_shop.s.money = 489
	check(not bulk_shop.purchase_stock(10).ok and int(bulk_shop.s.restocked) == 0 and bulk_shop.total_jars() == 6, "unaffordable batch leaves the phase and stock intact")
	bulk_shop.s.money = 20000
	single_shop.s.money = 20000
	bulk_shop.rng.seed = 661
	single_shop.rng.seed = 661
	check(bulk_shop.purchase_stock(10).ok, "batch purchase succeeds at the displayed price")
	for _i in 10:
		single_shop.purchase_stock(1)
	check(bulk_shop.s == single_shop.s, "batch matches ten single buys in stock, spend and phase")
	bulk_shop.s.restocked = 16
	check(bulk_shop.effective_stock_price(1) == 68 and is_equal_approx(bulk_shop.stock_probability(4), 0.035), "second phase raises stock price to 68 and improves obsidian odds")
	bulk_shop.s.restocked = 32
	check(bulk_shop.effective_stock_price(1) == 92 and is_equal_approx(bulk_shop.stock_probability(4), 0.055), "third phase raises stock price to 92")
	bulk_shop.s.restocked = 80
	check(bulk_shop.effective_stock_price(1) == 198, "late market applies progressive inflation step to prevent infinite gold")

	# Verify strictly DECREASING Perfect wear rate as rarity / jar tier increases (low = higher perfect, high = lower perfect!)
	var prev_tier_perf = 999.0
	var tier_wear_dec = true
	for t in 6:
		var tw = bulk_shop.data.tier_wear_weights[t]
		var pf = float(tw[0]) / float(tw[0] + tw[1] + tw[2])
		if pf >= prev_tier_perf:
			tier_wear_dec = false
		prev_tier_perf = pf
	var prev_jar_perf = 999.0
	var jar_wear_dec = true
	for jk in 5:
		var jpf = float(bulk_shop.jar_wear_probabilities(jk)[0])
		if jpf >= prev_jar_perf:
			jar_wear_dec = false
		prev_jar_perf = jpf
	check(tier_wear_dec and jar_wear_dec, "perfect wear rate strictly decreases from low to high rarity and jar tier")

	# Verify Mythic drop rates are genuinely rare & prestigious, and 「展柜同源寻珍」 strictly preserves rarity tier totals!
	var cry_myth = 0.0
	for tinfo in bulk_shop.jar_tier_probabilities(3):
		if int(tinfo.tier) == 5: cry_myth = float(tinfo.prob)
	var obs_myth = 0.0
	for tinfo in bulk_shop.jar_tier_probabilities(4):
		if int(tinfo.tier) == 5: obs_myth = float(tinfo.prob)
	check(is_equal_approx(cry_myth, 0.012) and is_equal_approx(obs_myth, 0.036), "mythic drop rates are rare: 1.2% in crystal, 3.6% in obsidian")

	var aff_shop = ShopState.new(false)
	aff_shop.keep_unclaimed(10, 0) # Mount 1 Perfect piece of 金殿御器套 (tier 3: [10, 17, 18, 26])
	var aff_mult = aff_shop.hunted_missing_multipliers()
	check(aff_mult.has(17) and aff_mult.has(18) and aff_mult.has(26) and not aff_mult.has(10), "mounted incomplete set boosts its missing pieces via 同源寻珍")
	var base_obs_w = aff_shop.data.jars[4].w
	var eff_obs_w = aff_shop.effective_jar_drop_weights(4, aff_mult)
	check(float(eff_obs_w[17]) > float(base_obs_w[17]), "missing piece weight increases inside its tier")
	var base_tier_sums = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var eff_tier_sums = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for i in 100:
		base_tier_sums[aff_shop.level_for(i)] += float(base_obs_w[i])
		eff_tier_sums[aff_shop.level_for(i)] += float(eff_obs_w[i])
	var tiers_preserved = true
	for t in 7:
		if not is_equal_approx(base_tier_sums[t], eff_tier_sums[t]):
			tiers_preserved = false
	check(tiers_preserved, "同源寻珍 strictly preserves every rarity tier total probability (Mythic/Prismatic unchanged)")

	var rank_shop = ShopState.new(false)
	rank_shop.s.money = 99999
	rank_shop.s.income = 99999
	check(rank_shop.current_rank_index() == 0, "cash and sales do not award titles")
	rank_shop.s.opened = 4
	check(rank_shop.current_title() == "罐子克星", "four openings award the first title")
	rank_shop.s.opened = 45
	for i in 36:
		rank_shop.s.found[i] = 1
	rank_shop.s.found[20] = 2 # Legendary
	check(rank_shop.current_rank_index() == 5 and rank_shop.current_title() == "传世掌柜", "without set synergies, progress caps at Rank 5 传世掌柜")
	rank_shop.s.peak_synergies = 1
	check(rank_shop.current_rank_index() == 6 and rank_shop.current_title() == "敲罐宗师", "activating a set synergy unlocks second-to-last title 敲罐宗师")
	for i in 56:
		rank_shop.s.found[i] = 1
	rank_shop.s.found[20] = 8
	rank_shop.s.found[22] = 2 # Mythic
	rank_shop.s.peak_synergies = 2
	check(rank_shop.current_rank_index() == 7 and rank_shop.current_title() == "神话缔造者", "final title 神话缔造者 requires 2 mythics + 54 kinds + 8 legendaries + 2 active sets")

	# 2. Verify phased hammer strike cadence lock (not instant!)
	st.s = st.fresh()
	st.s.jar_counts = [5, 3, 2, 1, 1]
	st.s.money = 3000
	app.refresh_all()
	await frames(4)
	app.views.jar_slots[0]._on_enter()
	await frames()
	await shot("00b-copper-sets-hover")
	app.views.jar_slots[0]._on_exit()
	app.views.jar_slots[4]._on_enter()
	await frames()
	check(app.hover_card.visible and app.hover_card.current_jar == 4, "obsidian hover card is shown")
	check(not app.views.jar_slots[4].hammer_preview.visible, "ineligible wood hammer has no obsidian preview")
	await shot("00-obsidian-hammer-comparison")
	app.views.jar_slots[4]._on_exit()
	var hits_before = int(st.s.hits)
	app.on_jar_clicked(0, app.views.jar_slots[0])
	check(app.striking == true, "clicking jar enters phased hammer cadence lock")
	# Attempt instant rapid double-click while striking -> must be ignored!
	app.on_jar_clicked(0, app.views.jar_slots[0])
	await wait_for_strike()
	if not app.pending_loot.is_empty():
		app._choose_sell_loot()
	await frames(3)
	check(not app.striking, "hammer swing cadence finishes cleanly and unlocks")
	check(int(st.s.hits) == hits_before + 1, "rapid double-click blocked during hammer swing interval")

	# Eligibility, independent rolls, durability costs and legacy migration
	st.s = st.fresh()
	st.s.jar_counts[4] = 2
	st.s.money = 2500
	var expected_rates = [[0.72, 0.15, 0, 0, 0], [0.80, 0.66, 0.14, 0, 0], [0.86, 0.75, 0.62, 0.13, 0], [0.92, 0.84, 0.74, 0.60, 0.16]]
	var cross_wear = [6, 7, 8, 10]
	for q in expected_rates.size():
		for k in st.data.jars.size():
			check(is_equal_approx(st.break_probability(k, q), float(expected_rates[q][k])), "break rate for hammer %d / jar %d" % [q, k])
		check(st.strike_wear(q + 1, q) == cross_wear[q] and st.strike_wear(q, q) == 1, "cross-tier wear for hammer %d" % q)
	app.refresh_all()
	await frames()
	var initial = st.s.duplicate(true)
	var rng_state = st.rng.state
	app.on_jar_clicked(4, app.views.jar_slots[4])
	check(not app.striking and st.s == initial, "ineligible click does not animate or modify state")
	check(not st.strike_jar(4).ok and st.s == initial and st.rng.state == rng_state, "ineligible strike spends neither wear nor a roll")
	var gold_price = int(st.data.hammers[3].price)
	check(gold_price == 1950 and st.buy_hammer(3) and st.active_hammer() == 3 and int(st.s.money) == 2500 - gold_price, "gold hammer costs 1950 and equips cleanly")
	st.s.money = gold_price
	check(st.buy_hammer(3), "a spare supplies durability for repeated attempts")
	for hit in 5:
		next_roll(st, 0.16, false)
		var strike = st.strike_jar(4)
		check(strike.ok and not strike.broken and strike.dur_cost == 10, "obsidian miss %d uses 10 wear and does not trigger a guarantee" % (hit + 1))
	check(st.s.jar_counts[4] == 2 and int(st.s.hammer_dur[3]) == 14, "misses keep jars in inventory and spend all 50 wear across spare")
	app.refresh_all()
	await frames()
	next_roll(st, 0.16, true)
	app.on_jar_clicked(4, app.views.jar_slots[4])
	await wait_for_strike()
	check(not app.pending_loot.is_empty() and int(st.s.jar_counts[4]) == 1 and int(st.s.hammer_dur[3]) == 4, "a successful roll awards loot and spends the full 10 cross-tier wear")
	if not app.pending_loot.is_empty():
		var milestone = app.inspect_overlay.find_child("DiscoveryMilestone", true, false)
		check(is_instance_valid(milestone) and "图鉴首次收录" in milestone.text, "first obsidian pull shows discovery milestone in appraisal")
		if st.is_unsellable(int(app.pending_loot.kind)):
			app._choose_keep_loot()
		else:
			var price = st.loot_price(int(app.pending_loot.kind), int(app.pending_loot.wear))
			var previous_money = int(st.s.money)
			app._choose_sell_loot()
			check(int(st.s.money) == previous_money + price, "selling from the real loot overlay grants the displayed price")

	st.s.hammer_dur[3] = 4
	check(not st.strike_jar(4).ok and int(st.s.hammer_dur[3]) == 4, "insufficient durability blocks a cross-tier hit")
	st.s.money = gold_price
	check(st.buy_hammer(3) and int(st.s.hammer_spare[3]) == 1, "buying another gold hammer adds a spare")
	next_roll(st, 0.16, false)
	var final_strike = st.strike_jar(4)
	check(final_strike.hammer_broke and not final_strike.broken and int(st.s.hammer_dur[3]) == 26 and int(st.s.hammer_spare[3]) == 0, "six wear carry over to the spare to pay the full 10 cross-tier cost")
	var save_path = output.path_join("balance-save-%d.json" % OS.get_process_id())
	var saved = ShopState.new(true, save_path)
	saved.s = st.s.duplicate(true)
	saved.s.restocked = 17
	saved.save()
	var reloaded = ShopState.new(true, save_path)
	check(not reloaded.s.has("jar_damage") and int(reloaded.s.jar_counts[4]) == 1, "current saves persist inventory without jar damage")
	check(int(reloaded.s.restocked) == 17 and reloaded.effective_stock_price(1) == 68, "reloading preserves stock progression and progressive phase pricing")
	var legacy = st.s.duplicate(true)
	legacy.version = 3
	legacy.found = legacy.found.slice(0, 29)
	legacy.jar_damage = [0, 0, 0, 0, 72]
	var legacy_file = FileAccess.open(save_path, FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify(legacy))
	legacy_file.close()
	var migrated = saved.read_snapshot(save_path)
	check(not migrated.is_empty() and int(migrated.version) == ShopState.SAVE_VERSION and not migrated.has("jar_damage") and migrated.found.size() == 100, "v3 accumulated damage is removed and found padded to 100")
	check(not migrated.is_empty() and int(migrated.jar_counts[4]) == 1 and int(migrated.money) == int(st.s.money) and int(migrated.hammer_dur[3]) == 26 and int(migrated.restocked) == 0, "migration preserves assets and opens the new market at its first phase")
	var v9_save = st.s.duplicate(true)
	v9_save.version = 9
	v9_save.restocked = 17
	v9_save.cabinet_level = 3
	v9_save.cabinet_slots = v9_save.cabinet_slots.slice(0, 9)
	var v9_file = FileAccess.open(save_path, FileAccess.WRITE)
	v9_file.store_string(JSON.stringify(v9_save))
	v9_file.close()
	var v9_migrated = saved.read_snapshot(save_path)
	check(not v9_migrated.is_empty() and int(v9_migrated.version) == ShopState.SAVE_VERSION and v9_migrated.cabinet_slots.size() == 14 and int(v9_migrated.cabinet_level) == 6 and int(v9_migrated.restocked) == 17, "v9 9-slot save migrates cleanly to v10 14-slot format preserving 9 unlocked slots")
	DirAccess.remove_absolute(save_path)

	# 3. Verify Tier 5 Mythic Genesis Godstone + Tier 6 Prismatic Easter-Egg Spectacle!
	app.stage_fx.clear_transient()
	app.fx.clear()
	app.set_message("")
	var center_pt = app.views.jar_global_center(4)
	preview_reveal(45, center_pt)
	check(app.stage_fx.reveal_theme == StageFX2D.RevealTheme.BASIC and app.stage_fx.set_motif == null and app.stage_fx.cloud == null, "rare dark-themed loot has the basic reveal")
	app.stage_fx.clear_transient()
	app.fx.clear()
	var previews = [
		[10, StageFX2D.RevealTheme.COURT, "01a-court-drapes"],
		[46, StageFX2D.RevealTheme.ARMS, "01b-arms-sweep"],
		[90, StageFX2D.RevealTheme.TALISMAN, "01c-talisman-orbit"],
		[95, StageFX2D.RevealTheme.LOTUS, "01d-dynasty-lotus"],
		[49, StageFX2D.RevealTheme.ABYSS, "01e-abyss-ink"],
	]
	for preview in previews:
		preview_reveal(int(preview[0]), center_pt)
		var theme = int(preview[1])
		var motif: Sprite2D = app.stage_fx.set_motif
		check(app.stage_fx.reveal_theme == theme and motif != null and motif.texture == StageFX2D.THEME_TEXTURES[theme] and app.stage_fx.cloud == null, "set reveal uses its own texture and no auspicious cloud: %s" % preview[2])
		if DisplayServer.get_name() != "headless":
			await get_tree().create_timer(0.56).timeout
			await shot(String(preview[2]))
		app.stage_fx.clear_transient()
		app.fx.clear()
	preview_reveal(22, center_pt)
	var genesis_motif: Sprite2D = app.stage_fx.set_motif
	check(app.stage_fx.reveal_theme == StageFX2D.RevealTheme.GENESIS and genesis_motif != null and genesis_motif.texture == StageFX2D.THEME_TEXTURES[StageFX2D.RevealTheme.GENESIS] and app.stage_fx.cloud == null, "genesis mythic reveal uses the eclipse motif")
	await get_tree().create_timer(0.62).timeout
	await shot("01-genesis-spectacle")
	app.stage_fx.clear_transient()
	app.fx.clear()

	# Tier 6 Prismatic Easter Egg: Act 1 Dimensional Rift + Act 2/3 Celestial Astrolabe & Fireworks!
	var pdur = preview_reveal(29, center_pt)
	check(pdur >= 3.0, "prismatic spectacle runs an extended multi-stage duration")
	var cloud: Sprite2D = app.stage_fx.cloud
	check(cloud != null and cloud.texture == StageFX2D.CLOUD and app.stage_fx.set_motif == null and "祥瑞幻彩壁" in app.stage_fx.plaque_title.text, "the renamed heirloom has the exclusive cloud and updated title")
	await get_tree().create_timer(0.36).timeout
	await shot("05-prismatic-rift-act1")
	await get_tree().create_timer(1.25).timeout
	await shot("06-prismatic-climax-act2")
	await get_tree().create_timer(0.87).timeout
	await shot("06b-prismatic-relic-act3")
	app.stage_fx.clear_transient()
	app.fx.clear()

	# Verify Prismatic Appraisal Scroll (unsellable -> no sell button, multi-color radiant UI!)
	st.s = st.fresh()
	st.s.found[29] = 1
	app._open_loot_choice(29, 0, center_pt, "图鉴首次收录  ｜  绝世炫彩孤品")
	await frames(6)
	var has_sell_btn = false
	var has_keep_btn = false
	for b in app.inspect_overlay.find_children("*", "Button", true, false):
		var lbl = b.text + String(b.get_meta("display_label", ""))
		if "卖出" in lbl:
			has_sell_btn = true
		if "珍藏" in lbl:
			has_keep_btn = true
	check(not has_sell_btn and has_keep_btn, "prismatic appraisal scroll has glowing Keep button and no Sell button")
	await get_tree().create_timer(0.20).timeout
	await shot("07-prismatic-appraisal")
	var money_before_refuse = int(st.s.money)
	app._choose_sell_loot()
	check(not app.pending_loot.is_empty() and int(st.s.money) == money_before_refuse, "attempting to sell pending prismatic item is blocked")
	app._choose_keep_loot()
	check(app.pending_loot.is_empty() and st.displayed_count() == 1, "keeping prismatic heirloom mounts it directly in display cabinet")

	# 4. Verify 3->14 Slot-by-Slot Cabinet Progression, Single-Effect/Gated Sets & Anti-Exploit Floor!
	st.s = st.fresh()
	check(st.cabinet_capacity() == 3 and int(st.data.cabinet_prices[0]) == 80 and int(st.data.cabinet_prices[5]) == 1000 and int(st.data.cabinet_prices[10]) == 8200, "cabinet starts at 3 slots and escalates steeply from 9th slot onward to 14")
	st.s.money = 50000
	var up_ok = true
	for step_i in 11:
		var before_cap = st.cabinet_capacity()
		if not st.upgrade_cabinet() or st.cabinet_capacity() != before_cap + 1:
			up_ok = false
	check(up_ok and st.cabinet_capacity() == 14 and not st.upgrade_cabinet(), "cabinet unlocks strictly 1 slot at a time up to max 14 slots")

	# Flawed (wear 1) MUST NOT mount in cabinet!
	var r_flawed = st.keep_unclaimed(11, 1)
	check(int(r_flawed.mounted_slot) == -1 and st.displayed_count() == 0, "flawed item cannot mount in cabinet")
	check(not st.can_mount_item(r_flawed.id), "can_mount_item rejects non-perfect item")

	# Partial 5-piece set MUST NOT activate! (Mount 4 of 5 pieces of 玄夜暗影套: 43, 44, 45, 81)
	for k in [43, 44, 45, 81]:
		st.s.found[k] = 1
		st.keep_unclaimed(k, 0)
	check(st.active_synergies().is_empty(), "incomplete 5-piece set (4/5 pieces) does not activate")

	# Complete 5th piece of 玄夜暗影套 (82) -> Rare set grants cross_wear_reduce -2 ONLY (NO hammer reach!)
	st.s.found[82] = 1
	st.keep_unclaimed(82, 0)
	check(st.active_synergies().size() == 1 and st.active_synergies()[0].id == "eclipse_dark", "completing all 5 perfect pieces of 玄夜暗影套 activates set bonus")
	check(not st.hammer_matches_jar(4, 2) and st.strike_wear(4, 3) == 8, "Rare 玄夜暗影套 no longer grants Steel->Obsidian reach and reduces Gold->Obsidian wear from 10 to 8")

	# Add Epic 5-piece 将门兵戈套 (9, 46, 47, 88, 89) -> Epic unlocks hammer_reach_bonus +1, and hard floor keeps Steel->Obsidian wear high (>=7)!
	for k in [9, 46, 47, 88, 89]:
		st.s.found[k] = 1
		st.keep_unclaimed(k, 0)
	check(st.hammer_matches_jar(4, 2) and st.strike_wear(4, 2) == 10, "Epic 将门兵戈套 unlocks reach +1 while anti-exploit floor keeps Steel->Obsidian wear heavy (10 dur)")

	# Test single-effect Tier-0 sets: 暗影残器套 (31..34,54 -> hammer_discount) & 渔樵旧物套 (60..64 -> extra_stock_chance 22%)!
	var mech_shop = ShopState.new(false)
	mech_shop.s.money = 50000
	for _u in 8:
		mech_shop.upgrade_cabinet()
	var base_hammer_cost = mech_shop.effective_hammer_price(3)
	for k in [31, 32, 33, 34, 54]:
		mech_shop.keep_unclaimed(k, 0)
	check(mech_shop.effective_hammer_price(3) < base_hammer_cost, "暗影残器套 discounts hammer purchase price")
	for k in [60, 61, 62, 63, 64]:
		mech_shop.keep_unclaimed(k, 0)
	mech_shop.rng.seed = 909
	var got_bonus_jar = false
	for _t in 8:
		var pr = mech_shop.purchase_stock(10)
		if int(pr.get("bonus_jars", 0)) > 0:
			got_bonus_jar = true
			break
	check(got_bonus_jar, "extra_stock_chance grants free bonus jars during restock")

	# Showcase 14-slot Gallery with 2 full 4-piece sets + standalone Prismatic!
	st.s = st.fresh()
	st.s.money = 50000
	for _u in 11:
		st.upgrade_cabinet()
	for k in [10, 17, 18, 26, 6, 8, 15, 79]: # 4-piece 金殿御器套 + 4-piece 翠玉流光套
		st.s.found[k] = 1
		st.keep_unclaimed(k, 0)
	var base_price_before_pris = st.loot_price(9, 0)
	st.s.found[29] = 1
	var pris_keep = st.keep_unclaimed(29, 0)
	check(int(pris_keep.mounted_slot) >= 0 and st.sell_kept_item(pris_keep.id) == -1, "prismatic heirloom mounts in cabinet and cannot be sold from kept items")
	var syns = st.active_synergies()
	check(syns.size() == 3, "2 full 4-piece sets + 1 standalone prismatic effect activate cleanly in 14-slot cabinet")
	check(st.loot_price(9, 0) > base_price_before_pris, "standalone prismatic effect boosts sell price")
	check(float(st.synergy_bonuses().free_strike_chance) >= 0.30 and float(st.synergy_bonuses().double_loot_chance) >= 0.20, "prismatic + 金殿御器套 expose free_strike and double_loot chances")

	app.switch_page("gallery")
	await frames(8)
	check(app.stage_fx.synergy_links.size() >= 6, "glowing set links connect all completed 4-piece set exhibits in gallery")
	await shot("02-gallery-synergies")

	app.synergy_menu()
	await frames(6)
	await shot("03-synergy-scroll")
	app.close_modal()

	app.compendium_menu()
	await frames(6)
	await shot("08-compendium-50")
	app.close_modal()

	# Exhibit and appraisal share the item-specific aura even without a completed set.
	st.s = st.fresh()
	st.s.money = 50000
	for _slot in st.cabinet_max_level():
		st.upgrade_cabinet()
	var halo_kinds = [95, 49, 22, 29, 6, 46]
	var halo_textures = [
		StageFX2D.THEME_TEXTURES[StageFX2D.RevealTheme.LOTUS],
		StageFX2D.THEME_TEXTURES[StageFX2D.RevealTheme.ABYSS],
		StageFX2D.THEME_TEXTURES[StageFX2D.RevealTheme.GENESIS],
		StageFX2D.CLOUD, null, null,
	]
	var kept_ids: Array[String] = []
	for kind in halo_kinds:
		kept_ids.append(st.keep_unclaimed(kind, 0).id)
	app.fx.clear()
	app.set_message("")
	app.refresh_all()
	await frames(6)
	for slot in halo_kinds.size():
		var exhibit_halo = app.views.cabinet_slot_nodes[slot].find_child("RelicHalo", true, false) as RelicHalo2D
		var expected: Texture2D = halo_textures[slot]
		if expected == null:
			check(exhibit_halo == null, "rare and epic exhibits do not add a persistent rarity halo")
		else:
			check(is_instance_valid(exhibit_halo) and exhibit_halo.motif.texture == expected, "cabinet halo matches the item's set in slot %d" % slot)
	var heirloom_halo = app.views.cabinet_slot_nodes[3].find_child("RelicHalo", true, false) as RelicHalo2D
	check(is_instance_valid(heirloom_halo) and heirloom_halo.seal != null and heirloom_halo.stars.size() == 4, "prismatic cabinet halo adds the exclusive second seal and orbiting glints")
	await shot("10-gallery-relic-halos")

	app.inspect_kept_item(kept_ids[1])
	var abyss_halo = app.inspect_overlay.find_child("RelicHalo", true, false) as RelicHalo2D
	check(is_instance_valid(abyss_halo) and abyss_halo.motif.texture == halo_textures[1], "inspecting an exhibited abyss relic preserves the ink halo")
	await get_tree().create_timer(0.22).timeout
	await shot("11-abyss-appraisal-halo")
	app.close_inspect()

	app.switch_page("main")
	app._open_loot_choice(22, 1, app.views.jar_global_center(4), "")
	var mythic_halo = app.inspect_overlay.find_child("RelicHalo", true, false) as RelicHalo2D
	check(is_instance_valid(mythic_halo) and mythic_halo.motif.texture == halo_textures[2], "newly opened mythic loot shows the matching background even at imperfect wear")
	await get_tree().create_timer(0.22).timeout
	await shot("12-mythic-appraisal-halo")
	app.pending_loot = {}
	app.close_inspect()

	# Reproduce the stalled crystal-jar save from the main screen.
	st.s = st.fresh()
	st.s.money = 40
	st.s.restocked = 56
	st.s.opened = 132
	st.s.jar_counts = [0, 0, 0, 1, 0]
	st.s.hammer_dur = [24, 32, 5, 3]
	st.s.hammer_spare = [1, 1, 0, 0]
	st.s.selected_hammer = 2
	app.switch_page("main")
	app.refresh_all()
	await frames(4)
	check(not st.is_bankrupt() and st.usable_hammer_for_jar(3) == 3, "three gold durability can still open crystal while steel needs six")
	app.views.jar_slots[3]._on_enter()
	await frames()
	await shot("09-crystal-hammer-fallback")
	app.on_jar_clicked(3, app.views.jar_slots[3])
	check(not app.striking and st.active_hammer() == 3 and int(st.s.hammer_dur[3]) == 3, "first click changes to gold without spending a swing")
	for _i in 3:
		next_roll(st, 0.60, false)
		app.on_jar_clicked(3, app.views.jar_slots[3])
		await wait_for_strike()
	check(int(st.s.hammer_dur[3]) == 0 and int(st.s.hammer_dur[2]) == 5 and app.modal_kind == "bankruptcy", "last usable swing triggers settlement when it misses")
	app.close_modal()
	var sale = st.keep_unclaimed(0, 0)
	app.check_bankruptcy()
	check(app.modal_kind.is_empty() and "藏品展柜" in app.prompt_label.text, "a sellable keepsake gives the player a recovery hint")
	st.sell_kept_item(sale.id)

	# 5. Verify Bankruptcy -> Game Over Title Settlement Scroll!
	st.s = st.fresh()
	st.s.opened = 18
	st.s.hits = 42
	st.s.income = 2480
	st.s.found[6] = 2; st.s.found[9] = 1; st.s.found[11] = 1
	st.s.money = 12
	st.s.jar_counts = [0, 0, 0, 0, 0]
	st.s.hammer_dur = [0, 0, 0, 0]
	st.s.kept_items.clear()
	st.s.jar_counts[4] = 2
	st.s.hammer_dur[0] = 24
	check(st.is_bankrupt(), "obsidian and a wood hammer do not prevent bankruptcy")
	st.s.money = st.effective_stock_price(1)
	check(not st.is_bankrupt(), "affording a new crate still offers a route to playable jars")
	st.s.money = 12
	st.s.found[29] = 1
	st.keep_unclaimed(29, 0)
	check(st.is_bankrupt(), "holding only an unsellable prismatic heirloom does not soft-lock bankruptcy")
	check(st.campaign_report().highlight == "祥瑞幻彩壁", "renamed prismatic heirloom is highlighted as the campaign centerpiece")
	app.check_bankruptcy()
	await frames(6)
	check(app.modal_kind == "bankruptcy", "bankruptcy opens settlement scroll with rank title")
	var ladder_bar = app.modal.find_child("RankLadderBar", true, false)
	var req_bars = app.modal.find_children("RankReqBar*", "ProgressBar", true, false)
	check(is_instance_valid(ladder_bar) and not req_bars.is_empty(), "settlement scroll displays 8-rank progress rail and per-requirement progress bars")
	await shot("04-bankruptcy-title")
	app.close_modal()

	# 6. Verify Early Finish Confirmation & Early Settlement Scroll!
	st.s.money = 1000
	app.confirm_early_finish_menu()
	await frames(6)
	check(app.modal_kind == "early_confirm", "early finish opens confirmation modal")
	await shot("10-early-finish")
	app.bankruptcy_menu(true)
	await frames(6)
	check(app.modal_kind == "bankruptcy", "confirming early finish opens settlement scroll cleanly")
	app.close_modal()

	var report = {"checks": checks, "failures": failures, "status": "PASS" if failures.is_empty() else "FAIL"}
	var f = FileAccess.open(output + "/QA_V3结果.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	print("2D V3 TEST: %d checks, %d failures -> %s" % [checks, failures.size(), report.status])
	for err in failures:
		print("  FAIL: " + err)
	get_tree().quit(0 if failures.is_empty() else 1)
