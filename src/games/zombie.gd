extends "res://src/games/base_game.gd"
## Gate Officer: screen survivors, manage quarantine and keep the settlement alive.

const ROLES := {"medic": ["a field medic", "medicine", 5, "medic po ako"], "farmer": ["a farmer with seed stock", "food", 14, "magsasaka po ako, may dala akong binhi"], "mechanic": ["a mechanic who can fix the generator", "morale", 10, "mekaniko po ako, kaya kong ayusin ang generator"]}

var tested := {}
var rolled := false
var walkers: Array = []
var _groan := 5.0
var thermometer: Label3D

func title() -> String: return "Gate Officer — Outbreak"

func rules(_d: int) -> String:
	var s := _settlement()
	var t := "[color=#dbad4d][b]Settlement:[/b][/color] %d people • food %d • medicine %d • morale %d\n\n" % [s.population, s.food, s.medicine, s.morale]
	t += "• [b]ALLOW[/b] healthy survivors.\n• [b]DENY[/b] the bitten and anyone with a forged certificate.\n• [b]QUARANTINE[/b] the uncertain: fever without a clear cause, early signs, or contaminated belongings. Beds: %d.\n" % beds()
	t += "• Normal temperature is 36.1–37.4 °C. Heat and ordinary flu can raise it.\n• A bite leaves two curved rows of punctures. Dog scratches leave parallel lines.\n• Infection shows as dark branching veins and bloodshot eyes — but not at first.\n"
	if day >= 3:
		t += "• Genuine immunity certificates start with [b]IM-7[/b] and are signed by [b]Dr. Ilse Varga[/b].\n"
	return t + "\nLose the settlement's morale or food and it falls."

func facts() -> Array:
	var s := _settlement()
	var out := ["Quarantine beds used: %d of %d" % [s.quarantine.size(), beds()]]
	if day >= 3: out.append("Real certificate: starts IM-7, signed Dr. Ilse Varga")
	return out

func case_count(d: int) -> int: return mini(4 + d, 10)

func beds() -> int: return int(R.get("beds", 3 + (1 if Save.has("beds") else 0)))

func _settlement() -> Dictionary:
	if state.has("s"):
		return state.s
	var saved: Dictionary = Save.data.games.zombie.get("settlement", {}) if persistent() else {}
	if saved.is_empty():
		saved = {"population": 40, "food": 60, "medicine": 10, "morale": 70, "quarantine": []}
	state.s = saved.duplicate(true)
	return state.s

func build_world() -> void:
	spot = Vector3(0, 0, -0.55)
	focus_body = Vector3(0, 1.18, 0)
	dist_body = 2.9
	var night := day % 2 == 0
	Scenery.environment(world, mood("night" if night else "overcast"))
	Scenery.ground(world, "ground", Vector2(70, 70), 0.3)
	var g := Scenery.gate(world, Vector3(2.4, 0, -6.0), 4.4)
	Scenery.text(g, "%s SAFE ZONE\nSTOP — SCREENING REQUIRED" % Places.info(place).post, Vector3(0, 3.45, 0.24), 0.2, Color(0.95, 0.85, 0.6))
	Scenery.fence(world, Vector3(-6.4, 0, -6.0), 9.0)
	var r := RandomNumberGenerator.new()
	r.seed = day * 7
	Scenery.tower(world, Vector3(-3.3, 0, -7.6), r)
	Scenery.tower(world, Vector3(8.2, 0, -7.0))
	Places.backdrop(world, place, -11.5, Vector3.ZERO, false, true)
	for x in [-4.6, 4.0]:
		Scenery.barrier(world, Vector3(x, 0, -2.2), 2.4, -0.25 if x < 0 else 0.3)
	Scenery.barrier(world, Vector3(-3.2, 0, -4.3), 2.0, 0.1, false)
	var wreck := Scenery.vehicle(world, "sedan", Color(0.22, 0.12, 0.08), "0000")
	wreck.position = Vector3(-8.0, -0.12, -10.5)
	wreck.rotation = Vector3(0, 0.6, 0.09)
	Scenery.smoke(world, Vector3(-9.0, 0.8, -11.5), 1.6)
	Scenery.smoke(world, Vector3(10.0, 3.0, -18.0), 3.0)
	for i in 3:
		Scenery.crate(world, Vector3(2.4 + i * 0.55, 0, -2.9 - (i % 2) * 0.4), 0.5, "wood", i * 0.5)
	for i in 4:
		var drum := Vector3(-2.6 - i * 0.55, 0, -1.6 - (i % 2) * 0.5)
		Scenery.cyl(world, 0.27, 0.8, drum + Vector3(0, 0.4, 0), Mats.pbr("rust", Color.WHITE, 1.4, 0.6, 0.4))
		Scenery.blob(world, drum, Vector2(0.8, 0.8))
	Scenery.desk(world, Vector3(1.75, 0, 0.45), 1.6)
	thermometer = Scenery.text(world, "", Vector3(0.45, 1.75, -0.45), 0.11, Color(1, 0.85, 0.4))
	thermometer.outline_size = 24
	Scenery.lamp(world, Vector3(-3.0, 0, -0.8), true, Color(1.0, 0.86, 0.62))
	Scenery.omni(world, Vector3(1.2, 2.8, 1.4), Color(1.0, 0.9, 0.75), 0.9 if night else 0.35, 6.0)
	if night:
		Scenery.rain(world, 350)
	var guard := Human.create(Human.staff_spec(r, "soldier"))
	guard.position = Vector3(2.15, 0, -1.6)
	guard.rotation.y = -0.5
	world.add_child(guard)
	Scenery.blob(world, guard.position, Vector2(0.8, 0.7))
	for i in 3:
		var z := Human.create(Human.random_spec(r, {"condition": "zombie", "marks": [{"kind": "bite", "where": "neck"}]}))
		z.mode = "zwalk"
		world.add_child(z)
		z.position = Vector3(-7.0 + i * 2.2, 0, -9.0 - i * 1.3)
		z.rotation.y = PI / 2
		walkers.append(z)

func _process(dt: float) -> void:
	super(dt)
	for i in walkers.size():
		var z: Human = walkers[i]
		z.position.x += dt * (0.14 + i * 0.03) * (1.0 if z.rotation.y > 0 else -1.0)
		if absf(z.position.x + 5.0) > 6.0:
			z.rotation.y = -signf(z.position.x + 5.0) * PI / 2
			z.position.x = clampf(z.position.x, -11.0, 1.0)
	_groan -= dt
	if _groan <= 0:
		_groan = randf_range(8.0, 16.0)
		Audio.play("zombie_groan", randf_range(0.8, 1.15))

func tools() -> Array:
	return [["eyes", "Eyes"], ["temp", "Temperature"], ["arms", "Arms"], ["ask", "Question"], ["records", "Records"], ["bag", "Bag"], ["test", "Blood Test (%d)" % state.get("tests", 0)]]

func decisions() -> Array:
	return [["deny", "DENY", UI.BAD], ["quarantine", "QUARANTINE", UI.WARN], ["allow", "ALLOW", UI.GOOD]]

func shift_start() -> void:
	var s := _settlement()
	state.tests = supply_of(2 + (2 if Save.has("lab") else 0) + (1 if s.medicine >= 12 else 0))
	var report: Array = []
	for p in s.quarantine:
		if p.infected:
			report.append("%s turned in quarantine and was contained safely." % p.name)
			s.morale += 2
		else:
			report.append("%s was cleared and joined the settlement." % p.name)
			s.population += 1
			s.morale += 3
	s.quarantine = []
	s.food -= int(s.population / 8.0)
	s.food += 8
	_clamp(s)
	state.night_report = report
	if not report.is_empty():
		Save.achievement_unlocked.emit("Quarantine results: " + " ".join(PackedStringArray(report)))

func _clamp(s: Dictionary) -> void:
	s.morale = clampi(int(s.morale), 0, 100)
	s.food = clampi(int(s.food), 0, 120)
	s.medicine = clampi(int(s.medicine), 0, 40)
	s.population = maxi(int(s.population), 0)

func status_text() -> String:
	var s := _settlement()
	return "Pop %d  Food %d  Med %d  Morale %d  Beds %d/%d" % [s.population, s.food, s.medicine, s.morale, s.quarantine.size(), beds()]

func make_case(i: int) -> Dictionary:
	var roll := rng.randf()
	var kind := "healthy"
	if roll < 0.28: kind = "healthy"
	elif roll < 0.48: kind = "odd"
	elif roll < 0.66: kind = "bitten"
	elif roll < 0.77: kind = "hidden"
	elif roll < 0.86: kind = "early"
	elif roll < 0.93: kind = "contaminated"
	else: kind = "forged"
	if day == 1 and kind in ["early", "forged", "contaminated"]: kind = "bitten" if kind == "forged" else "odd"
	if day == 2 and kind == "forged": kind = "hidden"
	if day >= 3 and rng.randf() < 0.08: kind = "forged"
	if kind in ["healthy", "odd"] and rng.randf() < float(R.threat) - 1.0: kind = "bitten" if day == 1 else pick(["bitten", "hidden", "early"])
	elif kind in ["bitten", "hidden"] and rng.randf() < 1.0 - float(R.threat): kind = "healthy"
	var spec := Human.random_spec(rng, {"backpack_": true})
	spec.outfit.sleeve = 0.97
	spec.outfit.backpack = rng.randf() < 0.55
	var c := {"name": random_name(spec.male), "kind": kind, "role": "", "temp": rng.randf_range(36.2, 37.2), "bag": ["canned food", "water bottle", pick(["a family photo", "a torch", "a blanket", "a map", "batteries"])],
		"story": "Naglakad po ako galing %s. Wala namang humawak sa akin." % pick(["sa river district", "sa Eastfield", "sa lumang quarry", "sa rail yard"]), "arm": "Clean. No wounds.", "eyes": "Clear and focused.", "test": false, "cert": "", "signer": "", "infected": false}
	var marks: Array = []
	match kind:
		"odd":
			var why: String = pick(["heat", "flu", "scar", "dog", "tired"])
			match why:
				"heat":
					c.temp = rng.randf_range(37.6, 38.1); c.story = "Anim na oras akong naghila ng kariton sa init. Wala pa akong inom simula tanghali."; spec.condition = "fever"
				"flu":
					c.temp = rng.randf_range(37.6, 38.2); c.story = "Sipon lang po ito. Buong linggo nang tumutulo ang ilong ko."; spec.mood = "ill"; c.bag.append("cold tablets")
				"scar":
					marks.append({"kind": "scratch", "where": "forearm"}); c.arm = "Parallel healed lines, pale edges. An old injury."; c.story = "Sa barbed wire po 'yan, ilang linggo na."; c.bite_answer = "Hindi po. " + c.story
				"dog":
					marks.append({"kind": "scratch", "where": "forearm"}); c.arm = "Three parallel scratches. No punctures."; c.story = "May asong gala po na tumalon sa akin kanina."; c.bite_answer = "Hindi po kagat ng infected. " + c.story
				"tired":
					spec.condition = "pale"; c.story = "Tatlong araw na po akong walang tulog."; spec.mood = "ill"
		"bitten":
			c.infected = true; c.test = true
			var where: String = "forearm" if rng.randf() < 0.75 else "neck"
			marks.append({"kind": "bite", "where": where})
			c.arm = "A fresh bite: two curved rows of punctures." if where == "forearm" else "Arms clean — but look at the neck."
			c.temp = rng.randf_range(37.0, 38.6)
			c.story = pick(["Wala po 'yan. Nadapa lang ako sa bubog.", "Parang awa niyo na, 'wag niyo akong palabasin.", "Okay na okay po ako, promise."])
			spec.mood = "nervous"
		"hidden":
			c.infected = true; c.test = true
			c.temp = rng.randf_range(38.2, 39.6)
			marks.append({"kind": "veins", "where": "neck"})
			spec.condition = "infected"
			c.eyes = "Bloodshot, pupils slow to react."
			c.story = pick(["Pagod lang po ako. Papasukin niyo na ako.", "Sa tubig lang 'to, sumama ang tiyan ko. 'Yun lang."])
		"early":
			c.infected = true; c.test = true
			c.temp = rng.randf_range(37.6, 38.0)
			c.story = pick(["May humablot po sa akin kahapon pero nakatakas ako... ay, nakakita lang pala ako. Sa malayo.", "Ilang araw na akong mag-isa. Ay, kasama ko pa pala ang kaibigan ko kagabi. Nagkasakit siya."])
			spec.mood = "nervous"
		"contaminated":
			c.bag.append("a jacket soaked in dark blood")
			c.story = "Sa kuya ko po ang jacket na 'yan. Hindi ko kayang iwanan."
		"forged":
			c.infected = true; c.test = true
			marks.append({"kind": "bite", "where": "forearm"})
			c.arm = "A recent bite, half hidden by dirt."
			c.cert = "IM-%d%03d" % [pick([1, 4, 9]), rng.randi() % 1000] if rng.randf() < 0.5 else "IM-7%03d" % (rng.randi() % 1000)
			c.signer = "Dr. Ilse Varga" if not c.cert.begins_with("IM-7") else pick(["Dr. Ilsa Vargo", "Dr. I. Vargas", "Dr. Ilse Vargha"])
			c.story = "Immune po ako. Nasa certificate ang lahat."
	if day >= 3 and kind in ["healthy", "odd"] and rng.randf() < 0.18:
		c.cert = "IM-7%03d" % (rng.randi() % 1000); c.signer = "Dr. Ilse Varga"
	if rng.randf() < 0.16 and kind in ["healthy", "odd", "early"]:
		c.role = pick(ROLES.keys())
		c.story += " Kung makakatulong po, %s." % ROLES[c.role][3]
	spec.marks = marks
	c.spec = spec
	c.greeting = pick(["Papasukin niyo po ako, dumidilim na.", "Sabi po nila safe dito.", "'Wag po kayong babaril! Tao po ako!", "Wala na po akong ibang mapupuntahan.", "Pakibuksan po ang gate. Please."])
	return c

func on_arrive() -> void:
	tested = {}
	rolled = false
	thermometer.text = ""

func on_leave(decision: String) -> void:
	thermometer.text = ""
	if decision == "allow":
		Audio.play("gate")

func _log(t: String) -> void:
	panel_text("Examination", t)

func use_tool(t: String) -> void:
	match t:
		"eyes":
			look_at_part("face")
			_log("[b]Eyes and face[/b]\n%s\n\n%s" % [case.eyes, "Skin is clammy and grey-tinged." if case.spec.condition == "infected" else ("Flushed and sweating." if case.spec.condition == "fever" else "Drag to look around; pinch to zoom.")])
		"temp":
			look_at_part("body")
			Audio.play("beep")
			thermometer.text = "%.1f °C" % case.temp
			var note := ""
			if Save.has("thermo"):
				note = "\n[color=#ff8a80]Outside the normal range.[/color]" if case.temp > 37.4 else "\n[color=#7fd694]Within the normal range.[/color]"
			_log("[b]Temperature:[/b] %.1f °C%s" % [case.temp, note])
		"arms":
			if not rolled:
				rolled = true
				var s: Dictionary = case.spec.duplicate(true)
				s.outfit.sleeve = 0.34
				s.outfit.jacket = false
				var at := subject.position
				spawn_subject(s)
				subject.position = at
			subject.mode = "showarm"
			subject._pose(0.0)
			var neck: bool = case.spec.marks.any(func(m): return m.where == "neck" and m.kind == "bite")
			if neck: look_at_part("face")
			else: look_at_part("arm")
			_log("[b]Arms[/b]\n" + case.arm)
		"ask":
			var v := open_panel("Question the survivor")
			for q in [["Saan po kayo galing?", case.story], ["Nakagat o nakalmot ba kayo?", _answer_bite()], ["Kumusta ang pakiramdam ninyo?", "Masama po... medyo nahihilo." if case.spec.condition in ["infected", "fever"] else pick(["Gutom at pagod, pero buhay pa.", "Okay lang po. Giniginaw lang."])]]:
				v.add_child(UI.button(q[0], say.bind(q[1]), UI.NEUTRAL, Vector2(560, 68)))
		"records":
			Audio.play("paper")
			var v := open_panel("Records")
			if case.cert != "":
				v.add_child(Documents.card({"title": "IMMUNITY CERTIFICATE", "authority": "Haven Medical Board", "color": Color(0.14, 0.38, 0.3), "genuine": case.cert.begins_with("IM-7") and case.signer == "Dr. Ilse Varga",
					"fields": [["Holder", case.name], ["Serial", case.cert], ["Physician", case.signer], ["Issued", date(today() - 86400 * 40)]]}))
			else:
				v.add_child(UI.label("No certificate or medical record.", 24, UI.DIM))
		"bag":
			var v := open_panel("Belongings")
			var bad: bool = case.kind == "contaminated"
			v.add_child(UI.rich("• " + "\n• ".join(PackedStringArray(case.bag)) + ("\n\n[color=#ffb74d]The jacket is contaminated.[/color]" if bad else "")))
		"test":
			if tested.has("done"):
				_log("[b]Blood test:[/b] %s" % tested.done)
			elif state.get("tests", 0) <= 0:
				_log("No test kits left this shift.")
			else:
				state.tests -= 1
				Audio.play("scan")
				tested.done = "[color=#ff8a80]POSITIVE[/color]" if case.test else "[color=#7fd694]NEGATIVE[/color]"
				_log("[b]Blood test:[/b] " + tested.done)
				_fill_bar(true)

func _answer_bite() -> String:
	match case.kind:
		"bitten", "forged": return pick(["Hindi! Bakit niyo naman natanong 'yan?", "Hindi po. Never. Kahit isang beses."])
		"early": return "Nahablot lang siguro. Hindi nakagat... yata."
		"odd": return case.get("bite_answer", "Wala po, hindi ako nakagat o nakalmot.")
	return "Hindi po."

func judge(decision: String) -> Dictionary:
	var s := _settlement()
	if decision == "quarantine" and s.quarantine.size() >= beds():
		say("Wala na bang kama para sa akin?")
		panel_text("Quarantine full", "All %d beds are occupied. You must ALLOW or DENY." % beds())
		return {}
	var k: String = case.kind
	var accepted: Array = {"healthy": ["allow"], "odd": ["allow", "quarantine"], "bitten": ["deny"], "hidden": ["quarantine", "deny"], "early": ["quarantine", "deny"], "contaminated": ["quarantine"], "forged": ["deny"]}[k]
	var why: String = {"healthy": "A healthy survivor.", "odd": "Unusual symptoms, but not infected.", "bitten": "They had been bitten.", "hidden": "They were hiding an infection.", "early": "They were in the first hours of infection.", "contaminated": "Healthy, but carrying contaminated belongings.", "forged": "The certificate was forged and they were bitten."}[k]
	var r := {"correct": decision in accepted, "message": why, "penalty": 60, "stopped": case.infected and decision != "allow",
		"stamp": {"allow": "ADMITTED", "quarantine": "QUARANTINE", "deny": "TURNED AWAY"}[decision], "color": {"allow": UI.GOOD, "quarantine": UI.WARN, "deny": UI.BAD}[decision]}
	var note := ""
	match decision:
		"allow":
			if case.infected:
				var dead := rng.randi_range(3, 7)
				s.population -= dead; s.morale -= 18; s.medicine -= 3; r.penalty = 110
				note = "\n[color=#ff8a80]OUTBREAK! %d residents were lost before it was contained.[/color]" % dead
				Audio.play("zombie_snarl")
				Audio.play("alarm")
			else:
				s.population += 1; s.food -= 1; s.morale += 2
				if k == "contaminated":
					s.medicine -= 3; s.morale -= 5; note = "\nThe blood-soaked jacket made two residents sick."
				if case.role != "":
					var perk: Array = ROLES[case.role]
					s[perk[1]] += perk[2]
					note += "\n[color=#7fd694]%s joined: +%d %s.[/color]" % [perk[0].capitalize(), perk[2], perk[1]]
		"quarantine":
			s.quarantine.append({"name": case.name, "infected": case.infected})
			s.food -= 2
			if k == "bitten" or k == "forged":
				r.penalty = 30; note = "\nA confirmed bite should not be brought inside, even to quarantine."
			elif k == "healthy":
				r.penalty = 30; note = "\nA bed and food were wasted on a healthy person."
			else:
				note = "\nThey will be observed until the next shift."
		"deny":
			if not case.infected:
				s.morale -= 7
				note = "\nWord spreads that you turned a healthy person away to die."
	_clamp(s)
	r.note = note
	return r

func truth() -> String:
	var t: String = {"healthy": "allow", "odd": "allow", "bitten": "deny", "hidden": "quarantine", "early": "quarantine", "contaminated": "quarantine", "forged": "deny"}[case.kind]
	if t == "quarantine" and _settlement().quarantine.size() >= beds():
		return "allow" if case.kind == "contaminated" else "deny"
	return t

func fatal_mistakes() -> int:
	return lives() + 2

func failure() -> String:
	var s := _settlement()
	var reason := ""
	if s.morale <= 0: reason = "Morale collapsed. The settlement has torn itself apart."
	elif s.food <= 0: reason = "The food is gone. The settlement is abandoned."
	elif s.population <= 20: reason = "Too few survivors remain to hold the walls."
	if reason == "" and mistakes >= lives() + 2:
		reason = "The council has lost faith in you and relieved you of the gate."
	if reason != "" and persistent():
		Save.data.games.zombie.erase("settlement")
	return reason

func shift_report() -> String:
	var s := _settlement()
	if persistent():
		Save.data.games.zombie["settlement"] = s.duplicate(true)
	return "\nSettlement: %d people, food %d, medicine %d, morale %d.\nIn quarantine overnight: %d." % [s.population, s.food, s.medicine, s.morale, s.quarantine.size()]
