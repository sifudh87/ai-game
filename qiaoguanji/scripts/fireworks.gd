class_name JarFireworks
extends Control

const PETAL = preload("res://assets/art2d/vfx/vfx_gold_petal.png")
const SPARK = preload("res://assets/art2d/vfx/vfx_soft_spark.png")
const NACRE = [Color("f2dfb2"), Color("a6c7b8"), Color("d7a6a4"), Color("dfb476"), Color("b5a4cb")]

var sparks: Array = []
var petals: Array = []
var glow_canvas: Node2D
var generation: int = 0

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow_canvas = Node2D.new()
	var additive = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_canvas.material = additive
	glow_canvas.draw.connect(_draw_glows)
	add_child(glow_canvas)
	set_process(false)

func clear():
	generation += 1
	sparks.clear()
	petals.clear()
	queue_redraw()
	glow_canvas.queue_redraw()
	set_process(false)

func _later(delay: float, work: Callable):
	var current = generation
	get_tree().create_timer(delay).timeout.connect(func():
		if current == generation and is_inside_tree():
			work.call())

func burst(count: int, color: Color):
	for index in count:
		_later(index * 0.20, func(): _spark_bloom(color))

func prismatic_burst(count: int = 5):
	for index in count:
		_later(index * 0.14, func(): _spark_bloom(NACRE[index % NACRE.size()], true))

func prismatic_rain():
	_petal_shower(48, true)

func play_treasure_reveal(theme: int, origin_global: Vector2):
	var near_relic = origin_global - global_position - Vector2(0, 118)
	var stage_center = size * Vector2(0.5, 0.54)
	match theme:
		StageFX2D.RevealTheme.COURT:
			_later(0.16, func(): _petal_shower(16, false, true, Color("d39c68"), near_relic))
		StageFX2D.RevealTheme.ARMS:
			_later(0.15, func(): _spark_bloom(Color("c1d5dd"), false, near_relic - Vector2(72, -29), true, Vector2(145, -65)))
		StageFX2D.RevealTheme.TALISMAN:
			_later(0.22, func(): _spark_bloom(Color("aac3a6"), false, near_relic, true))
		StageFX2D.RevealTheme.LOTUS:
			_later(0.24, func(): _petal_shower(24, false, true, Color("e7af9d"), stage_center + Vector2(0, 115)))
		StageFX2D.RevealTheme.ABYSS:
			_later(0.21, func(): _spark_bloom(Color("a6b3d6"), false, stage_center + Vector2(-55, 38), true, Vector2(-24, -44)))
			_later(0.55, func(): _spark_bloom(Color("b0a6cd"), false, stage_center + Vector2(75, -18), true, Vector2(24, -42)))
		StageFX2D.RevealTheme.GENESIS:
			_later(0.26, func(): _spark_bloom(Color("c99e73"), false, stage_center + Vector2(-188, -24)))
			_later(0.53, func(): _spark_bloom(Color("e6b17e"), false, stage_center + Vector2(179, 51)))
		StageFX2D.RevealTheme.XIANGRUI:
			_later(0.77, func(): prismatic_burst(5))
			_later(0.79, prismatic_rain)
			_later(1.66, func(): prismatic_burst(3))

func _spark_bloom(tint: Color, nacre: bool = false, origin: Vector2 = Vector2.INF, cool: bool = false, drift: Vector2 = Vector2.ZERO):
	if origin == Vector2.INF:
		origin = Vector2(randf_range(0.17, 0.83) * size.x, randf_range(0.20, 0.51) * size.y)
	var pigment = tint.lerp(Color("ead0a0"), 0.55 if nacre else 0.74)
	if cool:
		pigment = tint
	var count = 22 if nacre else 18
	var start_angle = randf() * TAU
	for i in count:
		var angle = start_angle + TAU * i / float(count) + randf_range(-0.10, 0.10)
		var speed = randf_range(30.0, 96.0) if cool else randf_range(68.0, 218.0)
		var lifetime = randf_range(0.55, 1.07)
		sparks.append({
			"pos": origin, "vel": Vector2.from_angle(angle) * speed + drift, "life": lifetime, "duration": lifetime,
			"diameter": randf_range(13.0, 28.0), "color": pigment.lerp(Color("eaedf4") if cool else Color("f9ead0"), randf_range(0.05, 0.44)),
		})
	set_process(true)

func _petal_shower(count: int, nacre: bool, rising: bool = false, tint: Color = Color("f2d5a2"), origin: Vector2 = Vector2.INF):
	for i in count:
		var lifetime = randf_range(1.2, 2.25) if not rising else randf_range(0.45, 0.81)
		var y = randf_range(-0.15, 0.18) if not rising else randf_range(0.48, 0.73)
		var x = randf_range(0.08, 0.92) if not rising else randf_range(0.22, 0.78)
		var hue = NACRE[i % NACRE.size()] if nacre else tint
		var start = size * Vector2(x, y) if origin == Vector2.INF else origin + Vector2(randf_range(-146, 146), randf_range(-36, 28))
		petals.append({
			"pos": start, "vel": Vector2(randf_range(-45.0, 45.0), randf_range(-106.0, -55.0) if rising else randf_range(62.0, 156.0)),
			"life": lifetime, "duration": lifetime, "angle": randf() * TAU, "spin": randf_range(-2.1, 2.1),
			"phase": randf() * TAU, "extent": randf_range(13.0, 28.0), "color": hue, "rising": rising,
		})
	set_process(true)

func _process(delta: float):
	for i in range(sparks.size() - 1, -1, -1):
		var p = sparks[i]
		p.pos += p.vel * delta
		p.vel *= pow(0.23, delta)
		p.vel.y += 90.0 * delta
		p.life -= delta
		if p.life <= 0.0:
			sparks.remove_at(i)
	for i in range(petals.size() - 1, -1, -1):
		var p = petals[i]
		p.phase += delta * 3.1
		p.pos += (p.vel + Vector2(sin(p.phase) * 29.0, 0.0)) * delta
		p.vel.y += (22.0 if p.rising else 43.0) * delta
		p.angle += p.spin * delta
		p.life -= delta
		if p.life <= 0.0 or p.pos.y > size.y + 24.0:
			petals.remove_at(i)
	queue_redraw()
	glow_canvas.queue_redraw()
	if sparks.is_empty() and petals.is_empty():
		set_process(false)

func _draw():
	for p in petals:
		var progress: float = 1.0 - p.life / p.duration
		var fade = smoothstep(0.0, 0.13, progress) * (1.0 - smoothstep(0.54, 1.0, progress))
		var roll = 0.47 + 0.53 * absf(cos(p.phase))
		var extent = Vector2(p.extent * roll, p.extent)
		draw_set_transform(p.pos, p.angle)
		draw_texture_rect(PETAL, Rect2(-extent * 0.5, extent), false, Color(p.color, fade * 0.83))
	draw_set_transform(Vector2.ZERO)

func _draw_glows():
	for p in sparks:
		var life: float = p.life / p.duration
		var fade = smoothstep(0.0, 0.56, life) * smoothstep(0.0, 0.10, 1.0 - life)
		for step in 3:
			var extent = Vector2.ONE * p.diameter * (1.0 - step * 0.21)
			var from = p.pos - p.vel * (0.024 * step)
			var alpha = fade * [0.83, 0.39, 0.15][step]
			glow_canvas.draw_texture_rect(SPARK, Rect2(from - extent * 0.5, extent), false, Color(p.color, alpha))

