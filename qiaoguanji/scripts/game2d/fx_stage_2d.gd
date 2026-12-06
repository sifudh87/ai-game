class_name StageFX2D
extends Control

const VFX = "res://assets/art2d/vfx/"
const CLOUD = preload(VFX + "vfx_auspicious_cloud_ring.png")
const SEAL = preload(VFX + "vfx_celestial_seal.png")
const PILLAR = preload(VFX + "vfx_divine_silk_pillar.png")
const RIFT = preload(VFX + "vfx_kintsugi_rift.png")
const PETAL = preload(VFX + "vfx_gold_petal.png")
const PLAQUE = preload(VFX + "vfx_imperial_plaque.png")
const PEARL_SHADER = preload("res://shaders/mother_of_pearl_aura.gdshader")
const GLINT_SHADER = preload("res://shaders/relic_glint.gdshader")
const DURATIONS = [0.42, 0.54, 0.68, 0.95, 1.35, 1.85, 3.40]

enum RevealTheme { BASIC, GENERIC, COURT, ARMS, TALISMAN, LOTUS, ABYSS, GENESIS, XIANGRUI }
const SET_THEMES = {
	"imperial_court": RevealTheme.COURT,
	"warlord_arms": RevealTheme.ARMS,
	"taoist_relics": RevealTheme.TALISMAN,
	"auspicious_dynasty": RevealTheme.LOTUS,
	"abyss_starfall": RevealTheme.ABYSS,
	"genesis_mythos": RevealTheme.GENESIS,
}
const THEME_TEXTURES = {
	RevealTheme.COURT: preload(VFX + "vfx_court_drapes.png"),
	RevealTheme.ARMS: preload(VFX + "vfx_arms_sweep.png"),
	RevealTheme.TALISMAN: preload(VFX + "vfx_talisman_orbit.png"),
	RevealTheme.LOTUS: preload(VFX + "vfx_dynasty_lotus.png"),
	RevealTheme.ABYSS: preload(VFX + "vfx_abyss_ink.png"),
	RevealTheme.GENESIS: preload(VFX + "vfx_genesis_eclipse.png"),
}

var motes: Array = []
var shards: Array = []
var rings: Array = []
var coin_pops: Array = []
var bubbles: Array = []
var synergy_links: Array = []
var time: float = 0.0
var shake_strength: float = 0.0
var shake_target: Control
var base_target_pos: Vector2
var anim_layer: Control
var bold_font: Font
var title_font: Font

var reveal_layer: Control
var reveal_clock: Tween
var reveal_origin: Vector2
var reveal_tier: int
var reveal_theme: int
var reveal_duration: float
var dimmer: ColorRect
var pearl_flash: ColorRect
var pillar: Sprite2D
var cloud: Sprite2D
var set_motif: Sprite2D
var outer_seal: Sprite2D
var inner_seal: Sprite2D
var rift: Sprite2D
var relic: Sprite2D
var plaque: TextureRect
var plaque_title: Label
var plaque_subtitle: Label

func setup(font: Font, target_to_shake: Control, heading_font: Font = null):
	bold_font = font
	title_font = heading_font if heading_font else font
	shake_target = target_to_shake
	base_target_pos = shake_target.position
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anim_layer = Control.new()
	anim_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anim_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anim_layer)
	_init_motes()

func set_synergy_links(links: Array):
	synergy_links = links

func clear_transient():
	shards.clear()
	rings.clear()
	coin_pops.clear()
	bubbles.clear()
	synergy_links.clear()
	_end_reveal()
	shake_strength = 0.0
	if is_instance_valid(shake_target):
		shake_target.position = base_target_pos
	for c in anim_layer.get_children():
		c.queue_free()

func trigger_shake(amount: float = 9.0):
	shake_strength = maxf(shake_strength, amount)

func _init_motes():
	motes.clear()
	for i in 26:
		motes.append({
			"x": randf(),
			"y": randf(),
			"r": randf_range(1.2, 2.8),
			"vx": randf_range(-0.005, 0.007),
			"vy": randf_range(-0.012, -0.004),
			"phase": randf() * TAU,
			"a": randf_range(0.14, 0.36),
		})

func play_phased_hammer(target_global: Vector2, hammer_tex: Texture2D, on_impact: Callable):
	if not hammer_tex or not is_instance_valid(anim_layer):
		on_impact.call()
		return
	var local_target = target_global - global_position
	var sprite = TextureRect.new()
	sprite.texture = hammer_tex
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.custom_minimum_size = Vector2(148, 148)
	sprite.size = Vector2(148, 148)
	sprite.pivot_offset = Vector2(30, 122)
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.position = local_target + Vector2(32, -112)
	sprite.rotation = 0.30
	sprite.modulate = Color(1.08, 1.04, 0.96, 1.0)
	anim_layer.add_child(sprite)

	var tw = create_tween().bind_node(sprite)
	# 1. Wind-up (pull back cleanly)
	tw.tween_property(sprite, "rotation", 0.92, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(sprite, "position", local_target + Vector2(46, -138), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# 2. Snappy smash downward
	tw.tween_property(sprite, "rotation", -0.72, 0.065).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(sprite, "position", local_target + Vector2(-8, -92), 0.065).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_callback(on_impact)
	# 3. Impact recoil & fade
	tw.tween_property(sprite, "rotation", -0.40, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.12)
	tw.tween_callback(sprite.queue_free)


static func pearl_material(strength: float = 0.52, phase: float = 0.0) -> ShaderMaterial:
	var material = ShaderMaterial.new()
	material.shader = PEARL_SHADER
	material.set_shader_parameter("hue_strength", strength)
	material.set_shader_parameter("phase_offset", phase)
	return material

static func relic_glint_material(pearlescent: bool) -> ShaderMaterial:
	var material = ShaderMaterial.new()
	material.shader = GLINT_SHADER
	material.set_shader_parameter("pearlescence", 1.0 if pearlescent else 0.0)
	material.set_shader_parameter("strength", 0.63 if pearlescent else 0.44)
	return material

func _reveal_sprite(texture: Texture2D, material: Material = null) -> Sprite2D:
	var sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.material = material
	reveal_layer.add_child(sprite)
	return sprite

func _veil(tint: Color) -> ColorRect:
	var veil = ColorRect.new()
	veil.color = tint
	veil.modulate.a = 0.0
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reveal_layer.add_child(veil)
	return veil

static func theme_for_reveal(tier: int, set_id: String) -> int:
	if tier < 3:
		return RevealTheme.BASIC
	if tier == 6 and set_id == "primordial_prism":
		return RevealTheme.XIANGRUI
	return SET_THEMES.get(set_id, RevealTheme.GENERIC)

func play_reveal_spectacle(origin_global: Vector2, tier: int, wear: int, tex: Texture2D, item_name: String, rcol: Color, theme: int) -> float:
	_end_reveal()
	reveal_origin = origin_global - global_position
	reveal_tier = clampi(tier, 0, DURATIONS.size() - 1)
	reveal_theme = RevealTheme.BASIC if reveal_tier < 3 else theme
	reveal_duration = DURATIONS[reveal_tier]
	reveal_layer = Control.new()
	reveal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reveal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(reveal_layer)

	var prismatic = reveal_theme == RevealTheme.XIANGRUI and reveal_tier == 6
	var veil_color = Color("111814")
	if prismatic:
		veil_color = Color("0a1b1a")
	elif reveal_theme == RevealTheme.ABYSS:
		veil_color = Color("121323")
	dimmer = _veil(veil_color)
	if prismatic:
		rift = _reveal_sprite(RIFT, pearl_material(0.56, 0.41))
	if prismatic or reveal_theme in [RevealTheme.COURT, RevealTheme.LOTUS, RevealTheme.GENESIS, RevealTheme.GENERIC]:
		pillar = _reveal_sprite(PILLAR, pearl_material(0.57 if prismatic else 0.06, 0.16))
	if THEME_TEXTURES.has(reveal_theme):
		set_motif = _reveal_sprite(THEME_TEXTURES[reveal_theme])
	if prismatic:
		outer_seal = _reveal_sprite(SEAL, pearl_material(0.38, 0.08))
		inner_seal = _reveal_sprite(SEAL, pearl_material(0.48, 0.62))
		cloud = _reveal_sprite(CLOUD, pearl_material(0.60, 0.29))
		pearl_flash = _veil(Color("faeaca"))
	var glints = reveal_tier >= 3 and (wear == 0 or prismatic)
	relic = _reveal_sprite(tex, relic_glint_material(prismatic) if glints else null)
	if reveal_tier >= 4:
		_make_plaque(item_name)
	if reveal_tier <= 2:
		spawn_impact_ring(origin_global, rcol.lerp(Color("d0ac71"), 0.62), 78.0 + tier * 19.0)
	_pose_reveal(0.0)
	reveal_clock = create_tween()
	reveal_clock.tween_method(_pose_reveal, 0.0, reveal_duration, reveal_duration)
	reveal_clock.tween_callback(_end_reveal)
	return reveal_duration

func _make_plaque(item_name: String):
	plaque = TextureRect.new()
	plaque.texture = PLAQUE
	plaque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reveal_layer.add_child(plaque)

	plaque_title = Label.new()
	plaque_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plaque_title.add_theme_font_override("font", title_font)
	plaque_title.add_theme_color_override("font_color", Color("f1dfaa"))
	plaque_title.add_theme_color_override("font_shadow_color", Color("221e0d"))
	plaque_title.add_theme_constant_override("shadow_offset_y", 2)
	plaque.add_child(plaque_title)

	plaque_subtitle = Label.new()
	plaque_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plaque_subtitle.add_theme_font_override("font", bold_font)
	plaque_subtitle.add_theme_color_override("font_color", Color("dfcfae"))
	plaque.add_child(plaque_subtitle)
	match reveal_tier:
		4:
			plaque_title.text = "传说降世  " + item_name
		5:
			plaque_title.text = "神话现世  " + item_name
		6:
			plaque_title.text = item_name + "  炫彩孤品"
			plaque_subtitle.text = "黑曜绝世珍藏 · 无价之宝 · 不可售卖"
	if reveal_theme == RevealTheme.ABYSS:
		plaque.modulate = Color("a9a8c3")
		plaque_title.add_theme_color_override("font_color", Color("e2e2ed"))

func _place_sprite(sprite: Sprite2D, center: Vector2, dimensions: Vector2, tint: Color, alpha: float, angle: float = 0.0):
	if sprite == null or sprite.texture == null:
		return
	sprite.visible = alpha > 0.002
	if not sprite.visible:
		return
	sprite.position = center
	sprite.scale = dimensions / sprite.texture.get_size()
	sprite.rotation = angle
	sprite.modulate = Color(tint, clampf(alpha, 0.0, 1.0))

func _pose_reveal(elapsed: float):
	if not is_instance_valid(reveal_layer):
		return
	var unit = maxf(0.55, minf(size.x / 1280.0, size.y / 800.0))
	var end = 1.0 - smoothstep(reveal_duration - 0.25, reveal_duration, elapsed)
	var center = Vector2(size.x * 0.5, size.y * 0.54)
	if reveal_tier <= 2:
		var rise = smoothstep(0.02, reveal_duration * 0.74, elapsed)
		var diameter = lerpf(82.0, 128.0 + reveal_tier * 17.0, rise) * unit
		center = reveal_origin - Vector2(0.0, rise * 90.0 * unit)
		_place_sprite(relic, center, Vector2.ONE * diameter, Color.WHITE, smoothstep(0.02, 0.1, elapsed) * end)
		return

	if reveal_theme == RevealTheme.XIANGRUI and reveal_tier == 6:
		_pose_prismatic(elapsed, center, unit, end)
		return

	var rise = smoothstep(0.04, 0.55, elapsed)
	var settle = end * smoothstep(0.08, 0.36, elapsed)
	if reveal_tier == 3:
		center = reveal_origin.lerp(reveal_origin - Vector2(0.0, 128.0 * unit), rise)
	else:
		center = reveal_origin.lerp(center, rise)
	var dim = 0.18 if reveal_tier == 3 else 0.44 if reveal_tier == 4 else 0.60
	dimmer.modulate.a = (0.79 if reveal_theme == RevealTheme.ABYSS else dim) * settle
	var silk_tint = [Color("cb9679"), Color("efd8a1"), Color("d99675")][clampi(reveal_tier - 3, 0, 2)]
	_place_sprite(pillar, center - Vector2(0, 50.0 * unit), Vector2(225.0 * unit, size.y * 1.05), silk_tint, 0.36 * settle)
	_pose_set_motif(elapsed, center, unit, rise, settle, end)
	var diameter = lerpf(110.0, 230.0 if reveal_tier >= 4 else 178.0, rise) * unit
	_place_sprite(relic, center + Vector2(0, sin(elapsed * 4.0) * 3.0 * unit), Vector2.ONE * diameter, Color.WHITE, smoothstep(0.045, 0.19, elapsed) * end)
	if reveal_tier >= 4:
		_layout_plaque(unit, smoothstep(0.24, 0.54, elapsed), end)

func _pose_set_motif(elapsed: float, center: Vector2, unit: float, rise: float, settle: float, fade: float):
	match reveal_theme:
		RevealTheme.COURT:
			var drape_size = Vector2(lerpf(238, 412, rise), 372.0) * unit
			_place_sprite(set_motif, center - Vector2(0, 24 * unit), drape_size, Color.WHITE, 0.81 * settle)
		RevealTheme.ARMS:
			var cut = smoothstep(0.08, 0.57, elapsed)
			var slide = Vector2(lerpf(-132, 100, cut), lerpf(78, -49, cut)) * unit
			var trailing = smoothstep(0.08, 0.27, elapsed) * (1.0 - smoothstep(0.46, 0.86, elapsed))
			_place_sprite(set_motif, center + slide, Vector2(408, 284) * unit, Color("d5e4e6"), trailing * 0.94 * fade)
		RevealTheme.TALISMAN:
			_place_sprite(set_motif, center, Vector2.ONE * lerpf(245, 399, rise) * unit, Color.WHITE, 0.81 * settle, elapsed * -0.37)
		RevealTheme.LOTUS:
			var blossom = Vector2(lerpf(235, 560, rise), lerpf(242, 398, rise)) * unit
			_place_sprite(set_motif, center + Vector2(0, 99 * unit), blossom, Color.WHITE, 0.94 * settle)
		RevealTheme.ABYSS:
			var drift = Vector2(sin(elapsed * 3.0) * 15, sin(elapsed * 2.0) * 8) * unit
			var ink_size = Vector2.ONE * lerpf(273, 562, rise) * unit
			_place_sprite(set_motif, center + drift, ink_size, Color("d5d7f3"), 0.94 * settle, elapsed * -0.53)
		RevealTheme.GENESIS:
			var orbit_size = Vector2.ONE * lerpf(270, 535, rise) * unit
			_place_sprite(set_motif, center, orbit_size, Color("e9d2ae"), 0.90 * settle, elapsed * 0.24 - 0.12)

func _pose_prismatic(elapsed: float, center: Vector2, unit: float, end: float):
	var veil = smoothstep(0.0, 0.32, elapsed)
	var opening = smoothstep(0.75, 1.64, elapsed)
	var rise = smoothstep(1.65, 2.18, elapsed)
	dimmer.modulate.a = veil * end * lerpf(0.79, 0.68, opening)
	var rift_envelope = smoothstep(0.015, 0.22, elapsed) * (1.0 - smoothstep(0.60, 0.91, elapsed))
	_place_sprite(rift, reveal_origin, Vector2.ONE * lerpf(180.0, 720.0, smoothstep(0.0, 0.72, elapsed)) * unit, Color("f5dfbb"), 0.92 * rift_envelope, -0.14)
	var flash = (smoothstep(0.72, 0.83, elapsed) - smoothstep(0.83, 1.08, elapsed)) * 0.29
	pearl_flash.modulate.a = flash
	var silk = smoothstep(0.76, 1.08, elapsed) * end
	_place_sprite(pillar, center - Vector2(0, 38 * unit), Vector2(340 * unit, size.y * 1.15), Color("f1dfc6"), silk * (0.62 - rise * 0.25))
	var ring_scale = lerpf(186.0, 600.0, opening) * unit
	_place_sprite(outer_seal, center, Vector2.ONE * ring_scale, Color("e7d1a1"), opening * end * 0.46, -elapsed * 0.18)
	_place_sprite(inner_seal, center, Vector2.ONE * ring_scale * 0.70, Color("bbccc1"), opening * end * (0.44 - rise * 0.10), elapsed * 0.26)
	_place_sprite(cloud, center, Vector2.ONE * ring_scale * 1.06, Color("f1d8b4"), opening * end * 0.45, elapsed * 0.16)
	var diameter = lerpf(172.0, 304.0, rise) * unit
	_place_sprite(relic, center + Vector2(0.0, lerpf(34.0, sin(elapsed * 3.6) * 5.0, rise) * unit), Vector2.ONE * diameter, Color.WHITE, rise * end)
	_layout_plaque(unit, smoothstep(1.80, 2.30, elapsed), end)

func _layout_plaque(unit: float, appear: float, fade: float):
	plaque.visible = appear * fade > 0.002
	if not plaque.visible:
		return
	plaque.modulate.a = appear * fade
	var width = (650.0 if reveal_tier == 6 else 555.0) * unit
	var height = width * 0.25
	plaque.size = Vector2(width, height)
	plaque.pivot_offset = plaque.size * 0.5
	plaque.scale = Vector2(lerpf(0.83, 1.0, appear), lerpf(0.94, 1.0, appear))
	plaque.position = Vector2((size.x - width) * 0.5, lerpf(84.0, 104.0, appear) * unit)
	plaque_title.add_theme_font_size_override("font_size", roundi((42.0 if reveal_tier == 6 else 35.0) * unit))
	plaque_title.position = Vector2(12, height * (0.17 if reveal_tier == 6 else 0.25))
	plaque_title.size = Vector2(width - 24, height * 0.48)
	plaque_subtitle.add_theme_font_size_override("font_size", roundi(14.0 * unit))
	plaque_subtitle.position = Vector2(12, height * 0.60)
	plaque_subtitle.size = Vector2(width - 24, height * 0.20)

func _end_reveal():
	if reveal_clock and reveal_clock.is_running():
		reveal_clock.kill()
	reveal_clock = null
	if is_instance_valid(reveal_layer):
		reveal_layer.hide()
		reveal_layer.queue_free()
	reveal_layer = null
	pillar = null
	cloud = null
	set_motif = null
	outer_seal = null
	inner_seal = null
	rift = null

func spawn_impact_ring(global_pos: Vector2, color: Color, max_radius: float = 95.0):
	rings.append({
		"p": global_pos - global_position,
		"r": 14.0,
		"max_r": max_radius,
		"life": 1.0,
		"c": color,
	})

func spawn_shards(global_pos: Vector2, color: Color, count: int = 16):
	var origin = global_pos - global_position
	for i in count:
		var ang = randf_range(-PI * 0.95, -PI * 0.05) + randf_range(-0.35, 0.35)
		var spd = randf_range(160.0, 460.0)
		shards.append({
			"p": origin + Vector2(randf_range(-18, 18), randf_range(-18, 18)),
			"v": Vector2(cos(ang), sin(ang)) * spd,
			"rot": randf() * TAU,
			"vr": randf_range(-11.0, 11.0),
			"s": randf_range(6.0, 15.0),
			"life": 1.0,
			"decay": randf_range(1.1, 1.7),
			"c": color.lightened(randf_range(-0.18, 0.25)),
		})

func spawn_coins(global_pos: Vector2, coin_tex: Texture2D, count: int = 9):
	var origin = global_pos - global_position
	for i in count:
		var ang = randf_range(-PI * 0.85, -PI * 0.15)
		var spd = randf_range(150.0, 340.0)
		coin_pops.append({
			"p": origin + Vector2(randf_range(-14, 14), randf_range(-14, 6)),
			"v": Vector2(cos(ang), sin(ang)) * spd,
			"s": randf_range(20.0, 28.0),
			"life": 1.0,
			"tex": coin_tex,
		})

func spawn_bubble(global_pos: Vector2, text: String, color: Color = Color("f2d58a")):
	var origin = global_pos - global_position
	bubbles.append({
		"p": origin,
		"text": text,
		"c": color,
		"life": 1.75,
		"max_life": 1.75,
	})
	while bubbles.size() > 6:
		bubbles.pop_front()


func _process(delta: float):
	time += delta
	if shake_strength > 0.05 and is_instance_valid(shake_target):
		var offset = Vector2(sin(time * 63.0), cos(time * 53.0) * 0.54) * shake_strength
		shake_target.position = base_target_pos + offset
		shake_strength = lerpf(shake_strength, 0.0, minf(1.0, delta * 17.0))
	elif is_instance_valid(shake_target) and shake_target.position != base_target_pos:
		shake_target.position = base_target_pos

	for m in motes:
		m.x = fposmod(m.x + m.vx * delta, 1.0)
		m.y = fposmod(m.y + m.vy * delta, 1.0)

	for i in range(shards.size() - 1, -1, -1):
		var p = shards[i]
		p.p += p.v * delta
		p.v.y += 640.0 * delta
		p.rot += p.vr * delta
		p.life -= p.decay * delta
		if p.life <= 0.0:
			shards.remove_at(i)

	for i in range(rings.size() - 1, -1, -1):
		var wave = rings[i]
		wave.life -= delta * 2.75
		wave.r = lerpf(wave.max_r, 14.0, maxf(0.0, wave.life))
		if wave.life <= 0.0:
			rings.remove_at(i)

	for i in range(coin_pops.size() - 1, -1, -1):
		var coin = coin_pops[i]
		coin.p += coin.v * delta
		coin.v.y += 580.0 * delta
		coin.life -= delta * 1.05
		if coin.life <= 0.0:
			coin_pops.remove_at(i)

	for i in range(bubbles.size() - 1, -1, -1):
		var bubble = bubbles[i]
		bubble.p.y -= 28.0 * delta
		bubble.life -= delta
		if bubble.life <= 0.0:
			bubbles.remove_at(i)
	queue_redraw()

func _draw():
	for m in motes:
		var pulse = 0.62 + 0.38 * sin(time * 1.9 + m.phase)
		var radius = m.r * 2.0
		draw_circle(Vector2(m.x * size.x, m.y * size.y), radius * 0.42, Color(0.94, 0.81, 0.57, m.a * pulse * 0.65), true, -1, true)

	for link in synergy_links:
		_draw_synergy(link)

	for wave in rings:
		var tint: Color = wave.c.lerp(Color("debf87"), 0.58)
		for layer in 4:
			var width = float(4 - layer) * 1.65
			draw_arc(wave.p, wave.r, 0.0, TAU, 64, Color(tint, wave.life * (0.085 + layer * 0.045)), width, true)

	for p in shards:
		var extent = Vector2(p.s, p.s * 0.78)
		draw_set_transform(p.p, p.rot)
		draw_texture_rect(PETAL, Rect2(-extent * 0.5, extent), false, Color(p.c.lerp(Color("d1bd94"), 0.49), p.life * 0.85))
	draw_set_transform(Vector2.ZERO)

	for coin in coin_pops:
		if coin.tex:
			var extent = Vector2.ONE * coin.s
			draw_texture_rect(coin.tex, Rect2(coin.p - extent * 0.5, extent), false, Color(1, 1, 1, clampf(coin.life * 1.2, 0.0, 1.0)))
	if bold_font:
		for bubble in bubbles:
			_draw_bubble(bubble)

func _draw_synergy(link: Dictionary):
	var a: Vector2 = link.a - global_position
	var b: Vector2 = link.b - global_position
	var mid = (a + b) * 0.5 + Vector2(0, -28)
	var tint: Color = link.col.lerp(Color("d2b98f"), 0.58)
	for bead in 19:
		var u = fposmod(time * 0.36 + bead / 19.0, 1.0)
		var point = a.lerp(mid, u).lerp(mid.lerp(b, u), u)
		var alpha = sin(u * PI) * (0.23 if bead % 4 == 0 else 0.10)
		draw_circle(point, 3.8 if bead % 4 == 0 else 1.9, Color(tint, alpha), true, -1, true)

func _draw_bubble(bubble: Dictionary):
	var alpha = clampf(bubble.life / 0.45, 0.0, 1.0)
	var text_size = bold_font.get_string_size(bubble.text, HORIZONTAL_ALIGNMENT_CENTER, -1, 16)
	var padding = Vector2(14, 7)
	var extent = text_size + padding * 2.0
	var at = Vector2(clampf(bubble.p.x - extent.x * 0.5, 16.0, size.x - extent.x - 16.0), clampf(bubble.p.y - extent.y, 70.0, size.y - 120.0))
	draw_rect(Rect2(at, extent), Color(0.90, 0.83, 0.69, 0.94 * alpha))
	draw_string(bold_font, at + Vector2(padding.x, padding.y + text_size.y * 0.78), bubble.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.18, 0.12, 0.08, alpha))

