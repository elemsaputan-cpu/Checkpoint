extends "res://src/games/base_game.gd"
## Prison Gate Officer: control visitor access to Blackstone Correctional Facility.

const CLASSES := ["Minimum", "Medium", "Maximum"]
const ALLOWED := ["clothes", "shoes", "keys"]
const SEVERE := ["pistol", "knife", "explosive", "narcotics"]

var photo_vp: SubViewport
var lamp: MeshInstance3D
var siren: OmniLight3D
var alert_label: Label3D
var uv_on := false
var _spin := 0.0

func title() -> String: return "Prison Gate Officer"
func ambience_name() -> String: return "amb_prison"
func case_count(d: int) -> int: return mini(5 + d, 10)

func locked_block() -> String:
	return ["A", "B", "C"][(day * 7) % 3]

func rules(d: int) -> String:
	var t := "[color=#dbad4d][b]Today: %s[/b][/color]\n" % date(today())
	t += "• Visitors need a [b]valid photo ID[/b] matching their face and a [b]visitor pass dated today[/b].\n"
	if d >= 2: t += "• Check the [b]Register[/b]: prisoner number, name and block must match the pass, and the visitor must be on the approved list.\n"
	if d >= 3:
		t += "• [b]Legal[/b] visitors also need a current bar licence. Legal visitors need not be on the approved list.\n"
		t += "• No [b]phones or laptops[/b] inside. Use the [b]Detector[/b] and [b]Search[/b].\n"
		t += "• [color=#ff8a80]Weapons, explosives, drugs or forged papers: raise the ALARM.[/color] Everything else: DENY.\n"
	if d >= 4: t += "• Genuine passes carry an [b]8-point[/b] seal that glows under [b]UV[/b].\n• Maximum-security prisoners may only be visited between [b]13:00 and 15:00[/b].\n"
	if d >= 5: t += "• [color=#ff8a80]Block %s is under lockdown: legal visitors only.[/color]\n" % locked_block()
	return t

func tips() -> Array:
	return [["Papers", "Open [b]Papers[/b] and compare the ID photo with the face. The pass must be dated today."],
		["Register and search", "From day 2 use the [b]Register[/b]. From day 3 search belongings."],
		["Three choices", "[b]ADMIT[/b] a clean visit, [b]DENY[/b] broken rules, and raise the [b]ALARM[/b] for contraband or forgery."]]

func build_world() -> void:
	spot = Vector3(0, 0, -0.55)
	focus_body = Vector3(0, 1.2, 0)
	dist_body = 3.0
	Scenery.environment(world, mood("overcast" if day % 2 else "day"))
	Scenery.ground(world, "concrete", Vector2(60, 60), 0.5)
	var con := Mats.pbr("concrete", Color(0.72, 0.72, 0.7), 0.5)
	var dark := Mats.pbr("metal", Color(0.25, 0.27, 0.3), 1.0, 0.45, 0.6)
	# cell block: two tiers of barred cells with prisoners
	Scenery.box(world, Vector3(13, 6.2, 0.4), Vector3(0, 3.1, -9.2), con)
	var r := RandomNumberGenerator.new()
	r.seed = 400 + day
	for tier in 2:
		var y := tier * 2.9
		for i in 5:
			var x := -5.2 + i * 2.6
			Scenery.box(world, Vector3(0.2, 2.7, 1.5), Vector3(x - 1.3, y + 1.35, -8.3), con)
			Scenery.box(world, Vector3(2.2, 2.3, 0.02), Vector3(x, y + 1.2, -8.95), Mats.flat(Color(0.07, 0.07, 0.08), 0.9))
			Scenery.box(world, Vector3(1.1, 0.14, 0.6), Vector3(x + 0.5, y + 0.5, -8.6), dark)
			Scenery.bars(world, Vector3(x, y, -7.6), 2.35, 2.6)
			Scenery.text(world, "%s-%02d" % ["ABC"[i % 3], tier * 10 + i + 1], Vector3(x, y + 2.72, -7.5), 0.16, Color(0.9, 0.85, 0.6))
		Scenery.box(world, Vector3(13.2, 0.18, 1.7), Vector3(0, y + 2.75, -8.25), con)
	for i in [0, 2, 3]:
		var spec := Human.random_spec(r, {"male": true})
		spec.outfit.merge({"shirt_rgb": Color(0.85, 0.34, 0.04), "pants_rgb": Color(0.8, 0.3, 0.03), "jacket": false, "backpack": false, "tie": false}, true)
		Scenery.person(world, spec, Vector3(-5.2 + i * 2.6 - 0.2, 0, -8.2), r.randf_range(-0.4, 0.4))
	# inner fence with razor wire and watchtowers
	Scenery.fence(world, Vector3(-7.5, 0, -5.0), 7.0)
	Scenery.fence(world, Vector3(7.8, 0, -5.0), 7.0)
	Scenery.tower(world, Vector3(-7.0, 0, -7.5), r)
	Scenery.tower(world, Vector3(7.6, 0, -7.5))
	Scenery.building(world, Vector3(-13.0, 0, -15.0), Vector3(9, 7, 3), "brick", false, 21, true)
	Scenery.building(world, Vector3(12.0, 0, -16.0), Vector3(10, 8, 3), "concrete", false, 22, true)
	# barred security gate, metal detector, cameras, waiting area
	for x in [-3.9, 3.9]:
		Scenery.box(world, Vector3(0.5, 3.4, 0.5), Vector3(x, 1.7, -3.6), con)
		Scenery.security_camera(world, Vector3(x, 3.05, -3.25), -signf(x) * 0.5)
	Scenery.bars(world, Vector3(-2.65, 0, -3.6), 2.0)
	Scenery.bars(world, Vector3(2.65, 0, -3.6), 2.0)
	Scenery.box(world, Vector3(8.3, 0.45, 0.45), Vector3(0, 3.45, -3.6), dark)
	Scenery.text(world, "BLACKSTONE CORRECTIONAL FACILITY — ALL VISITORS ARE SEARCHED", Vector3(0, 3.45, -3.36), 0.17, Color(0.95, 0.9, 0.75))
	lamp = Scenery.detector(world, Vector3(1.85, 0, -1.7))
	for i in 3:
		Scenery.chair(world, Vector3(-3.6 + i * 0.6, 0, -2.6), 0.5)
	Scenery.person(world, Human.random_spec(r), Vector3(-2.9, 0, -2.2), 0.7)
	Scenery.person(world, Human.staff_spec(r, "guard"), Vector3(2.55, 0, -1.2), -0.6)
	Scenery.person(world, Human.staff_spec(r, "police"), Vector3(-1.9, 0, -4.4), 0.2)
	var desk := Scenery.desk(world, Vector3(0.1, 0, 0.28), 2.5)
	desk.find_child("screen", true, false).text = "VISITOR REGISTER\nONLINE"
	for x in [-1.45, 1.6]:
		Scenery.box(world, Vector3(0.1, 2.8, 0.1), Vector3(x, 1.4, 0.0), dark)
	Scenery.box(world, Vector3(3.15, 0.14, 0.12), Vector3(0.07, 2.62, 0.0), dark)
	Scenery.omni(world, Vector3(0.6, 2.6, 0.9), Color(1.0, 0.92, 0.82), 0.7, 4.0)
	siren = Scenery.omni(world, Vector3(0, 3.2, -2.8), Color(1.0, 0.1, 0.05), 0.0, 8.0)
	alert_label = Scenery.text(world, "", Vector3(0, 2.95, -3.3), 0.2, Color(1.0, 0.3, 0.2))
	alert_label.outline_size = 30

func _process(dt: float) -> void:
	super(dt)
	_spin += dt * 7.0
	siren.light_energy = maxf(0.0, sin(_spin)) * 2.5 if alert_label.text != "" else 0.0

func tools() -> Array:
	var t := [["docs", "Papers"], ["face", "Face"], ["ask", "Question"]]
	if day >= 2: t.append(["register", "Register"])
	if day >= 3:
		t.append(["detector", "Detector"])
		t.append(["search", "Search"])
	if day >= 4: t.append(["uv", "UV Lamp"])
	return t

func decisions() -> Array:
	return [["alert", "ALARM", UI.BAD], ["deny", "DENY", UI.WARN], ["admit", "ADMIT", UI.GOOD]]

func truth() -> String:
	if case.severe: return "alert"
	return "deny" if not case.violations.is_empty() else "admit"

func make_case(_i: int) -> Dictionary:
	var spec := Human.random_spec(rng)
	var category: String = pick(["Family", "Family", "Friend", "Legal"] if day >= 3 else ["Family", "Family", "Friend"])
	var name := random_name(spec.male)
	var pname := random_name(true)
	var block: String = pick(["A", "B", "C"])
	var pclass: int = rng.randi_range(0, 2)
	var hour := rng.randi_range(9, 16)
	if pclass == 2 and day >= 4:
		hour = rng.randi_range(13, 14)
	var c := {"spec": spec, "photo_spec": spec, "name": name, "category": category, "prisoner": pname, "pno": "%s-%04d" % [block, rng.randi_range(1000, 9999)],
		"block": block, "class": pclass, "hour": hour, "violations": [], "severe": false, "genuine": true, "approved": true,
		"expiry": today() + rng.randi_range(60, 1500) * 86400, "pass_date": today(), "bar_expiry": today() + rng.randi_range(40, 700) * 86400, "bag": [], "alert": false}
	c.reg_pno = c.pno
	c.reg_name = pname
	for k in rng.randi_range(1, 3):
		c.bag.append(pick(ALLOWED))
	if day >= 5 and block == locked_block() and category != "Legal" and rng.randf() > threat(0.3):
		c.block = pick(["A", "B", "C"].filter(func(b): return b != locked_block()))
		c.pno = c.block + c.pno.substr(1)
		c.reg_pno = c.pno
	if rng.randf() < threat(0.5):
		var pool := ["id_expired", "photo", "pass_date"]
		if day >= 2: pool += ["register", "register", "unapproved", "unapproved"]
		if day >= 3:
			pool += ["phone", "weapon", "weapon", "drugs"]
			if category == "Legal": pool += ["bar", "bar", "bar"]
		if day >= 4:
			pool += ["forged", "forged"]
			if pclass == 2: pool += ["hours", "hours", "hours"]
		match pick(pool):
			"id_expired":
				c.expiry = today() - rng.randi_range(1, 90) * 86400; c.violations.append("Photo ID expired on %s." % date(c.expiry))
			"photo":
				c.photo_spec = Human.random_spec(rng, {"male": spec.male, "tone": spec.tone}); c.severe = day >= 3; c.violations.append("The ID photograph is of someone else.")
			"pass_date":
				c.pass_date = today() + pick([-7, -1, 1, 7]) * 86400; c.violations.append("The visitor pass is dated %s, not today." % date(c.pass_date))
			"register":
				if rng.randf() < 0.5: c.reg_pno = c.pno.left(2) + str(rng.randi_range(1000, 9999))
				else: c.reg_name = random_name(true)
				c.violations.append("The pass does not match the prisoner register.")
			"unapproved":
				if category == "Legal":
					c.pass_date = today() - 86400; c.violations.append("The visitor pass is not for today.")
				else:
					c.approved = false; c.violations.append("The visitor is not on the prisoner's approved list.")
			"phone":
				c.bag.append(pick(["phone", "laptop"])); c.violations.append("Electronic device in belongings.")
			"weapon":
				var item: String = pick(["knife", "pistol", "explosive", "knife"])
				c.bag.append(item); c.severe = true; c.violations.append("Attempt to carry in a %s." % item)
			"drugs":
				c.bag.append("narcotics"); c.severe = true; c.violations.append("Drugs concealed in belongings.")
			"bar":
				c.bar_expiry = today() - rng.randi_range(5, 200) * 86400; c.violations.append("Bar licence expired on %s." % date(c.bar_expiry))
			"forged":
				c.genuine = false; c.severe = true; c.violations.append("The visitor pass is forged (wrong seal).")
			"hours":
				c.hour = pick([9, 10, 11, 16]); c.violations.append("Maximum-security visit outside 13:00–15:00.")
	if day >= 5 and c.block == locked_block() and c.category != "Legal":
		c.violations.append("Block %s is locked down to all but legal visitors." % c.block)
	c.alert = day >= 5 and c.block == locked_block()
	if (not c.violations.is_empty() and rng.randf() < 0.5) or rng.randf() < 0.1:
		c.spec = spec.duplicate(true)
		c.spec.mood = "nervous"
	c.xray = []
	for k in c.bag.size():
		var cell := Vector2(0.22 + 0.28 * (k % 3), 0.33 if k < 3 else 0.7)
		c.xray.append({"type": c.bag[k], "pos": cell + Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05)), "rot": rng.randf_range(-0.8, 0.8)})
	c.greeting = pick(["I'm here for a visit.", "My appointment is today.", "I've come a long way. Here are my papers.", "Officer. The pass, as requested.", "Can we do this quickly?"])
	return c

func on_arrive() -> void:
	uv_on = false
	if photo_vp: photo_vp.queue_free()
	photo_vp = Documents.photo(self, case.photo_spec)
	lamp.material_override = Mats.flat(Color(0.2, 0.9, 0.3), 0.3, 0.0, 1.5)
	alert_label.text = "LOCKDOWN — BLOCK %s" % locked_block() if case.alert else ""
	if case.alert: Audio.play("siren")
	subject.mode = "present"
	var s := subject
	get_tree().create_timer(1.1, false).timeout.connect(func():
		if is_instance_valid(s) and s.mode == "present": s.mode = "idle")

func on_leave(decision: String) -> void:
	alert_label.text = "SECURITY RESPONDING" if decision == "alert" else ""
	if decision == "alert": Audio.play("siren")
	elif decision == "admit": Audio.play("gate")

func use_tool(t: String) -> void:
	match t:
		"docs", "uv":
			uv_on = t == "uv" and not uv_on
			look_at_part("body")
			Audio.play("paper")
			var v := open_panel("Papers" + ("  (UV light)" if uv_on else ""))
			v.add_child(Documents.card({"title": "PHOTO IDENTITY CARD", "authority": "Ministry of Interior", "color": Color(0.13, 0.25, 0.45), "genuine": true, "photo": photo_vp.get_texture(),
				"fields": [["Name", case.name], ["Expires", date(case.expiry)]]}, uv_on))
			v.add_child(Documents.card({"title": "VISITOR PASS", "authority": "Blackstone Visits Office", "color": Color(0.45, 0.24, 0.1), "genuine": case.genuine,
				"fields": [["Visitor", case.name], ["Category", case.category], ["Prisoner", case.prisoner], ["Number", case.pno], ["Block", case.block], ["Date", date(case.pass_date)], ["Time", "%02d:00" % case.hour]]}, uv_on))
			if case.category == "Legal" and day >= 3:
				v.add_child(Documents.card({"title": "BAR LICENCE", "authority": "Meridia Bar Council", "color": Color(0.25, 0.12, 0.3), "genuine": true,
					"fields": [["Counsel", case.name], ["Valid until", date(case.bar_expiry)]]}, uv_on))
		"face":
			close_panel()
			look_at_part("face")
		"register":
			Audio.play("beep")
			look_at_part("body")
			panel_text("Prisoner register", "[b]Number:[/b] %s\n[b]Name:[/b] %s\n[b]Block:[/b] %s\n[b]Classification:[/b] %s security\n[b]Approved visitors:[/b] %s\n" % [case.reg_pno, case.reg_name, case.block, CLASSES[case.class],
				case.name + ", one other" if case.approved else "two names — not this visitor"])
		"detector":
			Audio.play("scan")
			var metal: bool = case.bag.any(func(x): return x in ["keys", "phone", "laptop", "knife", "pistol", "explosive"])
			lamp.material_override = Mats.flat(Color(1.0, 0.15, 0.1) if metal else Color(0.2, 0.9, 0.3), 0.3, 0.0, 2.0)
			if metal: Audio.play("alarm")
			var extra := "\nBody scanner sees: %s." % ", ".join(PackedStringArray(case.bag)) if Save.has("bodyscan") else "\nKeys also set it off. Search to be sure."
			panel_text("Metal detector", ("[color=#ff8a80]METAL DETECTED[/color]" if metal else "[color=#7fd694]No metal signal.[/color]") + extra)
		"search":
			Audio.play("scan")
			var v := open_panel("Belongings X-ray")
			v.add_child(Documents.xray(case.xray))
			v.add_child(UI.rich("• " + "\n• ".join(PackedStringArray(case.bag))))
		"ask":
			var v := open_panel("Question the visitor")
			var shifty: bool = case.spec.get("mood", "") == "nervous"
			for q in [["Who are you visiting?", case.prisoner + "." if not shifty else "%s... yes, %s." % [case.prisoner, case.prisoner.split(" ")[0]]],
					["What is your relationship?", {"Family": "Family.", "Friend": "An old friend.", "Legal": "I'm counsel of record."}[case.category]],
					["Are you carrying anything you shouldn't?", "No, officer." if not case.severe else pick(["No. Why would I?", "N-no. Nothing."])]]:
				v.add_child(UI.button(q[0], say.bind(q[1]), UI.NEUTRAL, Vector2(560, 68)))

func judge(decision: String) -> Dictionary:
	var want := truth()
	var r := {"correct": decision == want, "stopped": want != "admit" and decision != "admit",
		"stamp": {"admit": "ADMITTED", "deny": "REFUSED", "alert": "ALARM"}[decision], "color": {"admit": UI.GOOD, "deny": UI.WARN, "alert": UI.BAD}[decision]}
	if case.violations.is_empty():
		r.message = "This was a legitimate visit."
		r.penalty = 60 if decision == "deny" else 90
		if not r.correct: r.note = "\nA lawful visitor was turned away. The governor has received a complaint." if decision == "deny" else "\nA false alarm locked the whole facility down."
	else:
		r.message = "• " + "\n• ".join(PackedStringArray(case.violations))
		r.penalty = 120 if decision == "admit" and case.severe else 80
		if not r.correct:
			if decision == "admit": r.note = "\n[color=#ff8a80]SECURITY INCIDENT: an unauthorised visit reached the block.[/color]"
			elif want == "alert": r.note = "\nThey walked away with no response from the guards. This called for the ALARM."
			else: r.note = "\nAn alarm was not warranted. A refusal was enough."
			r.penalty = r.penalty if decision == "admit" else 40
	return r

func failure() -> String:
	return "Too many security failures. You have been taken off the gate." if mistakes >= lives() else ""

func status_text() -> String:
	return "Incidents %d/%d" % [mistakes, lives()]

func shift_report() -> String:
	return "\nSecurity incidents this shift: [b]%d[/b]" % mistakes
