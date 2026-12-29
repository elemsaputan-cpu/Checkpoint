class_name Ranks
## Overall career ranks and a separate title ladder for every assignment.

## [experience needed, title] — modelled on military ladders: enlisted, warrant, company, field and general officers.
const LADDER := [
	[0, "Trainee"],
	[200, "Recruit"],
	[500, "Private"],
	[1000, "Private First Class"],
	[1700, "Lance Corporal"],
	[2600, "Corporal"],
	[3800, "Sergeant"],
	[5300, "Staff Sergeant"],
	[7100, "Sergeant First Class"],
	[9200, "Technical Sergeant"],
	[11700, "Master Sergeant"],
	[14600, "First Sergeant"],
	[18000, "Senior Master Sergeant"],
	[22000, "Chief Master Sergeant"],
	[26500, "Sergeant Major"],
	[31500, "Command Sergeant Major"],
	[37500, "Warrant Officer"],
	[44000, "Chief Warrant Officer"],
	[52000, "Second Lieutenant"],
	[61000, "First Lieutenant"],
	[72000, "Captain"],
	[85000, "Major"],
	[100000, "Lieutenant Colonel"],
	[118000, "Colonel"],
	[138000, "Brigadier General"],
	[162000, "Major General"],
	[190000, "Lieutenant General"],
	[222000, "General"],
	[260000, "General of the Army"],
	[320000, "Supreme Commander"],
]

const GROUPS := {0: "Entry and enlisted", 6: "Non-commissioned officers", 16: "Warrant officers", 18: "Company officers", 21: "Field officers", 24: "General officers"}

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

## Insignia drawn in code. Chevrons (with rockers) for enlisted ranks, diamonds for warrant officers,
## bars for company officers, suns for field officers and stars for generals.
class Badge extends Control:
	var index := 0

	func _star(at: Vector2, r: float, color: Color, points := 5, inner := 0.45) -> void:
		var pts := PackedVector2Array()
		for i in points * 2:
			var k := r if i % 2 == 0 else r * inner
			pts.append(at + Vector2(sin(i * PI / points), -cos(i * PI / points)) * k)
		draw_colored_polygon(pts, color)

	func _chevron(y: float, color: Color) -> void:
		var s := size.x
		draw_polyline(PackedVector2Array([Vector2(s * 0.24, y + s * 0.11), Vector2(s * 0.5, y), Vector2(s * 0.76, y + s * 0.11)]), color, maxf(1.5, s * 0.055), true)

	func _rocker(y: float, color: Color) -> void:
		var s := size.x
		draw_arc(Vector2(s * 0.5, y - s * 0.3), s * 0.36, PI * 0.25, PI * 0.75, 16, color, maxf(1.5, s * 0.05), true)

	func _draw() -> void:
		var s := size.x
		var gold := Color(0.93, 0.74, 0.28)
		var silver := Color(0.82, 0.86, 0.92)
		var field := Color(0.08, 0.16, 0.3)
		if index >= 24: field = Color(0.32, 0.07, 0.09)
		elif index >= 18: field = Color(0.06, 0.2, 0.17)
		elif index >= 16: field = Color(0.2, 0.14, 0.3)
		var shield := PackedVector2Array([Vector2(s * 0.1, s * 0.04), Vector2(s * 0.9, s * 0.04), Vector2(s * 0.9, s * 0.62), Vector2(s * 0.5, s * 0.98), Vector2(s * 0.1, s * 0.62)])
		draw_colored_polygon(shield, field)
		var edge := shield.duplicate()
		edge.append(shield[0])
		draw_polyline(edge, gold if index >= 6 else silver, maxf(2.0, s * 0.045), true)
		if index < 6:
			# Trainee: a ring. Then a dot, and one to two chevrons.
			if index == 0:
				draw_arc(Vector2(s * 0.5, s * 0.42), s * 0.14, 0, TAU, 24, silver, maxf(1.5, s * 0.05), true)
			elif index == 1:
				draw_circle(Vector2(s * 0.5, s * 0.42), s * 0.1, silver)
			else:
				var n: int = [1, 2, 2, 2][index - 2]
				for i in n:
					_chevron(s * (0.3 + i * 0.16), silver)
				if index == 3: _rocker(s * 0.72, silver)
				if index == 5: _star(Vector2(s * 0.5, s * 0.17), s * 0.09, silver)
		elif index < 16:
			# Sergeants: three chevrons, gaining rockers and then a star, sun or wreath.
			for i in 3:
				_chevron(s * (0.14 + i * 0.12), gold)
			var step := index - 6      # 0..9
			var rockers: int = [0, 1, 2, 2, 3, 3, 3, 3, 3, 3][step]
			for i in rockers:
				_rocker(s * (0.62 + i * 0.11), gold)
			var mark := Vector2(s * 0.5, s * 0.55)
			match step:
				3: draw_circle(mark, s * 0.055, gold)
				5: _star(mark, s * 0.09, gold, 4, 0.5)
				6: draw_circle(mark, s * 0.065, silver)
				7: _star(mark, s * 0.09, gold, 8, 0.55)
				8: _star(mark, s * 0.1, gold)
				9: _star(mark, s * 0.11, silver)
		elif index < 18:
			for i in index - 15:
				var c := Vector2(s * (0.5 + (i - (index - 16) * 0.5) * 0.3), s * 0.42)
				_star(c, s * 0.15, silver, 4, 0.55)
		elif index < 21:
			var n := index - 17
			for i in n:
				var x := s * (0.5 + (i - (n - 1) * 0.5) * 0.2)
				draw_rect(Rect2(x - s * 0.055, s * 0.22, s * 0.11, s * 0.42), gold if index == 18 else silver)
		elif index < 24:
			var n := index - 20
			var at: Array = [[Vector2(0.5, 0.42)], [Vector2(0.33, 0.42), Vector2(0.67, 0.42)], [Vector2(0.5, 0.28), Vector2(0.31, 0.56), Vector2(0.69, 0.56)]][n - 1]
			for p in at:
				_star(p * s, s * (0.2 if n == 1 else 0.14), gold, 8, 0.5)
				draw_circle(p * s, s * 0.04, field)
		else:
			var n := mini(index - 23, 5)
			var spots: Array = [[Vector2(0.5, 0.42)], [Vector2(0.33, 0.42), Vector2(0.67, 0.42)],
				[Vector2(0.5, 0.27), Vector2(0.31, 0.55), Vector2(0.69, 0.55)],
				[Vector2(0.33, 0.29), Vector2(0.67, 0.29), Vector2(0.33, 0.57), Vector2(0.67, 0.57)],
				[Vector2(0.3, 0.26), Vector2(0.7, 0.26), Vector2(0.5, 0.45), Vector2(0.3, 0.63), Vector2(0.7, 0.63)]]
			for p in spots[n - 1]:
				_star(p * s, s * (0.2 if n == 1 else 0.125), gold if index < 29 else silver)
			if index == 29:
				draw_arc(Vector2(s * 0.5, s * 0.44), s * 0.33, PI * 0.1, PI * 0.9, 24, gold, maxf(2.0, s * 0.055), true)
