extends Node
## Local profile, settings, progression, achievements and daily challenges (user://save.json).

signal achievement_unlocked(title: String)

const PATH := "user://save.json"
const GAMES := ["checkpoint", "zombie", "border", "quarantine"]

const ACHIEVEMENTS := {
	"first": ["First Shift", "Complete any shift."],
	"ten": ["Sharp Eye", "Make 10 correct decisions."],
	"hundred": ["Veteran Inspector", "Make 100 correct decisions."],
	"perfect": ["Flawless", "Finish a shift without a single mistake."],
	"catch": ["Nothing Gets Past", "Stop 25 people or vehicles that should not pass."],
	"cp3": ["Booth Regular", "Reach day 4 at the checkpoint."],
	"zm3": ["Keeper of the Gate", "Reach day 4 of the outbreak."],
	"br3": ["Line Sergeant", "Reach day 4 on border patrol."],
	"qr3": ["Chief Medical Officer", "Reach day 4 in quarantine."],
	"tour": ["Full Rotation", "Complete a shift in all four assignments."],
	"lvl5": ["Promoted", "Reach profile level 5."],
	"rich": ["Well Paid", "Hold 1000 credits."],
	"shop": ["Equipped", "Buy an equipment upgrade."],
	"daily": ["Dependable", "Complete a daily challenge."],
}

const UPGRADES := {
	"uv": ["Forensic UV Lamp", 300, "Checkpoint and Border: the lamp states plainly whether a security seal reacts."],
	"thermo": ["Precision Thermometer", 250, "Zombie and Quarantine: readings show whether they are outside the normal range."],
	"lab": ["Extra Lab Kits", 400, "Zombie and Quarantine: +2 rapid tests each shift."],
	"beds": ["Extra Isolation Bed", 500, "Zombie and Quarantine: +1 quarantine capacity."],
	"k9": ["Trained K9 Partner", 350, "Border: +2 sniffer dog checks each shift."],
	"union": ["Union Representative", 600, "The first mistake of each shift carries no score penalty."],
}

var data := {}

func _ready() -> void:
	load_data()

func _defaults() -> Dictionary:
	var games := {}
	for g in GAMES:
		games[g] = {"day": 1, "best": 0, "shifts": 0, "correct": 0, "total": 0, "resume": {}, "tutorial": false}
	return {"name": "Officer", "xp": 0, "credits": 0, "correct": 0, "total": 0, "played": 0, "caught": 0,
		"achievements": {}, "upgrades": {}, "games": games, "daily": {"date": "", "progress": [0, 0, 0], "claimed": [false, false, false]},
		"settings": {"music": 0.6, "sfx": 0.9, "master": 0.9, "mute": false, "shadows": true, "scale": 1.0}}

func _merge(base: Dictionary, from: Dictionary) -> void:
	for k in from:
		if base.has(k) and base[k] is Dictionary and from[k] is Dictionary and not k in ["achievements", "upgrades", "resume"]:
			_merge(base[k], from[k])
		elif not base.has(k) or typeof(base[k]) == typeof(from[k]) or (base[k] is int and from[k] is float):
			base[k] = int(from[k]) if base.get(k) is int else from[k]

func load_data() -> void:
	data = _defaults()
	for p in [PATH, PATH + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
		if parsed is Dictionary:
			_merge(data, parsed)
			break
	_refresh_daily()

func save() -> void:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()
	if FileAccess.file_exists(PATH):
		DirAccess.copy_absolute(PATH, PATH + ".bak")
	DirAccess.rename_absolute(PATH + ".tmp", PATH)

func reset() -> void:
	var settings: Dictionary = data.settings
	data = _defaults()
	data.settings = settings
	_refresh_daily()
	save()

func level() -> int:
	return 1 + int(sqrt(float(data.xp) / 250.0))

func level_progress() -> float:
	var l := level()
	var lo := 250.0 * (l - 1) * (l - 1)
	var hi := 250.0 * l * l
	return (float(data.xp) - lo) / (hi - lo)

func has(upgrade: String) -> bool:
	return data.upgrades.has(upgrade)

func buy(id: String) -> bool:
	var price: int = UPGRADES[id][1]
	if has(id) or data.credits < price:
		return false
	data.credits -= price
	data.upgrades[id] = true
	unlock("shop")
	save()
	return true

func unlock(id: String) -> void:
	if data.achievements.has(id):
		return
	data.achievements[id] = Time.get_date_string_from_system()
	data.xp += 50
	achievement_unlocked.emit(ACHIEVEMENTS[id][0])

# ---- daily challenges

func daily_challenges() -> Array:
	_refresh_daily()
	var r := RandomNumberGenerator.new()
	r.seed = hash(data.daily.date)
	var game: String = GAMES[r.randi() % 4]
	var n := r.randi_range(8, 14)
	var pts := r.randi_range(6, 10) * 100
	return [
		{"text": "Make %d correct decisions today" % n, "goal": n, "reward": 120},
		{"text": "Complete a shift: %s" % {"checkpoint": "Checkpoint Officer", "zombie": "Gate Officer", "border": "Border Patrol", "quarantine": "Quarantine Officer"}[game], "goal": 1, "reward": 150, "game": game},
		{"text": "Earn %d points today" % pts, "goal": pts, "reward": 100},
	]

func _refresh_daily() -> void:
	var today := Time.get_date_string_from_system()
	if data.daily.date != today:
		data.daily = {"date": today, "progress": [0, 0, 0], "claimed": [false, false, false]}

func _daily_add(i: int, amount: int) -> void:
	var c: Dictionary = daily_challenges()[i]
	data.daily.progress[i] = int(data.daily.progress[i]) + amount
	if data.daily.progress[i] >= c.goal and not data.daily.claimed[i]:
		data.daily.claimed[i] = true
		data.credits += c.reward
		data.xp += c.reward
		unlock("daily")
		achievement_unlocked.emit("Daily challenge: +%d credits" % c.reward)

# ---- recording play

func record_decision(game: String, correct: bool, points: int, stopped: bool) -> void:
	var g: Dictionary = data.games[game]
	g.total += 1
	data.total += 1
	if correct:
		g.correct += 1
		data.correct += 1
		data.xp += 20
		data.credits += 10
		_daily_add(0, 1)
		if stopped:
			data.caught += 1
	if points > 0:
		_daily_add(2, points)
	if data.correct >= 10: unlock("ten")
	if data.correct >= 100: unlock("hundred")
	if data.caught >= 25: unlock("catch")
	_check_totals()

func record_shift(game: String, score: int, mistakes: int, passed: bool) -> void:
	var g: Dictionary = data.games[game]
	g.shifts += 1
	data.played += 1
	g.best = maxi(g.best, score)
	g.resume = {}
	data.xp += maxi(0, score / 10)
	data.credits += maxi(0, score / 20)
	if passed:
		g.day += 1
		data.xp += 100
	unlock("first")
	if mistakes == 0: unlock("perfect")
	if daily_challenges()[1].game == game:
		_daily_add(1, 1)
	var ids := {"checkpoint": "cp3", "zombie": "zm3", "border": "br3", "quarantine": "qr3"}
	if g.day >= 4: unlock(ids[game])
	if GAMES.all(func(n): return data.games[n].shifts > 0): unlock("tour")
	_check_totals()
	save()

func _check_totals() -> void:
	if level() >= 5: unlock("lvl5")
	if data.credits >= 1000: unlock("rich")
