class_name BattleUnit
extends RefCounted
## Боец в столкновении. Для героев числа выводятся из подкласса и билда, для врагов берутся из foes.json.

enum { UP, DOWN, CRIT, SAVED, DEAD }     # стоит, упал, упал второй раз, спасён до конца боя, погиб

var id: String = ""
var foe: bool = false
var index: int = 0
var hero: Hero
var name: String = ""
var art: String = ""             # рисунок врага
# свойства
var hp: float = 100.0
var most: float = 100.0
var atk: float = 14.0
var every: float = 1.4           # секунд между ударами
var def: float = 0.1
var back: bool = false           # бьёт издали из заднего ряда
var flank: bool = false          # чаще идёт к тылу
var undead: bool = false
var taunt: bool = false
var inter: bool = false          # перехват
var hunt: bool = false           # охота на тыл
var assist: bool = false         # помощь фронту
var cleave: float = 0.0
var counter: float = 0.0
var stun: float = 0.0
var crit: float = 0.08
var evade: float = 0.0
var dot: float = 0.0
var slow: float = 0.0
var chain: float = 0.0
var brk: float = 0.0
var heal: float = 0.0
var ward: float = 0.0
var seal: bool = false
var aura: float = 0.0
var smite: float = 0.0
var burst: float = 0.0
var rage: float = 0.0
var take: float = 1.0            # множитель получаемого урона
var tired: float = 1.0           # множитель усталости, 1 — бодр
# ход боя
var st: int = UP
var falls: int = 0
var shield: float = 0.0
var wait: float = 0.0            # до следующего удара
var skill_wait: float = 2.5
var guard_wait: float = 0.0      # до следующего перехвата
var hits: int = 0
var stun_t: float = 0.0
var slow_t: float = 0.0
var brk_t: float = 0.0
var dot_t: float = 0.0
var dot_v: float = 0.0
var dot_a: float = 0.0
var dot_by: BattleUnit
var safe_t: float = 0.0          # только что встал
var rise_in: float = 0.0
var save_in: float = 0.0
var helps: BattleUnit            # кому помогает
var target: BattleUnit
var helped_by: String = ""
# итоги для отчёта
var dealt: float = 0.0
var taken: float = 0.0
var blocked: float = 0.0
var healed: float = 0.0
var kills: int = 0
var inters: int = 0
var rescues: int = 0


static func from_foe(f: Dictionary) -> BattleUnit:
	var u: BattleUnit = BattleUnit.new()
	u.foe = true
	u.name = f["name"]
	u.art = f["art"]
	u.hp = f["hp"]
	u.most = f["hp"]
	u.atk = f["atk"]
	u.every = f["iv"]
	u.def = f["def"]
	u.back = f.has("back")
	u.flank = f.has("flank")
	u.undead = f.has("undead")
	u.cleave = f.get("cleave", 0.0)
	u.crit = 0.06
	return u


static func from_hero(h: Hero) -> BattleUnit:
	var u: BattleUnit = BattleUnit.new()
	u.hero = h
	u.name = h.name
	var b: Dictionary = h.build
	var way: String = b.get("way", "")
	var role: String = h.role()
	match h.kind:
		"guard":
			u._base(155, 13, 1.45, .34)
			match b["wp"]:
				"Меч и щит": u.atk += 3
				"Копьё и щит": u.counter = .28
				"Молот и щит": u.stun = .18
		"bers":
			u._base(135, 22, 1.45, .12)
			if way == "Неистовый":
				u.rage = .5
			else:
				u.def += .1
				u.crit = .16
			if b["wp"] == "Двуручный меч":
				u.cleave = .35
			else:
				u.atk += 3
		"wind":
			u._base(118, 18, 1.15, .16)
			u.evade = .08
		"blade":
			u._base(122, 17, 1.15, .2)
			if way == "Контратака":
				u.counter = .32
			else:
				u.atk *= 1.18
		"quiet":
			u._base(96, 14, .8, .08)
			u.evade = .26
			u.crit = .22
		"archer":
			u._base(98, 29, 1.75, .05, true)
			u.crit = .18
		"scout":
			u._base(100, 16, 1.05, .08, true)
			u.slow = .3
			u.evade = .08
		"spell":
			u._base(116, 16, 1.25, .18)
			u.burst = 2.4
		"pala":
			if role == "Бастион":
				u._base(150, 14, 1.6, .3)
			else:
				u._base(132, 21, 1.6, .2)
			match way:
				"Щит богини": u.ward = 14
				"Вестник":
					u.aura = .1
					u.heal = 7
				"Каратель":
					u.smite = .45
					u.crit = .18
		"priest":
			u._base(96, 11, 1.5, .1, true)
			u._branch(way, 1.0)
			u._branch(b["way2"], .5)
		"red":
			u._base(104, 21, 1.6, .12, true)
			match way:
				"Поджигатель": u.dot = 5
				"Громовержец": u.chain = .5
				"Сокрушитель": u.brk = .2
			if role == "Поддержка":
				u.stun = .3
				u.brk = .28
				u.atk = 17
		"frost":
			u._base(106, 20, 1.6, .14, true)
			if role == "Урон":
				u.slow = .5
				u.atk = 24
			else:
				u.atk = 16
				if way == "Хранитель":
					u.ward = 15
				else:
					u.seal = true
		"druid":
			u._base(112, 14, 1.4, .12, true)
			u.heal = 11
			u.slow = .2
	u.taunt = role == "Бастион"
	u.inter = role == "Перехват"
	u.hunt = role == "Охотник"
	u.assist = role == "Помощь фронту"
	u.most = u.hp
	return u


func _base(health: float, attack: float, interval: float, armor: float, from_afar: bool = false) -> void:
	hp = health
	atk = attack
	every = interval
	def = armor
	back = from_afar


func _branch(way: String, k: float) -> void:
	match way:
		"Целитель": heal += 17 * k
		"Благословитель":
			aura += .16 * k
			ward += 7 * k
		"Изгоняющий":
			atk += 12 * k
			smite += .35 * k
