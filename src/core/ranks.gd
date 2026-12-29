class_name Ranks
## Overall career ranks and a separate title ladder for every assignment.

## [experience needed, title]
const LADDER := [
	[0, "Officer Cadet"], [300, "Officer I"], [900, "Officer II"], [2000, "Officer III"],
	[3500, "Senior Officer I"], [5500, "Senior Officer II"], [8000, "Senior Officer III"],
	[11000, "Inspector I"], [15000, "Inspector II"], [20000, "Inspector III"], [26000, "Chief Inspector"],
	[34000, "Superintendent"], [44000, "Senior Superintendent"], [56000, "Chief Superintendent"],
	[72000, "Director"], [90000, "Chief Commissioner"],
]

## Experience needed in one assignment for each of its six titles.
const GAME_STEPS := [0, 300, 1200, 3000, 6000, 10000]

const GAME_TITLES := {
	"checkpoint": ["Booth Trainee", "Checkpoint Officer", "Senior Checkpoint Officer", "Shift Supervisor", "Post Commander", "Checkpoint Chief"],
	"zombie": ["Rookie Sentry", "Gate Officer", "Senior Gate Officer", "Gate Sergeant", "Wall Captain", "Settlement Guardian"],
	"border": ["Patrol Trainee", "Patrol Officer", "Senior Patrol Officer", "Patrol Sergeant", "Patrol Inspector", "Border Commander"],
	"quarantine": ["Health Aide", "Quarantine Officer", "Senior Quarantine Officer", "Medical Inspector", "Chief Health Inspector", "Quarantine Director"],
	"prison": ["Jail Trainee", "Jail Officer", "Senior Jail Officer", "Jail Inspector", "Chief Jail Inspector", "Warden"],
	"evac": ["Volunteer", "Rescue Officer", "Senior Rescue Officer", "Team Leader", "Operations Chief", "Disaster Commander"],
	"night": ["Tanod Recruit", "Barangay Tanod", "Senior Tanod", "Watch Leader", "Chief Tanod", "Night Commander"],
	"supply": ["Stock Clerk", "Supply Inspector", "Senior Supply Inspector", "Warehouse Supervisor", "Logistics Chief", "Quartermaster General"],
}

static func index_of(xp: int) -> int:
	var at := 0
	for i in LADDER.size():
		if xp >= LADDER[i][0]:
			at = i
	return at

static func game_index(xp: int) -> int:
	var at := 0
	for i in GAME_STEPS.size():
		if xp >= GAME_STEPS[i]:
			at = i
	return at

static func title() -> String:
	return LADDER[index_of(Save.data.xp)][1]

static func game_title(game: String) -> String:
	return GAME_TITLES[game][game_index(Save.data.games[game].xp)]

## 0..1 towards the next overall rank (1 at the top).
static func progress() -> float:
	var i := index_of(Save.data.xp)
	if i >= LADDER.size() - 1:
		return 1.0
	return float(Save.data.xp - LADDER[i][0]) / float(LADDER[i + 1][0] - LADDER[i][0])

static func next_text() -> String:
	var i := index_of(Save.data.xp)
	if i >= LADDER.size() - 1:
		return "Highest rank reached"
	return "%d XP to %s" % [LADDER[i + 1][0] - Save.data.xp, LADDER[i + 1][1]]

static func badge(index: int, size := 72.0) -> Control:
	var b := Badge.new()
	b.index = index
	b.custom_minimum_size = Vector2(size, size)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

## Insignia drawn in code: chevrons for officers, stars for inspectors and above.
class Badge extends Control:
	var index := 0

	func _star(at: Vector2, r: float, color: Color) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var k := r if i % 2 == 0 else r * 0.45
			pts.append(at + Vector2(sin(i * TAU / 10), -cos(i * TAU / 10)) * k)
		draw_colored_polygon(pts, color)

	func _chevron(y: float, color: Color) -> void:
		var s := size.x
		draw_polyline(PackedVector2Array([Vector2(s * 0.24, y + s * 0.12), Vector2(s * 0.5, y), Vector2(s * 0.76, y + s * 0.12)]), color, maxf(2.0, s * 0.07), true)

	func _draw() -> void:
		var s := size.x
		var gold := Color(0.93, 0.74, 0.28)
		var silver := Color(0.82, 0.86, 0.92)
		var shield := PackedVector2Array([Vector2(s * 0.1, s * 0.04), Vector2(s * 0.9, s * 0.04), Vector2(s * 0.9, s * 0.62), Vector2(s * 0.5, s * 0.98), Vector2(s * 0.1, s * 0.62)])
		draw_colored_polygon(shield, Color(0.08, 0.16, 0.3) if index < 11 else Color(0.32, 0.07, 0.09))
		var edge := shield.duplicate()
		edge.append(shield[0])
		draw_polyline(edge, gold if index >= 4 else silver, maxf(2.0, s * 0.045), true)
		if index < 4:
			for i in maxi(index, 1):
				_chevron(s * (0.22 + i * 0.18), silver if index > 0 else Color(0.5, 0.55, 0.65))
		elif index < 7:
			_star(Vector2(s * 0.5, s * 0.21), s * 0.12, gold)
			for i in index - 3:
				_chevron(s * (0.36 + i * 0.15), gold)
		else:
			var count := index - 6 if index < 11 else (index - 10 if index < 14 else index - 10)
			var color := silver if index < 11 else gold
			var spots: Array = [[Vector2(0.5, 0.42)], [Vector2(0.33, 0.42), Vector2(0.67, 0.42)],
				[Vector2(0.5, 0.27), Vector2(0.31, 0.55), Vector2(0.69, 0.55)],
				[Vector2(0.33, 0.3), Vector2(0.67, 0.3), Vector2(0.33, 0.58), Vector2(0.67, 0.58)],
				[Vector2(0.3, 0.28), Vector2(0.7, 0.28), Vector2(0.5, 0.45), Vector2(0.3, 0.62), Vector2(0.7, 0.62)]]
			for p in spots[clampi(count, 1, 5) - 1]:
				_star(p * s, s * (0.19 if count == 1 else 0.13), color)
