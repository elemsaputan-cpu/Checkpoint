extends "res://src/games/base_game.gd"
## Supply Inspector: check deliveries for a struggling settlement and keep it stocked.

const SUPPLIERS := ["Northfield Co-op", "Harbor Trading", "Meridian Relief"]
const GOODS := {
	"food": [["Bean tins", "can"], ["Grain sacks", "sack"], ["Water bottles", "bottle"], ["Ration boxes", "box"]],
	"medicine": [["Amoxil-R tablets", "med"], ["Saline solution", "bottle"], ["Pain relief", "med"], ["Fever syrup", "bottle"]],
	"parts": [["Fuel filters", "box"], ["Pump valves", "can"], ["Cable reels", "can"], ["Battery packs", "box"]],
}
const NEED := {"food": 4, "medicine": 3, "parts": 2}

const STORES_BIN := Vector3(1.53, 0.855, 0.2)
const RETURN_BIN := Vector3(-0.66, 0.855, 0.2)

var truck: Node3D
var goods: Array = []
var selected := -1
var marker: MeshInstance3D
var uv_on := false

func title() -> String: return "Supply Inspector"
func ambience_name() -> String: return "amb_warehouse"
func case_count(d: int) -> int: return mini(4 + d, 9)

func recall() -> String:
	return "RC-%d" % (200 + (day * 37) % 700)

func rules(d: int) -> String:
	var t := "[color=#dbad4d][b]Today: %s[/b][/color]\n" % date(today())
	t += "• The number of units on the table must equal the [b]manifest[/b].\n• Nothing may be [b]past its expiry date[/b].\n"
	if d >= 2: t += "• Reject anything [b]mouldy, leaking or contaminated[/b] (use the [b]Scanner[/b]).\n"
	if d >= 3: t += "• Genuine medicines are spelled correctly and carry a hologram. A [b]Lab Test[/b] proves a fake.\n• The manifest seal has [b]8 points[/b] and glows under [b]UV[/b].\n"
	if d >= 4: t += "• [color=#ff8a80]Recalled batch today: %s. Reject it.[/color]\n" % recall()
	return t + "\nStock runs down with every delivery. If food, medicine or parts run out, the settlement is lost — so do not reject good supplies."

func facts() -> Array:
	var out := ["Today: %s" % date(today())]
	if day >= 4: out.append("Recalled batch: %s" % recall())
	return out

func build_world() -> void:
	spot = Vector3(-1.35, 0, -0.5)
	focus_body = Vector3(1.25, 1.05, 0.2)
	dist_body = 3.9
	base_pitch = 0.3
	Scenery.environment(world, "indoor")
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(30, 30)
	Scenery.mesh(world, floor_mesh, Mats.pbr("concrete", Color(0.55, 0.55, 0.54), 0.6, 0.95), Vector3.ZERO, Vector3.ZERO, false)
	var wall := Mats.pbr("metal", Color(0.52, 0.56, 0.58), 0.6, 0.6, 0.4)
	var steel := Mats.pbr("metal", Color(0.16, 0.24, 0.4), 1.0, 0.45, 0.6)
	var r := RandomNumberGenerator.new()
	r.seed = 90 + day
	# warehouse wall with an open loading bay
	Scenery.box(world, Vector3(5.0, 5.0, 0.2), Vector3(-5.4, 2.5, -4.4), wall)
	Scenery.box(world, Vector3(1.6, 5.0, 0.2), Vector3(5.4, 2.5, -4.4), wall)
	Scenery.box(world, Vector3(7.8, 1.3, 0.2), Vector3(0.8, 4.35, -4.4), wall)
	Scenery.text(world, Places.sign_text("supply", place) + "  •  BAY 1", Vector3(0.8, 4.3, -4.28), 0.24, Color(0.95, 0.9, 0.6))
	for x in [-3.1, 4.6]:
		Scenery.box(world, Vector3(0.22, 3.8, 0.3), Vector3(x, 1.9, -4.35), Mats.flat(Color(0.85, 0.65, 0.05), 0.6))
	Places.backdrop(world, place, -13.0)
	# racking full of stock
	for bay in 3:
		var base := Vector3(-7.0 + bay * 1.5, 0, -3.5)
		for x in [-0.65, 0.65]:
			Scenery.box(world, Vector3(0.06, 2.9, 0.06), base + Vector3(x, 1.45, 0.3), steel)
			Scenery.box(world, Vector3(0.06, 2.9, 0.06), base + Vector3(x, 1.45, -0.3), steel)
		for level in 3:
			Scenery.box(world, Vector3(1.4, 0.06, 0.7), base + Vector3(0, 0.35 + level * 0.9, 0), steel)
			for k in 2:
				Scenery.crate(world, base + Vector3(-0.32 + k * 0.64, 0.38 + level * 0.9, 0), r.randf_range(0.38, 0.55), ["wood", "concrete", "metal"][r.randi() % 3], r.randf_range(-0.1, 0.1))
	for i in 6:
		Scenery.crate(world, Vector3(5.0 + (i % 2) * 0.7, (i / 4) * 0.65, -2.8 + (i % 4 / 2) * 0.7), 0.65, "wood", r.randf() * 0.3)
	for x in [-3.0, 0.5, 4.0]:
		Scenery.box(world, Vector3(1.3, 0.06, 0.25), Vector3(x, 4.6, -1.5), Mats.flat(Color(1, 0.97, 0.9), 0.3, 0.0, 2.0))
		Scenery.omni(world, Vector3(x, 3.6, -0.6), Color(1.0, 0.95, 0.85), 0.5, 7.0)
	# inspection table with scanner and scale
	Scenery.box(world, Vector3(2.5, 0.07, 1.0), Vector3(0.45, 0.82, 0.2), Mats.pbr("metal", Color(0.75, 0.77, 0.8), 1.0, 0.35, 0.6))
	for x in [-0.7, 1.6]:
		for z in [-0.2, 0.6]:
			Scenery.box(world, Vector3(0.07, 0.8, 0.07), Vector3(x, 0.4, z), steel)
	Scenery.blob(world, Vector3(0.45, 0, 0.2), Vector2(3.0, 1.5))
	Scenery.desk(world, Vector3(2.75, 0, 0.1), 1.2)
	Scenery.person(world, Human.staff_spec(r, "guard"), Vector3(3.2, 0, -1.9), -0.5)
	var worker := Human.staff_spec(r, "guard")
	worker.outfit.shirt_rgb = Color(0.3, 0.32, 0.36)
	Scenery.person(world, worker, Vector3(-4.4, 0, -2.7), 0.8)
	# trays at both ends of the table: the goods hop into one when you decide
	for tray in [[STORES_BIN, "STORES", Color(0.12, 0.55, 0.24)], [RETURN_BIN, "RETURN", Color(0.72, 0.13, 0.08)]]:
		Scenery.box(world, Vector3(0.26, 0.09, 0.7), tray[0] + Vector3(0, 0.045, 0), Mats.flat(tray[2], 0.6))
		Scenery.text(world, tray[1], tray[0] + Vector3(0, 0.05, 0.37), 0.065, Color.WHITE)
	marker = Scenery.box(world, Vector3(0.24, 0.004, 0.24), Vector3(0, -1, 0), Mats.flat(Color(1.0, 0.8, 0.1, 0.55), 0.4, 0.0, 1.0))

func _stock() -> Dictionary:
	if state.has("s"):
		return state.s
	var saved: Dictionary = Save.data.games.supply.get("stock", {}) if persistent() else {}
	if saved.is_empty():
		saved = {"food": 40, "medicine": 28, "parts": 22, "rel": [70, 55, 85]}
	state.s = saved.duplicate(true)
	return state.s

func shift_start() -> void:
	var s := _stock()
	# every shift opens with enough in store to last it, even if nothing new is accepted
	for k in NEED:
		s[k] = maxi(int(s[k]), NEED[k] * (case_count(day) if mode != "endless" else 8) + 4)
	if perks() and Save.has("coldroom"):
		for k in NEED:
			s[k] = int(s[k]) + 10
	state.tests = supply_of(3 + (2 if Save.has("lab") else 0))

func status_text() -> String:
	var s := _stock()
	return "Food %d  Med %d  Parts %d  Errors %d/%d" % [s.food, s.medicine, s.parts, mistakes, lives()]

func tools() -> Array:
	var t := [["manifest", "Manifest"], ["count", "Count"], ["labels", "All Labels"], ["item", "Next Item"], ["ask", "Driver"], ["supplier", "Supplier"], ["stores", "Stores"]]
	if day >= 2: t.append(["scanner", "Scanner"])
	if day >= 3:
		t.append(["lab", "Lab Test (%d)" % state.get("tests", 0)])
		t.append(["uv", "UV"])
	return t

func decisions() -> Array:
	return [["reject", "REJECT", UI.BAD], ["accept", "ACCEPT", UI.GOOD]]

func truth() -> String:
	return "reject" if not case.violations.is_empty() else "accept"

func make_case(i: int) -> Dictionary:
	var kind: String = ["food", "medicine", "parts", "food", "medicine", "food"][(i + day) % 6]
	var product: Array = pick(GOODS[kind])
	var qty := rng.randi_range(5, 10)
	var supplier := rng.randi() % 3
	var spec := Human.random_spec(rng)
	spec.outfit.merge({"shirt_rgb": Color(0.2, 0.3, 0.42), "pants_rgb": Color(0.12, 0.12, 0.14), "sleeve": 0.97, "jacket": false, "skirt": false}, true)
	var c := {"spec": spec, "name": random_name(spec.male), "kind": kind, "product": product[0], "shape": product[1], "qty": qty, "supplier": supplier, "genuine": true, "violations": [], "items": []}
	var batch := "B-%d" % rng.randi_range(1000, 9999)
	for k in qty:
		c.items.append({"label": product[0], "batch": batch, "expiry": today() + rng.randi_range(40, 500) * 86400, "holo": true, "spoiled": false, "fake": false})
	var p := threat(0.34 + [0.08, 0.2, 0.0][supplier])
	if rng.randf() < p:
		var pool := ["short", "short", "expired", "expired"]
		if day >= 2: pool += ["spoiled", "spoiled", "spoiled"]
		if day >= 3:
			pool += ["forged"]
			if kind == "medicine": pool += ["fake", "fake", "fake", "fake"]
		if day >= 4: pool += ["recall", "recall"]
		var at := rng.randi() % qty
		match pick(pool):
			"short":
				var missing := rng.randi_range(1, 2)
				for k in missing: c.items.pop_back()
				c.violations.append("%d unit(s) missing: %d delivered, %d on the manifest." % [missing, c.items.size(), qty])
			"expired":
				c.items[at].expiry = today() - rng.randi_range(2, 200) * 86400; c.violations.append("Expired goods in the load.")
			"spoiled":
				c.items[at].spoiled = true; c.violations.append("Contaminated or spoiled goods in the load.")
			"forged":
				c.genuine = false; c.violations.append("The manifest carries a forged seal.")
			"fake":
				for k in [at, (at + 2) % c.items.size()]:
					c.items[k].fake = true
					c.items[k].holo = false
					c.items[k].label = product[0].replace("o", "0").replace("a", "e")
				c.violations.append("Counterfeit medicine.")
			"recall":
				for it in c.items: it.batch = recall()
				c.violations.append("The batch %s has been recalled." % recall())
	c.greeting = pick(["Delivery po para sa depot.", "Pakipirma na lang po, may tatlo pa akong stop.", "Bagong dating po. Halos lahat fresh.", "Ang sama ng daan, pero kumpleto 'yan... yata.", "Good morning! Saan ko po ilalagay?"])
	return c

func arrive() -> void:
	look_at_part("body")
	_clear_goods()
	if truck: truck.queue_free()
	truck = Scenery.vehicle(world, "truck", [Color(0.1, 0.3, 0.2), Color(0.45, 0.08, 0.05), Color(0.8, 0.8, 0.82)][case.supplier], "HV-%03d" % (100 + index * 7))
	truck.position = Vector3(-16, 0, -7.4)
	Audio.play("engine")
	var tw := truck.create_tween()
	tw.tween_property(truck, "position:x", 1.0, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	subject.position = spot + Vector3(-4.3, 0, -0.2)
	subject.rotation.y = PI / 2
	subject.mode = "walk"
	var w := subject.create_tween()
	w.tween_interval(0.4)
	w.tween_property(subject, "position", spot, 2.3)
	w.tween_callback(func(): subject.mode = "idle")
	w.tween_property(subject, "rotation:y", 0.25, 0.3)
	w.tween_callback(arrived)
	_footsteps(4)

func _item_pos(k: int) -> Vector3:
	return Vector3(-0.4 + (k % 5) * 0.4, 0.855, -0.02 + (k / 5) * 0.42)

func _build_item(it: Dictionary, k: int) -> Node3D:
	var n := Node3D.new()
	world.add_child(n)
	var tint: Color = {"food": Color(0.55, 0.3, 0.1), "medicine": Color(0.85, 0.88, 0.92), "parts": Color(0.2, 0.25, 0.3)}[case.kind]
	var label := Mats.flat(Color(0.92, 0.9, 0.82), 0.7)
	match case.shape:
		"can":
			Scenery.cyl(n, 0.085, 0.2, Vector3(0, 0.1, 0), Mats.pbr("metal", Color(0.75, 0.77, 0.8), 3.0, 0.3, 0.8))
			Scenery.cyl(n, 0.088, 0.11, Vector3(0, 0.1, 0), Mats.flat(tint.lightened(0.15), 0.6))
		"sack":
			var cm := CapsuleMesh.new()
			cm.radius = 0.11; cm.height = 0.3
			var mi := Scenery.mesh(n, cm, Mats.pbr("fabric", Color(0.7, 0.58, 0.38), 6.0, 0.95, 0.0, false), Vector3(0, 0.14, 0), Vector3.ZERO)
			mi.scale = Vector3(1.3, 0.95, 0.9)
		"bottle":
			Scenery.cyl(n, 0.065, 0.2, Vector3(0, 0.1, 0), Mats.flat(Color(0.5, 0.75, 0.9, 0.6) if case.kind == "food" else Color(0.45, 0.22, 0.06, 0.85), 0.1))
			Scenery.cyl(n, 0.028, 0.06, Vector3(0, 0.23, 0), Mats.flat(Color(0.95, 0.95, 0.95), 0.4))
			Scenery.cyl(n, 0.067, 0.08, Vector3(0, 0.09, 0), label)
		"med":
			Scenery.box(n, Vector3(0.2, 0.13, 0.1), Vector3(0, 0.065, 0), Mats.flat(Color(0.93, 0.94, 0.96), 0.5))
			Scenery.box(n, Vector3(0.202, 0.035, 0.102), Vector3(0, 0.1, 0), Mats.flat(Color(0.1, 0.45, 0.65), 0.5))
			if it.holo:
				Scenery.box(n, Vector3(0.03, 0.03, 0.003), Vector3(0.07, 0.04, 0.052), Mats.flat(Color(0.4, 0.95, 0.85), 0.1, 0.9, 0.6))
		"box":
			Scenery.box(n, Vector3(0.22, 0.17, 0.17), Vector3(0, 0.085, 0), Mats.pbr("wood", tint.lightened(0.45), 5.0, 0.8, 0.0, false))
			Scenery.box(n, Vector3(0.05, 0.172, 0.172), Vector3(0, 0.085, 0), label)
	Scenery.text(n, it.label.split(" ")[0], Vector3(0, 0.07, 0.115), 0.035, Color(0.05, 0.05, 0.08))
	if it.spoiled:
		for s in [Vector3(-0.05, 0.13, 0.085), Vector3(0.03, 0.07, 0.095), Vector3(0.0, 0.17, 0.075)]:
			Scenery.sphere(n, 0.024, s, Mats.flat(Color(0.16, 0.3, 0.07), 0.95))
		Scenery.cyl(n, 0.13, 0.004, Vector3(0.03, 0.002, 0.03), Mats.flat(Color(0.25, 0.3, 0.05, 0.75), 0.15))
	return n

func _clear_goods() -> void:
	for n in goods:
		n.queue_free()
	goods.clear()
	selected = -1
	if marker: marker.position.y = -1

func on_arrive() -> void:
	uv_on = false
	for k in case.items.size():
		var n := _build_item(case.items[k], k)
		n.position = _item_pos(k) + Vector3(0, 0.5, 0)
		n.create_tween().tween_property(n, "position", _item_pos(k), 0.3).set_delay(k * 0.06)
		goods.append(n)
	Audio.play("paper")

func _inspect(k: int) -> void:
	selected = k
	var it: Dictionary = case.items[k]
	marker.position = _item_pos(k) + Vector3(0, 0.002, 0)
	look_at_part("custom", _item_pos(k) + Vector3(0, 0.1, 0), 1.3)
	_want_pitch = 0.45
	panel_text("Item %d" % (k + 1), "[b]Product:[/b] %s\n[b]Batch:[/b] %s\n[b]Expires:[/b] %s\n[b]Hologram:[/b] %s\n\nToday is %s. Drag to turn the view." % [it.label, it.batch, date(it.expiry), ("present" if it.holo else "none") if case.kind == "medicine" else "not needed", date(today())])
	panel_body.add_child(UI.button("‹  All labels", _show_labels, UI.NEUTRAL, Vector2(560, 60)))

## Every label in one list, so nothing has to be memorised. Spotting the problem is the job.
func _show_labels() -> void:
	look_at_part("body")
	var v := open_panel("All labels")
	var head := "Today: [b]%s[/b]    Manifest goods: [b]%s[/b]" % [date(today()), case.product]
	if day >= 4: head += "\nRecalled batch: [b]%s[/b]" % recall()
	v.add_child(UI.rich(head + "\nTap an item to look at it closely."))
	for k in case.items.size():
		var it: Dictionary = case.items[k]
		var line := "%d. %s\n    expires %s   %s" % [k + 1, it.label, date(it.expiry), it.batch]
		if case.kind == "medicine":
			line += "   hologram: %s" % ("yes" if it.holo else "none")
		var b := UI.button(line, _inspect.bind(k), UI.NEUTRAL, Vector2(580, 66), 19)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(b)

func on_tap(at: Vector2) -> void:
	var best := -1
	var near := 90.0
	for k in goods.size():
		var d := cam.unproject_position(goods[k].global_position + Vector3(0, 0.1, 0)).distance_to(at)
		if d < near:
			near = d; best = k
	if best >= 0:
		_inspect(best)

func use_tool(t: String) -> void:
	match t:
		"manifest", "uv":
			uv_on = t == "uv" and not uv_on
			look_at_part("body")
			Audio.play("paper")
			open_panel("Delivery manifest" + ("  (UV)" if uv_on else "")).add_child(Documents.card({"title": "DELIVERY MANIFEST", "authority": SUPPLIERS[case.supplier], "color": Color(0.2, 0.32, 0.24), "genuine": case.genuine,
				"fields": [["Goods", case.product], ["Category", case.kind], ["Quantity", "%d units" % case.qty], ["Driver", case.name], ["Date", date(today())]]}, uv_on))
			if uv_on and Save.has("loupe"):
				_loupe(case.genuine, "manifest")
		"count":
			close_panel()
			look_at_part("custom", Vector3(0.4, 0.9, 0.2), 3.0)
			_want_pitch = 0.9
			panel_text("Count", "Units on the table: [b]%d[/b]\n\nCompare this with the [b]Quantity[/b] on the Manifest. If they are different, REJECT." % case.items.size())
		"labels":
			_show_labels()
		"item":
			_inspect((selected + 1) % case.items.size())
		"ask":
			var v := open_panel("Question the driver")
			var bad: bool = not case.violations.is_empty()
			for q in [["Kumpleto po ba ang delivery?", "Dapat po. Hindi ko na rin binilang, eh."], ["Saan po ito naka-store?", "Sa cold storage po, most of the time." if not bad else "Sa bodega sa tabi ng ilog... okay naman 'yun."], ["May problema po ba sa biyahe?", pick(["Na-flat po ako ng isang gulong.", "Wala naman po, smooth lang.", "Nag-detour ako sa may latian."])]]:
				v.add_child(UI.button(q[0], say.bind(q[1]), UI.NEUTRAL, Vector2(560, 68)))
		"supplier":
			panel_text("Supplier record", "[b]%s[/b]\nReliability: [b]%d%%[/b]\nDeliveries from less reliable suppliers deserve a closer look." % [SUPPLIERS[case.supplier], _stock().rel[case.supplier]])
		"stores":
			var s := _stock()
			var next := []
			for k in range(1, 4):
				next.append(["food", "medicine", "parts", "food", "medicine", "food"][(index + k + day) % 6])
			panel_text("Stores and schedule", "Food %d (uses %d per delivery)\nMedicine %d (uses %d)\nParts %d (uses %d)\n\n[b]Expected next:[/b] %s" % [s.food, NEED.food, s.medicine, NEED.medicine, s.parts, NEED.parts, ", ".join(PackedStringArray(next))])
		"scanner":
			Audio.play("scan")
			look_at_part("custom", Vector3(0.4, 0.9, 0.2), 3.0)
			_want_pitch = 0.6
			var found := []
			for k in case.items.size():
				if case.items[k].spoiled:
					found.append("item %d" % (k + 1))
					marker.position = _item_pos(k) + Vector3(0, 0.002, 0)
			panel_text("Contamination scan", "[color=#7fd694]No spoilage detected.[/color]" if found.is_empty() else "[color=#ff8a80]Contamination on %s.[/color]" % ", ".join(PackedStringArray(found)))
		"lab":
			if selected < 0:
				panel_text("Lab test", "Select an item first (tap it or use Next Item).")
			elif state.tests <= 0:
				panel_text("Lab test", "No test kits left this shift.")
			else:
				state.tests -= 1
				Audio.play("scan")
				var it: Dictionary = case.items[selected]
				panel_text("Lab test — item %d" % (selected + 1), "[color=#ff8a80]FAIL: not what the label claims.[/color]" if it.fake or it.spoiled else "[color=#7fd694]PASS: composition is genuine.[/color]")
				_fill_bar(true)

func judge(decision: String) -> Dictionary:
	var s := _stock()
	var bad: bool = not case.violations.is_empty()
	var r := {"correct": (decision == "reject") == bad, "stopped": bad and decision == "reject", "penalty": 70,
		"stamp": "ACCEPTED" if decision == "accept" else "REJECTED", "color": UI.GOOD if decision == "accept" else UI.BAD}
	r.message = "• " + "\n• ".join(PackedStringArray(case.violations)) if bad else "A sound delivery."
	var note := ""
	for k in NEED:
		s[k] = int(s[k]) - NEED[k]
	if decision == "accept":
		s[case.kind] += case.items.size() * 2 + 4
		if bad:
			var loss := 10 if case.kind != "parts" else 8
			s[case.kind] -= loss + case.items.size()
			if case.kind != "parts": s.medicine -= 5
			r.penalty = 110
			note = "\n[color=#ff8a80]INCIDENT: bad stock reached the settlement and spoiled supplies.[/color]"
	elif not bad:
		note = "\nGood supplies were sent away. The settlement goes short."
	s.rel[case.supplier] = clampi(int(s.rel[case.supplier]) + (-12 if bad else 3), 5, 99)
	for k in NEED:
		s[k] = clampi(int(s[k]), 0, 99)
	r.note = note
	return r

## Goods hop into the stores or return bin, then the driver walks out and the truck leaves.
func depart(decision: String) -> void:
	var bin := (STORES_BIN if decision == "accept" else RETURN_BIN) + Vector3(0, 0.08, 0)
	for k in goods.size():
		var n: Node3D = goods[k]
		var from := n.position
		var tw := n.create_tween()
		tw.tween_interval(k * 0.05)
		tw.tween_method(func(t: float): n.position = from.lerp(bin, t) + Vector3(0, sin(t * PI) * 0.45, 0), 0.0, 1.0, 0.45)
		tw.tween_callback(n.hide)
	marker.position.y = -1
	var leave := walk_route(subject, [Vector3(-5.6, 0, 0.0)], 2.4, goods.size() * 0.05 + 0.2)
	leave.tween_callback(next_case)
	Audio.play("engine")
	var drive := truck.create_tween()
	drive.tween_interval(0.9)
	drive.tween_property(truck, "position:x", 19.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func failure() -> String:
	var s := _stock()
	var why := ""
	for k in NEED:
		if int(s[k]) <= 0: why = "The settlement has run out of %s." % k
	if why == "" and mistakes >= lives(): why = "Too many bad calls. The council has taken over the depot."
	if why != "" and persistent():
		Save.data.games.supply.erase("stock")
	return why

func shift_report() -> String:
	var s := _stock()
	if persistent():
		Save.data.games.supply["stock"] = s.duplicate(true)
	return "\nStores: food %d, medicine %d, parts %d." % [s.food, s.medicine, s.parts]
