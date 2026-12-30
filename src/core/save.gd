extends Node
## Local profile, settings, progression, achievements and daily challenges (user://save.json).

signal achievement_unlocked(title: String)

const PATH := "user://save.json"
const GAMES := ["checkpoint", "zombie", "border", "quarantine", "prison", "evac", "night", "supply"]
const DAY4 := {"checkpoint": "cp3", "zombie": "zm3", "border": "br3", "quarantine": "qr3", "prison": "pr3", "evac": "ev3", "night": "nw3", "supply": "su3"}
# one-way checks for the developer switch; the codes themselves are not stored anywhere
const DEV_ON := "8849218b02120303f0686a98e6c7d0b68d40afc1766921f49cb9a682815bab1f"
const DEV_OFF := "706342ad7c2428380b19c7e7ead579403d3ddc0bbcf1352608e62b3d7e0b52ff"

const ACHIEVEMENTS := {
	"first": ["First Shift", "Complete any shift."],
	"ten": ["Sharp Eye", "Make 10 correct decisions."],
	"hundred": ["Veteran Inspector", "Make 100 correct decisions."],
	"perfect": ["Flawless", "Finish a shift without a single mistake."],
	"catch": ["Nothing Gets Past", "Stop 25 people or vehicles that should not pass."],
	"cp3": ["Booth Regular", "Reach day 4 at the checkpoint."],
	"zm3": ["Keeper of the Gate", "Reach day 4 of the outbreak."],
	"br3": ["Line Holder", "Reach day 4 on border patrol."],
	"qr3": ["Head Medic", "Reach day 4 in quarantine."],
	"tour": ["Full Rotation", "Complete a shift in four different assignments."],
	"pr3": ["Block Keeper", "Reach day 4 at the prison gate."],
	"ev3": ["Convoy Leader", "Reach day 4 of the evacuation."],
	"nw3": ["Night Owl", "Reach day 4 on night watch."],
	"su3": ["Quartermaster", "Reach day 4 as supply inspector."],
	"all8": ["The Whole Collection", "Complete a shift in all eight assignments."],
	"expert": ["Elite", "Pass a shift on Expert."],
	"challenge": ["Challenger", "Win 4 different challenges."],
	"endless": ["Marathon", "Handle 20 cases in one endless run."],
	"streak": ["On a Roll", "15 correct decisions in a row."],
	"lvl5": ["Promoted", "Reach profile level 5."],
	"rich": ["Well Paid", "Hold 1000 credits."],
	"shop": ["Equipped", "Buy an equipment upgrade."],
	"daily": ["Dependable", "Complete a daily challenge."],
	"senior": ["Sergeant's Stripes", "Reach the rank of Sergeant."],
	"collector": ["Collector", "Own 10 items from the shop."],
	"traveller": ["World Tour", "Unlock a location outside the Philippines."],
}

const UPGRADES := {
	"uv": ["Forensic UV Lamp", 300, "Checkpoint and Border: the lamp states plainly whether a security seal reacts."],
	"thermo": ["Precision Thermometer", 250, "Zombie and Quarantine: readings show whether they are outside the normal range."],
	"lab": ["Extra Lab Kits", 400, "Zombie, Quarantine and Supply: +2 lab tests each shift."],
	"beds": ["Extra Isolation Bed", 500, "Zombie and Quarantine: +1 quarantine capacity."],
	"k9": ["Trained K9 Partner", 350, "Border: +2 sniffer dog checks each shift."],
	"bodyscan": ["Body Scanner", 350, "Prison: the metal detector also shows what is being carried."],
	"bus": ["Larger Buses", 450, "Evacuation: +2 seats on every vehicle."],
	"battery": ["Backup Battery", 400, "Night Watch: power drains more slowly."],
	"union": ["Union Representative", 600, "The first mistake of each shift carries no score penalty."],
	"coffee": ["Coffee Thermos", 350, "The speed bonus lasts 15 seconds longer in every assignment."],
	"loupe": ["Jeweller's Loupe", 350, "Prison and Supply: the UV lamp states plainly whether the seal is genuine."],
	"stopwatch": ["Extra Time Permit", 450, "+20 seconds per case on timed difficulties (Career and Endless)."],
	"coldroom": ["Cold Storage Room", 500, "Supply: every shift opens with +10 food, medicine and parts."],
	"guardradio": ["Guard Handheld Radio", 500, "Night Watch: the patrol guard is free again twice as fast."],
	"spare_bus": ["Reserve Bus", 700, "Evacuation: one extra vehicle each Career or Endless run."],
	"manual": ["Training Manual", 900, "+15% experience, so you are promoted sooner."],
	"allowance": ["Hazard Pay", 1200, "+15% credits from every shift."],
	"trust": ["Chain of Trust", 1500, "One extra mistake allowed (Career and Endless)."],
}

## Used up one at a time. id: [name, price, quantity received, description]
const SUPPLIES := {
	"hint": ["Call HQ", 120, 1, "HQ tells you the right decision for one case."],
	"hint5": ["Call HQ — 5 pack", 500, 5, "Five calls to HQ at a better price."],
	"pardon": ["Commendation Slip", 400, 1, "Automatically cancels the mistake that would end your shift."],
	"pardon3": ["Commendation Slips — 3 pack", 1000, 3, "Three slips at a better price."],
}

var data := {}

func _ready() -> void:
	load_data()

func _defaults() -> Dictionary:
	var games := {}
	for g in GAMES:
		games[g] = {"day": 1, "best": 0, "shifts": 0, "correct": 0, "total": 0, "resume": {}, "tutorial": false, "xp": 0, "endless_best": 0, "endless_cases": 0, "won": false}
	return {"name": "Officer", "xp": 0, "credits": 0, "correct": 0, "total": 0, "played": 0, "caught": 0,
		"achievements": {}, "upgrades": {}, "games": games, "daily": {"date": "", "progress": [0, 0, 0], "claimed": [false, false, false]},
		"history": [], "streak": 0, "best_streak": 0, "perfect": 0, "daily_wins": 0, "daily_won": "", "expert_pass": false, "hard_pass": false,
		"cosmetics": {}, "equipped": {"uniform": "", "team": "", "sky": ""}, "dev": "",
		"items": {"hint": 0, "pardon": 0}, "places": {}, "where": {}, "desk": {}, "rank_paid": 0, "ladder": 2, "game_rank_paid": {},
		"settings": {"music": 0.6, "sfx": 0.9, "master": 0.9, "mute": false, "shadows": true, "graphics": "balanced", "difficulty": "normal", "voices": true, "voice_roles": {}, "coach": true}, "guide": 2}

func _merge(base: Dictionary, from: Dictionary) -> void:
	for k in from:
		if base.has(k) and base[k] is Dictionary and from[k] is Dictionary and not k in ["achievements", "upgrades", "resume", "cosmetics", "places", "where", "desk", "game_rank_paid", "voice_roles"]:
			_merge(base[k], from[k])
		elif not base.has(k) or typeof(base[k]) == typeof(from[k]) or (base[k] is int and from[k] is float):
			base[k] = int(from[k]) if base.get(k) is int else from[k]

func load_data() -> void:
	data = _defaults()
	var loaded := {}
	for p in [PATH, PATH + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
		if parsed is Dictionary:
			loaded = parsed
			_merge(data, parsed)
			break
	_refresh_daily()
	# saves from before ranks existed, or from the shorter ladder, start at their current rank, without back pay
	if not loaded.has("rank_paid") or not loaded.has("ladder"):
		data.rank_paid = Ranks.index_of(data.xp)
	# saves made before the How to Play guides see each guide once
	if not loaded.is_empty() and not loaded.has("guide"):
		for g in GAMES:
			data.games[g].tutorial = false
	for g in GAMES:
		if not data.game_rank_paid.has(g):
			data.game_rank_paid[g] = Ranks.game_index(data.games[g].xp)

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
	var dev: String = data.dev
	data = _defaults()
	data.settings = settings
	data.dev = dev
	for g in GAMES:
		data.game_rank_paid[g] = 0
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
	if has(id) or not _pay(price):
		return false
	data.upgrades[id] = true
	unlock("shop")
	_check_collector()
	save()
	return true

func item_count(id: String) -> int:
	return int(data["items"].get(id, 0))

func has_item(id: String) -> bool:
	return unlimited() or item_count(id) > 0

func buy_supply(id: String) -> bool:
	var s: Array = SUPPLIES[id]
	if not _pay(s[1]):
		return false
	var key: String = id.rstrip("0123456789")
	data["items"][key] = item_count(key) + int(s[2])
	unlock("shop")
	save()
	return true

func use_item(id: String) -> bool:
	if unlimited():
		return true
	if item_count(id) <= 0:
		return false
	data["items"][id] = item_count(id) - 1
	save()
	return true

# ---- places and desk decorations

func owns_place(id: String) -> bool:
	return int(Places.LIST[id].price) == 0 or data.places.has(id)

func place(game: String) -> String:
	var id: String = data.where.get(game, Places.DEFAULT[game])
	return id if Places.LIST.has(id) and owns_place(id) else Places.DEFAULT[game]

func set_place(game: String, id: String) -> void:
	if Places.LIST.has(id) and owns_place(id):
		data.where[game] = id
		save()

func buy_place(id: String) -> bool:
	if owns_place(id) or not _pay(Places.LIST[id].price):
		return false
	data.places[id] = true
	unlock("shop")
	unlock("traveller")
	_check_collector()
	save()
	return true

## Buys a desk decoration, or shows/hides it if already owned.
func desk_item(id: String) -> bool:
	if data.desk.has(id):
		data.desk[id] = not data.desk[id]
	else:
		if not _pay(Places.DESK_ITEMS[id][1]):
			return false
		data.desk[id] = true
		unlock("shop")
		_check_collector()
	save()
	return true

func _check_collector() -> void:
	if data.upgrades.size() + data.cosmetics.size() + data.places.size() + data.desk.size() >= 10:
		unlock("collector")

# ---- ranks

## Ranks just earned, waiting for their promotion screen. Not saved.
var promotions: Array = []

## Pays a one-off bonus for every new rank. Returns the lines to show.
func check_ranks() -> Array:
	var lines := []
	var now := Ranks.index_of(data.xp)
	while data.rank_paid < now:
		data.rank_paid += 1
		var bonus: int = 100 + 25 * data.rank_paid
		data.credits += bonus
		promotions.append(data.rank_paid)
		lines.append("PROMOTED to %s!  +%d credits" % [Ranks.name_of(data.rank_paid), bonus])
	for g in GAMES:
		var at := Ranks.game_index(data.games[g].xp)
		while int(data.game_rank_paid.get(g, 0)) < at:
			data.game_rank_paid[g] = int(data.game_rank_paid.get(g, 0)) + 1
			data.credits += 100
			lines.append("New title: %s  +100 credits" % Ranks.GAME_TITLES[g][int(data.game_rank_paid[g])])
	if now >= 6:
		unlock("senior")
	return lines

## Buys a cosmetic, or toggles it on/off if already owned.
func cosmetic(id: String) -> bool:
	var c: Dictionary = Modes.COSMETICS[id]
	if not data.cosmetics.has(id):
		if not _pay(c.price):
			return false
		data.cosmetics[id] = true
		data.equipped[c.slot] = c.value
		_check_collector()
	else:
		data.equipped[c.slot] = "" if data.equipped[c.slot] == c.value else c.value
	save()
	return true

func can_pay(price: int) -> bool:
	return unlimited() or data.credits >= price

func _pay(price: int) -> bool:
	if not can_pay(price):
		return false
	if not unlimited():
		data.credits -= price
	return true

func credits_text() -> String:
	return "∞" if unlimited() else str(int(data.credits))

# ---- developer switch

func _key(code: String) -> String:
	var h := "ctc|7f3a91" + code
	for i in 20000:
		h = h.sha256_text()
	return h

var _unlimited_token := ""
var _unlimited := false

func unlimited() -> bool:
	if data.dev != _unlimited_token:
		_unlimited_token = data.dev
		_unlimited = data.dev != "" and (str(data.dev) + "|check").sha256_text() == DEV_ON
	return _unlimited

## Handles whatever was typed into the nickname box. Returns "on", "off" or "name".
func submit_name(text: String) -> String:
	var t := text.strip_edges()
	var key := _key(t)
	var check := (key + "|check").sha256_text()
	if check == DEV_ON:
		data.dev = key
		save()
		return "on"
	if check == DEV_OFF:
		data.dev = ""
		save()
		return "off"
	data.name = t.left(16) if t != "" else "Officer"
	save()
	return "name"

# ---- unlocks

func difficulty_open(id: String) -> bool:
	match id:
		"hard": return unlimited() or level() >= 3 or GAMES.any(func(g): return data.games[g].day >= 3)
		"expert": return unlimited() or level() >= 6 or data.hard_pass
	return true

func difficulty() -> String:
	var d: String = data.settings.difficulty
	return d if Modes.DIFF.has(d) and difficulty_open(d) else "normal"

func challenge_open(game: String) -> bool:
	return unlimited() or data.games[game].day >= 2

func game_level(game: String) -> int:
	return 1 + int(sqrt(float(data.games[game].xp) / 150.0))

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
	var game: String = GAMES[r.randi() % GAMES.size()]
	var n := r.randi_range(8, 14)
	var pts := r.randi_range(6, 10) * 100
	return [
		{"text": "Make %d correct decisions today" % n, "goal": n, "reward": 120},
		{"text": "Complete a shift: %s" % Modes.TITLES[game], "goal": 1, "reward": 150, "game": game},
		{"text": "Earn %d points today" % pts, "goal": pts, "reward": 100},
	]

func today() -> String:
	return Time.get_date_string_from_system()

func _refresh_daily() -> void:
	if data.daily.date != today():
		data.daily = {"date": today(), "progress": [0, 0, 0], "claimed": [false, false, false]}

func _daily_add(i: int, amount: int) -> void:
	var c: Dictionary = daily_challenges()[i]
	data.daily.progress[i] = int(data.daily.progress[i]) + amount
	if data.daily.progress[i] >= c.goal and not data.daily.claimed[i]:
		data.daily.claimed[i] = true
		data.credits += c.reward
		data.xp += c.reward
		unlock("daily")
		achievement_unlocked.emit("Daily mission: +%d credits" % c.reward)

# ---- recording play

func _xp_boost() -> float:
	return 1.15 if has("manual") else 1.0

func _pay_boost() -> float:
	return 1.15 if has("allowance") else 1.0


func record_decision(game: String, correct: bool, points: int, stopped: bool, reward := 1.0) -> void:
	var g: Dictionary = data.games[game]
	g.total += 1
	data.total += 1
	if correct:
		g.correct += 1
		data.correct += 1
		data.xp += roundi(20 * reward * _xp_boost())
		g.xp += roundi(20 * reward * _xp_boost())
		data.credits += roundi(10 * reward * _pay_boost())
		data.streak += 1
		data.best_streak = maxi(data.best_streak, data.streak)
		_daily_add(0, 1)
		if stopped:
			data.caught += 1
	else:
		data.streak = 0
	if points > 0:
		_daily_add(2, points)
	if data.correct >= 10: unlock("ten")
	if data.correct >= 100: unlock("hundred")
	if data.caught >= 25: unlock("catch")
	if data.streak >= 15: unlock("streak")
	_check_totals()

## r: mode, difficulty, score, correct, handled, mistakes, passed, failed. Returns reward lines.
func record_run(game: String, r: Dictionary) -> Array:
	var g: Dictionary = data.games[game]
	var mult: float = Modes.DIFF[r.difficulty].reward
	var lines := []
	g.shifts += 1
	data.played += 1
	g.resume = {}
	var score: int = r.score
	var xp := roundi(maxi(0, score / 10) * mult * _xp_boost())
	var credits := roundi(maxi(0, score / 20) * mult * _pay_boost())
	match r.mode:
		"career":
			g.best = maxi(g.best, score)
			if r.passed:
				g.day += 1
				xp += roundi(100 * mult)
				if r.difficulty in ["hard", "expert"]:
					data.hard_pass = true
				if r.difficulty == "expert":
					data.expert_pass = true
					unlock("expert")
		"endless":
			if score > g.endless_best:
				lines.append("New endless record!")
			g.endless_best = maxi(g.endless_best, score)
			g.endless_cases = maxi(g.endless_cases, r.handled)
			if r.handled >= 20:
				unlock("endless")
		"challenge":
			if r.passed:
				var bonus := 60 if g.won else 300
				credits += bonus
				xp += bonus
				g.won = true
				lines.append("Challenge won: +%d credits" % bonus)
				if GAMES.filter(func(n): return data.games[n].won).size() >= 4:
					unlock("challenge")
		"daily":
			if r.passed and data.daily_won != today():
				data.daily_won = today()
				data.daily_wins += 1
				credits += 250
				xp += 250
				unlock("daily")
				lines.append("Daily challenge won: +250 credits")
	data.xp += xp
	g.xp += xp
	data.credits += credits
	lines.append("+%d XP   +%d credits" % [xp, credits])
	unlock("first")
	if r.mistakes == 0 and not r.failed and r.handled > 0:
		data.perfect += 1
		unlock("perfect")
	if not r.failed:
		if daily_challenges()[1].game == game:
			_daily_add(1, 1)
	if g.day >= 4: unlock(DAY4[game])
	var played: int = GAMES.filter(func(n): return data.games[n].shifts > 0).size()
	if played >= 4: unlock("tour")
	if played == GAMES.size(): unlock("all8")
	data.history.push_front([today(), game, r.mode, r.difficulty, score, r.correct, r.handled, r.passed])
	data.history = data.history.slice(0, 40)
	_check_totals()
	lines.append_array(check_ranks())
	save()
	return lines

func _check_totals() -> void:
	if level() >= 5: unlock("lvl5")
	if data.credits >= 1000: unlock("rich")
