class_name Words
extends RefCounted
## Числа и время по-русски.


static func plural(n: int, one: String, few: String, many: String) -> String:
	var a: int = absi(n) % 100
	var b: int = a % 10
	if a > 10 and a < 20:
		return many
	return one if b == 1 else (few if b > 1 and b < 5 else many)


static func count(n: int, one: String, few: String, many: String) -> String:
	return "%d %s" % [n, plural(n, one, few, many)]


static func coins(n: int) -> String:
	return count(n, "монета", "монеты", "монет")


static func portions(n: int) -> String:
	return count(n, "порция", "порции", "порций")


## Коротко: «30 мин», «1,5 ч».
static func hours(h: float) -> String:
	if h < 1.0:
		return "%d мин" % int(floorf(h * 60.0 + 0.5))
	return "%s ч" % ("%.1f" % h).trim_suffix(".0").replace(".", ",")


static func day(hour: float) -> int:
	return int(hour / 24.0) + 1


static func clock(hour: float) -> String:
	var h: float = fposmod(hour, 24.0)
	return "%02d:%02d" % [int(h), int(fposmod(h, 1.0) * 60.0)]


static func capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)
