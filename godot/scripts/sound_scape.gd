class_name SoundScape
extends Node
## Спокойная музыка в дороге, ветер и тема раскрытия. На время темы музыка стихает.
## В походе ещё костёр, далёкий барабан боя и короткие звуки: play("hit").

const QUIET: Dictionary = {"click": 0.5, "shot": 0.6, "hit": 0.7}      # громкость звуков, остальные в полный голос

var around: String = ""          # "" — дорога, "camp" — костёр, "battle" — бой

var _music: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _theme: AudioStreamPlayer
var _fire: AudioStreamPlayer
var _drums: AudioStreamPlayer
var _short: Array[AudioStreamPlayer] = []
var _next: int = 0
var _on: bool = true
var _ducked: bool = false
var _theme_done: bool = false
var _theme_out: bool = false
var _m: float = 0.0
var _w: float = 0.0
var _f: float = 0.0
var _d: float = 0.0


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


## Общая громкость, 0..1.
static func set_volume(v: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(0, v <= 0.001)


func play(what: String) -> void:
	if not _on:
		return
	if _short.size() < 5:
		_short.append(AudioStreamPlayer.new())
		add_child(_short.back())
	var p: AudioStreamPlayer = _short[_next % _short.size()]
	_next += 1
	p.stream = load("res://audio/%s.ogg" % what)
	p.volume_db = linear_to_db(float(QUIET.get(what, 1.0)))
	p.pitch_scale = randf_range(0.92, 1.08) if what != "good" else 1.0
	p.play()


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
	_m = move_toward(_m, (0.0 if _ducked else (0.22 if around == "battle" else (0.38 if around == "camp" else 0.55))) * k, dt * 0.45)
	_w = move_toward(_w, (0.42 if gaze else 0.16 + 0.30 * near) * k, dt * 0.25)
	_music.volume_db = linear_to_db(maxf(_m, 0.0001))
	_wind.volume_db = linear_to_db(maxf(_w, 0.0001))
	_fire = _loop(_fire, "fire", around == "camp")
	_f = move_toward(_f, 0.7 * k if around == "camp" else 0.0, dt * 0.6)
	_drums = _loop(_drums, "drums", around == "battle")
	_d = move_toward(_d, 0.55 * k if around == "battle" else 0.0, dt * 0.8)
	for q: Array in [[_fire, _f], [_drums, _d]]:
		if q[0] != null:
			(q[0] as AudioStreamPlayer).volume_db = linear_to_db(maxf(q[1], 0.0001))
			if float(q[1]) <= 0.0 and (q[0] as AudioStreamPlayer).playing:
				(q[0] as AudioStreamPlayer).stop()
	if _theme.playing and (_theme_out or not _on):
		_theme.volume_db -= dt * 40.0
		if _theme.volume_db < -60.0:
			_theme.stop()


func _loop(p: AudioStreamPlayer, file: String, on: bool) -> AudioStreamPlayer:
	if on and p == null:
		p = _player(file, true)
	if on and not p.playing:
		p.play()
	return p
