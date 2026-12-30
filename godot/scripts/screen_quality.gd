class_name ScreenQuality
extends RefCounted
## Плотность экрана и чёткость. Если кадров мало, в браузере снижаем чёткость, а не плавность.

var quality: float = 1.0         # доля чёткости, только в браузере

var _view: Viewport
var _slow: float = 0.0
var _page_width: float = 0.0


func attach(view: Viewport) -> void:
	_view = view
	if OS.has_feature("web"):
		view.size_changed.connect(_measure_page)
		_measure_page()


func _measure_page() -> void:
	_page_width = float(JavaScriptBridge.eval("window.innerWidth"))


## На телефоне и HiDPI всё крупнее. В браузере считаем по ширине страницы, чтобы кнопки не менялись вместе с чёткостью.
func density() -> float:
	if _page_width > 0.0:
		return clampf(_view.get_visible_rect().size.x / _page_width, 0.3, 4.0)
	return clampf(DisplayServer.screen_get_scale(), 0.5, 3.0)


## clock — секунды с запуска: первые кадры всегда медленные и не считаются.
func watch(dt: float, clock: float) -> void:
	_slow = maxf(0.0, _slow + (dt if dt > 1.0 / 32.0 else -dt * 2.0))
	if _slow > 2.0 and clock > 4.0:
		_slow = 0.0
		if OS.has_feature("web") and quality > 0.5:
			quality = maxf(0.5, quality * 0.8)
			JavaScriptBridge.eval("window.e7Quality=%f" % quality)
