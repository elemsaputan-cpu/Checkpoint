class_name Modes
## Game catalogue, difficulty levels, challenges, daily challenge and cosmetics.

const TITLES := {"checkpoint": "Checkpoint Officer", "zombie": "Gate Officer: Outbreak", "border": "Border Patrol", "quarantine": "Quarantine Officer",
	"prison": "Prison Gate Officer", "evac": "Evacuation Officer", "night": "Night Watch", "supply": "Supply Inspector"}

## threat: how often something is wrong. lives: mistakes that end a run. target: points needed per case.
## time: seconds per case (0 = unlimited). res: change to limited-use equipment. reward: XP/credit multiplier.
const DIFF := {
	"easy": {"name": "Easy", "threat": 0.8, "lives": 6, "target": 55, "time": 0, "res": 2, "reward": 0.75, "note": "Six mistakes allowed, extra equipment, lower target."},
	"normal": {"name": "Normal", "threat": 1.0, "lives": 4, "target": 70, "time": 0, "res": 0, "reward": 1.0, "note": "The standard rules."},
	"hard": {"name": "Hard", "threat": 1.2, "lives": 3, "target": 85, "time": 90, "res": -1, "reward": 1.35, "note": "More deception, 90 s per case, less equipment."},
	"expert": {"name": "Expert", "threat": 1.35, "lives": 2, "target": 100, "time": 60, "res": -1, "reward": 1.75, "note": "60 s per case, no nervous tells, two mistakes end the shift."},
}

const CHALLENGES := {
	"checkpoint": {"name": "Clean Sheet", "desc": "Process 8 travellers without a single mistake.", "cases": 8, "day": 4, "lives": 1},
	"zombie": {"name": "One Bed Left", "desc": "8 survivors, a single quarantine bed. Second mistake ends it.", "cases": 8, "day": 4, "lives": 2, "beds": 1},
	"border": {"name": "Dragnet", "desc": "8 vehicles, heavy smuggling. Stop at least 4 and make at most 1 mistake.", "cases": 8, "day": 4, "lives": 2, "threat": 1.7, "catch": 4},
	"quarantine": {"name": "Contain It", "desc": "8 patients with a single test kit. At most 1 mistake.", "cases": 8, "day": 4, "lives": 2, "res": -9, "threat": 1.25},
	"prison": {"name": "Lockdown", "desc": "8 visitors, 75 seconds each. At most 1 mistake.", "cases": 8, "day": 4, "lives": 2, "time": 75},
	"evac": {"name": "Last Convoy", "desc": "10 households, only two buses of six seats. At most 2 mistakes.", "cases": 10, "day": 5, "lives": 3, "buses": 2, "seats": 6},
	"night": {"name": "Silent Shift", "desc": "Catch every intruder. One false alarm or missed intruder ends it.", "cases": 8, "day": 3, "lives": 1},
	"supply": {"name": "Before Dawn", "desc": "7 deliveries in 6 minutes. At most 2 mistakes.", "cases": 7, "day": 4, "lives": 3, "deadline": 360},
}

const MODIFIERS := [
	{"name": "Rush Hour", "desc": "75 seconds per case.", "time": 75},
	{"name": "Short Staffed", "desc": "One less use of limited equipment.", "res": -1},
	{"name": "No Margin", "desc": "The second mistake ends the run.", "lives": 2},
	{"name": "Long Queue", "desc": "Three extra cases.", "extra": 3},
	{"name": "Red Alert", "desc": "Far more things are wrong than usual.", "threat": 1.6},
]

const COSMETICS := {
	"uni_olive": {"name": "Field Olive uniforms", "price": 400, "slot": "uniform", "value": "olive", "desc": "Your colleagues switch to olive field dress."},
	"uni_maroon": {"name": "Ceremonial Maroon uniforms", "price": 700, "slot": "uniform", "value": "maroon", "desc": "Maroon dress uniforms for police and guards."},
	"team_bravo": {"name": "Bravo Team", "price": 500, "slot": "team", "value": "bravo", "desc": "A different set of colleagues on every post."},
	"team_delta": {"name": "Delta Team", "price": 900, "slot": "team", "value": "delta", "desc": "A third set of colleagues."},
	"env_dusk": {"name": "Golden Hour environments", "price": 600, "slot": "sky", "value": "dusk", "desc": "Outdoor posts are lit by a low evening sun."},
	"env_night": {"name": "Graveyard Shift environments", "price": 600, "slot": "sky", "value": "night", "desc": "Outdoor posts at night."},
	"env_sunrise": {"name": "Sunrise Shift environments", "price": 700, "slot": "sky", "value": "sunrise", "desc": "Outdoor posts in soft pink morning light."},
	"env_rain": {"name": "Habagat Monsoon environments", "price": 800, "slot": "sky", "value": "rain", "desc": "Outdoor posts under heavy monsoon rain."},
	"uni_navy": {"name": "Navy Patrol uniforms", "price": 800, "slot": "uniform", "value": "navy", "desc": "Deep navy uniforms for police and guards."},
	"uni_orange": {"name": "Rescue Orange uniforms", "price": 900, "slot": "uniform", "value": "orange", "desc": "High-visibility orange for your colleagues."},
	"uni_khaki": {"name": "Heritage Khaki uniforms", "price": 1000, "slot": "uniform", "value": "khaki", "desc": "Classic khaki field uniforms."},
	"team_echo": {"name": "Echo Team", "price": 1100, "slot": "team", "value": "echo", "desc": "A fourth set of colleagues."},
}

const UNIFORMS := {"olive": Color(0.24, 0.27, 0.15), "maroon": Color(0.28, 0.06, 0.09),
	"navy": Color(0.03, 0.06, 0.2), "orange": Color(0.85, 0.34, 0.03), "khaki": Color(0.55, 0.45, 0.26)}

static func daily(date: String) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash("daily|" + date)
	var ids: Array = TITLES.keys()
	var game: String = ids[r.randi() % ids.size()]
	var mod: Dictionary = MODIFIERS[r.randi() % MODIFIERS.size()]
	# timers make no sense on the live surveillance shift
	if game == "night" and (mod.has("time") or mod.has("res") or mod.has("extra")):
		mod = MODIFIERS[2 if r.randf() < 0.5 else 4]
	return {"game": game, "mod": mod, "day": r.randi_range(2, 5), "cases": 8}
