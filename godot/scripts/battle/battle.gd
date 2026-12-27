class_name Battle
extends RefCounted
## Временный автобой из HTML-демки, без картинки. Этим же расчётом оценивается опасность.
## Одно зерно и один состав дают один и тот же бой. Порядок бросков менять нельзя: разойдётся сверка с демкой.

const STEP: float = 0.05         # шаг боя на экране
const RISE_SELF: float = 6.5     # встаёт сам
const RISE_HELP: float = 2.6     # встаёт с помощью
const CRIT_TIME: float = 11.0    # сколько ждёт помощи после второго падения
const SAVE_TIME: float = 3.2
const LONGEST: float = 150.0
const LEAVE_TIME: float = 2.5

static var _data: Dictionary = {}

var units: Array[BattleUnit] = []
var ours: Array[BattleUnit] = []
var foes: Array[BattleUnit] = []
var group: String
var prep: String
var time: float = 0.0
var end: String = ""             # win, retreat, loss
var leaving: float = 0.0         # отряд отходит, секунд осталось
var quiet: bool = false          # прогон для оценки: события не нужны
var events: Array[Array] = []    # [что, кто, с кем, сколько] — для показа

var _dice: Dice


static func data() -> Dictionary:
	if _data.is_empty():
		_data = Region.read_json("res://data/battle/foes.json")
	return _data


func _init(party: Array[Hero], foe_group: String, readiness: String, dice_seed: int, silent: bool = false) -> void:
	group = foe_group
	prep = readiness
	quiet = silent
	_dice = Dice.new(dice_seed)
	# маленький отряд труднее окружить; врагов это не меняет
	var few_atk: float = [1.3, 1.08, 1.0][clampi(party.size(), 1, 3) - 1]
	var few_take: float = [.58, .8, 1.0][clampi(party.size(), 1, 3) - 1]
	for i: int in party.size():
		var h: Hero = party[i]
		var u: BattleUnit = BattleUnit.from_hero(h)
		u.id = "p%d" % i
		u.index = i
		var hurt: float = 1.0 if h.wound.is_empty() else .86
		var mood: float = 1.0 + clampf((h.mood - 60.0) / 40.0, -1.0, 1.0) * .06
		u.tired = 1.0 - clampf((h.fatigue - 30.0) / 70.0, 0.0, 1.0) * .32
		u.hp *= hurt
		u.most = u.hp
		u.atk = u.atk * (u.tired * mood * hurt * (1.12 if prep == "focus" else 1.0)) * few_atk
		u.wait = .4 + i * .25
		u.take = (.85 if prep == "wall" else 1.0) * few_take
		ours.append(u)
	var kinds: Dictionary = data()["foes"]
	var names: Array = data()["groups"][group]
	for i: int in names.size():
		var u: BattleUnit = BattleUnit.from_foe(kinds[names[i]])
		u.id = "e%d" % i
		u.index = i
		u.wait = 1 + i * .3 + (3.0 if prep == "watch" else 0.0)
		foes.append(u)
	units.append_array(ours)
	units.append_array(foes)


func retreat() -> void:
	if leaving <= 0.0:
		leaving = LEAVE_TIME


func _tell(what: String, who: BattleUnit, to: BattleUnit = null, much: int = 0) -> void:
	if not quiet:
		events.append([what, who, to, much])


static func _standing(list: Array[BattleUnit]) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in list:
		if u.st == BattleUnit.UP:
			out.append(u)
	return out


func _drop(u: BattleUnit) -> void:
	u.hp = 0.0
	u.shield = 0.0
	u.dot_t = 0.0
	u.helps = null
	if u.foe:
		u.st = BattleUnit.DEAD
		_tell("die", u)
		return
	u.falls += 1
	if u.falls == 1:
		u.st = BattleUnit.DOWN
		u.rise_in = RISE_SELF
	else:
		u.st = BattleUnit.CRIT
		u.rise_in = CRIT_TIME
		u.save_in = SAVE_TIME
	_tell("fall", u)


func _hurt(a: BattleUnit, d: BattleUnit, v: float, what: String) -> void:
	if d.st != BattleUnit.UP or d.safe_t > 0.0:
		return
	if what != "burn" and d.evade > 0.0 and _dice.roll() < d.evade:
		_tell("miss", a, d)
		return
	var raw: float = v
	var cracked: bool = d.brk_t > 0.0
	v *= (1.0 - maxf(0.0, d.def - (.15 if cracked else 0.0))) * d.take * (1.15 if cracked else 1.0)
	var soaked: float = minf(d.shield, v)
	d.shield -= soaked
	v -= soaked
	d.blocked += raw - v
	v = minf(v, d.hp)
	d.hp -= v
	d.taken += v
	if a != null:
		a.dealt += v
	_tell(what, a, d, int(floorf(v + .5)))
	if d.hp <= 0.5:
		if a != null:
			a.kills += 1
		_drop(d)


func _strike(a: BattleUnit, d: BattleUnit, k: float = 1.0, what: String = "hit") -> void:
	var v: float = a.atk * (.85 + _dice.roll() * .3) * k
	if a.rage > 0.0:
		v *= 1.0 + a.rage * (1.0 - a.hp / a.most)
	if a.smite > 0.0 and d.undead:
		v *= 1.0 + a.smite
	if _dice.roll() < a.crit:
		v *= 1.6
	if not a.foe:
		var aura: float = 0.0
		for x: BattleUnit in ours:
			if x.st == BattleUnit.UP:
				aura = maxf(aura, x.aura)
		v *= 1.0 + aura
	_hurt(a, d, v, what)


func step(dt: float) -> void:
	if end != "":
		return
	time += dt
	for u: BattleUnit in units:
		if u.stun_t > 0.0: u.stun_t -= dt
		if u.slow_t > 0.0: u.slow_t -= dt
		if u.brk_t > 0.0: u.brk_t -= dt
		if u.safe_t > 0.0: u.safe_t -= dt
		if u.guard_wait > 0.0: u.guard_wait -= dt
		if u.dot_t > 0.0 and u.st == BattleUnit.UP:
			u.dot_t -= dt
			u.dot_a += dt
			if u.dot_a >= 1.0:
				u.dot_a = 0.0
				_hurt(u.dot_by, u, u.dot_v, "burn")
	_help(dt)
	for u: BattleUnit in units:
		if u.st != BattleUnit.UP or u.stun_t > 0.0 or u.helps != null:
			continue
		u.wait -= dt * (.65 if u.slow_t > 0.0 else 1.0)
		if u.foe:
			_foe_turn(u)
		else:
			_our_turn(u, dt)
	if _standing(foes).is_empty():
		end = "win"
		return
	if leaving > 0.0:
		leaving -= dt
		if leaving <= 0.0 and not _standing(ours).is_empty():
			end = "retreat"
			return
	if _standing(ours).is_empty() and not ours.any(func(u: BattleUnit) -> bool: return u.st == BattleUnit.DOWN):
		for u: BattleUnit in ours:
			if u.st == BattleUnit.CRIT:
				u.st = BattleUnit.DEAD
				_tell("dead", u)
		end = "loss"
	if time > LONGEST:
		end = "retreat"


## Упавшим помогает свободный товарищ, сначала не бастион, потом лекарь. Без помощи после первого падения встают сами.
func _help(dt: float) -> void:
	for u: BattleUnit in ours:
		if u.st != BattleUnit.DOWN and u.st != BattleUnit.CRIT:
			continue
		var by: BattleUnit = null
		for x: BattleUnit in ours:
			if x.helps == u and x.st == BattleUnit.UP:
				by = x
				break
		if by == null:
			for x: BattleUnit in ours:
				if x.st == BattleUnit.UP and x.helps == null and (by == null or int(x.taunt) < int(by.taunt) or (x.taunt == by.taunt and x.heal > by.heal)):
					by = x
			if by != null:
				by.helps = u
				_tell("help", by, u)
		if u.st == BattleUnit.DOWN:
			u.rise_in -= dt * (RISE_SELF / RISE_HELP if by != null else 1.0)
			if u.rise_in <= 0.0:
				u.st = BattleUnit.UP
				u.hp = u.most * .42
				u.safe_t = 1.2
				u.wait = .6
				if by != null:
					by.helps = null
					by.rescues += 1
				u.helped_by = by.name if by != null else ""
				_tell("rise", u, by)
		elif by != null:
			u.save_in -= dt
			if u.save_in <= 0.0:
				u.st = BattleUnit.SAVED
				by.helps = null
				by.rescues += 1
				u.helped_by = by.name
				_tell("saved", u, by)
		else:
			u.rise_in -= dt
			if u.rise_in <= 0.0:
				u.st = BattleUnit.DEAD
				_tell("dead", u)
	for u: BattleUnit in ours:
		if u.helps != null and u.helps.st != BattleUnit.DOWN and u.helps.st != BattleUnit.CRIT:
			u.helps = null


func _skills(u: BattleUnit) -> void:
	u.skill_wait = 3.6
	if u.heal > 0.0:
		var w: BattleUnit = null
		for x: BattleUnit in ours:
			if x.st == BattleUnit.UP and (w == null or x.hp / x.most < w.hp / w.most):
				w = x
		if w != null and w.hp < w.most * .92:
			var v: float = minf(w.most - w.hp, u.heal * u.tired)
			w.hp += v
			u.healed += v
			_tell("heal", u, w, int(floorf(v + .5)))
	if u.ward > 0.0:
		var w: BattleUnit = null
		for x: BattleUnit in ours:
			if x.st == BattleUnit.UP and (w == null or int(x.taunt) > int(w.taunt) or (x.taunt == w.taunt and x.hp / x.most < w.hp / w.most)):
				w = x
		if w != null:
			w.shield = maxf(w.shield, u.ward * u.tired)
			_tell("ward", u, w)
	if u.seal:
		var w: BattleUnit = null
		for x: BattleUnit in foes:
			if x.st == BattleUnit.UP and (w == null or x.atk > w.atk):
				w = x
		if w != null:
			w.stun_t = 1.7
			_tell("seal", u, w)


func _our_turn(u: BattleUnit, dt: float) -> void:
	u.skill_wait -= dt
	if u.skill_wait <= 0.0:
		_skills(u)
	if u.wait > 0.0:
		return
	u.wait = u.every / maxf(.6, u.tired)
	var es: Array[BattleUnit] = _standing(foes)
	if es.is_empty():
		return
	var d: BattleUnit = null
	if u.hunt:
		for e: BattleUnit in es:
			if e.back:
				d = e
				break
	if d == null and u.assist:
		for x: BattleUnit in ours:
			if x.st == BattleUnit.UP and x != u and not x.back and x.target != null and x.target.st == BattleUnit.UP:
				d = x.target
				break
	elif d == null and u.back:
		for e: BattleUnit in es:
			if d == null or e.hp < d.hp:
				d = e
	if d == null:
		d = es[0]
		for e: BattleUnit in es:
			if not e.back:
				d = e
				break
	u.target = d
	u.hits += 1
	var k: float = 1.0
	if u.hunt and d.back:
		k *= 1.3
	if u.assist and ours.any(func(x: BattleUnit) -> bool: return x.st == BattleUnit.UP and x != u and x.target == d):
		k *= 1.22
	if u.burst > 0.0 and u.hits % 4 == 0:
		k *= u.burst
		_tell("burst", u, d)
	_strike(u, d, k, "shot" if u.back else "hit")
	if d.st == BattleUnit.UP:
		if u.dot > 0.0:
			d.dot_t = 4.0
			d.dot_v = u.dot * u.tired
			d.dot_by = u
		if u.slow > 0.0 and _dice.roll() < u.slow:
			d.slow_t = 2.2
		if u.stun > 0.0 and _dice.roll() < u.stun:
			d.stun_t = 1.1
			_tell("stun", u, d)
		if u.brk > 0.0:
			d.brk_t = 3.0
	if u.cleave > 0.0 or u.chain > 0.0:
		var others: Array[BattleUnit] = []
		for e: BattleUnit in es:
			if e != d and e.st == BattleUnit.UP:
				others.append(e)
		if u.cleave > 0.0 and not others.is_empty():
			_strike(u, others[0], u.cleave)
		if u.chain > 0.0 and not others.is_empty():
			_strike(u, others[_dice.index(others.size())], u.chain, "bolt")


func _foe_turn(u: BattleUnit) -> void:
	if u.wait > 0.0:
		return
	var ps: Array[BattleUnit] = _standing(ours)
	if ps.is_empty():
		return
	# к одному герою одновременно подступают не больше двух врагов ближнего боя
	if not u.back:
		var ahead: int = 0
		for e: BattleUnit in foes:
			if e == u:
				break
			ahead += int(e.st == BattleUnit.UP and not e.back)
		if ahead >= ps.size() * 2:
			u.wait = .4
			return
	u.wait = u.every
	var front: Array[BattleUnit] = []
	var rear: Array[BattleUnit] = []
	var bait: BattleUnit = null
	for p: BattleUnit in ps:
		(rear if p.back else front).append(p)
		if p.taunt and bait == null:
			bait = p
	var d: BattleUnit
	if bait != null and _dice.roll() < (.55 if u.flank else .8):
		d = bait
	elif not rear.is_empty() and (_dice.roll() < .6 if u.flank else (front.is_empty() or _dice.roll() < .15)):
		d = rear[_dice.index(rear.size())]
	else:
		var from: Array[BattleUnit] = ps if front.is_empty() else front
		d = from[_dice.index(from.size())]
	var k: float = 1.0
	if d.back:
		for g: BattleUnit in ps:
			if g.inter and g != d and g.guard_wait <= 0.0 and g.helps == null:
				g.guard_wait = 2.0
				g.inters += 1
				_tell("inter", g, u)
				d = g
				k = .5
				_strike(g, u, .7)
				if u.st != BattleUnit.UP:
					return
				break
	_strike(u, d, k, "shot" if u.back else "hit")
	if u.cleave > 0.0:
		var o: BattleUnit = null
		for p: BattleUnit in ps:
			if p != d and p.st == BattleUnit.UP and (o == null or (o.back and not p.back)):
				o = p
		if o != null:
			_strike(u, o, u.cleave)
	if d.st == BattleUnit.UP and d.counter > 0.0 and _dice.roll() < d.counter:
		_strike(d, u, .7)
	if d.inter and d.st == BattleUnit.UP and ps.size() == 1 and _dice.roll() < .2:
		_strike(d, u, .5)
