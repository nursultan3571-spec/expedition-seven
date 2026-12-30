class_name BattleReport
extends RefCounted
## Что бой изменил в отряде и короткий отчёт по фактам расчёта.

var title: String
var text: String
var lines: Array[String] = []
var table: Array[Array] = []     # имя, урон, получено, отражено, лечение
var won: bool = false


## Переносит итог боя на отряд: усталость, ранения, погибшие. where — где это было, about — как называлась встреча.
static func settle(battle: Battle, party: Party, dice: Dice, where: String, about: String) -> BattleReport:
	var r: BattleReport = BattleReport.new()
	var size: int = party.heroes.size()
	r.won = battle.end == "win"
	for u: BattleUnit in battle.ours:
		var h: Hero = u.hero
		h.tire(7 + u.falls * 5)
		if u.falls > 0 and u.st != BattleUnit.DEAD and h.wound.is_empty() and dice.roll() < (.7 if u.falls > 1 else .35):
			var need: int = 2 if dice.roll() < .15 else 1
			h.wound = {"name": "тяжёлое" if need > 1 else "обычное", "need": need, "nights": 3}
	party.prep = ""
	var fallen: Array = battle.ours.filter(func(u: BattleUnit) -> bool: return u.st == BattleUnit.DEAD)
	for u: BattleUnit in fallen:
		party.bury(u.hero, where)
		party.log.write("%s %s" % [u.name, u.hero.form("погиб", "погибла")], about + ".")
	if not fallen.is_empty():
		party.cheer(-18.0)
	r._explain(battle, size)
	r.title = {"win": "Победа", "retreat": "Отход", "loss": "Выжившие отошли"}[battle.end]
	var beaten: int = battle.foes.filter(func(u: BattleUnit) -> bool: return u.st == BattleUnit.DEAD).size()
	r.text = "Бой длился %s. Врагов побеждено: %d из %d." % [Words.count(int(floorf(battle.time + .5)), "секунду", "секунды", "секунд"), beaten, battle.foes.size()]
	return r


func _explain(battle: Battle, size: int) -> void:
	var tired: PackedStringArray = []
	for u: BattleUnit in battle.ours:
		if u.tired < .985:
			tired.append("%s −%d%%" % [u.name, int(floorf((1.0 - u.tired) * 100.0 + .5))])
	if not tired.is_empty():
		lines.append("Усталость ослабила удары. " + ", ".join(tired))
	if battle.prep != "":
		lines.append("Подготовка сработала. " + str(Battle.data()["preps"][battle.prep]["text"]))
	if size == 1:
		lines.append("Одиночку труднее окружить. Удар +30%, полученный урон −42%")
	elif size == 2:
		lines.append("Двоих труднее окружить. Удар +8%, полученный урон −20%")
	for u: BattleUnit in battle.ours:
		var h: Hero = u.hero
		if u.inters > 0:
			lines.append("%s не подпускает врагов к тылу: %s" % [u.name, Words.count(u.inters, "раз", "раза", "раз")])
		if u.falls > 0:
			lines.append("%s %s %s%s" % [u.name, h.form("упал", "упала"), "дважды" if u.falls > 1 else "один раз", _fate(u, battle)])
		if u.falls > 0 and u.st != BattleUnit.DEAD and not h.wound.is_empty():
			lines.append("%s получает %s ранение" % [u.name, h.wound["name"]])
		table.append([u.name, _round(u.dealt), _round(u.taken), _round(u.blocked), _round(u.healed)])


func _fate(u: BattleUnit, battle: Battle) -> String:
	var h: Hero = u.hero
	var by: Hero = null
	for q: BattleUnit in battle.ours:
		if u.helped_by != "" and q.name == u.helped_by:
			by = q.hero
	match u.st:
		BattleUnit.DEAD: return ", помощь не успела"
		BattleUnit.SAVED: return ", %s %s %s" % [by.name, by.form("спас", "спасла"), h.form("его", "её")]
		BattleUnit.CRIT, BattleUnit.DOWN: return ", победа спасла " + h.form("его", "её")
	if by != null:
		return ", %s %s %s подняться" % [by.name, by.form("помог", "помогла"), h.form("ему", "ей")]
	return ", " + h.form("встал сам", "встала сама")


static func _round(v: float) -> int:
	return int(floorf(v + .5))
