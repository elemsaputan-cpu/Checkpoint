class_name Places
## Locations inspired by the Philippines and other real-world regions, their scenery,
## and the desk decorations sold in the shop. Every place is built from code.

## ph: Philippine-inspired (free). price 0 = owned from the start.
const LIST := {
	"intramuros": {"name": "Old Manila", "post": "OLD MANILA", "ph": true, "price": 0, "desc": "Stone city walls, a heritage church and capiz-window houses."},
	"metro": {"name": "Metro Manila", "post": "METRO MANILA", "ph": true, "price": 0, "desc": "Towers, an elevated railway and jeepneys."},
	"barangay": {"name": "Barangay Street", "post": "BARANGAY SAN ROQUE", "ph": true, "price": 0, "desc": "Sari-sari store, tricycle, basketball hoop and power lines."},
	"mayon": {"name": "Volcano Province", "post": "ALBAY PROVINCE", "ph": true, "price": 0, "desc": "A perfect volcano cone behind nipa huts and coconut palms."},
	"port": {"name": "Southern Port", "post": "BATANGAS PORT", "ph": true, "price": 0, "desc": "Harbour water, outrigger boats and stacked containers."},
	"terraces": {"name": "Rice Terraces", "post": "CORDILLERA HIGHLANDS", "ph": true, "price": 0, "desc": "Green mountain terraces and pine trees."},
	"island": {"name": "Island Lagoon", "post": "PALAWAN ISLAND", "ph": true, "price": 0, "desc": "Limestone islands rising from a turquoise lagoon."},
	"japan": {"name": "Old Kyoto Quarter", "post": "KYOTO QUARTER", "ph": false, "price": 800, "desc": "Pagoda, torii gate and cherry blossoms. Inspired by Japan."},
	"desert": {"name": "Desert Frontier", "post": "DESERT FRONTIER", "ph": false, "price": 800, "desc": "Dunes, mud-brick houses and date palms. Inspired by the Middle East."},
	"alpine": {"name": "Alpine Pass", "post": "ALPINE PASS", "ph": false, "price": 1000, "desc": "Snow peaks, chalets and falling snow. Inspired by the Alps."},
	"europe": {"name": "European Old Town", "post": "OLD TOWN", "ph": false, "price": 1200, "desc": "Gabled houses and a clock tower."},
}

const DEFAULT := {"checkpoint": "intramuros", "zombie": "metro", "border": "port", "quarantine": "island",
	"prison": "terraces", "evac": "mayon", "night": "barangay", "supply": "barangay"}

const FACILITY := {"checkpoint": "CITY GATE CHECKPOINT", "zombie": "SAFE ZONE", "border": "PORT OF ENTRY", "quarantine": "HEALTH STATION",
	"prison": "PROVINCIAL JAIL", "evac": "EVACUATION CENTER", "night": "NIGHT PATROL", "supply": "RELIEF DEPOT"}

const PH_GREETINGS := ["Magandang umaga po, officer.", "Magandang araw po.", "Heto po ang papeles ko.", "Sir, ma'am, pasensya na po sa abala.", "Salamat po. Sana po mabilis lang."]

const DESK_ITEMS := {
	"flag": ["Desk Flag", 150, "A small Philippine flag on your desk."],
	"mug": ["Barako Coffee Mug", 150, "Strong coffee for long shifts."],
	"plant": ["Potted Plant", 200, "A bit of green beside the paperwork."],
	"nameplate": ["Officer Nameplate", 250, "Shows your nickname and current rank."],
	"fan": ["Electric Fan", 300, "A spinning desk fan for humid days."],
	"parol": ["Parol Lantern", 350, "A glowing Christmas star hung by the post."],
	"jeepney": ["Model Jeepney", 500, "A hand-painted miniature jeepney."],
}

static func info(id: String) -> Dictionary:
	return LIST.get(id, LIST.intramuros)

static func sign_text(game: String, id: String) -> String:
	return "%s  •  %s" % [info(id).post, FACILITY.get(game, "CHECKPOINT")]

# ------------------------------------------------------------------ helpers

static func _node(parent: Node3D, at: Vector3, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	parent.add_child(n)
	return n

static func _flat(c: Color, rough := 0.85) -> Material:
	return Mats.flat(c, rough)

static func _box(p: Node3D, size: Vector3, at: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	return Scenery.box(p, size, at, m, rot)

static func _cyl(p: Node3D, r: float, h: float, at: Vector3, m: Material, rot := Vector3.ZERO, top := -1.0) -> MeshInstance3D:
	return Scenery.cyl(p, r, h, at, m, rot, top)

static func _ball(p: Node3D, r: float, at: Vector3, m: Material, squash := Vector3.ONE) -> MeshInstance3D:
	var s := Scenery.sphere(p, r, at, m)
	s.scale = squash
	return s

static func _roof(p: Node3D, width: float, depth: float, height: float, at: Vector3, m: Material, eave := 0.3) -> void:
	var prof := PackedVector2Array([Vector2(-width / 2 - eave, 0), Vector2(width / 2 + eave, 0), Vector2(0, height)])
	Scenery.mesh(p, Scenery.extrude(prof, depth + eave, 0.03), m, at)

## A drooping palm or banana leaf, built once per colour.
static func _leaf(p: Node3D, at: Vector3, length: float, width: float, yaw: float, rise: float, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 6
	var pts: Array = []
	for i in steps + 1:
		var t := float(i) / steps
		var w := width * sin(PI * clampf(t * 0.9 + 0.05, 0.0, 1.0)) * 0.5
		var y := rise * t - length * 0.55 * t * t
		pts.append([Vector3(length * t, y, -w), Vector3(length * t, y + w * 0.25, 0), Vector3(length * t, y, w)])
	for i in steps:
		for k in 2:
			for v in [pts[i][k], pts[i + 1][k], pts[i + 1][k + 1], pts[i][k], pts[i + 1][k + 1], pts[i][k + 1]]:
				st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	Scenery.mesh(p, st.commit(), m, at, Vector3(0, yaw, 0))

static func palm(p: Node3D, at: Vector3, height := 5.0, lean := 0.12) -> void:
	var n := _node(p, at)
	var bark := _flat(Color(0.34, 0.25, 0.16), 0.95)
	var top := Vector3.ZERO
	var seg := height / 6.0
	for i in 6:
		var a := lean * (i / 5.0) * 2.0
		var mid := top + Vector3(sin(a), cos(a), 0) * seg * 0.5
		_cyl(n, 0.13 - i * 0.008, seg * 1.06, mid, bark, Vector3(0, 0, -a))
		top += Vector3(sin(a), cos(a), 0) * seg
	for i in 9:
		_leaf(n, top, height * 0.45, 0.55, i * TAU / 9 + at.x, 0.7 if i % 2 else 1.1, Color(0.12, 0.36 + 0.05 * (i % 3), 0.12))
	for i in 3:
		_ball(n, 0.14, top + Vector3(cos(i * 2.1) * 0.18, -0.14, sin(i * 2.1) * 0.18), _flat(Color(0.3, 0.38, 0.1), 0.6))

static func banana(p: Node3D, at: Vector3) -> void:
	var n := _node(p, at)
	_cyl(n, 0.09, 1.3, Vector3(0, 0.65, 0), _flat(Color(0.3, 0.4, 0.15)))
	for i in 6:
		_leaf(n, Vector3(0, 1.3, 0), 1.3, 0.6, i * TAU / 6 + at.z, 1.3, Color(0.2, 0.48, 0.14))

static func pine(p: Node3D, at: Vector3, height := 4.0, snow := false) -> void:
	_cyl(p, 0.12, height * 0.3, at + Vector3(0, height * 0.15, 0), _flat(Color(0.25, 0.16, 0.1)))
	for i in 3:
		var w := height * (0.3 - i * 0.065)
		_cyl(p, w, height * 0.34, at + Vector3(0, height * (0.36 + i * 0.22), 0), _flat(Color(0.07, 0.24, 0.15)), Vector3.ZERO, 0.02)
		if snow:
			_cyl(p, w * 0.45, height * 0.12, at + Vector3(0, height * (0.48 + i * 0.22), 0), _flat(Color(0.93, 0.95, 0.98)), Vector3.ZERO, 0.02)

static func flag(p: Node3D, at: Vector3, height := 4.0, s := 1.0) -> void:
	var n := _node(p, at)
	_cyl(n, 0.035 * s, height, Vector3(0, height / 2, 0), Mats.flat(Color(0.75, 0.76, 0.78), 0.35, 0.7))
	var w := 1.2 * s
	var h := 0.72 * s
	var y := height - h / 2 - 0.05 * s
	_box(n, Vector3(w, h / 2, 0.015 * s), Vector3(w / 2, y + h / 4, 0), _flat(Color(0.0, 0.22, 0.65)))
	_box(n, Vector3(w, h / 2, 0.015 * s), Vector3(w / 2, y - h / 4, 0), _flat(Color(0.8, 0.07, 0.15)))
	var tri := PackedVector2Array([Vector2(0, -h / 2), Vector2(0, h / 2), Vector2(w * 0.48, 0)])
	Scenery.mesh(n, Scenery.extrude(tri, 0.022 * s, 0.001), _flat(Color(0.96, 0.96, 0.94)), Vector3(0, y, 0))
	_cyl(n, 0.075 * s, 0.028 * s, Vector3(w * 0.16, y, 0), Mats.flat(Color(1.0, 0.8, 0.08), 0.5, 0.0, 0.3), Vector3(PI / 2, 0, 0))
	for i in 8:
		_box(n, Vector3(0.24 * s, 0.018 * s, 0.028 * s), Vector3(w * 0.16, y, 0), _flat(Color(1.0, 0.8, 0.08)), Vector3(0, 0, i * PI / 8))

static func jeepney(p: Node3D, at: Vector3, yaw := 0.0, color := Color(0.8, 0.08, 0.07), route := "PLAZA — PIER") -> Node3D:
	var n := _node(p, at, yaw)
	var paint := Mats.flat(color, 0.3, 0.3)
	var chrome := Mats.flat(Color(0.82, 0.84, 0.87), 0.18, 0.95)
	var glass := Mats.flat(Color(0.25, 0.38, 0.5), 0.08, 0.7)
	_box(n, Vector3(3.6, 0.75, 1.7), Vector3(-0.35, 0.95, 0), chrome)
	_box(n, Vector3(3.6, 0.2, 1.74), Vector3(-0.35, 0.82, 0), paint)
	_box(n, Vector3(3.9, 0.14, 1.85), Vector3(-0.3, 2.12, 0), paint)
	for i in 6:
		for z in [-0.82, 0.82]:
			_box(n, Vector3(0.07, 0.75, 0.07), Vector3(-2.1 + i * 0.7, 1.7, z), chrome)
	for z in [-0.9, 0.9]:
		_box(n, Vector3(3.5, 0.05, 0.05), Vector3(-0.35, 2.3, z * 0.85), chrome)
		Scenery.text(n, route, Vector3(-0.35, 1.02, z * 0.975), 0.2, Color(0.95, 0.75, 0.05), Vector3(0, 0.0 if z > 0 else PI, 0))
		for i in 3:
			_box(n, Vector3(0.9, 0.07, 0.01), Vector3(-1.5 + i * 1.1, 0.68, z * 0.96), _flat([Color(0.95, 0.7, 0.05), Color(0.05, 0.3, 0.7), Color(0.1, 0.55, 0.25)][i]))
	_box(n, Vector3(1.0, 0.55, 1.35), Vector3(1.95, 0.85, 0), paint)
	_box(n, Vector3(0.05, 0.42, 1.1), Vector3(2.47, 0.85, 0), chrome)
	for i in 7:
		_box(n, Vector3(0.02, 0.36, 0.03), Vector3(2.5, 0.85, -0.42 + i * 0.14), _flat(Color(0.12, 0.12, 0.13)))
	_box(n, Vector3(0.05, 0.62, 1.55), Vector3(1.46, 1.62, 0), glass)
	_box(n, Vector3(0.14, 0.24, 1.7), Vector3(1.55, 2.32, 0), paint)
	Scenery.text(n, "BIYAHE", Vector3(1.63, 2.32, 0), 0.16, Color.WHITE, Vector3(0, PI / 2, 0))
	for z in [-0.82, 0.82]:
		Scenery.wheel(n, Vector3(1.9, 0.42, z), 0.42)
		Scenery.wheel(n, Vector3(-1.5, 0.42, z), 0.42)
		_ball(n, 0.09, Vector3(2.48, 0.98, z * 0.6), Mats.flat(Color(1.0, 0.97, 0.85), 0.2, 0.0, 0.8))
	Scenery.blob(n, Vector3.ZERO, Vector2(5.4, 2.6), 0.6)
	return n

static func tricycle(p: Node3D, at: Vector3, yaw := 0.0, color := Color(0.05, 0.3, 0.68)) -> void:
	var n := _node(p, at, yaw)
	var paint := Mats.flat(color, 0.3, 0.3)
	var dark := _flat(Color(0.07, 0.07, 0.08), 0.5)
	Scenery.wheel(n, Vector3(0.75, 0.3, -0.45), 0.3)
	Scenery.wheel(n, Vector3(-0.65, 0.3, -0.45), 0.3)
	Scenery.wheel(n, Vector3(-0.2, 0.26, 0.6), 0.26)
	_box(n, Vector3(0.9, 0.25, 0.22), Vector3(0.05, 0.62, -0.45), paint)
	_box(n, Vector3(0.55, 0.1, 0.24), Vector3(-0.3, 0.82, -0.45), dark)
	_cyl(n, 0.03, 0.75, Vector3(0.66, 0.72, -0.45), dark, Vector3(0, 0, 0.45))
	_box(n, Vector3(0.05, 0.05, 0.55), Vector3(0.52, 1.08, -0.45), dark)
	_box(n, Vector3(1.3, 0.55, 0.72), Vector3(0.0, 0.6, 0.3), paint)
	_box(n, Vector3(0.6, 0.42, 0.68), Vector3(0.3, 1.05, 0.3), Mats.flat(Color(0.3, 0.45, 0.6), 0.1, 0.6))
	for x in [-0.55, 0.6]:
		_box(n, Vector3(0.05, 0.75, 0.05), Vector3(x, 1.22, 0.62), paint)
	_box(n, Vector3(1.7, 0.09, 1.35), Vector3(0.0, 1.62, 0.05), Mats.flat(Color(0.92, 0.92, 0.9), 0.4))
	Scenery.blob(n, Vector3.ZERO, Vector2(2.2, 1.7), 0.5)

static func sari_sari(p: Node3D, at: Vector3, name_ := "ALING NENA'S STORE") -> void:
	var n := _node(p, at)
	var wall := Mats.pbr("plaster", Color(0.55, 0.8, 0.7), 0.8)
	_box(n, Vector3(3.4, 2.7, 2.0), Vector3(0, 1.35, 0), wall)
	_box(n, Vector3(2.4, 1.1, 0.05), Vector3(0, 1.45, 1.0), _flat(Color(0.12, 0.09, 0.07)))
	for i in 9:
		_box(n, Vector3(0.025, 1.1, 0.025), Vector3(-1.2 + i * 0.3, 1.45, 1.06), Mats.flat(Color(0.5, 0.5, 0.52), 0.4, 0.8))
	for row in 2:
		for i in 10:
			_box(n, Vector3(0.14, 0.2, 0.06), Vector3(-1.08 + i * 0.24, 1.2 + row * 0.42, 1.03), _flat(Color.from_hsv(fmod(i * 0.17 + row * 0.3, 1.0), 0.75, 0.85), 0.4))
	_box(n, Vector3(2.6, 0.08, 0.35), Vector3(0, 0.86, 1.15), Mats.pbr("wood", Color.WHITE, 1.0))
	for i in 8:
		_box(n, Vector3(0.44, 0.05, 0.95), Vector3(-1.54 + i * 0.44, 2.27, 1.4), _flat(Color(0.82, 0.08, 0.07) if i % 2 == 0 else Color(0.95, 0.95, 0.92)), Vector3(0.38, 0, 0))
	_box(n, Vector3(3.7, 0.1, 2.3), Vector3(0, 2.8, 0), Mats.pbr("rust", Color(0.75, 0.75, 0.75), 0.8, 0.6, 0.4))
	_box(n, Vector3(3.0, 0.42, 0.06), Vector3(0, 3.1, 0.95), _flat(Color(0.95, 0.75, 0.08)))
	Scenery.text(n, name_, Vector3(0, 3.1, 1.0), 0.24, Color(0.5, 0.03, 0.03))

static func nipa_hut(p: Node3D, at: Vector3, yaw := 0.0) -> void:
	var n := _node(p, at, yaw)
	var bamboo := Mats.pbr("wood", Color(0.9, 0.75, 0.45), 1.4)
	var thatch := Mats.pbr("fabric", Color(0.55, 0.43, 0.2), 1.2)
	for x in [-1.2, 1.2]:
		for z in [-0.8, 0.8]:
			_cyl(n, 0.08, 1.0, Vector3(x, 0.5, z), bamboo)
	_box(n, Vector3(2.9, 0.12, 2.1), Vector3(0, 1.0, 0), bamboo)
	_box(n, Vector3(2.6, 1.3, 1.8), Vector3(0, 1.7, 0), bamboo)
	_box(n, Vector3(0.6, 1.0, 0.02), Vector3(-0.5, 1.55, 0.92), _flat(Color(0.12, 0.08, 0.05)))
	_box(n, Vector3(0.6, 0.5, 0.02), Vector3(0.6, 1.8, 0.92), _flat(Color(0.12, 0.08, 0.05)))
	_roof(n, 2.7, 1.9, 1.35, Vector3(0, 2.35, 0), thatch, 0.45)
	for i in 4:
		_box(n, Vector3(0.6, 0.06, 0.05), Vector3(-0.5, 0.15 + i * 0.24, 1.35 - i * 0.12), bamboo)

static func heritage_house(p: Node3D, at: Vector3, width := 3.6, tint := Color(0.92, 0.82, 0.6)) -> void:
	var n := _node(p, at)
	_box(n, Vector3(width, 2.2, 2.0), Vector3(0, 1.1, 0), Mats.pbr("concrete", Color(0.75, 0.68, 0.55), 1.1))
	_box(n, Vector3(width + 0.3, 2.0, 2.3), Vector3(0, 3.2, 0), Mats.pbr("plaster", tint, 0.7))
	var dark := _flat(Color(0.25, 0.13, 0.07), 0.6)
	var capiz := Mats.flat(Color(0.95, 0.92, 0.78), 0.35, 0.1, 0.15)
	var cols := int(width / 1.1)
	for i in cols:
		var x := -width / 2 + (i + 0.5) * width / cols
		_box(n, Vector3(0.82, 1.2, 0.05), Vector3(x, 3.2, 1.16), capiz)
		for k in 4:
			_box(n, Vector3(0.025, 1.2, 0.02), Vector3(x - 0.3 + k * 0.2, 3.2, 1.2), dark)
		for k in 5:
			_box(n, Vector3(0.82, 0.025, 0.02), Vector3(x, 2.65 + k * 0.28, 1.2), dark)
		_box(n, Vector3(0.6, 1.3, 0.05), Vector3(x, 0.75, 1.02), dark)
	_box(n, Vector3(width + 0.5, 0.14, 2.5), Vector3(0, 2.2, 0), dark)
	_roof(n, width + 0.3, 2.3, 0.9, Vector3(0, 4.2, 0), Mats.pbr("brick", Color(0.85, 0.45, 0.3), 2.0), 0.35)

static func church(p: Node3D, at: Vector3) -> void:
	var n := _node(p, at)
	var stone := Mats.pbr("concrete", Color(0.82, 0.73, 0.57), 0.6)
	var dark := _flat(Color(0.2, 0.12, 0.07))
	_box(n, Vector3(6.0, 6.0, 2.0), Vector3(0, 3.0, 0), stone)
	_roof(n, 6.0, 2.0, 2.0, Vector3(0, 6.0, 0), stone, 0.1)
	_box(n, Vector3(2.4, 9.0, 2.4), Vector3(4.2, 4.5, 0), stone)
	_cyl(n, 1.3, 1.6, Vector3(4.2, 9.8, 0), stone, Vector3.ZERO, 0.05)
	for y in [2.6, 4.6]:
		_box(n, Vector3(6.3, 0.18, 2.2), Vector3(0, y, 0), stone)
	for x in [-2.6, -1.0, 1.0, 2.6]:
		_box(n, Vector3(0.3, 6.0, 0.2), Vector3(x, 3.0, 1.05), stone)
	_box(n, Vector3(1.4, 2.2, 0.06), Vector3(0, 1.1, 1.04), dark)
	_cyl(n, 0.7, 0.06, Vector3(0, 2.2, 1.04), dark, Vector3(PI / 2, 0, 0))
	_cyl(n, 0.55, 0.06, Vector3(0, 5.4, 1.04), Mats.flat(Color(0.3, 0.45, 0.7), 0.2, 0.5), Vector3(PI / 2, 0, 0))
	for y in [5.2, 7.4]:
		_box(n, Vector3(0.7, 1.0, 0.06), Vector3(4.2, y, 1.24), dark)
	_box(n, Vector3(0.12, 0.9, 0.12), Vector3(0, 8.4, 0), dark)
	_box(n, Vector3(0.55, 0.12, 0.12), Vector3(0, 8.55, 0), dark)

static func stone_wall(p: Node3D, at: Vector3, length: float, height := 3.2) -> void:
	var stone := Mats.pbr("brick", Color(0.62, 0.55, 0.45), 0.7)
	var cap := Mats.pbr("concrete", Color(0.6, 0.55, 0.45), 0.8)
	_box(p, Vector3(length, height, 0.9), at + Vector3(0, height / 2, 0), stone)
	_box(p, Vector3(length + 0.1, 0.2, 1.05), at + Vector3(0, height, 0), cap)
	for i in int(length / 0.9):
		_box(p, Vector3(0.45, 0.4, 0.9), at + Vector3(-length / 2 + 0.45 + i * 0.9, height + 0.3, 0), cap)

static func bangka(p: Node3D, at: Vector3, yaw := 0.0, color := Color(0.1, 0.4, 0.75)) -> void:
	var n := _node(p, at, yaw)
	var prof := PackedVector2Array([Vector2(-2.0, 0.55), Vector2(-1.4, 0.05), Vector2(1.4, 0.05), Vector2(2.3, 0.75)])
	Scenery.mesh(n, Scenery.extrude(prof, 0.6, 0.08), Mats.flat(color, 0.4), Vector3.ZERO)
	_box(n, Vector3(2.8, 0.1, 0.66), Vector3(0, 0.55, 0), Mats.flat(Color(0.95, 0.94, 0.9), 0.5))
	var bamboo := _flat(Color(0.75, 0.62, 0.32))
	for x in [-0.8, 0.7]:
		_box(n, Vector3(0.08, 0.08, 3.2), Vector3(x, 0.65, 0), bamboo)
	for z in [-1.55, 1.55]:
		_box(n, Vector3(3.2, 0.1, 0.1), Vector3(0, 0.2, z), bamboo)
		for x in [-0.8, 0.7]:
			_box(n, Vector3(0.05, 0.45, 0.05), Vector3(x, 0.42, z), bamboo)
	for x in [-0.5, 0.5]:
		_box(n, Vector3(0.05, 0.8, 0.05), Vector3(x, 0.95, 0), bamboo)
	_box(n, Vector3(1.4, 0.06, 0.75), Vector3(0, 1.38, 0), _flat(Color(0.85, 0.15, 0.1)))

static func _containers(p: Node3D, at: Vector3) -> void:
	var cols := [Color(0.55, 0.12, 0.08), Color(0.08, 0.28, 0.45), Color(0.75, 0.5, 0.08), Color(0.12, 0.38, 0.24)]
	for i in 3:
		for k in 2 - (i % 2):
			var c := at + Vector3(i * 2.7, 0.7 + k * 1.4, 0)
			_box(p, Vector3(2.6, 1.35, 1.3), c, Mats.pbr("metal", cols[(i + k * 2) % 4], 0.8, 0.6, 0.3))
			for r in 9:
				_box(p, Vector3(0.06, 1.2, 0.02), c + Vector3(-1.15 + r * 0.29, 0, 0.67), _flat(cols[(i + k * 2) % 4] * 0.7))

static func _crane(p: Node3D, at: Vector3) -> void:
	var y := Mats.flat(Color(0.92, 0.66, 0.05), 0.5, 0.3)
	_box(p, Vector3(0.45, 9.0, 0.45), at + Vector3(0, 4.5, 0), y)
	_box(p, Vector3(7.0, 0.35, 0.35), at + Vector3(2.2, 9.0, 0), y)
	_box(p, Vector3(0.04, 3.4, 0.04), at + Vector3(4.8, 7.2, 0), _flat(Color(0.1, 0.1, 0.1)))
	_box(p, Vector3(0.9, 0.6, 0.8), at + Vector3(4.8, 5.3, 0), _flat(Color(0.2, 0.35, 0.5)))
	_box(p, Vector3(1.2, 0.9, 0.8), at + Vector3(-1.3, 8.9, 0), _flat(Color(0.3, 0.3, 0.33)))

static func _water(p: Node3D, z_near: float, color: Color) -> void:
	_box(p, Vector3(90, 0.02, 30), Vector3(0, 0.02, z_near - 15.0), Mats.flat(color, 0.06, 0.55))

static func _mountain(p: Node3D, at: Vector3, radius: float, height: float, color: Color, snow := false, flat_top := 0.04) -> void:
	_cyl(p, radius, height, at + Vector3(0, height / 2, 0), _flat(color, 1.0), Vector3.ZERO, radius * flat_top)
	if snow:
		var k := 0.34
		_cyl(p, radius * (k + flat_top * (1.0 - k)) * 1.02, height * k, at + Vector3(0, height * (1.0 - k / 2) + 0.03, 0), _flat(Color(0.94, 0.96, 1.0), 0.7), Vector3.ZERO, radius * flat_top * 1.02)

static func _poles(p: Node3D, z: float) -> void:
	var wood := _flat(Color(0.3, 0.24, 0.18))
	var wire := _flat(Color(0.04, 0.04, 0.05))
	for i in 5:
		var x := -12.0 + i * 6.0
		_cyl(p, 0.1, 6.2, Vector3(x, 3.1, z), wood)
		_box(p, Vector3(0.9, 0.08, 0.08), Vector3(x, 5.9, z), wood)
		_box(p, Vector3(0.3, 0.45, 0.25), Vector3(x + 0.15, 4.9, z + 0.1), _flat(Color(0.5, 0.52, 0.55), 0.4))
	for k in 5:
		for i in 4:
			var x := -9.0 + i * 6.0
			_box(p, Vector3(6.0, 0.015, 0.015), Vector3(x, 5.9 - k * 0.22 - 0.1 * (i % 2), z + (k - 2) * 0.12), wire, Vector3(0, 0, 0.02 * ((k + i) % 3 - 1)))

static func _hoop(p: Node3D, at: Vector3) -> void:
	_cyl(p, 0.07, 3.1, at + Vector3(0, 1.55, 0), Mats.flat(Color(0.4, 0.42, 0.45), 0.4, 0.7))
	_box(p, Vector3(1.3, 0.85, 0.06), at + Vector3(0, 3.3, 0.1), _flat(Color(0.95, 0.95, 0.95), 0.4))
	_box(p, Vector3(0.5, 0.36, 0.02), at + Vector3(0, 3.2, 0.14), _flat(Color(0.8, 0.15, 0.1)))
	var t := TorusMesh.new()
	t.inner_radius = 0.2
	t.outer_radius = 0.235
	Scenery.mesh(p, t, _flat(Color(0.95, 0.4, 0.02), 0.4), at + Vector3(0, 3.05, 0.4))

static func _tower(p: Node3D, at: Vector3, w: float, h: float, tint: Color, seed_: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	_box(p, Vector3(w, h, w * 0.7), at + Vector3(0, h / 2, 0), Mats.flat(tint, 0.12, 0.65))
	var rib := _flat(Color(0.82, 0.83, 0.85), 0.5)
	for i in int(h / 0.9):
		_box(p, Vector3(w + 0.06, 0.07, w * 0.7 + 0.06), at + Vector3(0, 0.6 + i * 0.9, 0), rib)
	for i in 3:
		_box(p, Vector3(0.09, h, 0.05), at + Vector3(-w / 2 + (i + 1) * w / 4, h / 2, w * 0.36), rib)
	_box(p, Vector3(w * 0.4, r.randf_range(0.4, 1.2), w * 0.3), at + Vector3(0, h + 0.3, 0), rib)

static func _train(p: Node3D, z: float) -> void:
	var con := Mats.pbr("concrete", Color(0.75, 0.75, 0.73), 0.6)
	for i in 7:
		_box(p, Vector3(0.7, 4.0, 0.7), Vector3(-18 + i * 6, 2.0, z), con)
	_box(p, Vector3(44, 0.6, 2.0), Vector3(0, 4.3, z), con)
	var train := _node(p, Vector3(-9, 4.6, z))
	for c in 3:
		var x := c * 4.3
		_box(train, Vector3(4.1, 1.35, 1.5), Vector3(x, 0.68, 0), Mats.flat(Color(0.85, 0.86, 0.88), 0.3, 0.5))
		_box(train, Vector3(4.12, 0.22, 1.52), Vector3(x, 0.38, 0), _flat(Color(0.05, 0.3, 0.72), 0.4))
		for w in 5:
			_box(train, Vector3(0.55, 0.5, 0.02), Vector3(x - 1.6 + w * 0.8, 0.92, 0.76), Mats.flat(Color(0.2, 0.3, 0.42), 0.1, 0.7))
	var tw := train.create_tween().set_loops()
	tw.tween_property(train, "position:x", 24.0, 9.0)
	tw.tween_property(train, "position:x", -34.0, 0.0)
	tw.tween_interval(4.0)

static func _snowfall(p: Node3D) -> void:
	var fall := CPUParticles3D.new()
	fall.amount = 260
	fall.lifetime = 6.0
	fall.preprocess = 6.0
	fall.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(12, 0.2, 7)
	fall.position = Vector3(0, 7, 2)
	fall.direction = Vector3(0.2, -1, 0)
	fall.spread = 10.0
	fall.initial_velocity_min = 0.9
	fall.initial_velocity_max = 1.4
	fall.gravity = Vector3(0, -0.05, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.95, 0.97, 1.0)
	q.material = m
	fall.mesh = q
	p.add_child(fall)

# ------------------------------------------------------------------ backdrops

## Builds the scenery of a place behind the action. "near" is the z of the closest row;
## everything else is further away. compact leaves out very distant and wide pieces.
static func backdrop(world: Node3D, id: String, near: float, origin := Vector3.ZERO, compact := false, damaged := false) -> Node3D:
	var n := _node(world, origin + Vector3(0, 0, near))
	n.name = "place_" + id
	var far := not compact
	match id:
		"intramuros":
			stone_wall(n, Vector3(-9.0, 0, -1.0), 9.0)
			stone_wall(n, Vector3(9.0, 0, -1.0), 9.0)
			for x in [-3.9, 3.9]:
				_box(n, Vector3(1.2, 4.6, 1.2), Vector3(x, 2.3, -1.0), Mats.pbr("brick", Color(0.6, 0.53, 0.43), 0.7))
				_cyl(n, 0.75, 0.9, Vector3(x, 5.0, -1.0), Mats.pbr("concrete", Color(0.6, 0.55, 0.45), 0.8), Vector3.ZERO, 0.05)
			_box(n, Vector3(6.6, 0.8, 1.0), Vector3(0, 4.2, -1.0), Mats.pbr("brick", Color(0.62, 0.55, 0.45), 0.7))
			church(n, Vector3(-4.0, 0, -10.0))
			heritage_house(n, Vector3(3.2, 0, -7.0))
			heritage_house(n, Vector3(8.4, 0, -8.0), 4.2, Color(0.72, 0.85, 0.82))
			heritage_house(n, Vector3(-11.0, 0, -7.0), 4.0, Color(0.95, 0.7, 0.55))
			flag(n, Vector3(5.2, 0, 0.2), 5.0)
			palm(n, Vector3(-6.6, 0, 0.3), 4.6, -0.1)
		"metro":
			jeepney(n, Vector3(-4.2, 0, 0.0), 0.12)
			tricycle(n, Vector3(4.6, 0, 0.3), PI - 0.2)
			heritage_house(n, Vector3(8.6, 0, -4.0), 3.6, Color(0.8, 0.82, 0.86))
			sari_sari(n, Vector3(1.2, 0, -3.5), "JAY'S CARINDERIA")
			_train(n, -7.5)
			var cols := [Color(0.18, 0.3, 0.45), Color(0.3, 0.42, 0.5), Color(0.2, 0.24, 0.32), Color(0.35, 0.4, 0.42)]
			for i in 8:
				_tower(n, Vector3(-15.0 + i * 4.3, 0, -13.0 - (i % 3) * 3.0), 2.4 + (i % 2) * 0.6, 8.0 + float((i * 5) % 7) * 1.3, cols[i % 4], i + 4)
			flag(n, Vector3(-7.6, 0, -1.0), 5.0)
		"barangay":
			sari_sari(n, Vector3(-4.6, 0, -2.0))
			sari_sari(n, Vector3(6.4, 0, -3.0), "KUYA BOY'S BAKERY")
			heritage_house(n, Vector3(1.2, 0, -5.5), 3.8, Color(0.6, 0.75, 0.92))
			heritage_house(n, Vector3(-9.6, 0, -5.0), 3.4, Color(0.95, 0.66, 0.66))
			heritage_house(n, Vector3(11.0, 0, -5.5), 3.4, Color(0.95, 0.86, 0.45))
			tricycle(n, Vector3(2.8, 0, 0.2), -0.3, Color(0.75, 0.1, 0.08))
			_hoop(n, Vector3(-1.4, 0, -1.6))
			_poles(n, -0.9)
			banana(n, Vector3(-7.2, 0, -0.4))
			banana(n, Vector3(9.2, 0, -0.6))
			Scenery.text(n, "BARANGAY SAN ROQUE  •  MABUHAY!", Vector3(0.4, 4.45, -0.85), 0.34, Color(0.98, 0.85, 0.2))
			if far:
				for i in 5:
					palm(n, Vector3(-13.0 + i * 6.5, 0, -9.0), 6.0 + (i % 2), 0.1 if i % 2 else -0.12)
		"mayon":
			nipa_hut(n, Vector3(-6.0, 0, -2.0), 0.3)
			nipa_hut(n, Vector3(6.4, 0, -3.0), -0.35)
			nipa_hut(n, Vector3(1.6, 0, -8.0), 0.1)
			for x in [-10.0, -8.2, -3.0, 3.4, 9.0, 11.6]:
				palm(n, Vector3(x, 0, -2.5 - fmod(absf(x), 3.0)), 4.6 + fmod(absf(x), 2.0), 0.14 if x > 0 else -0.14)
			banana(n, Vector3(-3.6, 0, -0.8))
			banana(n, Vector3(4.2, 0, -0.6))
			for i in 4:
				_box(n, Vector3(30, 0.03, 1.1), Vector3(0, 0.03, -4.5 - i * 1.7), _flat(Color(0.3, 0.52, 0.16) if i % 2 else Color(0.42, 0.6, 0.2)))
			if far:
				_mountain(n, Vector3(-3.0, 0, -34.0), 19.0, 15.0, Color(0.2, 0.32, 0.34))
				Scenery.smoke(n, Vector3(-3.0, 15.2, -34.0), 3.0)
		"port":
			_containers(n, Vector3(-10.5, 0, -1.0))
			_containers(n, Vector3(5.6, 0, -2.0))
			_crane(n, Vector3(-4.2, 0, -4.0))
			flag(n, Vector3(3.6, 0, 0.2), 4.6)
			Scenery.text(n, "BATANGAS BAY TERMINAL", Vector3(1.0, 2.9, -2.6), 0.36, Color(0.95, 0.95, 0.9))
			_box(n, Vector3(5.2, 0.6, 0.1), Vector3(1.0, 2.9, -2.67), _flat(Color(0.05, 0.22, 0.45)))
			for x in [-1.4, 3.4]:
				_box(n, Vector3(0.12, 2.9, 0.12), Vector3(x, 1.45, -2.67), _flat(Color(0.4, 0.42, 0.45)))
			if far:
				_water(n, -6.0, Color(0.05, 0.3, 0.45))
				bangka(n, Vector3(-1.0, 0.0, -10.0), 0.2)
				bangka(n, Vector3(6.0, 0.0, -14.0), -0.3, Color(0.85, 0.2, 0.1))
				for i in 4:
					_mountain(n, Vector3(-24.0 + i * 16.0, 0, -36.0), 11.0, 4.5 + (i % 2) * 2.0, Color(0.14, 0.28, 0.3), false, 0.2)
		"terraces":
			for step in 7:
				var z := -5.0 - step * 2.4
				for side in [-1.0, 1.0]:
					var x: float = side * (10.0 + step * 0.4)
					_box(n, Vector3(14.0 - step, 0.85, 2.6), Vector3(x, 0.42 + step * 0.8, z), Mats.pbr("concrete", Color(0.45, 0.4, 0.32), 1.4))
					_box(n, Vector3(14.0 - step, 0.1, 2.6), Vector3(x, 0.9 + step * 0.8, z), _flat(Color(0.3 + 0.04 * (step % 2), 0.55, 0.15)))
				_box(n, Vector3(9.0, 0.5, 2.4), Vector3(0, 0.1 + step * 0.45, z - 1.0), _flat(Color(0.26 + 0.05 * (step % 2), 0.5, 0.14)))
			for i in 8:
				var x := -11.0 + i * 3.2
				pine(n, Vector3(x, 0, -1.5 - (i % 3)), 3.2 + (i % 3) * 0.6)
			nipa_hut(n, Vector3(-4.0, 0.9, -8.0), 0.3)
			if far:
				for i in 4:
					_mountain(n, Vector3(-27.0 + i * 18.0, 0, -36.0), 14.0, 11.0 + (i % 2) * 4.0, Color(0.14, 0.3, 0.2))
		"island":
			for x in [-9.0, -5.4, 5.0, 8.8]:
				palm(n, Vector3(x, 0, -0.8 - fmod(absf(x), 2.0)), 4.4 + fmod(absf(x), 1.5), 0.2 if x > 0 else -0.2)
			nipa_hut(n, Vector3(-7.4, 0, -3.0), 0.4)
			_box(n, Vector3(30, 0.04, 2.0), Vector3(0, 0.03, -3.6), _flat(Color(0.86, 0.77, 0.55), 0.95))
			bangka(n, Vector3(2.6, 0.02, -3.6), 0.15, Color(0.95, 0.65, 0.05))
			if far:
				_water(n, -4.6, Color(0.03, 0.55, 0.58))
				var rock := Mats.pbr("concrete", Color(0.52, 0.55, 0.52), 0.25)
				for e in [[-11.0, -18.0, 3.2, 8.0], [-3.5, -26.0, 4.5, 11.0], [6.5, -20.0, 2.6, 6.5], [14.0, -28.0, 4.0, 9.0]]:
					_cyl(n, e[2], e[3], Vector3(e[0], e[3] / 2, e[1]), rock, Vector3.ZERO, e[2] * 0.5)
					_ball(n, e[2] * 0.75, Vector3(e[0], e[3], e[1]), _flat(Color(0.08, 0.32, 0.13)), Vector3(1.0, 0.7, 1.0))
				bangka(n, Vector3(-6.0, 0.0, -11.0), -0.4)
		"japan":
			var red := Mats.flat(Color(0.75, 0.09, 0.05), 0.5)
			for x in [-2.6, 2.6]:
				_cyl(n, 0.2, 4.2, Vector3(x, 2.1, -1.5), red)
			_box(n, Vector3(7.0, 0.32, 0.45), Vector3(0, 4.35, -1.5), red)
			_box(n, Vector3(5.6, 0.22, 0.3), Vector3(0, 3.7, -1.5), red)
			var wood := Mats.pbr("wood", Color(0.45, 0.32, 0.25), 1.0)
			var tile := _flat(Color(0.14, 0.17, 0.22), 0.5)
			for x in [-9.5, -5.6, 5.6, 9.5]:
				_box(n, Vector3(3.2, 2.6, 2.0), Vector3(x, 1.3, -4.0), wood)
				for k in 3:
					_box(n, Vector3(0.7, 1.2, 0.04), Vector3(x - 0.9 + k * 0.9, 1.2, -2.98), Mats.flat(Color(0.97, 0.93, 0.8), 0.6, 0.0, 0.35))
				_roof(n, 3.2, 2.0, 1.0, Vector3(x, 2.6, -4.0), tile, 0.55)
				_ball(n, 0.18, Vector3(x + 1.4, 2.1, -2.8), Mats.flat(Color(1.0, 0.25, 0.1), 0.6, 0.0, 0.9), Vector3(1, 1.35, 1))
			for i in 5:
				var y := 1.4 + i * 1.6
				var w := 3.6 - i * 0.4
				_box(n, Vector3(w * 0.7, 1.2, w * 0.7), Vector3(1.0, y, -11.0), red)
				_roof(n, w, w * 0.7, 0.45, Vector3(1.0, y + 0.6, -11.0), tile, 0.5)
			_cyl(n, 0.08, 1.6, Vector3(1.0, 9.4, -11.0), Mats.flat(Color(0.8, 0.65, 0.2), 0.3, 0.8))
			for x in [-7.6, -3.8, 4.0, 7.8]:
				_cyl(n, 0.16, 1.8, Vector3(x, 0.9, -1.2), _flat(Color(0.25, 0.15, 0.12)))
				for k in 7:
					_ball(n, 0.6, Vector3(x + cos(k * 0.9) * 0.7, 2.3 + sin(k * 1.7) * 0.4, -1.2 + sin(k * 0.9) * 0.4), _flat(Color(0.98, 0.66 + 0.03 * (k % 3), 0.77)))
			if far:
				_mountain(n, Vector3(-9.0, 0, -36.0), 20.0, 14.0, Color(0.24, 0.32, 0.46), true, 0.08)
		"desert":
			var sand := _flat(Color(0.82, 0.66, 0.42), 1.0)
			var mud := Mats.pbr("plaster", Color(0.85, 0.63, 0.4), 0.8)
			for e in [[-8.0, 2.8], [-4.4, 2.2], [3.8, 3.4], [8.2, 2.6], [12.0, 3.0]]:
				_box(n, Vector3(3.2, e[1], 2.4), Vector3(e[0], e[1] / 2, -3.0), mud)
				_box(n, Vector3(3.35, 0.25, 2.55), Vector3(e[0], e[1], -3.0), mud)
				_box(n, Vector3(0.75, 1.5, 0.04), Vector3(e[0] - 0.6, 0.75, -1.78), _flat(Color(0.2, 0.3, 0.36)))
				_box(n, Vector3(0.6, 0.6, 0.04), Vector3(e[0] + 0.7, e[1] - 0.9, -1.78), _flat(Color(0.18, 0.12, 0.08)))
			_ball(n, 1.1, Vector3(3.8, 3.4, -3.0), mud, Vector3(1, 0.85, 1))
			for x in [-6.2, 0.8, 6.0]:
				palm(n, Vector3(x, 0, -1.4 - fmod(absf(x), 2.0)), 4.2, 0.1)
			for i in 3:
				_box(n, Vector3(1.6, 0.05, 1.0), Vector3(-2.0 + i * 2.0, 2.3, -1.6), _flat([Color(0.7, 0.15, 0.1), Color(0.1, 0.35, 0.55), Color(0.8, 0.55, 0.1)][i]), Vector3(0.3, 0, 0))
			if far:
				for i in 7:
					_ball(n, 7.0, Vector3(-30.0 + i * 10.0, -0.5, -18.0 - (i % 3) * 6.0), sand, Vector3(1.4, 0.42 + 0.14 * (i % 2), 1.0))
		"alpine":
			var snow := _flat(Color(0.92, 0.94, 0.98), 0.8)
			for x in [-7.0, 6.6]:
				_box(n, Vector3(3.8, 1.4, 2.4), Vector3(x, 0.7, -4.0), Mats.pbr("concrete", Color(0.55, 0.55, 0.55), 1.0))
				_box(n, Vector3(4.0, 1.6, 2.6), Vector3(x, 2.2, -4.0), Mats.pbr("wood", Color(0.75, 0.5, 0.32), 1.0))
				_box(n, Vector3(4.2, 0.1, 0.5), Vector3(x, 2.0, -2.55), _flat(Color(0.3, 0.18, 0.1)))
				for k in 3:
					_box(n, Vector3(0.65, 0.75, 0.04), Vector3(x - 1.2 + k * 1.2, 2.35, -2.68), Mats.flat(Color(1.0, 0.8, 0.45), 0.4, 0.0, 0.8))
				_roof(n, 4.0, 2.6, 1.6, Vector3(x, 3.0, -4.0), snow, 0.6)
			for i in 11:
				var x := -13.0 + i * 2.6
				if absf(x) > 2.0:
					pine(n, Vector3(x, 0, -1.0 - float((i * 3) % 4)), 3.0 + (i % 3) * 0.7, true)
			for i in 8:
				_ball(n, 0.9, Vector3(-10.0 + i * 2.9, -0.15, 0.2), snow, Vector3(1.5, 0.45, 1.0))
			_snowfall(n)
			if far:
				for i in 4:
					_mountain(n, Vector3(-27.0 + i * 18.0, 0, -36.0), 15.0, 13.0 + (i % 2) * 6.0, Color(0.3, 0.36, 0.48), true)
		"europe":
			var cols := [Color(0.9, 0.62, 0.45), Color(0.93, 0.83, 0.55), Color(0.62, 0.76, 0.82), Color(0.82, 0.5, 0.48), Color(0.7, 0.8, 0.62)]
			var x := -13.0
			for i in 9:
				if i == 4:
					x += 3.0
					continue
				var w := 2.3 + (i % 3) * 0.3
				var h := 3.6 + ((i * 2) % 3) * 0.7
				var c := Vector3(x + w / 2, 0, -3.5)
				_box(n, Vector3(w, h, 2.2), c + Vector3(0, h / 2, 0), Mats.pbr("plaster", cols[i % 5], 0.7))
				_roof(n, w, 2.2, 1.3, c + Vector3(0, h, 0), Mats.pbr("brick", Color(0.65, 0.3, 0.22), 2.0), 0.08)
				for f in int(h / 1.25):
					for k in 2:
						var p := c + Vector3(-w / 4 + k * w / 2, 0.9 + f * 1.25, 1.12)
						_box(n, Vector3(0.55, 0.8, 0.04), p, _flat(Color(0.96, 0.95, 0.9)))
						_box(n, Vector3(0.45, 0.7, 0.02), p + Vector3(0, 0, 0.025), Mats.flat(Color(0.18, 0.25, 0.34), 0.1, 0.6))
				x += w + 0.05
			var stone := Mats.pbr("concrete", Color(0.8, 0.75, 0.65), 0.7)
			_box(n, Vector3(2.4, 8.5, 2.0), Vector3(0.3, 4.25, -8.0), stone)
			_cyl(n, 1.6, 2.4, Vector3(0.3, 9.7, -8.0), _flat(Color(0.2, 0.42, 0.38), 0.4), Vector3.ZERO, 0.02)
			_cyl(n, 0.75, 0.08, Vector3(0.3, 7.2, -6.97), _flat(Color(0.97, 0.96, 0.9)), Vector3(PI / 2, 0, 0))
			_box(n, Vector3(0.06, 0.55, 0.02), Vector3(0.3, 7.42, -6.9), _flat(Color.BLACK))
			_box(n, Vector3(0.4, 0.06, 0.02), Vector3(0.48, 7.2, -6.9), _flat(Color.BLACK))
			for lx in [-3.0, 3.4]:
				Scenery.lamp(n, Vector3(lx, 0, -0.6), false)
	if damaged:
		for i in 4:
			Scenery.rubble(n, Vector3(-9.0 + i * 6.0, 0, 0.8), 1.3, 14, i + 11)
		Scenery.smoke(n, Vector3(7.0, 3.0, -6.0), 2.4)
	# distant scenery never needs to cast shadows; this keeps phones fast
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

# ------------------------------------------------------------------ desk decorations

## Adds the owned and displayed decorations to a desk (top surface at y = 0.92).
static func decorate(desk: Node3D, width: float) -> void:
	var on: Dictionary = Save.data.desk
	var hw := width / 2.0
	var top := 0.92
	if on.get("flag", false):
		flag(desk, Vector3(-hw + 0.08, top, -0.27), 0.42, 0.17)
		_cyl(desk, 0.05, 0.02, Vector3(-hw + 0.08, top + 0.01, -0.27), Mats.flat(Color(0.6, 0.5, 0.2), 0.3, 0.8))
	if on.get("mug", false):
		var at := Vector3(-hw + 0.56, top, -0.2)
		_cyl(desk, 0.045, 0.1, at + Vector3(0, 0.05, 0), _flat(Color(0.95, 0.94, 0.9), 0.25))
		_cyl(desk, 0.038, 0.005, at + Vector3(0, 0.102, 0), _flat(Color(0.18, 0.09, 0.04), 0.2))
		var t := TorusMesh.new()
		t.inner_radius = 0.022
		t.outer_radius = 0.032
		Scenery.mesh(desk, t, _flat(Color(0.95, 0.94, 0.9), 0.25), at + Vector3(0.052, 0.052, 0), Vector3(PI / 2, 0, 0))
	if on.get("plant", false):
		var at := Vector3(hw - 0.13, top, -0.24)
		_cyl(desk, 0.05, 0.1, at + Vector3(0, 0.05, 0), _flat(Color(0.66, 0.32, 0.18)), Vector3.ZERO, 0.07)
		for i in 9:
			_leaf(desk, at + Vector3(0, 0.1, 0), 0.17, 0.07, i * 0.7, 0.2, Color(0.16, 0.45, 0.17))
	if on.get("fan", false):
		var at := Vector3(-hw * 0.42, top, -0.25)
		var shell := _flat(Color(0.25, 0.55, 0.75), 0.4)
		_cyl(desk, 0.075, 0.025, at + Vector3(0, 0.012, 0), shell)
		_cyl(desk, 0.014, 0.16, at + Vector3(0, 0.09, 0), shell)
		var t := TorusMesh.new()
		t.inner_radius = 0.108
		t.outer_radius = 0.118
		Scenery.mesh(desk, t, shell, at + Vector3(0, 0.27, 0.02), Vector3(PI / 2, 0, 0))
		var blades := _node(desk, at + Vector3(0, 0.27, 0.02))
		for i in 3:
			_box(blades, Vector3(0.045, 0.1, 0.006), Vector3(sin(i * TAU / 3), cos(i * TAU / 3), 0) * 0.05, _flat(Color(0.85, 0.9, 0.95), 0.3), Vector3(0, 0, -i * TAU / 3))
		_ball(blades, 0.022, Vector3.ZERO, shell)
		var tw := blades.create_tween().set_loops()
		tw.tween_property(blades, "rotation:z", TAU, 0.6).from(0.0)
	if on.get("jeepney", false):
		var model := jeepney(desk, Vector3(hw * 0.4, top, -0.24), 0.25, Color(0.92, 0.65, 0.05), "BIYAHE")
		model.scale = Vector3.ONE * 0.065
	if on.get("nameplate", false):
		var at := Vector3(hw * 0.18, top, 0.28)
		_box(desk, Vector3(0.36, 0.09, 0.02), at + Vector3(0, 0.05, 0), _flat(Color(0.1, 0.07, 0.04), 0.4), Vector3(-0.3, 0, 0))
		var plate := Scenery.text(desk, "%s\n%s" % [str(Save.data.name).to_upper(), Ranks.title()], at + Vector3(0, 0.052, 0.015), 0.028, Color(0.98, 0.82, 0.35), Vector3(-0.3, 0, 0))
		plate.name = "nameplate"
		var emblem := Sprite3D.new()
		emblem.name = "rank_badge"
		emblem.texture = Ranks.texture(Ranks.index_of(Save.data.xp))
		emblem.pixel_size = 0.11 / 512.0
		emblem.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		emblem.position = at + Vector3(-0.235, 0.062, 0.015)
		emblem.rotation.x = -0.3
		desk.add_child(emblem)
	if on.get("parol", false):
		var at := Vector3(-hw + 0.1, 1.7, -0.2)
		var glow := Mats.flat(Color(1.0, 0.72, 0.12), 0.5, 0.0, 1.6)
		var red := Mats.flat(Color(0.95, 0.15, 0.1), 0.5, 0.0, 1.0)
		var star := PackedVector2Array()
		for i in 10:
			var r := 0.125 if i % 2 == 0 else 0.052
			star.append(Vector2(sin(i * TAU / 10), cos(i * TAU / 10)) * r)
		Scenery.mesh(desk, Scenery.extrude(star, 0.04, 0.005), glow, at)
		var t := TorusMesh.new()
		t.inner_radius = 0.125
		t.outer_radius = 0.14
		Scenery.mesh(desk, t, red, at, Vector3(PI / 2, 0, 0))
		for x in [-0.09, 0.09]:
			_box(desk, Vector3(0.015, 0.16, 0.005), at + Vector3(x, -0.17, 0), red)
		_box(desk, Vector3(0.005, 0.55, 0.005), at + Vector3(0, 0.44, 0), _flat(Color(0.2, 0.2, 0.22)))
