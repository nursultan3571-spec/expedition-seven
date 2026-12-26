class_name Daylight
extends RefCounted
## Свет по часам: общий цвет, дымка, длина и сторона тени.

const KEYS: Array[Array] = [
	[0.0, Vector3(.34, .42, .74), Vector3(.28, .33, .52)],
	[4.5, Vector3(.40, .48, .78), Vector3(.42, .46, .62)], [6.5, Vector3(.98, .80, .74), Vector3(.96, .78, .70)],
	[9.0, Vector3(1.04, .99, .90), Vector3(.86, .88, .86)], [14.0, Vector3(1.05, 1.03, .97), Vector3(.80, .87, .90)],
	[17.0, Vector3(1.08, .93, .74), Vector3(.96, .84, .66)], [19.2, Vector3(1.02, .66, .50), Vector3(.97, .66, .48)],
	[21.0, Vector3(.46, .48, .78), Vector3(.42, .42, .62)], [24.0, Vector3(.34, .42, .74), Vector3(.28, .33, .52)]]

var tint: Vector3
var haze: Vector3
var night: float
var shadow: Vector2
var mist: float
var sun: Vector2


## Час от 0 до 24. Полночь без скачка: значения в 0 и в 24 совпадают.
func set_hour(hour: float) -> void:
	var i: int = 1
	while i < KEYS.size() - 1 and float(KEYS[i][0]) < hour:
		i += 1
	var a: Array = KEYS[i - 1]
	var b: Array = KEYS[i]
	var t: float = smoothstep(float(a[0]), float(b[0]), hour)
	tint = (a[1] as Vector3).lerp(b[1], t)
	haze = (a[2] as Vector3).lerp(b[2], t)
	var u: float = clampf((hour - 6.0) / 14.0, 0.0, 1.0)
	var up: float = sin(u * PI)
	night = clampf(smoothstep(18.6, 21.0, hour) + 1.0 - smoothstep(5.0, 6.6, hour), 0.0, 1.0)
	shadow = Vector2(lerpf(1.25, 0.42, up), -lerpf(0.24, 0.30, up))
	mist = lerpf(1.0, 0.28, smoothstep(6.5, 11.0, hour)) + 0.5 * smoothstep(17.5, 20.5, hour) - 0.22 * (1.0 - smoothstep(0.0, 3.0, hour))
	sun = Vector2(0.60 + 0.1 * (u - 0.5), 0.50 - 0.26 * up)
	RenderingServer.global_shader_parameter_set("g_tint", tint)
	RenderingServer.global_shader_parameter_set("g_haze", haze)
	RenderingServer.global_shader_parameter_set("g_night", night)
	RenderingServer.global_shader_parameter_set("g_sun", shadow)
