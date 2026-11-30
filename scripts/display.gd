extends RefCounted
## Makes the game look right on any monitor size, and handles fullscreen.
## Use it from any script with:  const Display = preload("res://scripts/display.gd")
##
## Pixel art only looks sharp when every art pixel is a whole number of screen pixels.
## Godot's normal stretching would scale by e.g. 1.67 on a 1080p screen, so some pixels
## end up wider than others. Instead:
##   - Menus and HUD are scaled in steps of 1/4, so a UI art pixel (4 units) is always
##     a whole number of screen pixels. The UI always gets at least 1152x648 of space.
##   - The level camera zooms so one world pixel = N whole screen pixels, picked so you
##     see about the same amount of level (162 pixels tall) on every screen.
##   - Wider or taller screens (ultrawide, 16:10, 4:3) simply show a bit more around the edges.

const BASE_SIZE := Vector2(1152, 648)    # the size the menus were designed for
const WORLD_VIEW_HEIGHT := 162.0         # level pixels visible top to bottom (648 / zoom 4)
const SETTINGS_PATH := "user://settings.cfg"


## Scale of menus/HUD for this window size (1.0 at 1152x648, 1.5 at 1080p, 2.0 at 1440p...)
static func ui_scale(window_size: Vector2) -> float:
	var fit := minf(window_size.x / BASE_SIZE.x, window_size.y / BASE_SIZE.y)
	return maxf(0.25, floorf(fit * 4.0) / 4.0)


## Screen pixels per level pixel for this window size (4 at 648 tall, 7 at 1080p, 13 at 4K...)
static func world_pixel_size(window_size: Vector2) -> int:
	return maxi(2, roundi(window_size.y / WORLD_VIEW_HEIGHT))


## Camera zoom that gives whole-pixel level art. Call it whenever the window size changes.
static func camera_zoom(window_size: Vector2) -> Vector2:
	return Vector2.ONE * float(world_pixel_size(window_size)) / ui_scale(window_size)


## Re-fits the UI to the window. Hooked to the window's size_changed by the DevMode autoload.
static func fit_window(window: Window) -> void:
	var window_size := Vector2(window.size)
	if window_size.x < 1.0 or window_size.y < 1.0:
		return  # minimized
	var canvas := Vector2i((window_size / ui_scale(window_size)).round())
	if window.content_scale_size != canvas:  # avoids an endless size_changed loop
		window.content_scale_size = canvas


static func is_fullscreen(window: Window) -> bool:
	return window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN


static func set_fullscreen(window: Window, on: bool) -> void:
	window.mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # keep the volume settings that live in the same file
	cfg.set_value("video", "fullscreen", on)
	cfg.save(SETTINGS_PATH)


static func toggle_fullscreen(window: Window) -> void:
	set_fullscreen(window, not is_fullscreen(window))


## Called once at startup
static func apply_saved(window: Window) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK and bool(cfg.get_value("video", "fullscreen", false)):
		window.mode = Window.MODE_FULLSCREEN
	fit_window(window)
