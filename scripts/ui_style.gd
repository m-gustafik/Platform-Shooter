extends RefCounted
## The game's UI look: pixel-art panels, block buttons and icons drawn in the tileset's colors
## (assets/ui/ui.png and assets/ui/icons.png). Everything is scaled up by PX like the game
## camera (zoom 4), so one art pixel is always 4x4 screen pixels.
## Use it from any script with:  const UiStyle = preload("res://scripts/ui_style.gd")

const Sfx = preload("res://scripts/sfx.gd")
const PX := 4  # screen pixels per art pixel (same as the camera zoom)
const FONT_PATH := "res://assets/fonts/PixelOperator8.ttf"
const FONT_BOLD_PATH := "res://assets/fonts/PixelOperator8-Bold.ttf"
const UI_SHEET := "res://assets/ui/ui.png"
const ICON_SHEET := "res://assets/ui/icons.png"

# Colors taken from the tileset
const OUTLINE := Color("231c19")
const TEXT := Color("ffffff")
const INK := Color("352b26")        # dark text on paper
const INK_SOFT := Color("7d5a3c")
const GOLD := Color("ffd233")
const GOOD := Color("95d836")       # on dark / sky
const GOOD_INK := Color("0a7030")   # on paper
const BAD := Color("f99c0b")
const BAD_INK := Color("af101b")
const SKY := Color("1498dc")
const SHIELD := Color("a0fcd8")

const RARITY_INK := {"Common": Color("67332d"), "Rare": Color("1950c0"), "Epic": Color("6f2c77")}
const RARITY_CARD := {"Common": "card_common", "Rare": "card_rare", "Epic": "card_epic"}

## Where each piece is in ui.png: x, y, width, height (art pixels)
const REGIONS := {
	"panel": Rect2i(0, 0, 16, 16), "panel_dark": Rect2i(16, 0, 16, 16),
	"card_common": Rect2i(32, 0, 16, 16), "card_rare": Rect2i(48, 0, 16, 16),
	"card_epic": Rect2i(64, 0, 16, 16), "card_off": Rect2i(80, 0, 16, 16), "card_gold": Rect2i(96, 0, 16, 16),
	"btn_green_normal": Rect2i(0, 16, 16, 16), "btn_green_hover": Rect2i(16, 16, 16, 16), "btn_green_pressed": Rect2i(32, 16, 16, 16),
	"btn_wood_normal": Rect2i(48, 16, 16, 16), "btn_wood_hover": Rect2i(64, 16, 16, 16), "btn_wood_pressed": Rect2i(80, 16, 16, 16),
	"btn_blue_normal": Rect2i(0, 32, 16, 16), "btn_blue_hover": Rect2i(16, 32, 16, 16), "btn_blue_pressed": Rect2i(32, 32, 16, 16),
	"btn_red_normal": Rect2i(48, 32, 16, 16), "btn_red_hover": Rect2i(64, 32, 16, 16), "btn_red_pressed": Rect2i(80, 32, 16, 16),
	"btn_grey_normal": Rect2i(0, 48, 16, 16), "btn_grey_hover": Rect2i(16, 48, 16, 16), "btn_grey_pressed": Rect2i(32, 48, 16, 16),
	"btn_gold_normal": Rect2i(48, 48, 16, 16), "btn_gold_hover": Rect2i(64, 48, 16, 16), "btn_gold_pressed": Rect2i(80, 48, 16, 16),
	"bar_frame": Rect2i(0, 64, 8, 8), "bar_fill": Rect2i(8, 64, 4, 4),
	"pip_on": Rect2i(16, 64, 7, 7), "pip_off": Rect2i(24, 64, 7, 7), "heart": Rect2i(32, 64, 7, 7),
	"slot": Rect2i(40, 64, 8, 8), "plank": Rect2i(48, 64, 16, 12),
}

## Position of each icon in icons.png (16x16 cells, 8 per row)
const ICONS := {
	"twin_shot": 0, "ricochet": 1, "pierce": 2, "explosive": 3, "homing": 4, "vampire": 5,
	"adrenaline": 6, "sky_walker": 7, "trigger_happy": 8, "glass_cannon": 9, "golden_touch": 10,
	"max_health": 11, "max_ammo": 12, "ammo_regen": 13, "jump": 14, "damage": 15,
	"health_regen": 16, "extra_life": 17, "shield": 18, "magnet": 19, "greed": 20, "luck": 21,
}

static var _font: Font
static var _font_bold: Font
static var _textures: Dictionary = {}  # cache of scaled-up pieces


# ---------------- Fonts ----------------

static func font() -> Font:
	if _font == null:
		_font = _crisp(load(FONT_PATH))
	return _font


static func font_bold() -> Font:
	if _font_bold == null:
		_font_bold = _crisp(load(FONT_BOLD_PATH))
	return _font_bold


## Turns off smoothing so the pixel font stays sharp
static func _crisp(f: Font) -> Font:
	var file := f as FontFile
	if file:
		file.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		file.hinting = TextServer.HINTING_NONE
		file.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return f


## White text with a hard dark outline, like the game's sprites.
## Use sizes 16, 32 or 48 (multiples of 8 keep the pixel font sharp).
static func label(text: String, size: int = 32, color: Color = TEXT, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font_bold() if bold else font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", maxi(4, size / 4))
	l.add_theme_color_override("font_shadow_color", OUTLINE)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", maxi(2, size / 8))
	return l


## Dark text without outline, for writing on the paper inside panels
static func ink(text: String, size: int = 16, color: Color = INK, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font_bold() if bold else font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ---------------- Textures ----------------

## A piece of ui.png, scaled up by PX with hard pixel edges
static func piece(name: String) -> Texture2D:
	if _textures.has(name):
		return _textures[name]
	var sheet: Texture2D = load(UI_SHEET)
	var img := sheet.get_image().get_region(REGIONS[name])
	var tex := _scaled(img, PX)
	_textures[name] = tex
	return tex


static func _scaled(img: Image, scale: int) -> ImageTexture:
	img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


## 9-slice box from a piece of ui.png. margins are in art pixels.
static func box(name: String, margin: int = 5, content_x: int = 4, content_y: int = 4) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = piece(name)
	s.texture_margin_left = margin * PX
	s.texture_margin_right = margin * PX
	s.texture_margin_top = margin * PX
	s.texture_margin_bottom = margin * PX
	s.content_margin_left = (margin + content_x) * PX
	s.content_margin_right = (margin + content_x) * PX
	s.content_margin_top = (margin + content_y) * PX
	s.content_margin_bottom = (margin + content_y) * PX
	return s


## Wooden frame with paper inside ("panel") or dark wood inside ("panel_dark")
static func panel(kind: String = "panel", content_x: int = 4, content_y: int = 3) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box(kind, 5, content_x, content_y))
	return p


static func icon(id: String, scale: int = PX) -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	var key := "icon_%s_%d" % [id, scale]
	if not _textures.has(key):
		var sheet: Texture2D = load(ICON_SHEET)
		var index: int = ICONS.get(id, 0)
		var img := sheet.get_image().get_region(Rect2i((index % 8) * 16, (index / 8) * 16, 16, 16))
		_textures[key] = _scaled(img, scale)
	r.texture = _textures[key]
	r.custom_minimum_size = Vector2(16, 16) * scale
	return r


static func piece_rect(name: String) -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.texture = piece(name)
	r.custom_minimum_size = r.texture.get_size()
	return r


static func coin_icon(scale: int = PX) -> TextureRect:
	var key := "coin_%d" % scale
	if not _textures.has(key):
		var sheet: Texture2D = load("res://assets/sprites/coin.png")
		_textures[key] = _scaled(sheet.get_image().get_region(Rect2i(0, 0, 16, 16)), scale)
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.texture = _textures[key]
	r.custom_minimum_size = Vector2(16, 16) * scale
	return r


## Coins on a dark wooden plank: [coin] 120
static func coin_badge(amount: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box("panel_dark", 5, 1, -1))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	p.add_child(row)
	row.add_child(coin_icon(2))
	var l := label(str(amount), 32, GOLD)
	l.name = "Amount"
	row.add_child(l)
	return p


# ---------------- Buttons ----------------

## Chunky block button like the ?-blocks. color: green, wood, blue, red, gold
static func style_button(b: Button, color: String = "wood", size: int = 32) -> Button:
	if not b.has_meta("click_sound"):  # styling a button twice must not double the click
		b.set_meta("click_sound", true)
		b.pressed.connect(func() -> void: Sfx.play(b, "click"))
	b.add_theme_font_override("font", font_bold())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", TEXT)
	b.add_theme_color_override("font_focus_color", TEXT)
	b.add_theme_color_override("font_pressed_color", TEXT)
	b.add_theme_color_override("font_hover_pressed_color", TEXT)
	b.add_theme_color_override("font_disabled_color", Color("aeb4ce"))
	b.add_theme_color_override("font_outline_color", OUTLINE)
	b.add_theme_constant_override("outline_size", maxi(4, size / 4))
	var normal := _button_box("btn_%s_normal" % color, false)
	var hover := _button_box("btn_%s_hover" % color, false)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed", _button_box("btn_%s_pressed" % color, true))
	b.add_theme_stylebox_override("hover_pressed", _button_box("btn_%s_pressed" % color, true))
	b.add_theme_stylebox_override("disabled", _button_box("btn_grey_normal", false))
	# Keyboard focus looks like hover
	b.focus_entered.connect(func() -> void: b.add_theme_stylebox_override("normal", hover))
	b.focus_exited.connect(func() -> void: b.add_theme_stylebox_override("normal", normal))
	return b


static func _button_box(name: String, pressed: bool) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = piece(name)
	s.texture_margin_left = 4 * PX
	s.texture_margin_right = 4 * PX
	s.texture_margin_top = 4 * PX
	s.texture_margin_bottom = 4 * PX
	s.content_margin_left = 6 * PX
	s.content_margin_right = 6 * PX
	# The face sinks 2 art pixels when pressed, so the text moves down with it
	s.content_margin_top = (4 if pressed else 2) * PX
	s.content_margin_bottom = (2 if pressed else 4) * PX
	return s


static func button(text: String, color: String = "wood", size: int = 32) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	return style_button(b, color, size)


## Big framed card (powers, shop offers). Hovering turns the frame gold.
static func card(frame: String, min_size: Vector2) -> Button:
	var c := Button.new()
	c.custom_minimum_size = min_size
	c.focus_mode = Control.FOCUS_ALL
	var normal := box(frame)
	var gold := box("card_gold")
	c.add_theme_stylebox_override("normal", normal)
	c.add_theme_stylebox_override("hover", gold)
	c.add_theme_stylebox_override("pressed", gold)
	c.add_theme_stylebox_override("hover_pressed", gold)
	c.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	c.add_theme_stylebox_override("disabled", box("card_off"))
	c.focus_entered.connect(func() -> void: c.add_theme_stylebox_override("normal", gold))
	c.focus_exited.connect(func() -> void: c.add_theme_stylebox_override("normal", normal))
	return c


static func card_content(c: Button, separation: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", separation)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 7 * PX
	v.offset_right = -7 * PX
	v.offset_top = 6 * PX
	v.offset_bottom = -6 * PX
	c.add_child(v)
	return v


# ---------------- Background ----------------

## The level's own sky (built from the background tiles), grass, bushes,
## and the knight + a slime hanging around
static func background(parent: Control, with_ground: bool = true, with_characters: bool = true) -> void:
	var white := ColorRect.new()
	white.color = Color.WHITE
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(white)

	# Same tile order as the background layer in the levels, top to bottom
	var tileset: Texture2D = load("res://assets/sprites/world_tileset.png")
	var tiles := tileset.get_image()
	var rows := [9, 9, 10, 11, 11, 11, 12, 13, 13, 14, 15, 15]
	var column := Image.create(16, 16 * rows.size(), false, tiles.get_format())
	for i in rows.size():
		column.blit_rect(tiles, Rect2i(0, int(rows[i]) * 16, 16, 16), Vector2i(0, i * 16))
	var sky := TextureRect.new()
	sky.texture = _scaled(column, PX)
	sky.stretch_mode = TextureRect.STRETCH_TILE
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sky.offset_top = -16 * PX * rows.size()
	sky.offset_bottom = 0
	parent.add_child(sky)

	if not with_ground:
		return
	var ground_top := -2 * 16 * PX
	parent.add_child(_tile_strip(tiles, Vector2i(0, 0), ground_top, ground_top + 16 * PX))  # grass
	parent.add_child(_tile_strip(tiles, Vector2i(1, 0), ground_top + 16 * PX, 0))          # dirt

	# Decorations standing on the grass: anchor x (0-1), tile
	for d in [[0.04, Vector2i(1, 4)], [0.12, Vector2i(8, 5)], [0.2, Vector2i(1, 6)], [0.78, Vector2i(9, 3)],
			[0.84, Vector2i(1, 5)], [0.9, Vector2i(7, 6)], [0.95, Vector2i(1, 4)]]:
		var deco := TextureRect.new()
		deco.texture = _scaled(tiles.get_region(Rect2i(Vector2i(d[1]) * 16, Vector2i(16, 16))), PX)
		deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stand_on_ground(deco, float(d[0]), 16 * PX, ground_top)
		parent.add_child(deco)

	if with_characters:
		parent.add_child(_animated_sprite("res://assets/sprites/knight.png", Rect2i(0, 0, 32, 32), 4, 0.15, 0.27, ground_top + 5 * PX))
		parent.add_child(_animated_sprite("res://assets/sprites/slime_green.png", Rect2i(0, 24, 24, 24), 4, 0.15, 0.68, ground_top + 1 * PX))


static func _tile_strip(tiles: Image, tile: Vector2i, top: int, bottom: int) -> TextureRect:
	var strip := TextureRect.new()
	strip.texture = _scaled(tiles.get_region(Rect2i(tile * 16, Vector2i(16, 16))), PX)
	strip.stretch_mode = TextureRect.STRETCH_TILE
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_top = top
	strip.offset_bottom = bottom
	return strip


static func _stand_on_ground(c: Control, x: float, size: int, ground_top: int) -> void:
	c.anchor_left = x
	c.anchor_right = x
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = -size / 2.0
	c.offset_right = size / 2.0
	c.offset_top = ground_top - size
	c.offset_bottom = ground_top


## A looping sprite-sheet animation in the menu (first `frames` frames of one row)
static func _animated_sprite(path: String, first: Rect2i, frames: int, speed: float, x: float, feet_y: int) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(path)
	atlas.region = Rect2(first)
	var r := TextureRect.new()
	r.texture = atlas
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stand_on_ground(r, x, first.size.x * PX, feet_y)
	var timer := Timer.new()
	timer.wait_time = speed
	timer.autostart = true
	var state := {"frame": 0}
	timer.timeout.connect(func() -> void:
		state.frame = (int(state.frame) + 1) % frames
		atlas.region = Rect2(first.position + Vector2i(first.size.x * int(state.frame), 0), first.size))
	r.add_child(timer)
	return r


# ---------------- Small helpers ----------------

## Cards and panels appear one after another
static func pop_in(c: Control, delay: float = 0.0) -> void:
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(c, "modulate:a", 1.0, 0.12)


static func rarity_ink(rarity: String) -> Color:
	return RARITY_INK.get(rarity, INK)


static func rarity_card(rarity: String) -> String:
	return RARITY_CARD.get(rarity, "card_common")
