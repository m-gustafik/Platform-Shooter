extends RefCounted
## One place for the game's look: colors, fonts, panels and buttons.
## Every menu and the HUD use these, so changing a color here changes it everywhere.
## Use it from any script with:  const UiStyle = preload("res://scripts/ui_style.gd")

const FONT_PATH := "res://assets/fonts/PixelOperator8.ttf"
const FONT_BOLD_PATH := "res://assets/fonts/PixelOperator8-Bold.ttf"

const BG_TOP := Color(0.09, 0.13, 0.28)
const BG_BOTTOM := Color(0.03, 0.04, 0.10)
const PANEL := Color(0.06, 0.08, 0.15, 0.92)
const PANEL_LIGHT := Color(0.12, 0.15, 0.26, 0.95)
const ACCENT := Color(1.0, 0.78, 0.25)    # gold
const TEXT := Color(0.96, 0.96, 1.0)
const SOFT := Color(0.66, 0.71, 0.84)
const GOOD := Color(0.45, 1.0, 0.55)
const BAD := Color(1.0, 0.38, 0.38)
const SHIELD := Color(0.45, 0.85, 1.0)

const RARITY_COLORS := {
	"Common": Color(0.78, 0.82, 0.9),
	"Rare": Color(0.35, 0.68, 1.0),
	"Epic": Color(0.82, 0.45, 1.0),
}

static var _font: Font
static var _font_bold: Font


static func font() -> Font:
	if _font == null:
		_font = load(FONT_PATH)
	return _font


static func font_bold() -> Font:
	if _font_bold == null:
		_font_bold = load(FONT_BOLD_PATH)
	return _font_bold


static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, RARITY_COLORS["Common"])


## A rounded box with a colored border and a soft shadow
static func box(border: Color = ACCENT, bg: Color = PANEL, border_width: int = 3, radius: int = 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 4)
	style.set_content_margin_all(14)
	return style


static func panel(border: Color = ACCENT, bg: Color = PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box(border, bg))
	return p


static func label(text: String, size: int = 24, color: Color = TEXT, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font_bold() if bold else font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", maxi(4, size / 5))
	return l


## Turns any Button (also ones made in the editor) into the game's button style
static func style_button(b: Button, accent: Color = ACCENT, font_size: int = 28) -> Button:
	b.add_theme_font_override("font", font_bold())
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", accent)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.52, 0.6))
	b.add_theme_color_override("font_outline_color", Color.BLACK)
	b.add_theme_constant_override("outline_size", 6)
	var normal := box(accent.darkened(0.35), PANEL_LIGHT, 3, 10)
	var hover := box(accent, PANEL_LIGHT.lerp(accent, 0.22), 4, 10)
	var pressed := box(accent, PANEL_LIGHT.lerp(accent, 0.38), 4, 10)
	var disabled := box(Color(0.25, 0.27, 0.35), Color(0.08, 0.09, 0.14, 0.9), 2, 10)
	for s in [normal, hover, pressed, disabled]:
		s.content_margin_left = 24
		s.content_margin_right = 24
		s.content_margin_top = 10
		s.content_margin_bottom = 10
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.mouse_entered.connect(func() -> void: _hover_pop(b))
	return b


static func button(text: String, accent: Color = ACCENT, font_size: int = 28) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	return style_button(b, accent, font_size)


## Big card button (used for powers and shop offers). Put content into card_content(card).
static func card(accent: Color, min_size: Vector2) -> Button:
	var c := Button.new()
	c.custom_minimum_size = min_size
	c.focus_mode = Control.FOCUS_ALL
	c.add_theme_stylebox_override("normal", box(accent.darkened(0.2), PANEL.lerp(accent, 0.08), 3, 14))
	c.add_theme_stylebox_override("hover", box(accent, PANEL.lerp(accent, 0.22), 5, 14))
	c.add_theme_stylebox_override("focus", box(accent, PANEL.lerp(accent, 0.22), 5, 14))
	c.add_theme_stylebox_override("pressed", box(accent.lightened(0.3), PANEL.lerp(accent, 0.35), 5, 14))
	c.add_theme_stylebox_override("disabled", box(accent.darkened(0.6), Color(0.05, 0.06, 0.1, 0.9), 2, 14))
	c.mouse_entered.connect(func() -> void: _hover_pop(c))
	return c


static func card_content(c: Button, separation: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", separation)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -14
	v.offset_top = 10
	v.offset_bottom = -10
	c.add_child(v)
	return v


## Wrapping label for text inside fixed-width cards
static func wrap_label(text: String, size: int, color: Color = TEXT, bold: bool = false) -> Label:
	var l := label(text, size, color, bold)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Full-screen night-sky gradient with a strip of grass at the bottom
static func background(parent: Control, with_ground: bool = true) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, BG_TOP)
	gradient.set_color(1, BG_BOTTOM)
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(rect)

	# Little twinkling stars
	var stars := Control.new()
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(stars)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 60:
		var star := ColorRect.new()
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := rng.randf_range(2.0, 4.0)
		star.size = Vector2(s, s)
		star.anchor_left = rng.randf()
		star.anchor_right = star.anchor_left
		star.anchor_top = rng.randf() * 0.7
		star.anchor_bottom = star.anchor_top
		star.color = Color(1, 1, 1, rng.randf_range(0.25, 0.8))
		stars.add_child(star)
		var tw := star.create_tween().set_loops()
		tw.tween_property(star, "modulate:a", 0.2, rng.randf_range(0.8, 2.0))
		tw.tween_property(star, "modulate:a", 1.0, rng.randf_range(0.8, 2.0))

	if with_ground:
		parent.add_child(_tile_strip(Rect2i(0, 0, 16, 16), -128, -64))   # grass
		parent.add_child(_tile_strip(Rect2i(16, 0, 16, 16), -64, 0))     # dirt


static func _tile_strip(region: Rect2i, top: int, bottom: int) -> TextureRect:
	var tileset: Texture2D = load("res://assets/sprites/world_tileset.png")
	var img := tileset.get_image().get_region(region)
	img.resize(64, 64, Image.INTERPOLATE_NEAREST)
	var strip := TextureRect.new()
	strip.texture = ImageTexture.create_from_image(img)
	strip.stretch_mode = TextureRect.STRETCH_TILE
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_top = top
	strip.offset_bottom = bottom
	return strip


## The spinning coin's first frame, as an icon
static func coin_icon(px: int = 32) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = load("res://assets/sprites/coin.png")
	atlas.region = Rect2(0, 0, 16, 16)
	var icon := TextureRect.new()
	icon.texture = atlas
	icon.custom_minimum_size = Vector2(px, px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## "Coins: 120" badge with a coin icon
static func coin_badge(amount: int, size: int = 28) -> PanelContainer:
	var p := panel(ACCENT.darkened(0.2))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	row.add_child(coin_icon(size + 4))
	var l := label(str(amount), size, ACCENT, true)
	l.name = "Amount"
	row.add_child(l)
	return p


## Fades and scales a control in (call after adding it to the tree)
static func pop_in(c: Control, delay: float = 0.0) -> void:
	c.modulate.a = 0.0
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(0.9, 0.9)
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "modulate:a", 1.0, 0.25).set_delay(delay)
	tw.tween_property(c, "scale", Vector2.ONE, 0.3).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func _hover_pop(c: Control) -> void:
	if c is BaseButton and c.disabled:
		return
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(1.04, 1.04)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.15)
