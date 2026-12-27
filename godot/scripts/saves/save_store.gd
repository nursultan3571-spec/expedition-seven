class_name SaveStore
extends RefCounted
## Записи на диске, в браузере — в хранилище страницы. Если хранилища нет, всё живёт в памяти до закрытия.
## Что внутри записи, хранилище не знает.

var lasting: bool = true         # переживёт ли запись закрытие игры

var _folder: String
var _memory: Dictionary[String, String] = {}


func _init(folder: String = "user://journey") -> void:
	_folder = folder
	lasting = OS.is_userfs_persistent() and DirAccess.make_dir_recursive_absolute(folder) == OK


func put(slot: String, what: Dictionary) -> void:
	# полная точность: после загрузки поход продолжается ровно с того же места
	_memory[slot] = JSON.stringify(what, "", false, true)
	if not lasting:
		return
	var f: FileAccess = FileAccess.open(_file(slot), FileAccess.WRITE)
	if f == null:
		lasting = false
		return
	f.store_string(_memory[slot])


## Пустой словарь, если записи нет или она испорчена.
func take(slot: String) -> Dictionary:
	if not _memory.has(slot) and lasting and FileAccess.file_exists(_file(slot)):
		_memory[slot] = FileAccess.get_file_as_string(_file(slot))
	var reader: JSON = JSON.new()
	if not _memory.has(slot) or reader.parse(_memory[slot]) != OK or not reader.data is Dictionary:
		return {}
	return reader.data


func _file(slot: String) -> String:
	return "%s/%s.json" % [_folder, slot]
