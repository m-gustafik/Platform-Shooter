extends RefCounted
## Sound effects. Plays a sound from assets/sounds/sfx/ on the SFX bus (so the volume
## slider in Options controls it), with a small random pitch change so repeated sounds
## (gunshots, coins) don't get annoying.
## Use it from any script with:  const Sfx = preload("res://scripts/sfx.gd")
##   Sfx.play(self, "shoot")
##   Sfx.play(self, "coin", 0.0, 1.2)   -> volume_db, pitch
##
## Sounds keep playing through pauses and scene changes (e.g. the click on NEXT LEVEL).

const FOLDER := "res://assets/sounds/sfx/"
const MAX_SAME_SOUND := 4      # stops 20 coins at once from being deafening
const PITCH_VARIATION := 0.06  # +-6%

static var _streams: Dictionary = {}  # name -> AudioStream
static var _playing: Dictionary = {}  # name -> how many are playing right now


static func play(from: Node, sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if from == null or not from.is_inside_tree():
		return
	if int(_playing.get(sound, 0)) >= MAX_SAME_SOUND:
		return
	if not _streams.has(sound):
		_streams[sound] = load(FOLDER + sound + ".wav")
	var stream: AudioStream = _streams[sound]
	if stream == null:
		return

	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(1.0 - PITCH_VARIATION, 1.0 + PITCH_VARIATION)
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("SFX") != -1:
		player.bus = &"SFX"
	_playing[sound] = int(_playing.get(sound, 0)) + 1
	player.finished.connect(func() -> void:
		_playing[sound] = maxi(0, int(_playing.get(sound, 1)) - 1)
		player.queue_free())
	from.get_tree().root.add_child(player)
	player.play()
