class_name Ranks
## Overall career ranks and a separate title ladder for every assignment.

## [experience needed, title] — enlisted, non-commissioned, warrant, junior and senior officers drawn from
## army, navy and police ladders, then general officers and the two overall commands.
const LADDER := [
	[0, "Trainee"],
	[200, "Recruit"],
	[500, "Private"],
	[1000, "Private First Class"],
	[1700, "Lance Corporal"],
	[2600, "Corporal"],
	[3800, "Sergeant"],
	[5300, "Staff Sergeant"],
	[7100, "Petty Officer"],
	[9200, "Chief Petty Officer"],
	[11700, "Master Sergeant"],
	[14600, "Sergeant Major"],
	[18000, "Warrant Officer"],
	[22000, "Chief Warrant Officer"],
	[26500, "Ensign"],
	[31500, "Lieutenant"],
	[37500, "Inspector"],
	[44000, "Chief Inspector"],
	[52000, "Captain"],
	[61000, "Major"],
	[72000, "Commander"],
	[85000, "Superintendent"],
	[100000, "Colonel"],
	[118000, "Commodore"],
	[138000, "Brigadier General"],
	[162000, "Major General"],
	[190000, "Lieutenant General"],
	[222000, "General"],
	[260000, "Marshal"],
	[320000, "Supreme Commander"],
]

const GROUPS := {0: "Entry and enlisted", 6: "Non-commissioned officers", 12: "Warrant officers", 14: "Junior officers", 18: "Senior officers", 24: "General officers", 28: "Highest command"}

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

## Insignia drawn in code, always inside the shield: chevrons for enlisted ranks and sergeants, anchors for
## petty officers, diamonds for warrant officers, bars for army officers, triangles for inspectors,
## stripes for naval officers, suns for field officers and stars for generals.
class Badge extends Control:
	var index := 0
	## Draws only the shield, so tests can tell the insignia apart from it.
	var bare := false

	const GOLD := Color(0.93, 0.74, 0.28)
	const SILVER := Color(0.82, 0.86, 0.92)

	func _star(x: float, y: float, r: float, color: Color, points := 5, inner := 0.45) -> void:
		var s := size.x
		var pts := PackedVector2Array()
		for i in points * 2:
			var k := r if i % 2 == 0 else r * inner
			pts.append((Vector2(x, y) + Vector2(sin(i * PI / points), -cos(i * PI / points)) * k) * s)
		draw_colored_polygon(pts, color)

	func _sun(x: float, y: float, r: float, field: Color) -> void:
		_star(x, y, r, GOLD, 8, 0.5)
		draw_circle(Vector2(x, y) * size.x, size.x * r * 0.22, field)

	func _chevron(y: float, color: Color) -> void:
		var s := size.x
		draw_polyline(PackedVector2Array([Vector2(0.26, y + 0.1) * s, Vector2(0.5, y) * s, Vector2(0.74, y + 0.1) * s]), color, maxf(1.5, s * 0.052), true)

	func _rocker(y: float, color: Color) -> void:
		var s := size.x
		draw_arc(Vector2(0.5, y - 0.27) * s, s * 0.31, PI * 0.26, PI * 0.74, 16, color, maxf(1.5, s * 0.048), true)

	func _bar(x: float, color: Color) -> void:
		var s := size.x
		draw_rect(Rect2((x - 0.05) * s, 0.22 * s, 0.1 * s, 0.4 * s), color)

	func _stripe(y: float, h: float) -> void:
		var s := size.x
		draw_rect(Rect2(0.2 * s, y * s, 0.6 * s, h * s), GOLD)

	func _anchor(y: float, color: Color) -> void:
		var s := size.x
		var w := maxf(1.5, s * 0.042)
		draw_arc(Vector2(0.5, y - 0.11) * s, s * 0.035, 0, TAU, 16, color, w * 0.8, true)
		draw_line(Vector2(0.5, y - 0.075) * s, Vector2(0.5, y + 0.14) * s, color, w, true)
		draw_line(Vector2(0.42, y - 0.035) * s, Vector2(0.58, y - 0.035) * s, color, w, true)
		draw_arc(Vector2(0.5, y + 0.02) * s, s * 0.12, PI * 0.12, PI * 0.88, 16, color, w, true)

	func _triangle(x: float, y: float) -> void:
		_star(x, y, 0.13, GOLD, 3, 0.5)

	func _draw() -> void:
		var s := size.x
		var field := Color(0.08, 0.16, 0.3)
		if index >= 24: field = Color(0.32, 0.07, 0.09)
		elif index >= 14: field = Color(0.06, 0.2, 0.17)
		elif index >= 12: field = Color(0.2, 0.14, 0.3)
		var shield := PackedVector2Array([Vector2(s * 0.1, s * 0.04), Vector2(s * 0.9, s * 0.04), Vector2(s * 0.9, s * 0.62), Vector2(s * 0.5, s * 0.98), Vector2(s * 0.1, s * 0.62)])
		draw_colored_polygon(shield, field)
		var edge := shield.duplicate()
		edge.append(shield[0])
		draw_polyline(edge, GOLD if index >= 6 else SILVER, maxf(2.0, s * 0.045), true)
		if bare:
			return
		match index:
			0: draw_arc(Vector2(0.5, 0.42) * s, s * 0.14, 0, TAU, 24, SILVER, maxf(1.5, s * 0.05), true)
			1: draw_circle(Vector2(0.5, 0.42) * s, s * 0.1, SILVER)
			2: _chevron(0.36, SILVER)
			3:
				_chevron(0.28, SILVER)
				_chevron(0.44, SILVER)
				_rocker(0.7, SILVER)
			4:
				_chevron(0.32, SILVER)
				_chevron(0.48, SILVER)
			5:
				_star(0.5, 0.2, 0.09, SILVER)
				_chevron(0.36, SILVER)
				_chevron(0.52, SILVER)
			6, 7, 10, 11:
				for i in 3:
					_chevron(0.14 + i * 0.12, GOLD)
				if index >= 7: _rocker(0.65, GOLD)
				if index >= 10: _rocker(0.755, GOLD)
				if index == 11: _star(0.5, 0.55, 0.085, SILVER)
			8:
				_anchor(0.3, GOLD)
				_chevron(0.56, GOLD)
			9:
				_anchor(0.27, GOLD)
				_chevron(0.47, GOLD)
				_chevron(0.59, GOLD)
				_star(0.27, 0.19, 0.075, SILVER)
				_star(0.73, 0.19, 0.075, SILVER)
			12: _star(0.5, 0.42, 0.17, SILVER, 4, 0.55)
			13:
				_star(0.34, 0.42, 0.15, SILVER, 4, 0.55)
				_star(0.66, 0.42, 0.15, SILVER, 4, 0.55)
			14: _bar(0.5, GOLD)
			15:
				_bar(0.39, SILVER)
				_bar(0.61, SILVER)
			16: _triangle(0.5, 0.45)
			17:
				_triangle(0.33, 0.45)
				_triangle(0.67, 0.45)
			18:
				for i in 3:
					_bar(0.3 + i * 0.2, SILVER)
			19: _sun(0.5, 0.42, 0.2, field)
			20:
				_star(0.5, 0.2, 0.09, GOLD)
				for i in 3:
					_stripe(0.34 + i * 0.12, 0.065)
			21:
				_sun(0.32, 0.42, 0.155, field)
				_sun(0.68, 0.42, 0.155, field)
			22:
				_sun(0.5, 0.26, 0.15, field)
				_sun(0.32, 0.54, 0.15, field)
				_sun(0.68, 0.54, 0.15, field)
			23:
				_star(0.5, 0.26, 0.14, SILVER)
				_stripe(0.45, 0.15)
			24: _star(0.5, 0.42, 0.21, GOLD)
			25:
				_star(0.32, 0.42, 0.15, GOLD)
				_star(0.68, 0.42, 0.15, GOLD)
			26:
				_star(0.5, 0.25, 0.135, GOLD)
				_star(0.32, 0.53, 0.135, GOLD)
				_star(0.68, 0.53, 0.135, GOLD)
			27:
				for p: Vector2 in [Vector2(0.33, 0.27), Vector2(0.67, 0.27), Vector2(0.33, 0.56), Vector2(0.67, 0.56)]:
					_star(p.x, p.y, 0.125, GOLD)
			28:
				for p: Vector2 in [Vector2(0.32, 0.25), Vector2(0.68, 0.25), Vector2(0.5, 0.43), Vector2(0.34, 0.61), Vector2(0.66, 0.61)]:
					_star(p.x, p.y, 0.11, SILVER)
			29:
				# Four small stars over a great star cradled by a laurel.
				for p: Vector2 in [Vector2(0.25, 0.2), Vector2(0.41, 0.15), Vector2(0.59, 0.15), Vector2(0.75, 0.2)]:
					_star(p.x, p.y, 0.065, SILVER)
				_star(0.5, 0.43, 0.17, GOLD)
				for i in 11:
					var a := PI * (0.1 + 0.08 * i)
					draw_circle((Vector2(0.5, 0.42) + Vector2(cos(a), sin(a)) * 0.25) * s, s * 0.035, GOLD)
