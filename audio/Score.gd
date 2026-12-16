extends Node
## Crossfading original score and one-shot effects for OS Quest.
## Audio is authored in stereo. The city and ending loops include the rain bed.

const MUSIC := {
	"city": preload("res://audio/city.ogg"),
	"kernel": preload("res://audio/kernel.ogg"),
	"ending": preload("res://audio/ending.ogg")
}
const FX := {
	"tap": preload("res://audio/tap.wav"),
	"bad": preload("res://audio/bad.wav"),
	"ok": preload("res://audio/ok.wav"),
	"solve": preload("res://audio/solve.wav"),
	"step": preload("res://audio/step.wav"),
	"ping": preload("res://audio/ping.wav"),
	"walk": preload("res://audio/walk.wav"),
	"dive": preload("res://audio/dive.wav"),
	"surface": preload("res://audio/surface.wav"),
	"lift": preload("res://audio/lift.wav"),
	"voice": preload("res://audio/voice.wav")
}
const FOREGROUND := ["dive", "surface", "solve", "lift", "voice"]
const FADE_SECONDS := 1.18

# Skip real-time mixing in non-rendering test runs. Movie capture uses
# its own mixer alongside an active display driver.
var _silent_test := DisplayServer.get_name()=="headless"
var _state := "off"
var _stems := {}
var _gains := {}
var _effects := {}
var _duck := 0.0
var _variation := RandomNumberGenerator.new()


func _ready() -> void:
	_variation.seed = 2087
	for id in MUSIC:
		var player := AudioStreamPlayer.new()
		var track: AudioStreamOggVorbis = MUSIC[id]
		track.loop = true
		player.stream = track
		player.volume_db = -80.0
		add_child(player)
		_stems[id] = player
		_gains[id] = 0.0
	for id in FX:
		var player := AudioStreamPlayer.new()
		player.stream = FX[id]
		player.max_polyphony = 1 if id in FOREGROUND else 2
		add_child(player)
		_effects[id] = player


func mode(id: String) -> void:
	if _silent_test or id == _state or (id != "off" and not MUSIC.has(id)):
		return
	_state = id
	if id != "off":
		var next: AudioStreamPlayer = _stems[id]
		if not next.playing:
			next.play()


func cue(id: String) -> void:
	if _silent_test or not _effects.has(id):
		return
	var sound: AudioStreamPlayer = _effects[id]
	if id == "walk" or id == "step":
		sound.pitch_scale = _variation.randf_range(0.89, 1.08)
		sound.volume_db = _variation.randf_range(-2.0, 0.0)
	sound.play()


func _process(delta: float) -> void:
	var foreground := false
	for id in FOREGROUND:
		if _effects[id].playing:
			foreground = true
			break
	# Briefly make space for transition cues. Return to full gain more slowly.
	_duck = move_toward(_duck, -4.5 if foreground else 0.0, delta * (58.0 if foreground else 7.5))
	for id in MUSIC:
		var player: AudioStreamPlayer = _stems[id]
		var blend := move_toward(_gains[id], 1.0 if id == _state else 0.0, delta / FADE_SECONDS)
		_gains[id] = blend
		if blend > 0.0:
			player.volume_db = linear_to_db(sin(blend * PI * 0.5)) + _duck
		elif player.playing:
			player.volume_db = -80.0
			player.stop()
