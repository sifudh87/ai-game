class_name ShopState
extends RefCounted

const Ranks = preload("res://scripts/ranks.gd")
const SAVE_PATH = "user://qiaoguanji_2d_v1.json"
const SAVE_VERSION = 10
const START_CASH = 450
const MAX_CABINET_SLOTS = 14
const LEGACY_HAMMER_DURABILITY = 25

var data: Dictionary
var s: Dictionary
var persist: bool = true
var path: String = SAVE_PATH
var rng = RandomNumberGenerator.new()

func _init(enabled: bool = true, file: String = SAVE_PATH):
	persist = enabled
	path = file
	rng.randomize()
	data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/release/rules.json"))
	s = fresh()
	if persist:
		var loaded = read_snapshot(path)
		if not loaded.is_empty():
			s = loaded

func fresh() -> Dictionary:
	var found_arr: Array = []
	found_arr.resize(data.items.size())
	found_arr.fill(0)
	var cab_slots: Array = []
	cab_slots.resize(MAX_CABINET_SLOTS)
	cab_slots.fill("")
	return {
		"version": SAVE_VERSION,
		"money": START_CASH,
		"jar_counts": [3, 2, 1, 0, 0],
		"restocked": 0,
		"hammer_dur": [hammer_max_durability(0), 0, 0, 0],
		"hammer_spare": [0, 0, 0, 0],
		"selected_hammer": 0,
		"cabinet_level": 0,
		"cabinet_slots": cab_slots,
		"kept_items": {},
		"next_id": 1,
		"found": found_arr,
		"opened": 0,
		"hits": 0,
		"income": 0,
		"spent": 0,
		"peak_synergies": 0,
		"game_over": false,
	}

func read_snapshot(source: String) -> Dictionary:
	if not FileAccess.file_exists(source):
		return {}
	var parser = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(source)) != OK:
		return {}
	var v = parser.data
	if not v is Dictionary:
		return {}
	var version = int(v.get("version", -1))
	if version == 1:
		v["peak_synergies"] = 0
		v["game_over"] = false
		# Migrate v1: unmount non-perfect items from cabinet into vault
		if v.get("cabinet_slots") is Array and v.get("kept_items") is Dictionary:
			for i in v.cabinet_slots.size():
				var id = String(v.cabinet_slots[i])
				if not id.is_empty() and v.kept_items.has(id) and int(v.kept_items[id].get("wear", 1)) != 0:
					v.cabinet_slots[i] = ""
	if version in [1, 2]:
		if v.get("hammer_dur") is Array and v.hammer_dur.size() == data.hammers.size():
			for q in data.hammers.size():
				var old_dur = clampi(int(v.hammer_dur[q]), 0, LEGACY_HAMMER_DURABILITY)
				v.hammer_dur[q] = ceili(float(old_dur * hammer_max_durability(q)) / LEGACY_HAMMER_DURABILITY)
	if version in [1, 2, 3]:
		v.erase("jar_attempts")
		v.erase("jar_damage")
	if version in [1, 2, 3, 4]:
		v["restocked"] = 0
	if version in [1, 2, 3, 4, 5, 6, 7, 8, 9]:
		if v.get("found") is Array:
			while v.found.size() < data.items.size():
				v.found.append(0)
		if v.get("cabinet_slots") is Array:
			while v.cabinet_slots.size() < MAX_CABINET_SLOTS:
				v.cabinet_slots.append("")
		# Map old 4-level cabinet (capacities 2/4/6/9) to new 12-level slot-by-slot ladder (3..14)
		var old_cl = clampi(int(v.get("cabinet_level", 0)), 0, 3)
		var mapped_cl = [0, 1, 3, 6][old_cl]
		v["cabinet_level"] = mapped_cl
		v["version"] = SAVE_VERSION
	return v if valid(v) else {}

func valid(v) -> bool:
	if not v is Dictionary or int(v.get("version", -1)) != SAVE_VERSION:
		return false
	for key in ["money", "jar_counts", "restocked", "hammer_dur", "hammer_spare", "selected_hammer", "cabinet_level", "cabinet_slots", "kept_items", "next_id", "found", "opened", "hits", "income", "spent"]:
		if not v.has(key):
			return false
	if not v.jar_counts is Array or v.jar_counts.size() != 5:
		return false
	if not (v.restocked is int or v.restocked is float) or int(v.restocked) < 0:
		return false
	if not v.hammer_dur is Array or v.hammer_dur.size() != 4:
		return false
	if not v.hammer_spare is Array or v.hammer_spare.size() != 4:
		return false
	if not v.cabinet_slots is Array or v.cabinet_slots.size() != MAX_CABINET_SLOTS:
		return false
	if not v.found is Array or v.found.size() != data.items.size():
		return false
	if not v.kept_items is Dictionary:
		return false
	var cl = int(v.cabinet_level)
	if cl < 0 or cl >= data.cabinet_capacity.size():
		return false
	return true

func save():
	if not persist:
		return
	var f = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not f:
		return
	f.store_string(JSON.stringify(s))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)

# ==============================================================================
# SET COMPLETION SYNERGIES & STANDALONE PRISMATIC EFFECT (Perfect-Only Cabinet!)
# ==============================================================================
func all_sets() -> Array:
	return data.get("sets", [])

func set_for_id(set_id: String) -> Dictionary:
	for st_def in all_sets():
		if String(st_def.id) == set_id:
			return st_def
	return {}

func set_for_item(item_kind: int) -> Dictionary:
	if item_kind < 0 or item_kind >= data.items.size():
		return {}
	return set_for_id(String(data.items[item_kind].get("set", "")))

func displayed_kind_to_slots() -> Dictionary:
	var map: Dictionary = {}
	for slot in cabinet_capacity():
		var id = String(s.cabinet_slots[slot])
		if id.is_empty() or not s.kept_items.has(id):
			continue
		var obj = s.kept_items[id]
		if int(obj.wear) != 0:
			continue
		var k = int(obj.kind)
		if not map.has(k):
			map[k] = []
		map[k].append(slot)
	return map

func active_synergies() -> Array:
	var kind_slots = displayed_kind_to_slots()
	var result: Array = []
	for st_def in all_sets():
		var req_items: Array = st_def.items
		var matched_kinds: Array = []
		var matched_slots: Array = []
		for raw_k in req_items:
			var k = int(raw_k)
			if kind_slots.has(k):
				matched_kinds.append(k)
				matched_slots.append(int(kind_slots[k][0]))
		# Require EVERY piece of the set to be mounted in Perfect condition!
		if matched_kinds.size() == req_items.size() and req_items.size() > 0:
			var entry = st_def.duplicate(true)
			entry["matched_kinds"] = matched_kinds
			entry["matched_slots"] = matched_slots
			result.append(entry)
	return result

func synergy_bonuses() -> Dictionary:
	var bonuses = {
		"sell_bonus": 0.0,
		"break_bonus": 0.0,
		"stock_discount": 0.0,
		"perfect_boost": 0.0,
		"save_dur_chance": 0.0,
		"free_strike_chance": 0.0,
		"high_jar_boost": 0.0,
		"cross_wear_reduce": 0,
		"extra_stock_chance": 0.0,
		"hammer_reach_bonus": 0,
		"double_loot_chance": 0.0,
		"hammer_discount": 0.0,
	}
	for syn in active_synergies():
		var eff: Dictionary = syn.effect
		bonuses.sell_bonus += float(eff.get("sell_bonus", 0.0))
		bonuses.break_bonus += float(eff.get("break_bonus", 0.0))
		bonuses.stock_discount += float(eff.get("stock_discount", 0.0))
		bonuses.perfect_boost += float(eff.get("perfect_boost", 0.0))
		var free_c = float(eff.get("free_strike_chance", eff.get("save_dur_chance", 0.0)))
		bonuses.save_dur_chance += free_c
		bonuses.free_strike_chance += free_c
		bonuses.high_jar_boost += float(eff.get("high_jar_boost", 0.0))
		bonuses.cross_wear_reduce += int(eff.get("cross_wear_reduce", 0))
		bonuses.extra_stock_chance += float(eff.get("extra_stock_chance", 0.0))
		bonuses.hammer_reach_bonus += int(eff.get("hammer_reach_bonus", 0))
		bonuses.double_loot_chance += float(eff.get("double_loot_chance", 0.0))
		bonuses.hammer_discount += float(eff.get("hammer_discount", 0.0))
	return bonuses

func update_peak_synergies():
	var cur = active_synergies().size()
	s["peak_synergies"] = maxi(int(s.get("peak_synergies", 0)), cur)

# ==============================================================================
# PROBABILITY & RULE HELPERS
# ==============================================================================
func weighted(weights: Array) -> int:
	var total = 0.0
	for n in weights:
		total += float(n)
	var r = rng.randf() * total
	for i in weights.size():
		r -= float(weights[i])
		if r < 0.0:
			return i
	return 0

func hammer_max_jar(hammer_kind: int) -> int:
	if hammer_kind < 0 or hammer_kind >= data.hammers.size():
		return -1
	return mini(data.jars.size() - 1, hammer_kind + 1 + int(synergy_bonuses().hammer_reach_bonus))

func hammer_matches_jar(jar_kind: int, hammer_kind: int) -> bool:
	return hammer_kind >= 0 and hammer_kind < data.hammers.size() and jar_kind >= 0 and jar_kind <= hammer_max_jar(hammer_kind)

func break_probability(jar_kind: int, hammer_kind: int) -> float:
	if not hammer_matches_jar(jar_kind, hammer_kind):
		return 0.0
	var rates: Array = data.hammers[hammer_kind].break_rates
	var base: float
	if jar_kind < rates.size():
		base = float(rates[jar_kind])
	else:
		var extra = jar_kind - (rates.size() - 1)
		base = maxf(0.07, float(rates[rates.size() - 1]) - 0.06 * float(extra))
	return minf(0.96, base + float(synergy_bonuses().break_bonus))

func strike_wear(jar_kind: int, hammer_kind: int) -> int:
	if jar_kind > hammer_kind:
		var extra_tiers = maxi(0, jar_kind - (hammer_kind + 1))
		var red = mini(4, int(synergy_bonuses().cross_wear_reduce))
		var raw = int(data.hammers[hammer_kind].cross_wear) + extra_tiers * 4 - red
		var floor_wear = 5 + extra_tiers * 2
		return maxi(floor_wear, raw)
	return 1

func has_strike_durability(jar_kind: int, hammer_kind: int) -> bool:
	return has_hammer(hammer_kind) and (int(s.hammer_dur[hammer_kind]) >= strike_wear(jar_kind, hammer_kind) or int(s.hammer_spare[hammer_kind]) > 0)

func usable_hammer_for_jar(jar_kind: int) -> int:
	if jar_kind < 0 or jar_kind >= data.jars.size() or int(s.jar_counts[jar_kind]) <= 0:
		return -1
	for q in range(data.hammers.size() - 1, -1, -1):
		if hammer_matches_jar(jar_kind, q) and has_strike_durability(jar_kind, q):
			return q
	return -1

func strike_error(jar_kind: int, hammer_kind: int) -> String:
	if jar_kind < 0 or jar_kind >= data.jars.size() or int(s.jar_counts[jar_kind]) <= 0:
		return "该罐子暂无库存，请先在进货账簿补罐。"
	if not has_hammer(hammer_kind):
		return "暂无可用锤子，请在下方锤架购置新锤。"
	if not hammer_matches_jar(jar_kind, hammer_kind):
		var min_h = maxi(0, jar_kind - 1 - int(synergy_bonuses().hammer_reach_bonus))
		return "敲%s至少需要%s。" % [data.jars[jar_kind].n, data.hammers[min_h].n]
	if not has_strike_durability(jar_kind, hammer_kind):
		return "跨级一击需 %d 点锤子耐久，请换锤或买备用锤。" % strike_wear(jar_kind, hammer_kind)
	return ""

func stock_phase(offset: int = 0) -> int:
	return floori(float(int(s.restocked) + offset) / int(data.stock_phase_size))

func effective_stock_weights(phase: int, boost: float) -> Array:
	var row: Dictionary = data.stock_phases[mini(phase, data.stock_phases.size() - 1)]
	var w: Array = row.weights.duplicate()
	if boost > 0.0:
		for k in [2, 3, 4]:
			w[k] = float(w[k]) * (1.0 + boost)
	return w

func stock_probability(jar_kind: int) -> float:
	var w = effective_stock_weights(stock_phase(), float(synergy_bonuses().high_jar_boost))
	var total = 0.0
	for n in w:
		total += float(n)
	return float(w[jar_kind]) / maxf(1.0, total)

func stock_base_unit_price(phase: int) -> int:
	var phases: Array = data.stock_phases
	var last = phases.size() - 1
	return int(phases[mini(phase, last)].price) + maxi(0, phase - last) * int(data.stock_late_price_step)

func stock_remaining_in_phase() -> int:
	var sz = int(data.stock_phase_size)
	return sz - (int(s.restocked) % sz)

func effective_stock_price(count: int) -> int:
	var disc = clampf(float(synergy_bonuses().stock_discount), 0.0, 0.30)
	var total = 0
	for offset in count:
		var base = stock_base_unit_price(stock_phase(offset))
		total += maxi(1, roundi(float(base) * (1.0 - disc)))
	return total

func hunted_missing_multipliers() -> Dictionary:
	var cab_set = displayed_kind_to_slots()
	if cab_set.is_empty():
		return {}
	var owned_perf: Dictionary = {}
	for k in cab_set.keys():
		owned_perf[int(k)] = true
	for obj in s.kept_items.values():
		if int(obj.wear) == 0:
			owned_perf[int(obj.kind)] = true
	var mult_table = [1.0, 9.0, 20.0, 36.0, 50.0]
	var missing_mult: Dictionary = {}
	for st_def in all_sets():
		if bool(st_def.get("prismatic", false)) or bool(st_def.get("standalone", false)):
			continue
		var in_cab = 0
		var owned_n = 0
		for raw_k in st_def.items:
			var k = int(raw_k)
			if cab_set.has(k):
				in_cab += 1
			if owned_perf.has(k):
				owned_n += 1
		if in_cab <= 0 or owned_n >= st_def.items.size():
			continue
		var mult = float(mult_table[mini(owned_n, 4)])
		for raw_k in st_def.items:
			var k = int(raw_k)
			if not owned_perf.has(k):
				missing_mult[k] = mult
	return missing_mult

func effective_jar_drop_weights(jar_kind: int, missing_mult: Dictionary = {}) -> Array:
	var base_w: Array = data.jars[jar_kind].w
	if missing_mult.is_empty():
		return base_w
	var w: Array = base_w.duplicate()
	var boosted = false
	for k in missing_mult.keys():
		var idx = int(k)
		if idx >= 0 and idx < w.size() and float(w[idx]) > 0.0:
			w[idx] = float(w[idx]) * float(missing_mult[k])
			boosted = true
	if not boosted:
		return base_w
	var tier_orig: Dictionary = {}
	var tier_mod: Dictionary = {}
	for i in base_w.size():
		var bw = float(base_w[i])
		if bw > 0.0:
			var t = level_for(i)
			tier_orig[t] = float(tier_orig.get(t, 0.0)) + bw
			tier_mod[t] = float(tier_mod.get(t, 0.0)) + float(w[i])
	for i in base_w.size():
		if float(base_w[i]) > 0.0:
			var t = level_for(i)
			w[i] = float(w[i]) * (float(tier_orig[t]) / maxf(0.0001, float(tier_mod[t])))
	return w

func jar_drop_entries(jar_kind: int) -> Array:
	var weights: Array = data.jars[jar_kind].w
	var total = 0.0
	for w in weights:
		total += float(w)
	var entries: Array = []
	for i in weights.size():
		var w = float(weights[i])
		if w <= 0.0:
			continue
		entries.append({
			"kind": i,
			"name": data.items[i].n,
			"tier": int(data.items[i].tier),
			"value": int(data.items[i].v),
			"unsellable": is_unsellable(i),
			"prob": w / total,
		})
	entries.sort_custom(func(a, b):
		if a.tier != b.tier:
			return a.tier > b.tier
		return a.prob < b.prob)
	return entries

func jar_set_probabilities(jar_kind: int) -> Array:
	var weights: Array = data.jars[jar_kind].w
	var total = 0.0
	for w in weights:
		total += float(w)
	var set_sums: Dictionary = {}
	for i in weights.size():
		var w = float(weights[i])
		if w <= 0.0:
			continue
		var sid = String(data.items[i].get("set", ""))
		set_sums[sid] = float(set_sums.get(sid, 0.0)) + w
	var out: Array = []
	for st_def in all_sets():
		var sid = String(st_def.id)
		var sw = float(set_sums.get(sid, 0.0))
		if sw <= 0.0:
			continue
		out.append({
			"id": sid,
			"name": String(st_def.name),
			"theme": String(st_def.get("theme", "")),
			"tier": int(st_def.tier),
			"color": String(st_def.color),
			"prismatic": bool(st_def.get("prismatic", false)),
			"standalone": bool(st_def.get("standalone", false)),
			"item_count": st_def.items.size(),
			"prob": sw / maxf(1.0, total),
			"bonus_name": String(st_def.get("bonus_name", "")),
			"desc": String(st_def.get("desc", "")),
		})
	out.sort_custom(func(a, b):
		if int(a.tier) != int(b.tier):
			return int(a.tier) > int(b.tier)
		return float(a.prob) < float(b.prob))
	return out

func jar_tier_probabilities(jar_kind: int) -> Array:
	var weights: Array = data.jars[jar_kind].w
	var total = 0.0
	var sums: Array = []
	sums.resize(data.rarities.size())
	sums.fill(0.0)
	for i in weights.size():
		var w = float(weights[i])
		total += w
		sums[int(data.items[i].tier)] += w
	var out: Array = []
	for t in sums.size():
		if sums[t] > 0.0:
			out.append({"tier": t, "name": data.rarities[t].name, "color": data.rarities[t].color, "prob": sums[t] / total})
	return out

func item_wear_weights(item_kind: int, extra_perfect_boost: float = 0.0) -> Array:
	var t = level_for(item_kind)
	if is_prismatic(item_kind):
		return [100.0, 0.0, 0.0]
	var tw_all: Array = data.get("tier_wear_weights", [])
	var w: Array = tw_all[clampi(t, 0, tw_all.size() - 1)].duplicate() if not tw_all.is_empty() else data.wear_weights.duplicate()
	var pboost = float(synergy_bonuses().perfect_boost) + extra_perfect_boost
	if pboost > 0.0:
		w[0] = float(w[0]) * (1.0 + pboost)
	return w

func jar_wear_weights(jar_kind: int, extra_perfect_boost: float = 0.0) -> Array:
	var jar = data.jars[clampi(jar_kind, 0, data.jars.size() - 1)]
	var w: Array = jar.get("wear_weights", data.wear_weights).duplicate()
	var pboost = float(synergy_bonuses().perfect_boost) + extra_perfect_boost
	if pboost > 0.0:
		w[0] = float(w[0]) * (1.0 + pboost)
	return w

func jar_wear_probabilities(jar_kind: int) -> Array:
	var item_weights: Array = data.jars[clampi(jar_kind, 0, data.jars.size() - 1)].w
	var total_w = 0.0
	for iw in item_weights:
		total_w += float(iw)
	var out = [0.0, 0.0, 0.0]
	for i in item_weights.size():
		var iw = float(item_weights[i])
		if iw <= 0.0:
			continue
		var p = iw / maxf(1.0, total_w)
		var ww = item_wear_weights(i)
		var wsum = 0.0
		for n in ww:
			wsum += float(n)
		for wi in 3:
			out[wi] += p * (float(ww[wi]) / maxf(1.0, wsum))
	return out

static func format_percent(rate: float) -> String:
	var pct = rate * 100.0
	if pct >= 10.0:
		return "%.1f%%" % pct
	elif pct >= 0.05:
		return "%.2f%%" % pct
	elif pct >= 0.005:
		return "%.3f%%" % pct
	else:
		return "%.4f%%" % pct

func level_for(item_kind: int) -> int:
	return int(data.items[item_kind].tier)

func rarity_for(item_kind: int) -> Dictionary:
	return data.rarities[level_for(item_kind)]

func is_prismatic(item_kind: int) -> bool:
	return bool(rarity_for(item_kind).get("prismatic", false))

func is_unsellable(item_kind: int) -> bool:
	return bool(data.items[item_kind].get("unsellable", false))

func has_sellable_kept_item() -> bool:
	for obj in s.kept_items.values():
		if not is_unsellable(int(obj.kind)):
			return true
	return false

func wear_name(wear: int) -> String:
	return data.wear_names[clampi(wear, 0, data.wear_names.size() - 1)]

func loot_price(item_kind: int, wear: int) -> int:
	if is_unsellable(item_kind):
		return 0
	var base = floori(int(data.items[item_kind].v) * int(data.wear_prices[wear]) / 100.0)
	var bonus = float(synergy_bonuses().sell_bonus)
	return floori(float(base) * (1.0 + bonus))

# ==============================================================================
# HAMMERS
# ==============================================================================
func hammer_max_durability(q: int) -> int:
	return int(data.hammers[q].durability)

func has_hammer(q: int) -> bool:
	return q >= 0 and q < 4 and int(s.hammer_dur[q]) > 0

func active_hammer() -> int:
	var sel = int(s.selected_hammer)
	if has_hammer(sel):
		return sel
	for q in [3, 2, 1, 0]:
		if has_hammer(q):
			s.selected_hammer = q
			return q
	return -1

func select_hammer(q: int) -> bool:
	if not has_hammer(q):
		return false
	s.selected_hammer = q
	save()
	return true

func effective_hammer_price(q: int) -> int:
	var disc = clampf(float(synergy_bonuses().hammer_discount), 0.0, 0.35)
	return maxi(1, roundi(int(data.hammers[q].price) * (1.0 - disc)))

func buy_hammer(q: int) -> bool:
	if q < 0 or q >= 4:
		return false
	var cost = effective_hammer_price(q)
	if int(s.money) < cost:
		return false
	s.money = int(s.money) - cost
	s.spent = int(s.spent) + cost
	if int(s.hammer_dur[q]) <= 0:
		s.hammer_dur[q] = hammer_max_durability(q)
	else:
		s.hammer_spare[q] = int(s.hammer_spare[q]) + 1
	s.selected_hammer = q
	save()
	return true

# ==============================================================================
# STOCK & SMASHING
# ==============================================================================
func total_jars() -> int:
	var n = 0
	for c in s.jar_counts:
		n += int(c)
	return n

func purchase_stock(count: int) -> Dictionary:
	if count not in [1, 10]:
		return {"ok": false, "reason": "无效进货数量"}
	var cost = effective_stock_price(count)
	if int(s.money) < cost:
		return {"ok": false, "reason": "金币不足"}
	s.money = int(s.money) - cost
	s.spent = int(s.spent) + cost
	var bonuses = synergy_bonuses()
	var boost = float(bonuses.high_jar_boost)
	var extra_chance = clampf(float(bonuses.extra_stock_chance), 0.0, 0.40)
	var added = [0, 0, 0, 0, 0]
	var bonus_added = [0, 0, 0, 0, 0]
	var bonus_jars = 0
	for offset in count:
		var w = effective_stock_weights(stock_phase(offset), boost)
		var kind = weighted(w)
		s.jar_counts[kind] = int(s.jar_counts[kind]) + 1
		added[kind] += 1
		if extra_chance > 0.0 and rng.randf() < extra_chance:
			var bkind = weighted(w)
			s.jar_counts[bkind] = int(s.jar_counts[bkind]) + 1
			added[bkind] += 1
			bonus_added[bkind] += 1
			bonus_jars += 1
	s.restocked = int(s.restocked) + count
	save()
	return {"ok": true, "cost": cost, "added": added, "bonus_jars": bonus_jars, "bonus_added": bonus_added}

func strike_jar(jar_kind: int) -> Dictionary:
	var hq = active_hammer()
	var error = strike_error(jar_kind, hq)
	if not error.is_empty():
		return {"ok": false, "reason": error}

	var bonuses = synergy_bonuses()
	var wear_cost = strike_wear(jar_kind, hq)
	var free_chance = clampf(float(bonuses.free_strike_chance), 0.0, 0.45)
	var dur_saved = free_chance > 0.0 and rng.randf() < free_chance
	var hammer_broke = false
	if not dur_saved:
		var remaining_dur = int(s.hammer_dur[hq]) - wear_cost
		hammer_broke = remaining_dur <= 0
		if hammer_broke:
			if int(s.hammer_spare[hq]) > 0:
				s.hammer_spare[hq] = int(s.hammer_spare[hq]) - 1
				remaining_dur += hammer_max_durability(hq)
		s.hammer_dur[hq] = remaining_dur
		if remaining_dur == 0:
			active_hammer()

	s.hits = int(s.hits) + 1
	var broken = rng.randf() < break_probability(jar_kind, hq)
	var result = {
		"ok": true,
		"jar": jar_kind,
		"hammer": hq,
		"broken": broken,
		"hammer_broke": hammer_broke,
		"dur_saved": dur_saved,
		"dur_cost": 0 if dur_saved else wear_cost,
	}
	if broken:
		s.jar_counts[jar_kind] = int(s.jar_counts[jar_kind]) - 1
		s.opened = int(s.opened) + 1
		var missing_mult = hunted_missing_multipliers()
		var item_kind = weighted(effective_jar_drop_weights(jar_kind, missing_mult))
		var affinity_boost = 1.60 if missing_mult.has(item_kind) else 0.0
		var wear = 0 if is_prismatic(item_kind) else weighted(item_wear_weights(item_kind, affinity_boost))
		s.found[item_kind] = int(s.found[item_kind]) + 1
		result["item_kind"] = item_kind
		result["wear"] = wear
		result["price"] = loot_price(item_kind, wear)
		result["unsellable"] = is_unsellable(item_kind)

		var dbl_chance = clampf(float(bonuses.double_loot_chance), 0.0, 0.35)
		if dbl_chance > 0.0 and rng.randf() < dbl_chance:
			var bkind = weighted(data.jars[jar_kind].w)
			if is_unsellable(bkind):
				bkind = weighted(data.jars[jar_kind].w)
			if not is_unsellable(bkind):
				var bwear = weighted(item_wear_weights(bkind))
				var bgold = loot_price(bkind, bwear)
				s.found[bkind] = int(s.found[bkind]) + 1
				s.money = int(s.money) + bgold
				s.income = int(s.income) + bgold
				result["bonus_item_kind"] = bkind
				result["bonus_item_name"] = String(data.items[bkind].n)
				result["bonus_gold"] = bgold
	save()
	return result

# ==============================================================================
# POST-SMASH CHOICE: SELL OR KEEP (ONLY PERFECT CAN MOUNT IN CABINET!)
# ==============================================================================
func sell_unclaimed(item_kind: int, wear: int) -> int:
	if is_unsellable(item_kind):
		return -1
	var val = loot_price(item_kind, wear)
	s.money = int(s.money) + val
	s.income = int(s.income) + val
	save()
	return val

func keep_unclaimed(item_kind: int, wear: int) -> Dictionary:
	var id = "k%d" % int(s.next_id)
	s.next_id = int(s.next_id) + 1
	s.kept_items[id] = {"kind": item_kind, "wear": wear}
	var mounted_slot = -1
	var prev_syns = active_synergies().map(func(x): return x.id)
	# Strictly ONLY Perfect condition (wear == 0) can mount into the Display Cabinet!
	if wear == 0:
		var cap = cabinet_capacity()
		for slot in cap:
			if String(s.cabinet_slots[slot]).is_empty():
				s.cabinet_slots[slot] = id
				mounted_slot = slot
				break
	update_peak_synergies()
	var new_syns: Array = []
	for syn in active_synergies():
		if syn.id not in prev_syns:
			new_syns.append(syn)
	save()
	return {"id": id, "mounted_slot": mounted_slot, "new_synergies": new_syns}

# ==============================================================================
# GALLERY / CABINET MANAGEMENT (PERFECT-ONLY DISPLAY)
# ==============================================================================
func can_mount_item(id: String) -> bool:
	return s.kept_items.has(id) and int(s.kept_items[id].wear) == 0

func cabinet_capacity() -> int:
	return int(data.cabinet_capacity[int(s.cabinet_level)])

func displayed_count() -> int:
	var n = 0
	for slot in cabinet_capacity():
		if not String(s.cabinet_slots[slot]).is_empty():
			n += 1
	return n

func cabinet_max_level() -> int:
	return data.cabinet_capacity.size() - 1

func cabinet_grade_index(lvl: int = -1) -> int:
	var lv = int(s.cabinet_level) if lvl < 0 else lvl
	var cap = int(data.cabinet_capacity[clampi(lv, 0, cabinet_max_level())])
	if cap <= 4:
		return 0
	elif cap <= 7:
		return 1
	elif cap <= 10:
		return 2
	return 3

func cabinet_grade_name(lvl: int = -1) -> String:
	return ["木柜", "铜饰柜", "银饰柜", "鎏金柜"][cabinet_grade_index(lvl)]

func upgrade_cabinet() -> bool:
	var lvl = int(s.cabinet_level)
	if lvl >= cabinet_max_level():
		return false
	var cost = int(data.cabinet_prices[lvl])
	if int(s.money) < cost:
		return false
	s.money = int(s.money) - cost
	s.spent = int(s.spent) + cost
	s.cabinet_level = lvl + 1
	save()
	return true

func slot_of_item(id: String) -> int:
	for i in cabinet_capacity():
		if String(s.cabinet_slots[i]) == id:
			return i
	return -1

func vault_item_ids() -> Array:
	var displayed = {}
	for i in cabinet_capacity():
		var id = String(s.cabinet_slots[i])
		if not id.is_empty():
			displayed[id] = true
	var out: Array = []
	for id in s.kept_items.keys():
		if not displayed.has(id):
			out.append(id)
	out.sort_custom(func(a, b):
		var oa = s.kept_items[a]
		var ob = s.kept_items[b]
		if int(oa.wear) != int(ob.wear):
			return int(oa.wear) < int(ob.wear) # Perfect first!
		var ta = level_for(int(oa.kind))
		var tb = level_for(int(ob.kind))
		if ta != tb:
			return ta > tb
		return loot_price(int(oa.kind), int(oa.wear)) > loot_price(int(ob.kind), int(ob.wear)))
	return out

func mount_first_open_slot(id: String) -> Dictionary:
	if not can_mount_item(id) or slot_of_item(id) >= 0:
		return {"ok": false, "slot": -1, "new_synergies": []}
	var prev_syns = active_synergies().map(func(x): return x.id)
	for i in cabinet_capacity():
		if String(s.cabinet_slots[i]).is_empty():
			s.cabinet_slots[i] = id
			update_peak_synergies()
			var new_syns: Array = []
			for syn in active_synergies():
				if syn.id not in prev_syns:
					new_syns.append(syn)
			save()
			return {"ok": true, "slot": i, "new_synergies": new_syns}
	return {"ok": false, "slot": -1, "new_synergies": []}

func unmount_slot(slot: int) -> bool:
	if slot < 0 or slot >= cabinet_capacity() or String(s.cabinet_slots[slot]).is_empty():
		return false
	s.cabinet_slots[slot] = ""
	save()
	return true

func sell_kept_item(id: String) -> int:
	if not s.kept_items.has(id):
		return -1
	var item = s.kept_items[id]
	if is_unsellable(int(item.kind)):
		return -1
	var val = loot_price(int(item.kind), int(item.wear))
	var slot = slot_of_item(id)
	if slot >= 0:
		s.cabinet_slots[slot] = ""
	s.kept_items.erase(id)
	s.money = int(s.money) + val
	s.income = int(s.income) + val
	save()
	return val

# ==============================================================================
# BANKRUPTCY GAME OVER & FULL RANK LADDER
# ==============================================================================
func is_bankrupt() -> bool:
	return not can_continue_without_selling() and not has_sellable_kept_item()

func can_continue_without_selling() -> bool:
	var money = int(s.money)
	var cheapest_hammer = effective_hammer_price(0) if active_hammer() < 0 else 0
	if money >= effective_stock_price(1) + cheapest_hammer:
		return true
	for jar_kind in data.jars.size():
		if int(s.jar_counts[jar_kind]) <= 0:
			continue
		if usable_hammer_for_jar(jar_kind) >= 0:
			return true
		for q in data.hammers.size():
			if hammer_matches_jar(jar_kind, q) and money >= effective_hammer_price(q):
				return true
	return false

func discovery_metrics() -> Dictionary:
	var count: Array = []
	count.resize(data.rarities.size())
	count.fill(0)
	var kinds = 0
	var value = 0
	var best_kind = -1
	for i in data.items.size():
		var f = int(s.found[i])
		if f <= 0:
			continue
		kinds += 1
		value += f * int(data.items[i].v)
		var tier = level_for(i)
		if best_kind < 0 or tier > level_for(best_kind):
			best_kind = i
		for level in range(tier + 1):
			count[level] += f
	return {"count": count, "kinds": kinds, "value": value, "best_kind": best_kind}

func rank_rows() -> Array:
	var m = discovery_metrics()
	var c = m.count
	return Ranks.shop_ladder(int(s.opened), m.kinds, c[2], c[3], c[4], c[5], int(s.get("peak_synergies", 0)))

func current_rank_index() -> int:
	return Ranks.current(rank_rows())

func current_title() -> String:
	var rows = rank_rows()
	return rows[Ranks.current(rows)][0]

func campaign_report() -> Dictionary:
	var rows = rank_rows()
	var idx = Ranks.current(rows)
	var m = discovery_metrics()
	return {
		"title": rows[idx][0],
		"subtitle": rows[idx][1],
		"rank_index": idx,
		"rows": rows,
		"opened": int(s.opened),
		"hits": int(s.hits),
		"income": int(s.income),
		"spent": int(s.spent),
		"money": int(s.money),
		"kinds": m.kinds,
		"total_items": data.items.size(),
		"highlight": "暂无" if m.best_kind < 0 else String(data.items[m.best_kind].n),
		"peak_synergies": int(s.get("peak_synergies", 0)),
	}
