class_name ScrollTheme
extends RefCounted

# Proposal A: 宣纸古卷 × 朱砂印章风 (Antique Rice-Paper Scroll & Cinnabar Seal Palette)
const INK = Color("2c1e14")            # Deep sumi ink on parchment
const INK_MUTED = Color("6e563b")      # Aged walnut annotation ink
const CINNABAR = Color("a62b22")       # Vermilion seal red
const GOLD_INK = Color("9c6a18")       # Antique bronze-gold ink on parchment
const CREAM = Color("f8ecd0")          # Bright ivory ink on cinnabar seals / dark backgrounds
const RULE_RED = Color("a83a2c88")     # Classical Zhu-Si-Lan red rule

# Parchment-calibrated 7-tier rarity ink colors (0..5 regular + 6 prismatic)
const PAPER_RARITY_COLORS = [
	Color("4c4740"), # 0 普通 · 松烟墨灰
	Color("1f6f3c"), # 1 一般 · 石绿松青
	Color("1b569c"), # 2 稀有 · 石青花蓝
	Color("6f2f9e"), # 3 史诗 · 紫檀绛紫
	Color("a6670a"), # 4 传说 · 泥金赤褐
	Color("c43818"), # 5 神话 · 丹砂赤焰（含创世神石）
	Color("1e7ca8"), # 6 炫彩 · 流虹霓裳（动态UI改由 PrismaticUI 多色发光绘制）
]

# Luminous jewel rarity colors for dark emerald gallery niches
const DARK_RARITY_COLORS = [
	Color("f2efe6"),
	Color("78ca85"),
	Color("78aff7"),
	Color("c18bfa"),
	Color("f0c56e"),
	Color("ff7a58"),
	Color("7af2ff"),
]

static var _cache: Dictionary = {}

static func _tex(name: String) -> Texture2D:
	var p = "res://assets/art2d/ui/%s.png" % name
	if not _cache.has(p):
		_cache[p] = load(p)
	return _cache[p]

static func ninepatch(name: String, ml: float, mr: float, mt: float, mb: float, cl: float = -1, cr: float = -1, ct: float = -1, cb: float = -1) -> StyleBoxTexture:
	var sb = StyleBoxTexture.new()
	sb.texture = _tex(name)
	sb.texture_margin_left = ml
	sb.texture_margin_right = mr
	sb.texture_margin_top = mt
	sb.texture_margin_bottom = mb
	sb.content_margin_left = ml if cl < 0 else cl
	sb.content_margin_right = mr if cr < 0 else cr
	sb.content_margin_top = mt if ct < 0 else ct
	sb.content_margin_bottom = mb if cb < 0 else cb
	return sb

static func scroll_panel(pad_x: float = 34, pad_y: float = 22) -> StyleBoxTexture:
	return ninepatch("ui_scroll_panel", 44, 44, 34, 34, pad_x, pad_x, pad_y, pad_y)

static func top_scroll() -> StyleBoxTexture:
	return ninepatch("ui_top_scroll", 34, 34, 14, 14, 32, 32, 9, 9)

static func ledger_panel(pad_x: float = 28, pad_y: float = 12) -> StyleBoxTexture:
	return ninepatch("ui_ledger_panel", 34, 24, 20, 20, pad_x, 18, pad_y, pad_y)

static func paper_slip() -> StyleBoxTexture:
	return ninepatch("ui_paper_slip", 14, 14, 15, 10, 10, 10, 10, 4)

static func hammer_slot(active: bool) -> StyleBoxTexture:
	return ninepatch("ui_hammer_active" if active else "ui_hammer_idle", 14, 14, 14, 14, 9, 9, 7, 7)

static func gallery_niche(level: int) -> StyleBoxTexture:
	var idx = clampi(level, 0, 3)
	return ninepatch("ui_niche_%d" % idx, 34, 34, 34, 34, 10, 10, 10, 10)

static func apply_seal_button(b: Button, pad_x: float = 14, pad_y: float = 7):
	b.add_theme_stylebox_override("normal", ninepatch("ui_seal_normal", 11, 11, 9, 9, pad_x, pad_x, pad_y, pad_y))
	b.add_theme_stylebox_override("hover", ninepatch("ui_seal_hover", 11, 11, 9, 9, pad_x, pad_x, pad_y, pad_y))
	b.add_theme_stylebox_override("pressed", ninepatch("ui_seal_pressed", 11, 11, 9, 9, pad_x, pad_x, pad_y, pad_y))
	b.add_theme_stylebox_override("disabled", ninepatch("ui_seal_disabled", 11, 11, 9, 9, pad_x, pad_x, pad_y, pad_y))
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_hover_color", Color("fff8e6"))
	b.add_theme_color_override("font_pressed_color", Color("f2dfc0"))
	b.add_theme_color_override("font_disabled_color", Color("e6dcc8aa"))

static func apply_silk_button(b: Button, pad_x: float = 12, pad_y: float = 6):
	b.add_theme_stylebox_override("normal", ninepatch("ui_silk_normal", 12, 12, 10, 10, pad_x, pad_x, pad_y, pad_y))
	b.add_theme_stylebox_override("hover", ninepatch("ui_silk_hover", 12, 12, 10, 10, pad_x, pad_x, pad_y, pad_y))
	b.add_theme_stylebox_override("pressed", ninepatch("ui_silk_pressed", 12, 12, 10, 10, pad_x, pad_x, pad_y, pad_y))
	b.add_theme_stylebox_override("disabled", ninepatch("ui_silk_disabled", 12, 12, 10, 10, pad_x, pad_x, pad_y, pad_y))
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", CINNABAR)
	b.add_theme_color_override("font_pressed_color", CINNABAR)
	b.add_theme_color_override("font_disabled_color", Color("7a6d59aa"))

static func paper_rarity_color(tier: int) -> Color:
	return PAPER_RARITY_COLORS[clampi(tier, 0, PAPER_RARITY_COLORS.size() - 1)]

static func dark_rarity_color(tier: int) -> Color:
	return DARK_RARITY_COLORS[clampi(tier, 0, DARK_RARITY_COLORS.size() - 1)]

static func prismatic_color(t: float, on_paper: bool = false, offset: float = 0.0) -> Color:
	var h = fposmod(0.54 + t * 0.28 + offset, 1.0)
	if on_paper:
		return Color.from_hsv(h, 0.84, 0.68, 1.0)
	return Color.from_hsv(h, 0.62, 1.0, 1.0)
