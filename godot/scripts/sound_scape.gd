class_name SoundScape
extends Node
## Спокойная музыка в дороге, ветер и тема раскрытия. На время темы музыка стихает.

var _music: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _theme: AudioStreamPlayer
var _on: bool = true
var _ducked: bool = false
var _theme_done: bool = false
var _theme_out: bool = false
var _m: float = 0.0
var _w: float = 0.0


func _ready() -> void:
	_music = _player("road", true)
	_wind = _player("wind", true)
	_theme = _player("reveal", false)


func _player(file: String, loop: bool) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load("res://audio/%s.ogg" % file)
	s.loop = loop
	p.stream = s
	p.volume_db = -80.0
	add_child(p)
	return p


func duck(on: bool) -> void:
	_ducked = on
	if not on:
		_theme_done = false


func toggle() -> void:
	_on = not _on


func play_theme() -> void:
	if not _theme_done:
		_theme_done = true
		_theme_out = false
		_theme.volume_db = linear_to_db(0.8 if _on else 0.0001)
		_theme.play()


func stop_theme() -> void:
	_theme_out = true
	_theme_done = true


## near — близость особого места, 0..1: ветер крепнет заранее, это первый намёк.
func present(gaze: bool, near: float, walking: bool) -> void:
	var dt: float = minf(get_process_delta_time(), 0.1)
	if walking and not _music.playing:
		_music.play()
		_wind.play()
	var k: float = 1.0 if _on else 0.0
	_m = move_toward(_m, (0.0 if _ducked else 0.55) * k, dt * 0.45)
	_w = move_toward(_w, (0.42 if gaze else 0.16 + 0.30 * near) * k, dt * 0.25)
	_music.volume_db = linear_to_db(maxf(_m, 0.0001))
	_wind.volume_db = linear_to_db(maxf(_w, 0.0001))
	if _theme.playing and (_theme_out or not _on):
		_theme.volume_db -= dt * 40.0
		if _theme.volume_db < -60.0:
			_theme.stop()
