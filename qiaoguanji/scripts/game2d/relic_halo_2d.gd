class_name RelicHalo2D
extends Control

const FX = preload("res://scripts/game2d/fx_stage_2d.gd")
const SPARK = preload("res://assets/art2d/vfx/vfx_soft_spark.png")

var halo_theme: int
var on_paper: bool
var motif: Sprite2D
var seal: Sprite2D
var stars: Array[Sprite2D] = []
var elapsed: float = 0.0

static func for_relic(tier: int, set_id: String, paper: bool = false) -> RelicHalo2D:
	if tier < 4:
		return null
	var reveal_theme = FX.theme_for_reveal(tier, set_id)
	var texture: Texture2D = FX.CLOUD if reveal_theme == FX.RevealTheme.XIANGRUI else FX.THEME_TEXTURES.get(reveal_theme)
	if texture == null:
		return null
	var halo = RelicHalo2D.new()
	halo._setup(reveal_theme, texture, paper)
	return halo

func _setup(reveal_theme: int, texture: Texture2D, paper: bool):
	name = "RelicHalo"
	halo_theme = reveal_theme
	on_paper = paper
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	if halo_theme == FX.RevealTheme.XIANGRUI:
		seal = _add_sprite(FX.SEAL, FX.pearl_material(0.45, 0.42))
		seal.name = "PearlSeal"
		seal.modulate = Color("bc9b624f") if on_paper else Color("cfb88a8c")
		motif = _add_sprite(texture, null if on_paper else FX.pearl_material(0.59, 0.18))
		var additive = CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		for _i in 4:
			stars.append(_add_sprite(SPARK, additive))
	else:
		motif = _add_sprite(texture)
	motif.name = "HaloMotif"

func _add_sprite(texture: Texture2D, material: Material = null) -> Sprite2D:
	var sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.material = material
	add_child(sprite)
	return sprite

func layout_at(center: Vector2, diameter: float):
	size = Vector2.ONE * diameter
	position = center - size * 0.5
	_pose()

func _process(delta: float):
	elapsed += delta
	_pose()

func _pose():
	var center = size * 0.5
	var diameter = size.x
	var breath = sin(elapsed * 1.7)
	motif.position = center
	motif.scale = Vector2.ONE * diameter / motif.texture.get_width()

	match halo_theme:
		FX.RevealTheme.LOTUS:
			motif.position.y += diameter * 0.225
			motif.rotation = sin(elapsed * 1.08) * 0.045
			motif.modulate = Color(1.0, 0.95, 0.86, 0.82 + breath * 0.07)
		FX.RevealTheme.ABYSS:
			motif.rotation = -elapsed * 0.24
			motif.modulate = Color(0.76, 0.78, 0.99, 0.82 + breath * 0.08)
		FX.RevealTheme.GENESIS:
			motif.rotation = elapsed * 0.16
			motif.modulate = Color(1.0, 0.92, 0.79, 0.85 + breath * 0.07)
		FX.RevealTheme.XIANGRUI:
			motif.rotation = elapsed * 0.17
			if on_paper:
				motif.modulate = Color(1.0, 0.90 + breath * 0.035, 0.74, 0.93)
			else:
				motif.modulate = Color(1.0, 0.9, 0.72, 0.83 + breath * 0.10)
			seal.position = center
			seal.rotation = -elapsed * 0.23
			seal.scale = Vector2.ONE * diameter * 0.78 / seal.texture.get_width()
			for i in stars.size():
				var star = stars[i]
				var angle = elapsed * 0.32 + TAU * i / stars.size()
				var shimmer = 0.44 + 0.56 * pow(absf(sin(elapsed * 2.1 + i * 1.7)), 2.0)
				star.position = center + Vector2.from_angle(angle) * diameter * 0.44
				star.scale = Vector2.ONE * diameter * (0.18 + shimmer * 0.11) / SPARK.get_width()
				star.modulate = Color(1.0, 0.88, 0.59, shimmer)
