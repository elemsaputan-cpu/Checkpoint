extends RefCounted
## THE rank table. Every title, division, colour and insignia in the game comes from this file.
## After changing artwork fields run:  godot --headless --path . -s tools/build_badges.gd
## IDs are stored in save files: never reorder or remove a rank.

const ASSET := "res://assets/ranks/badge_%02d.png"

## id of a division -> name, shield colour, border metal
const DIVISIONS := {
	1: {"name": "Entry & Enlisted", "field": "#14285a", "border": "silver"},
	2: {"name": "Non-Commissioned Officers", "field": "#14285a", "border": "gold"},
	3: {"name": "Warrant & Inspection", "field": "#0b5138", "border": "silver"},
	4: {"name": "Commissioned Officers", "field": "#1d47b4", "border": "silver"},
	5: {"name": "Generals & Marshal", "field": "#651226", "border": "gold"},
	6: {"name": "Supreme Command", "field": "#101f4a", "border": "gold"},
}

## [title, experience needed, division, insignia, count, metal, special]
const TABLE := [
	["Trainee", 0, 1, "circle", 1, "silver", {"hollow": true}],
	["Recruit", 200, 1, "circle", 1, "silver", {}],
	["Private", 500, 1, "chevron", 1, "silver", {}],
	["Private First Class", 1000, 1, "chevron", 2, "silver", {}],
	["Lance Corporal", 1700, 1, "chevron", 3, "silver", {}],
	["Corporal", 2600, 1, "chevron", 3, "silver", {"star": true}],
	["Sergeant", 3800, 2, "chevron", 1, "gold", {}],
	["Staff Sergeant", 5300, 2, "chevron", 2, "gold", {}],
	["Sergeant First Class", 7100, 2, "chevron", 3, "gold", {}],
	["Master Sergeant", 9200, 2, "chevron", 3, "gold", {"star": true}],
	["Senior Master Sergeant", 11700, 2, "chevron", 4, "gold", {"star": true}],
	["Chief Master Sergeant", 14600, 2, "chevron", 5, "gold", {"star": true}],
	["Warrant Officer", 18000, 3, "diamond", 1, "silver", {}],
	["Senior Warrant Officer", 22000, 3, "diamond", 2, "silver", {}],
	["Chief Warrant Officer", 26500, 3, "diamond", 3, "silver", {}],
	["Inspector", 31500, 3, "diamond", 4, "silver", {}],
	["Senior Inspector", 37500, 3, "diamond", 5, "silver", {}],
	["Chief Inspector", 44000, 3, "diamond", 6, "silver", {}],
	["Second Lieutenant", 52000, 4, "bar", 1, "silver", {}],
	["First Lieutenant", 61000, 4, "bar", 2, "silver", {}],
	["Captain", 72000, 4, "bar", 3, "silver", {}],
	["Major", 85000, 4, "oak", 1, "gold", {}],
	["Lieutenant Colonel", 100000, 4, "oak", 1, "silver", {"acorns": true}],
	["Colonel", 118000, 4, "eagle", 1, "silver", {}],
	["Brigadier General", 138000, 5, "star", 1, "gold", {}],
	["Major General", 162000, 5, "star", 2, "gold", {}],
	["Lieutenant General", 190000, 5, "star", 3, "gold", {}],
	["General", 222000, 5, "star", 4, "gold", {}],
	["Marshal", 260000, 5, "star", 5, "gold", {"batons": true}],
	["Supreme Commander", 320000, 6, "supreme", 1, "gold", {"laurel": true, "surrounding": 7}],
]


static func count() -> int:
	return TABLE.size()


## One rank as a dictionary.
static func rank(id: int) -> Dictionary:
	var r: Array = TABLE[id]
	var d: Dictionary = DIVISIONS[r[2]]
	return {"id": id, "title": r[0], "xp": r[1], "division_id": r[2], "division": d.name, "field": d.field,
		"border": d.border, "insignia": r[3], "count": r[4], "metal": r[5], "special": r[6], "asset": ASSET % id}
