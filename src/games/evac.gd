extends "res://src/games/base_game.gd"
## Evacuation Officer: decide who boards the few vehicles leaving a disaster zone.

const SCENARIOS := [
	{"name": "Monsoon Flood", "tl": "baha", "zone": "RIVERSIDE", "hazard": "hypothermia", "sign": "Shivering, lips blue, soaked to the chest.", "amb": "amb_flood"},
	{"name": "Earthquake", "tl": "lindol", "zone": "OLDTOWN", "hazard": "crush injury", "sign": "Swollen, bruised arm — trapped under masonry for hours.", "amb": "amb_disaster"},
	{"name": "Volcanic Eruption", "tl": "pagputok ng bulkan", "zone": "FOOTHILLS", "hazard": "ash inhalation", "sign": "Grey ash around the mouth, a wheezing cough.", "amb": "amb_fire"},
	{"name": "Zombie Outbreak", "tl": "outbreak", "zone": "EASTFIELD", "hazard": "a bite", "sign": "A bite wound hidden under a sleeve.", "amb": "amb_zombie"},
	{"name": "Chemical Release", "tl": "chemical leak", "zone": "DOCKLANDS", "hazard": "contamination", "sign": "Burning rash and yellow residue on clothing.", "amb": "amb_disaster"},
]

var bus: Node3D
var family: Array = []
var photo_vp: SubViewport
var seats_label: Label3D
var shake := 0.0

func scenario() -> Dictionary:
	return SCENARIOS[(day - 1) % SCENARIOS.size()]

func title() -> String: return "Evacuation Officer"
func ambience_name() -> String: return scenario().amb
func case_count(d: int) -> int: return mini(6 + d, 11)
func capacity() -> int: return int(R.get("seats", 10)) + (2 if Save.has("bus") else 0)
func target() -> int: return 0 if mode in ["endless", "challenge"] else total * int(R.target)

func rules(_d: int) -> String:
	var s := scenario()
	return ("[color=#dbad4d][b]%s — evacuation zone %s[/b][/color]\n" % [s.name, s.zone]
		+ "• A household needs a pass for [b]zone %s[/b] and every name on the [b]passenger list[/b]; the pass photo must match. Otherwise [b]DENY[/b].\n" % s.zone
		+ "• Anyone showing [b]%s[/b] goes to medical transport: [b]REFER[/b].\n" % s.hazard
		+ "• [b]Priority households[/b] (elderly member, injury, or medical card) always [b]BOARD[/b].\n"
		+ "• Others [b]BOARD[/b] only if at least [b]2 seats[/b] stay free afterwards, otherwise [b]HOLD[/b] them for a later vehicle.\n"
		+ "• [b]Send Bus[/b] when it is full. Sending it nearly empty wastes fuel. You have a limited number of buses.")

func facts() -> Array:
	var s := scenario()
	return ["Today's zone: %s" % s.zone, "Danger sign (REFER): %s" % s.sign]

func build_world() -> void:
	spot = Vector3(0, 0, 0.1)
	focus_body = Vector3(0, 1.15, -0.4)
	dist_body = 4.6
	base_pitch = 0.1
	var k := (day - 1) % SCENARIOS.size()
	Scenery.environment(world, ["overcast", "day", "dusk", "night", "overcast"][k])
	Scenery.ground(world, "asphalt", Vector2(70, 70), 0.3)
	var r := RandomNumberGenerator.new()
	r.seed = day * 17
	Places.backdrop(world, place, -10.0, Vector3.ZERO, false, k == 1)
	Scenery.barrier_line(world, Vector3(-9.0, 0, -6.6), 10)
	for i in 4:
		Scenery.crate(world, Vector3(-4.2 + i * 0.55, 0, -2.6 - (i % 2) * 0.4), 0.5, "metal" if i % 2 else "wood", i * 0.4, Color(0.7, 0.75, 0.6))
	# aid tent and emergency workers
	var canvas := Mats.pbr("fabric", Color(0.82, 0.82, 0.78), 1.0)
	for x in [-6.6, -4.4]:
		for z in [-4.6, -3.0]:
			Scenery.cyl(world, 0.03, 2.3, Vector3(x, 1.15, z), Mats.flat(Color(0.5, 0.5, 0.52), 0.4, 0.7))
	Scenery.box(world, Vector3(2.5, 0.1, 1.9), Vector3(-5.5, 2.34, -3.8), canvas, Vector3(0, 0, 0.06))
	Scenery.text(world, "✚ AID STATION", Vector3(-5.5, 2.38, -2.82), 0.24, Color(0.8, 0.05, 0.05))
	Scenery.box(world, Vector3(1.8, 0.12, 0.65), Vector3(-5.5, 0.55, -3.8), canvas)
	Scenery.person(world, Human.staff_spec(r, "medic"), Vector3(-4.3, 0, -2.6), 0.7)
	Scenery.person(world, Human.staff_spec(r, "soldier"), Vector3(3.2, 0, -1.3), -0.6)
	Scenery.desk(world, Vector3(1.9, 0, 0.9), 1.5)
	seats_label = Scenery.text(world, "", Vector3(0.2, 3.75, -3.0), 0.34, Color(1.0, 0.85, 0.3))
	seats_label.outline_size = 32
	match k:
		0:
			var water := Scenery.box(world, Vector3(60, 0.02, 40), Vector3(0, 0.07, -5), Mats.flat(Color(0.22, 0.2, 0.14, 0.62), 0.05, 0.3))
			water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Scenery.rain(world, 500)
			for x in [-2.0, 2.4]:
				for i in 4:
					Scenery.box(world, Vector3(0.55, 0.18, 0.32), Vector3(x + (i % 2) * 0.2, 0.09 + i * 0.08, -2.9), Mats.pbr("fabric", Color(0.55, 0.45, 0.28), 3.0))
		1:
			for i in 5:
				Scenery.rubble(world, Vector3(-9 + i * 4.5, 0, -8.5), 1.6, 22, i + 3)
			Scenery.smoke(world, Vector3(6, 0.5, -11), 2.0)
			shake = 0.02
		2:
			for i in 3:
				Scenery.fire(world, Vector3(-9.0 + i * 8.5, 0.3, -9.0), 1.2, i % 2 == 0)
				Scenery.smoke(world, Vector3(-8.0 + i * 8.0, 2.0, -11), 3.0)
			for i in 14:
				Scenery.box(world, Vector3(r.randf_range(0.5, 1.4), 0.02, r.randf_range(0.4, 1.0)), Vector3(r.randf_range(-6, 6), 0.012, r.randf_range(-3, 1)), Mats.flat(Color(0.33, 0.32, 0.31), 1.0), Vector3(0, r.randf() * 3, 0))
		3:
			Scenery.fence(world, Vector3(0, 0, -8.2), 22.0)
			for i in 4:
				var z := Scenery.person(world, Human.random_spec(r, {"condition": "zombie"}), Vector3(-6 + i * 3.6, 0, -10.0), r.randf_range(-0.3, 0.3))
				z.mode = "zombie"
			Scenery.lamp(world, Vector3(-3.4, 0, -2.4), true)
		4:
			for i in 3:
				var drum := Vector3(3.6 + i * 0.7, 0, -5.2)
				Scenery.cyl(world, 0.3, 0.9, drum + Vector3(0, 0.45, 0), Mats.flat(Color(0.85, 0.7, 0.05), 0.5, 0.3))
				Scenery.text(world, "☣", drum + Vector3(0, 0.55, 0.32), 0.3, Color.BLACK)
			for i in 4:
				var p := Vector3(-7 + i * 4.5, 1.2, -8)
				var cloud := Scenery.sphere(world, 1.5, p, Mats.flat(Color(0.65, 0.75, 0.15, 0.16), 1.0))
				cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var suit := Human.staff_spec(r, "medic")
			suit.outfit.shirt_rgb = Color(0.9, 0.75, 0.05); suit.outfit.pants_rgb = Color(0.85, 0.7, 0.04)
			Scenery.person(world, suit, Vector3(4.2, 0, -2.4), -0.5)
	_new_bus(false)

func _new_bus(animated: bool) -> void:
	bus = Scenery.bus(world, Color(0.75, 0.5, 0.06), "EVACUATION  •  %s" % Places.info(place).post)
	bus.position = Vector3(-18.0 if animated else 0.0, 0, -4.6)
	if animated:
		bus.create_tween().tween_property(bus, "position:x", 0.0, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func shift_start() -> void:
	state.buses = int(R.get("buses", supply_of(3) + 1)) + (1 if perks() and Save.has("spare_bus") else 0)
	state.seats = capacity()
	state.held = 0
	state.saved = 0
	state.wasted = 0

func status_text() -> String:
	if not state.has("seats"): return ""
	seats_label.text = "FREE SEATS %d/%d   •   BUSES AFTER THIS: %d" % [state.seats, capacity(), maxi(0, int(state.buses) - 1)] if state.buses > 0 else "NO VEHICLES LEFT"
	return "Seats %d  Buses %d  Saved %d  Errors %d/%d" % [state.seats, state.buses, state.saved, mistakes, lives()]

func tools() -> Array:
	return [["pass", "Pass"], ["list", "List"], ["face", "Face"], ["check", "Check"], ["ask", "Question"], ["send", "Send Bus"]]

func decisions() -> Array:
	return [["deny", "DENY", UI.BAD], ["refer", "REFER", UI.WARN], ["hold", "HOLD", UI.NEUTRAL], ["board", "BOARD", UI.GOOD]]

func make_case(_i: int) -> Dictionary:
	var s := scenario()
	var spec := Human.random_spec(rng)
	var last: String = last_name()
	var name := "%s %s" % [first_name(spec.male), last]
	var size: int = pick([1, 1, 2, 2, 3, 4])
	var members := []
	var names := [name]
	for i in size - 1:
		var m := Human.random_spec(rng)
		members.append(m)
		names.append("%s %s" % [first_name(m.male), last])
	var c := {"spec": spec, "photo_spec": spec, "name": name, "members": members, "names": names, "listed": names.duplicate(), "zone": s.zone,
		"violations": [], "hazard": false, "priority": "", "arm": "No visible injuries.", "size": size}
	if rng.randf() < 0.36:
		var why: String = pick(["elderly", "injured", "medical"])
		c.priority = why
		match why:
			"elderly":
				if size > 1:
					members[0].age = 0.95; members[0].hair_color = 5
				else:
					spec.age = 0.95; spec.hair_color = 5
			"injured":
				c.arm = "A deep cut on the forearm, roughly bandaged."
				spec.marks = [{"kind": "scratch", "where": "forearm"}]
			"medical":
				c.arm = "Carries a card: insulin-dependent."
	if rng.randf() < threat(0.42):
		match pick(["photo", "unlisted", "zone", "hazard", "hazard"]):
			"photo":
				c.photo_spec = Human.random_spec(rng, {"male": spec.male, "tone": spec.tone}); c.violations.append("The pass photograph is not this person.")
			"unlisted":
				var at := rng.randi() % names.size()
				c.listed[at] = random_name(rng.randf() < 0.5)
				c.violations.append("%s is not on the passenger list." % names[at])
			"zone":
				c.zone = pick(SCENARIOS.filter(func(x): return x.zone != s.zone)).zone
				c.violations.append("The pass is for zone %s, not %s." % [c.zone, s.zone])
			"hazard":
				c.hazard = true
				c.arm = s.sign
				c.violations.append("Signs of %s: needs medical transport." % s.hazard)
				match s.hazard:
					"a bite": spec.marks = [{"kind": "bite", "where": "neck"}]
					"contamination": spec.marks = [{"kind": "rash", "where": "neck"}, {"kind": "rash", "where": "face"}]
					"hypothermia": spec.condition = "pale"
					"ash inhalation": spec.mood = "ill"
					_: spec.marks = [{"kind": "scratch", "where": "forearm"}]
	c.greeting = pick(["Parang awa niyo na, kailangan na naming umalis.", "Ito na po ba ang last bus?", "Heto po ang evacuation pass namin.", "Grabe ang " + str(s.tl) + ", wala na ang bahay namin.", "Isakay niyo na po kami. Kumpleto kami."])
	return c

func arrive() -> void:
	super()
	_clear_family()
	for i in case.members.size():
		var h := Human.create(case.members[i])
		world.add_child(h)
		Scenery.blob(h, Vector3.ZERO, Vector2(0.8, 0.7))
		var goal := spot + Vector3([-0.75, 0.75, -1.45][i], 0, -0.55)
		h.position = goal + Vector3(-3.0, 0, 0)
		h.rotation.y = PI / 2
		h.mode = "walk"
		var tw := h.create_tween()
		tw.tween_property(h, "position", goal, 2.3)
		tw.tween_callback(func(): h.mode = "idle"; h.rotation.y = 0.0)
		family.append(h)

func _clear_family() -> void:
	for h: Human in family:
		h.queue_free()
	family.clear()

func on_arrive() -> void:
	if photo_vp: photo_vp.queue_free()
	photo_vp = Documents.photo(self, case.photo_spec)

func _send_bus() -> void:
	if state.buses <= 0:
		panel_text("No vehicles", "There are no more buses. HOLD anyone still waiting: they go to the rooftop shelter.")
		return
	if state.seats > 3:
		state.wasted += 1
		score -= 40
		panel_text("Dispatch", "[color=#ffb74d]The bus left with %d empty seats (-40).[/color]" % state.seats)
	else:
		panel_text("Dispatch", "The bus is away, well filled.")
	Audio.play("engine")
	var old := bus
	var tw: Tween = old.create_tween()
	tw.tween_property(old, "position:x", 24.0, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(old.queue_free)
	state.buses -= 1
	if state.buses > 0:
		state.seats = capacity()
		_new_bus(true)
	else:
		state.seats = 0
		bus = Node3D.new()
		world.add_child(bus)
	_refresh_top()

func advice() -> String:
	if case.hazard: return "refer"
	if not case.violations.is_empty(): return "deny"
	if case.priority != "":
		return "board" if state.seats >= case.size or state.buses > 1 else "hold"
	return "board" if state.seats - case.size >= 2 else "hold"

func truth() -> String:
	if case.hazard: return "refer"
	if not case.violations.is_empty(): return "deny"
	if case.priority != "":
		if state.seats < case.size:
			if state.buses <= 1: return "hold"
			_send_bus()
		return "board"
	return "board" if state.seats - case.size >= 2 else "hold"

func use_tool(t: String) -> void:
	match t:
		"pass":
			Audio.play("paper")
			look_at_part("body")
			open_panel("Evacuation pass").add_child(Documents.card({"title": "EVACUATION PASS", "authority": "Civil Protection Agency", "color": Color(0.55, 0.3, 0.05), "genuine": true, "photo": photo_vp.get_texture(),
				"fields": [["Holder", case.name], ["Zone", case.zone], ["Household", "%d person(s)" % case.size], ["Names", "\n".join(PackedStringArray(case.names))]]}))
		"list":
			Audio.play("paper")
			panel_text("Passenger list — zone %s" % scenario().zone, "Registered at this address:\n\n• " + "\n• ".join(PackedStringArray(case.listed)))
		"face":
			close_panel()
			look_at_part("face")
		"check":
			look_at_part("face" if case.hazard else "body")
			panel_text("Household check", "%s\n\nPriority: %s" % [case.arm, {"": "none seen", "elderly": "[b]elderly member[/b]", "injured": "[b]injured[/b]", "medical": "[b]medical dependency[/b]"}[case.priority]])
		"ask":
			var v := open_panel("Question them")
			for q in [["Saan po kayo nakatira?", "Sa %s district po." % case.zone.capitalize()], ["May injured o masama ba ang pakiramdam?", "Wala po, okay lang kami. Pasakayin niyo na kami." if case.hazard else ("Opo, tulungan niyo po kami." if case.priority != "" else "Wala naman po, salamat sa Diyos.")], ["Ilan po kayong lahat?", ["Ako lang po.", "Dalawa po kami.", "Tatlo po kami.", "Apat po kami."][case.size - 1]]]:
				v.add_child(UI.button(q[0], say.bind(q[1]), UI.NEUTRAL, Vector2(560, 68)))
		"send":
			_send_bus()

func judge(decision: String) -> Dictionary:
	if decision == "board" and state.seats < case.size:
		say("Hala, hindi kami kasyang lahat!")
		panel_text("Not enough seats", "%d seats free, %d people. Send the bus, or choose another option." % [state.seats, case.size])
		return {}
	var want: String
	if case.hazard: want = "refer"
	elif not case.violations.is_empty(): want = "deny"
	elif case.priority != "": want = "board" if state.seats >= case.size else "hold"
	else: want = "board" if state.seats - case.size >= 2 else "hold"
	var r := {"correct": decision == want, "stopped": not case.violations.is_empty() and decision != "board", "penalty": 60,
		"stamp": {"board": "BOARD", "hold": "HOLD", "refer": "MEDICAL", "deny": "DENIED"}[decision], "color": {"board": UI.GOOD, "hold": UI.NEUTRAL, "refer": UI.WARN, "deny": UI.BAD}[decision]}
	if decision == "board":
		state.seats -= case.size
		state.saved += case.size
	elif decision == "hold":
		state.held += case.size
	r.message = "• " + "\n• ".join(PackedStringArray(case.violations)) if not case.violations.is_empty() else ("A priority household." if case.priority != "" else "An eligible household.")
	if not r.correct:
		r.note = "\nThe right call was [b]%s[/b]." % want.to_upper()
		if case.priority != "" and decision == "deny": r.penalty = 100
		if case.hazard and decision == "board": r.penalty = 110
	return r

## Boarding households file in through the bus door one by one; the others leave together to the left.
func depart(decision: String) -> void:
	var people: Array = [subject] + family
	var boarding := decision == "board"
	people.sort_custom(func(a, b): return a.position.x > b.position.x if boarding else a.position.x < b.position.x)
	var last: Tween = null
	for k in people.size():
		var h: Human = people[k]
		if boarding:
			last = walk_route(h, [Vector3(1.6, 0, -2.0), Vector3(2.6, 0, -2.7), Vector3(2.6, 0, -3.3)], 2.6, k * 0.3)
			last.tween_callback(h.hide)
		else:
			last = walk_route(h, [Vector3(h.position.x - 0.5, 0, -0.5), Vector3(-6.0, 0, -0.6)], 2.6, k * 0.12)
	last.tween_callback(next_case)
	_footsteps(5)

func _process(dt: float) -> void:
	super(dt)
	if shake > 0.0 and fmod(Time.get_ticks_msec() / 1000.0, 9.0) < 0.8:
		cam.h_offset += randf_range(-shake, shake)
		cam.v_offset = randf_range(-shake, shake)

func failure() -> String:
	return "Too many wrong calls. Command has replaced you." if mistakes >= lives() else ""

func shift_report() -> String:
	return "\nPeople evacuated: [b]%d[/b]   Held for later: [b]%d[/b]   Buses sent nearly empty: [b]%d[/b]" % [state.get("saved", 0), state.get("held", 0), state.get("wasted", 0)]
