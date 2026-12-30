extends "res://src/games/base_game.gd"
## Border Patrol: inspect vehicles, passengers and cargo at an international crossing.

const MAKES := {"sedan": ["Vantor S4", "Ileri Lumen", "Cassia GT"], "van": ["Bruma Cargo", "Ostler V9"], "truck": ["Hauler HX", "Gorm 18T"], "pickup": ["Rook Ranger", "Terrano X"]}
const COLOURS := {"white": Color(0.82, 0.83, 0.84), "red": Color(0.45, 0.04, 0.04), "blue": Color(0.05, 0.14, 0.38), "black": Color(0.025, 0.025, 0.03), "silver": Color(0.45, 0.47, 0.5), "green": Color(0.06, 0.24, 0.13)}
const GOODS := {"furniture": 140, "machine parts": 220, "textiles": 90, "tinned food": 170, "ceramics": 120, "electronics": 80}
const CONTRABAND := ["military rifles", "sealed narcotics bricks", "protected wildlife crates", "untaxed medicine"]

var vehicle: Node3D
var cargo_node: Node3D
var dog: Node3D
var photo_vp: SubViewport
var extras: Array = []
var cargo_open := false
var xray_on := false
var uv_on := false
var scale_label: Label3D
var alert_label: Label3D
var barrier_arm: Node3D

func title() -> String: return "Border Patrol"

func rules(d: int) -> String:
	var t := "[color=#dbad4d][b]Today: %s[/b][/color]\n" % date(today())
	t += "• Licence and registration must be [b]unexpired[/b]; the licence photo must be the driver.\n"
	if d >= 2: t += "• Plate, VIN and colour must match the registration ([b]Database[/b]).\n"
	if d >= 3: t += "• Cargo must match the manifest. [b]Weigh[/b] it: more than 60 kg over the declared load is suspicious. Contraband means REFUSE.\n"
	if d >= 4: t += "• Smugglers build [b]hidden compartments[/b] — use the X-ray and the dog. Forged licences show no seal under UV.\n"
	if d >= 5: t += "• Every person must be on the passenger list. Plates on the [b]watch list[/b] must be refused.\n• Watch list today: [color=#ff8a80]%s[/color]\n" % ", ".join(PackedStringArray(watchlist()))
	return t + "\nSecondary inspection reveals everything, but only a few times per shift."

func facts() -> Array:
	var out := ["Today: %s" % date(today())]
	if day >= 5: out.append("Watch list: %s" % ", ".join(PackedStringArray(watchlist())))
	return out

func case_count(d: int) -> int: return mini(4 + d, 10)

func watchlist() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = day * 977
	var out := []
	for i in 2:
		out.append("BX-%03d" % r.randi_range(100, 999))
	return out

func build_world() -> void:
	spot = Vector3(-0.7, 0, 0.55)
	focus_body = Vector3(1.2, 1.05, -0.8)
	dist_body = 7.4
	base_pitch = 0.16
	Scenery.environment(world, mood(["day", "dusk", "overcast", "night"][(day - 1) % 4]))
	Scenery.ground(world, "asphalt", Vector2(70, 70), 0.3)
	var white := Mats.flat(Color(0.82, 0.82, 0.78), 0.8)
	var yellow := Mats.flat(Color(0.85, 0.65, 0.08), 0.7)
	for z in [-3.4, 1.5]:
		Scenery.box(world, Vector3(24, 0.008, 0.12), Vector3(0, 0.005, z), white)
	for i in 10:
		Scenery.box(world, Vector3(0.14, 0.009, 1.4), Vector3(3.9 + i * 0.3, 0.006, -0.9), yellow, Vector3(0, 0.6, 0))
	# canopy over the inspection lane
	var steel := Mats.pbr("metal", Color(0.55, 0.58, 0.62), 0.8, 0.4, 0.7)
	for x in [-5.0, 5.6]:
		Scenery.box(world, Vector3(0.3, 4.6, 0.3), Vector3(x, 2.3, -4.0), steel)
	Scenery.box(world, Vector3(11.6, 0.55, 2.6), Vector3(0.3, 4.75, -3.6), Mats.pbr("metal", Color(0.12, 0.2, 0.34), 0.7, 0.5, 0.4))
	Scenery.text(world, Places.sign_text("border", place) + "  •  LANE 2  •  SWITCH OFF ENGINE", Vector3(0.3, 4.75, -2.28), 0.2)
	for x in [-2.5, 3.0]:
		Scenery.box(world, Vector3(1.4, 0.06, 0.3), Vector3(x, 4.45, -3.0), Mats.flat(Color(1, 0.96, 0.85), 0.3, 0.0, 2.0))
		Scenery.omni(world, Vector3(x, 4.0, -1.8), Color(1.0, 0.94, 0.82), 0.7 if day % 4 == 0 else 0.3, 7.0)
	# booth
	var booth := Vector3(-6.4, 0, -3.7)   # clear of the lane
	Scenery.box(world, Vector3(1.9, 1.05, 1.7), booth + Vector3(0, 0.52, 0), Mats.pbr("plaster", Color(0.45, 0.55, 0.68), 0.8))
	Scenery.box(world, Vector3(1.75, 1.05, 1.55), booth + Vector3(0, 1.6, 0), Mats.glass(Color(0.5, 0.7, 0.85, 0.28)))
	Scenery.box(world, Vector3(2.15, 0.16, 1.95), booth + Vector3(0, 2.2, 0), steel)
	# barrier arm: stays down until a vehicle is cleared
	Scenery.box(world, Vector3(0.35, 1.1, 0.35), Vector3(5.6, 0.55, 0.8), yellow)
	barrier_arm = Node3D.new()
	barrier_arm.position = Vector3(5.6, 1.1, 0.8)
	world.add_child(barrier_arm)
	for i in 8:
		Scenery.box(barrier_arm, Vector3(0.07, 0.1, 0.45), Vector3(0, 0, -0.25 - i * 0.45), Mats.flat(Color(0.75, 0.08, 0.05) if i % 2 == 0 else Color.WHITE, 0.5))
	Scenery.barrier_line(world, Vector3(-9.0, 0, -4.9), 10)
	Scenery.fence(world, Vector3(0, 0, -7.0), 24.0)
	Places.backdrop(world, place, -9.5)
	for x in [-8.0, 8.0]:
		Scenery.lamp(world, Vector3(x, 0, -4.4), day % 4 in [0, 2])
	if day % 4 == 3:
		Scenery.rain(world)
	for i in 4:
		var cone := Vector3(-3.6 + i * 2.4, 0, 1.75)
		Scenery.cyl(world, 0.14, 0.5, cone + Vector3(0, 0.25, 0), Mats.flat(Color(0.95, 0.35, 0.03), 0.6), Vector3.ZERO, 0.02)
		Scenery.box(world, Vector3(0.34, 0.03, 0.34), cone + Vector3(0, 0.015, 0), Mats.flat(Color(0.05, 0.05, 0.05)))
	var r := RandomNumberGenerator.new()
	r.seed = day * 5
	for e in [[Vector3(-4.0, 0, -3.1), "guard", 0.8], [Vector3(4.8, 0, -3.4), "police", -0.6]]:
		var h := Human.create(Human.staff_spec(r, e[1]))
		h.position = e[0]
		h.rotation.y = e[2]
		world.add_child(h)
		Scenery.blob(world, e[0], Vector2(0.8, 0.7))
	scale_label = Scenery.text(world, "WEIGHBRIDGE", Vector3(3.9, 2.5, -3.3), 0.24, Color(0.4, 1.0, 0.5))
	scale_label.outline_size = 30
	alert_label = Scenery.text(world, "", Vector3(-1.0, 3.6, -2.3), 0.3, Color(1.0, 0.25, 0.15))
	alert_label.outline_size = 30
	_build_dog()

func _build_dog() -> void:
	dog = Node3D.new()
	world.add_child(dog)
	var fur := Mats.pbr("fabric", Color(0.36, 0.22, 0.1), 5.0, 0.95, 0.0, false)
	var dark := Mats.pbr("fabric", Color(0.08, 0.06, 0.04), 5.0, 0.95, 0.0, false)
	var cap := func(r: float, h: float, at: Vector3, rot: Vector3, m: Material):
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = h
		Scenery.mesh(dog, c, m, at, rot)
	cap.call(0.14, 0.66, Vector3(0, 0.48, 0), Vector3(0, 0, PI / 2), fur)
	cap.call(0.12, 0.34, Vector3(-0.05, 0.54, 0), Vector3(0, 0, PI / 2), dark)
	cap.call(0.085, 0.3, Vector3(0.33, 0.62, 0), Vector3(0, 0, -0.7), fur)
	Scenery.sphere(dog, 0.11, Vector3(0.43, 0.74, 0), fur)
	cap.call(0.05, 0.2, Vector3(0.54, 0.71, 0), Vector3(0, 0, PI / 2 - 0.15), dark)
	for z in [-0.065, 0.065]:
		Scenery.cyl(dog, 0.035, 0.12, Vector3(0.4, 0.87, z), dark, Vector3.ZERO, 0.004)
		for x in [-0.24, 0.24]:
			cap.call(0.042, 0.45, Vector3(x, 0.22, z * 1.4), Vector3.ZERO, fur)
	cap.call(0.035, 0.36, Vector3(-0.42, 0.55, 0), Vector3(0, 0, 1.0), dark)
	Scenery.blob(dog, Vector3.ZERO, Vector2(1.0, 0.5))
	dog.position = Vector3(-3.2, 0, -0.2)

func tools() -> Array:
	var t := [["docs", "Papers"], ["face", "Face"], ["ask", "Question"]]
	if day >= 2: t.append(["db", "Database"])
	t.append(["cargo", "Open Cargo"])
	if day >= 3:
		t.append(["weigh", "Weigh"])
		t.append(["k9", "K9 (%d)" % state.get("k9", 0)])
		t.append(["xray", "X-Ray"])
	if day >= 4: t.append(["uv", "UV"])
	t.append(["secondary", "Secondary (%d)" % state.get("secondary", 0)])
	return t

func truth() -> String:
	return "refuse" if not case.violations.is_empty() else "clear"

func decisions() -> Array:
	return [["refuse", "REFUSE", UI.BAD], ["clear", "CLEAR", UI.GOOD]]

func shift_start() -> void:
	state.k9 = supply_of(3 + (2 if Save.has("k9") else 0))
	state.secondary = supply_of(2)

func make_case(i: int) -> Dictionary:
	var spec := Human.random_spec(rng)
	var kind: String = pick(["sedan", "sedan", "van", "pickup", "truck"])
	var colour: String = pick(COLOURS.keys())
	var plate := "%s-%03d" % [pick(["KA", "LM", "RT", "VD", "OP"]), rng.randi_range(100, 999)]
	var vin := "%sX%05d" % [pick(["7HG", "3VW", "9BR", "5NP"]), rng.randi_range(10000, 99999)]
	var goods: String = pick(GOODS.keys())
	var declared: int = GOODS[goods] + rng.randi_range(-20, 30)
	var passengers := rng.randi_range(0, 2 if kind != "truck" else 1)
	var c := {"spec": spec, "name": random_name(spec.male), "kind": kind, "colour": colour, "plate": plate, "vin": vin, "make": pick(MAKES[kind]), "goods": goods,
		"declared": declared, "weight": declared + rng.randi_range(-25, 35), "passengers": passengers, "listed": passengers, "violations": [], "contraband": "", "hidden": "", "stowaway": false,
		"lic_exp": today() + rng.randi_range(30, 1200) * 86400, "reg_exp": today() + rng.randi_range(20, 400) * 86400, "genuine": true, "photo_spec": spec,
		"db_plate": plate, "db_vin": vin, "db_colour": colour}
	if rng.randf() < threat(0.5):
		var pool := ["lic", "reg", "photo"]
		if day >= 2: pool += ["plate", "vin", "colour"]
		if day >= 3: pool += ["contraband", "contraband", "contraband", "overweight"]
		if day >= 4: pool += ["hidden", "hidden", "hidden", "forged"]
		if day >= 5: pool += ["stowaway", "stowaway", "wanted"]
		match pick(pool):
			"lic":
				c.lic_exp = today() - rng.randi_range(1, 120) * 86400; c.violations.append("Driving licence expired on %s." % date(c.lic_exp))
			"reg":
				c.reg_exp = today() - rng.randi_range(1, 90) * 86400; c.violations.append("Registration expired on %s." % date(c.reg_exp))
			"photo":
				c.photo_spec = Human.random_spec(rng, {"male": spec.male, "tone": spec.tone}); c.violations.append("The licence photo is not the driver.")
			"plate":
				c.db_plate = plate.substr(0, plate.length() - 1) + str((int(plate.right(1)) + 3) % 10); c.violations.append("The mounted plate does not match the database record.")
			"vin":
				c.db_vin = vin.substr(0, vin.length() - 2) + "%02d" % ((int(vin.right(2)) + 17) % 100); c.violations.append("VIN mismatch: the vehicle identity has been altered.")
			"colour":
				c.db_colour = pick(COLOURS.keys().filter(func(k): return k != colour)); c.violations.append("The database lists a %s vehicle; this one is %s." % [c.db_colour, colour])
			"contraband":
				c.contraband = pick(CONTRABAND); c.weight += rng.randi_range(20, 90); c.violations.append("Contraband in the cargo: %s." % c.contraband)
			"overweight":
				c.weight = declared + rng.randi_range(110, 260); c.hidden = "false floor packed with undeclared goods"; c.violations.append("Load far heavier than declared — undeclared goods under a false floor.")
			"hidden":
				c.hidden = pick(["cash bundles in a door panel", "narcotics inside the spare wheel", "weapons under a false floor"]); c.weight += rng.randi_range(30, 100); c.violations.append("Hidden compartment: %s." % c.hidden)
			"forged":
				c.genuine = false; c.violations.append("The driving licence is a forgery (no security seal).")
			"stowaway":
				c.stowaway = true; c.weight += 75; c.violations.append("A person is concealed in the cargo area.")
			"wanted":
				c.plate = watchlist()[rng.randi() % 2]; c.db_plate = c.plate; c.violations.append("The vehicle is on the watch list.")
	if (not c.violations.is_empty() and rng.randf() < 0.55) or rng.randf() < 0.1:
		c.spec = spec.duplicate(true)
		c.spec.mood = "nervous"
	c.alert = day >= 2 and rng.randf() < 0.14
	c.greeting = pick(["Good evening po. Dadaan lang kami.", "Heto po, sir. Pwede po bang pakibilisan?", "May delivery po ako papuntang city.", "Dadalaw lang po kami sa mga kamag-anak.", "May problema po ba, officer?"])
	return c

func arrive() -> void:
	look_at_part("body")
	_clear_vehicle()
	vehicle = Scenery.vehicle(world, case.kind, COLOURS[case.colour], case.plate)
	var z := -1.55
	vehicle.position = Vector3(-14, 0, z)
	var L: float = vehicle.get_meta("length")
	var x := 2.3 if case.kind == "truck" else 1.7
	_build_cargo()
	barrier_arm.create_tween().tween_property(barrier_arm, "rotation:x", 0.0, 0.6)
	subject.visible = false
	Audio.play("engine")
	var tw := vehicle.create_tween()
	tw.tween_property(vehicle, "position:x", x, 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		subject.visible = true
		subject.position = Vector3(minf(x + L * 0.15, 1.0), 0, -0.3)
		subject.rotation.y = -0.9
		subject.mode = "walk"
		var w := subject.create_tween()
		w.tween_property(subject, "position", spot, 1.2)
		w.parallel().tween_property(subject, "rotation:y", 0.1, 1.2)
		w.tween_callback(func(): subject.mode = "idle")
		w.tween_callback(arrived)
		for p in case.passengers:
			var s := Human.random_spec(rng)
			var h := Human.create(s)
			world.add_child(h)
			h.position = _door(p + 1)
			Scenery.blob(h, Vector3.ZERO, Vector2(0.8, 0.7))
			walk_route(h, [Vector3(-2.2 - p * 0.75, 0, -0.2 + p * 0.1)], 1.9, p * 0.25).tween_callback(func():
				h.mode = "idle"
				h.create_tween().tween_property(h, "rotation:y", 0.45, 0.25))
			extras.append(h))

## Where someone steps in or out of the vehicle: 0 is the driver's door, 1+ the passengers'.
func _door(seat: int) -> Vector3:
	var length: float = vehicle.get_meta("length")
	var along := length * 0.24 if seat == 0 else -length * 0.04 - (seat - 1) * 0.6
	return Vector3(vehicle.position.x + along, 0, -0.3)

func _clear_vehicle() -> void:
	if vehicle: vehicle.queue_free(); vehicle = null
	for h in extras:
		h.queue_free()
	extras.clear()
	cargo_open = false
	xray_on = false
	uv_on = false

func _build_cargo() -> void:
	cargo_node = Node3D.new()
	vehicle.add_child(cargo_node)
	var k: String = case.kind
	var floor_y: float = {"sedan": 0.53, "van": 0.58, "truck": 1.1, "pickup": 0.75}[k]
	var x0: float = {"sedan": -1.76, "van": -1.98, "truck": -2.7, "pickup": -1.9}[k]
	var cols: int = {"sedan": 1, "van": 3, "truck": 5, "pickup": 1}[k]
	var s: float = {"sedan": 0.36, "van": 0.55, "truck": 0.72, "pickup": 0.46}[k]
	var tex: String = {"furniture": "wood", "machine parts": "metal", "textiles": "fabric", "tinned food": "wood", "ceramics": "wood", "electronics": "concrete"}[case.goods]
	var tint: Color = {"textiles": Color(0.55, 0.3, 0.3), "electronics": Color(0.45, 0.55, 0.7)}.get(case.goods, Color.WHITE)
	for i in cols:
		for z in [-0.45, 0.45]:
			Scenery.crate(cargo_node, Vector3(x0 + i * (s + 0.08), floor_y, z * (s + 0.3)), s, tex, randf_range(-0.1, 0.1), tint)
	if case.contraband != "":
		var at := Vector3(x0 + 0.02, floor_y + s + 0.01, 0.0)
		if case.contraband == "military rifles":
			var black := Mats.flat(Color(0.03, 0.03, 0.035), 0.35, 0.8)
			for i in 3:
				Scenery.box(cargo_node, Vector3(0.09, 0.08, 0.8), at + Vector3(i * 0.14 - 0.1, 0.05, 0), black, Vector3(0, i * 0.12, 0))
				Scenery.box(cargo_node, Vector3(0.05, 0.18, 0.08), at + Vector3(i * 0.14 - 0.1, -0.02, 0.1), black, Vector3(0.3, 0, 0))
		elif case.contraband == "sealed narcotics bricks":
			for i in 8:
				Scenery.box(cargo_node, Vector3(0.14, 0.09, 0.22), at + Vector3((i % 2) * 0.16 - 0.08, 0.05 + (i / 4) * 0.1, (i % 4) * 0.12 - 0.18), Mats.flat(Color(0.78, 0.7, 0.52), 0.35))
		elif case.contraband == "protected wildlife crates":
			var c := Scenery.crate(cargo_node, at, s * 0.8, "rust", 0.3, Color(0.7, 0.8, 0.6))
			for i in 5:
				Scenery.box(c, Vector3(0.02, s * 0.5, 0.01), Vector3(-s * 0.25 + i * s * 0.125, s * 0.4, s * 0.41), Mats.flat(Color.BLACK))
		else:
			for i in 6:
				Scenery.box(cargo_node, Vector3(0.16, 0.12, 0.2), at + Vector3((i % 2) * 0.18 - 0.09, 0.07, (i % 3) * 0.22 - 0.22), Mats.flat(Color(0.92, 0.92, 0.94), 0.5))
				Scenery.box(cargo_node, Vector3(0.162, 0.03, 0.202), at + Vector3((i % 2) * 0.18 - 0.09, 0.09, (i % 3) * 0.22 - 0.22), Mats.flat(Color(0.75, 0.1, 0.1), 0.5))
	var hot := Mats.flat(Color(1.0, 0.45, 0.05), 0.5, 0.0, 1.6)
	var secret := Node3D.new()
	secret.name = "secret"
	secret.visible = false
	vehicle.add_child(secret)
	if case.hidden != "":
		var p := Vector3(0.1, 0.45, 0.0)
		if "floor" in case.hidden: p = Vector3(x0 + 0.2, floor_y - 0.12, 0)
		elif "wheel" in case.hidden: p = Vector3(x0, floor_y - 0.2, 0.25)
		for i in 5:
			Scenery.box(secret, Vector3(0.22, 0.1, 0.3), p + Vector3(i * 0.24, 0, 0.0), hot)
	if case.stowaway:
		var h := Human.create(Human.random_spec(rng))
		secret.add_child(h)
		h.set_process(false)
		h.position = Vector3(x0 - 0.2, floor_y + 0.2, 0)
		h.rotation = Vector3(0, 0, -PI / 2)
		h.scale = Vector3.ONE * 0.85
		for m in h._meshes:
			m.material_override = hot

func _set_xray(on: bool) -> void:
	xray_on = on
	if not vehicle: return
	var ghost := Mats.flat(Color(0.25, 0.65, 1.0, 0.16), 0.3, 0.0, 0.5)
	for mi in vehicle.get_meta("shells"):
		if not mi.has_meta("paint"):
			mi.set_meta("paint", mi.material_override)
		mi.material_override = ghost if on else mi.get_meta("paint")
	vehicle.get_node("secret").visible = on
	if case.stowaway or case.hidden != "" or case.contraband != "":
		if on: Audio.play("alarm")

func on_arrive() -> void:
	scale_label.text = "WEIGHBRIDGE"
	if photo_vp: photo_vp.queue_free()
	photo_vp = Documents.photo(self, case.photo_spec)
	alert_label.text = ""
	if case.alert:
		Audio.play("alarm")
		alert_label.text = "SECURITY ALERT — CHECK ALL VEHICLES"
		say("Ano po 'yung siren na 'yun?")
	dog.position = Vector3(-3.2, 0, -0.2)

func on_tap(at: Vector2) -> void:
	if vehicle and cam.unproject_position(vehicle.global_position + Vector3(vehicle.get_meta("rear"), 1.0, 0)).distance_to(at) < 160:
		use_tool("cargo")

func _focus_vehicle(off: Vector3, d: float, yaw: float) -> void:
	look_at_part("custom", vehicle.position + off, d)
	_want_yaw = yaw

func use_tool(t: String) -> void:
	if xray_on and t != "xray": _set_xray(false)
	match t:
		"docs", "uv":
			uv_on = t == "uv" and not uv_on
			look_at_part("body")
			Audio.play("paper")
			var v := open_panel("Papers" + ("  (UV light)" if uv_on else ""))
			v.add_child(Documents.card({"title": "DRIVING LICENCE", "authority": "Transport Authority", "color": Color(0.14, 0.28, 0.42), "genuine": case.genuine, "photo": photo_vp.get_texture(),
				"fields": [["Name", case.name], ["Class", "C+E" if case.kind == "truck" else "B"], ["Expires", date(case.lic_exp)]]}, uv_on))
			v.add_child(Documents.card({"title": "VEHICLE REGISTRATION", "authority": "Transport Authority", "color": Color(0.3, 0.25, 0.18),
				"fields": [["Owner", case.name], ["Plate", case.plate], ["VIN", case.vin], ["Model", case.make], ["Colour", case.colour], ["Expires", date(case.reg_exp)]]}, uv_on))
			v.add_child(Documents.card({"title": "CARGO MANIFEST", "authority": "Customs Declaration", "color": Color(0.2, 0.32, 0.24),
				"fields": [["Goods", case.goods], ["Declared load", "%d kg" % case.declared], ["Passengers", str(case.listed)]]}, uv_on))
			if uv_on and Save.has("uv"):
				v.add_child(UI.label("Lamp analysis: seal reacts." if case.genuine else "Lamp analysis: NO REACTION.", 24, UI.ACCENT))
		"face":
			close_panel()
			look_at_part("face")
		"ask":
			var v := open_panel("Question the driver")
			var shifty: bool = case.spec.get("mood", "") == "nervous"
			var load_name: String = {"furniture": "mga furniture", "machine parts": "piyesa ng makina", "textiles": "mga tela", "tinned food": "de-lata", "ceramics": "mga ceramics", "electronics": "electronics"}[case.goods]
			for q in [["Ano po ang karga ninyo?", "%s lang po, gaya ng nasa manifest." % load_name.capitalize() if not shifty else "%s... yata. Hindi po ako ang nag-load, eh." % load_name.capitalize()],
					["Saan po ang punta ninyo?", pick(["Sa city po, tapos uwi na.", "Sa depot po sa Canal Road.", "Sa bahay ng kapatid ko."]) if not shifty else "Sa north... ay, south pala. Sa city."],
					["May kasama po ba kayo?", "%s" % ["Wala po, mag-isa lang ako.", "Isa lang po ang pasahero ko.", "Dalawa po ang kasama ko."][case.listed] if not case.stowaway else "Wala po. Bakit? Wala talaga."],
					["Sa inyo po ba ang sasakyan na ito?", "Opo, sa akin po naka-register." if not shifty else "Ah... sa kaibigan ko. Pero nasa pangalan ko ang papeles."]]:
				v.add_child(UI.button(q[0], say.bind(q[1]), UI.NEUTRAL, Vector2(560, 68)))
		"db":
			Audio.play("beep")
			var bad_plate: bool = case.plate in watchlist() and day >= 5
			panel_text("Database query", "[b]Plate on vehicle:[/b] %s\n[b]Record plate:[/b] %s\n[b]Record VIN:[/b] %s\n[b]VIN read from chassis:[/b] %s\n[b]Record colour:[/b] %s\n[b]Vehicle colour:[/b] %s\n\n%s" % [case.plate, case.db_plate, case.db_vin, case.vin, case.db_colour, case.colour, "[color=#ff8a80]WATCH LIST MATCH[/color]" if bad_plate else "No watch-list match."])
		"cargo":
			if not cargo_open:
				cargo_open = true
				Audio.play("gate", 1.6)
				var door: Node3D = vehicle.get_meta("cargo")
				var tw := door.create_tween()
				tw.tween_property(door, "rotation:z", vehicle.get_meta("open_angle"), 0.9)
			var rear: float = vehicle.get_meta("rear")
			_focus_vehicle(Vector3(rear + 0.6, 1.0, 0), 4.3, -1.15)
			_want_pitch = 0.4
			panel_text("Cargo area", "Manifest: [b]%s[/b].\n%s" % [case.goods, "[color=#ffb74d]Something here is not on the manifest.[/color]" if case.contraband != "" else "The visible load looks like the declared goods."])
		"weigh":
			Audio.play("scan")
			var over: int = case.weight - case.declared
			scale_label.text = "LOAD %d kg" % case.weight
			panel_text("Weighbridge", "Measured load: [b]%d kg[/b]\nDeclared load: [b]%d kg[/b]\nDifference: [b]%+d kg[/b]" % [case.weight, case.declared, over])
		"k9":
			if state.k9 <= 0:
				panel_text("K9", "The dog needs a rest. No checks left.")
				return
			state.k9 -= 1
			_fill_bar(true)
			_want_focus = spot + focus_body
			_want_dist = dist_body
			var found: bool = case.hidden != "" or case.stowaway or case.contraband in ["sealed narcotics bricks", "military rifles", "protected wildlife crates"]
			var tw := dog.create_tween()
			var rear: float = vehicle.position.x + vehicle.get_meta("rear")
			dog.rotation.y = 0.0
			tw.tween_property(dog, "position", Vector3(vehicle.position.x + 1.0, 0, -0.35), 0.9)
			tw.tween_property(dog, "rotation:y", PI, 0.2)
			tw.tween_property(dog, "position", Vector3(rear - 0.3, 0, -0.45), 1.3)
			tw.tween_callback(func():
				if found: Audio.play("alarm")
				panel_text("K9 result", "[color=#ff8a80]The dog sits and barks at the vehicle.[/color]" if found else "The dog circles the vehicle and shows no interest."))
		"xray":
			Audio.play("scan")
			_set_xray(not xray_on)
			if xray_on:
				_focus_vehicle(Vector3(0, 1.1, 0), 6.0, 0.0)
				panel_text("X-ray scan", "Orange shapes are dense objects or bodies behind panels.\n\n%s" % ("[color=#ff8a80]Anomaly detected.[/color]" if case.hidden != "" or case.stowaway else "No concealed spaces detected."))
			else:
				close_panel()
				look_at_part("body")
		"secondary":
			if not case.get("searched", false):
				if state.secondary <= 0:
					panel_text("Secondary inspection", "No secondary bays are free this shift.")
					return
				state.secondary -= 1
				case.searched = true
				_fill_bar(true)
				Audio.play("scan")
			panel_text("Secondary inspection report", "[color=#ff8a80]• " + "\n• ".join(PackedStringArray(case.violations)) + "[/color]" if not case.violations.is_empty() else "[color=#7fd694]Full search completed. Nothing irregular.[/color]")

func judge(decision: String) -> Dictionary:
	var bad: bool = not case.violations.is_empty()
	var r := {"correct": (decision == "refuse") == bad, "stopped": bad and decision == "refuse", "stamp": "CLEARED" if decision == "clear" else "REFUSED", "color": UI.GOOD if decision == "clear" else UI.BAD}
	if bad:
		r.message = "• " + "\n• ".join(PackedStringArray(case.violations))
		r.penalty = 100
		if not r.correct: r.note = "\n[color=#ff8a80]The vehicle crossed the border with the violation aboard.[/color]"
	else:
		r.message = "The vehicle, papers and load were all legitimate."
		r.penalty = 50
		if not r.correct: r.note = "\nAn honest traveller was turned back."
	return r

func on_leave(decision: String) -> void:
	_set_xray(false)
	alert_label.text = ""
	if vehicle and cargo_open:
		var door: Node3D = vehicle.get_meta("cargo")
		door.create_tween().tween_property(door, "rotation:z", 0.0, 0.5)
	dog.create_tween().tween_property(dog, "position", Vector3(-3.2, 0, -0.2), 0.8)

## Everyone walks back and gets in before the vehicle moves: cleared traffic drives on
## through the raised barrier, refused traffic reverses back the way it came.
func depart(decision: String) -> void:
	var wait := 0.0
	var riders: Array = [subject] + extras
	for seat in riders.size():
		var h: Human = riders[seat]
		var delay: float = 0.0 if seat == 0 else 0.15 * seat
		var door := _door(seat)
		wait = maxf(wait, delay + h.position.distance_to(door) / 2.4)
		walk_route(h, [door], 2.4, delay).tween_callback(h.hide)
	_footsteps(4)
	var tw := vehicle.create_tween()
	tw.tween_interval(wait + 0.2)
	tw.tween_callback(Audio.play.bind("engine"))
	if decision == "clear":
		tw.tween_property(barrier_arm, "rotation:x", 1.45, 0.55)
	else:
		tw.tween_interval(0.2)
	tw.tween_property(vehicle, "position:x", 17.0 if decision == "clear" else -17.0, 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(next_case)

func failure() -> String:
	return "%d serious errors. You have been removed from the line." % mistakes if mistakes >= lives() else ""

func status_text() -> String:
	return "Errors %d/%d" % [mistakes, lives()]
