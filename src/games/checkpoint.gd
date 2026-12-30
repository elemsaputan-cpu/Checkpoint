extends "res://src/games/base_game.gd"
## Checkpoint Officer: compare papers, faces, plates and baggage against the day's regulations.

const NATIONS := ["Meridia", "Korrin", "Sudmark", "Talvia", "Oruna"]
const PURPOSES := ["visiting family", "a trade fair", "medical treatment", "tourism", "a university interview"]
const HARMLESS := ["laptop", "bottle", "phone", "keys", "clothes", "shoes"]
const BANNED := ["pistol", "knife", "explosive", "narcotics"]

var cctv: Label3D
var photo_vp: SubViewport
var papers_3d: Node3D
var uv_on := false
var daily := {}

func title() -> String: return "Checkpoint Officer"

func banned_nation() -> String:
	return NATIONS[1 + day % 4]

func rules(d: int) -> String:
	var t := "[color=#dbad4d][b]Today: %s[/b][/color]\n" % date(today())
	t += "• Every traveller needs a [b]valid, unexpired identity document[/b].\n• The photograph must match the person in front of you.\n"
	if d >= 2:
		t += "• Foreigners (not Meridian) on a visit need an [b]Entry Permit[/b].\n• Names and document numbers must match on [b]all[/b] papers.\n• Dates of birth they state must match their papers.\n"
	if d >= 3:
		t += "• Workers need a current [b]Work Authorization[/b].\n• Drivers' registration plate must match the [b]CCTV plate[/b].\n• Genuine seals have an [b]8-point star[/b], glow under the [b]UV lamp[/b] and name the [b]Ministry of Interior[/b].\n"
	if d >= 4:
		t += "• Scan baggage. [b]Weapons, blades, explosives and narcotics[/b] are forbidden.\n"
	if d >= 5:
		t += "• [color=#ff8a80]Entry from %s is SUSPENDED today.[/color]\n" % banned_nation()
	return t + "\nToo many wrong decisions and you are suspended."

func facts() -> Array:
	var out := ["Today: %s" % date(today())]
	if day >= 5: out.append("Entry from %s is SUSPENDED." % banned_nation())
	return out

func case_count(d: int) -> int: return mini(5 + d, 11)

func build_world() -> void:
	spot = Vector3(0, 0, -0.55)
	focus_body = Vector3(0, 1.2, 0)
	dist_body = 2.9
	Scenery.environment(world, "indoor" if day % 3 else mood("dusk"))
	Scenery.ground(world, "tiles", Vector2(16, 12), 0.7)
	var wall := Mats.pbr("plaster", Color(0.62, 0.68, 0.72), 0.5)
	var trim := Mats.pbr("metal", Color(0.3, 0.33, 0.38), 1.0, 0.4, 0.7)
	# back wall with a window onto the city and a door
	Scenery.box(world, Vector3(2.6, 3.6, 0.2), Vector3(-3.3, 1.8, -4.2), wall)
	Scenery.box(world, Vector3(2.4, 3.6, 0.2), Vector3(3.6, 1.8, -4.2), wall)
	Scenery.box(world, Vector3(4.4, 1.0, 0.2), Vector3(0.2, 0.5, -4.2), wall)
	Scenery.box(world, Vector3(4.4, 0.7, 0.2), Vector3(0.2, 3.25, -4.2), wall)
	for x in [-2.0, -0.5, 1.0, 2.4]:
		Scenery.box(world, Vector3(0.09, 1.9, 0.24), Vector3(x, 1.95, -4.2), trim)
	Scenery.box(world, Vector3(4.4, 1.9, 0.02), Vector3(0.2, 1.95, -4.22), Mats.glass())
	Places.backdrop(world, place, -9.0)
	Scenery.box(world, Vector3(0.1, 2.3, 1.2), Vector3(-4.5, 1.15, -2.6), Mats.pbr("wood", Color(0.6, 0.6, 0.6), 1.0))
	Scenery.box(world, Vector3(0.2, 3.6, 8.0), Vector3(-4.65, 1.8, -0.4), wall)
	Scenery.box(world, Vector3(0.2, 3.6, 8.0), Vector3(4.9, 1.8, -0.4), wall)
	# wall clock and posters
	Scenery.cyl(world, 0.22, 0.05, Vector3(-2.7, 2.6, -4.08), Mats.flat(Color.WHITE, 0.3), Vector3(PI / 2, 0, 0))
	Scenery.box(world, Vector3(0.015, 0.14, 0.01), Vector3(-2.7, 2.66, -4.04), Mats.flat(Color.BLACK))
	Scenery.box(world, Vector3(0.1, 0.015, 0.01), Vector3(-2.65, 2.6, -4.04), Mats.flat(Color.BLACK))
	for i in 2:
		var p := Vector3(3.1 + i * 0.8, 1.9, -4.08)
		Scenery.box(world, Vector3(0.62, 0.85, 0.02), p, Mats.flat(Color(0.82, 0.78, 0.66), 0.8))
		Scenery.text(world, ["DECLARE\nALL ITEMS", "WANTED\nFORGERS"][i], p + Vector3(0, 0.22, 0.02), 0.085, Color(0.45, 0.08, 0.06))
		Scenery.box(world, Vector3(0.36, 0.34, 0.005), p + Vector3(0, -0.14, 0.015), Mats.flat(Color(0.25, 0.27, 0.3), 0.9))
	# queue barriers, waiting bench and people
	for i in 4:
		Scenery.cyl(world, 0.03, 1.0, Vector3(-3.4 + i * 0.85, 0.5, -1.9), trim)
		if i < 3:
			Scenery.box(world, Vector3(0.85, 0.05, 0.015), Vector3(-2.97 + i * 0.85, 0.94, -1.9), Mats.flat(Color(0.55, 0.06, 0.05), 0.6))
	for x in [2.3, 2.9, 3.5]:
		Scenery.chair(world, Vector3(x, 0, -3.5))
	var r := RandomNumberGenerator.new()
	r.seed = day * 31
	for p in [Vector3(-2.9, 0, -3.0), Vector3(-2.1, 0, -3.3)]:
		var h := Human.create(Human.random_spec(r))
		h.position = p
		h.rotation.y = 0.8
		world.add_child(h)
		Scenery.blob(world, p, Vector2(0.8, 0.7))
	var guard := Human.create(Human.staff_spec(r, "police"))
	guard.position = Vector3(2.0, 0, -2.6)
	guard.rotation.y = -0.45
	world.add_child(guard)
	# booth counter and window frame between officer and traveller
	var desk := Scenery.desk(world, Vector3(0.1, 0, 0.28), 2.5)
	for x in [-1.45, 1.6]:
		Scenery.box(world, Vector3(0.1, 2.8, 0.1), Vector3(x, 1.4, 0.0), trim)
	Scenery.box(world, Vector3(3.15, 0.14, 0.12), Vector3(0.07, 2.62, 0.0), trim)
	Scenery.omni(world, Vector3(0.6, 2.6, 0.9), Color(1.0, 0.92, 0.82), 0.7, 4.0)
	Scenery.text(world, Places.sign_text("checkpoint", place), Vector3(0.2, 3.25, -4.07), 0.19, Color(0.05, 0.12, 0.25))
	cctv = desk.find_child("screen", true, false)

func tools() -> Array:
	var t := [["docs", "Documents"], ["face", "Face"], ["ask", "Question"]]
	if day >= 2: t.append(["uv", "UV Lamp"])
	if day >= 3: t.append(["scan", "Bag Scan"])
	return t

func truth() -> String:
	return "deny" if not case.violations.is_empty() else "approve"

func decisions() -> Array:
	return [["deny", "DENY", UI.BAD], ["approve", "APPROVE", UI.GOOD]]

func _id_no() -> String:
	return "%s%06d" % [["MX", "KR", "SD", "TL", "OR"][rng.randi() % 5], rng.randi_range(100000, 999999)]

func _plate() -> String:
	return "%s%s-%03d" % [pick(["M", "K", "T", "R", "B"]), pick(["A", "C", "E", "H", "V"]), rng.randi_range(100, 999)]

func make_case(i: int) -> Dictionary:
	var category: String = pick(["resident", "resident", "visitor", "visitor", "worker", "driver"] if day >= 3 else (["resident", "resident", "visitor"] if day == 2 else ["resident"]))
	var spec := Human.random_spec(rng)
	var age_years := int(21 + spec.age * 52)
	var nation: String = "Meridia" if category in ["resident", "driver"] else pick(NATIONS.slice(1))
	if day >= 5 and nation == banned_nation() and rng.randf() < 0.7:
		nation = pick(NATIONS.slice(1).filter(func(n): return n != banned_nation()))
	var name := random_name(spec.male)
	var dob := today() - age_years * 31557600 - rng.randi_range(0, 300) * 86400
	var idno := _id_no()
	var expiry := today() + rng.randi_range(40, 900) * 86400
	var c := {"spec": spec, "name": name, "dob": dob, "category": category, "violations": [], "photo_spec": spec,
		"purpose": pick(PURPOSES) if category == "visitor" else ("work" if category == "worker" else "going home")}
	var id_doc := {"title": "PASSPORT" if category in ["visitor", "worker"] else "IDENTITY CARD", "authority": "Ministry of Interior — %s" % nation,
		"color": {"Meridia": Color(0.13, 0.25, 0.45), "Korrin": Color(0.45, 0.1, 0.12), "Sudmark": Color(0.1, 0.34, 0.22), "Talvia": Color(0.3, 0.16, 0.42), "Oruna": Color(0.42, 0.27, 0.08)}[nation],
		"genuine": true, "name": name, "idno": idno, "dob": dob, "expiry": expiry, "nation": nation}
	var docs: Array = [id_doc]
	var permit := {}
	if category == "visitor" and day >= 2:
		permit = {"title": "ENTRY PERMIT", "authority": "Meridia Ministry of Interior", "color": Color(0.16, 0.36, 0.38), "genuine": true, "name": name, "idno": idno, "purpose": c.purpose, "expiry": today() + rng.randi_range(2, 60) * 86400}
		docs.append(permit)
	if category == "worker":
		permit = {"title": "WORK AUTHORIZATION", "authority": "Meridia Ministry of Interior", "color": Color(0.4, 0.3, 0.1), "genuine": true, "name": name, "idno": idno, "purpose": pick(["dock labourer", "nurse", "engineer", "cook"]), "expiry": today() + rng.randi_range(20, 300) * 86400}
		docs.append(permit)
	var plate := ""
	var slip := {}
	if category == "driver":
		plate = _plate()
		slip = {"title": "VEHICLE REGISTRATION", "authority": "Meridia Ministry of Interior", "color": Color(0.25, 0.25, 0.3), "genuine": true, "name": name, "idno": idno, "plate": plate, "expiry": today() + rng.randi_range(20, 300) * 86400}
		docs.append(slip)
	c.camera_plate = plate
	c.bag = []
	for k in rng.randi_range(2, 4):
		c.bag.append(pick(HARMLESS))

	# ---- violations
	if rng.randf() < threat(0.48):
		var pool := ["expired", "photo"]
		if day >= 2:
			pool += ["name", "idno", "dob"]
			if category == "visitor": pool += ["nopermit", "nopermit"]
		if day >= 3:
			pool += ["forged", "forged"]
			if category == "worker": pool += ["workexpired", "workexpired"]
			if category == "driver": pool += ["plate", "plate", "plate"]
		if day >= 4: pool += ["contraband", "contraband", "contraband"]
		if day >= 5 and nation != "Meridia": pool += ["banned"]
		var v: String = pick(pool)
		if v in ["name", "idno"] and docs.size() < 2:
			v = "expired"
		match v:
			"expired":
				id_doc.expiry = today() - rng.randi_range(1, 200 if day < 3 else 25) * 86400
				c.violations.append("Identity document expired on %s." % date(id_doc.expiry))
			"photo":
				c.photo_spec = Human.random_spec(rng, {"male": spec.male, "tone": spec.tone, "age": clampf(spec.age + rng.randf_range(-0.25, 0.25), 0, 1)})
				c.impostor = true
				c.violations.append("The photograph is of a different person.")
			"name":
				var parts := name.split(" ")
				var other: String = parts[0] + " " + pick(LAST.filter(func(n): return n != parts[1]))
				docs[1].name = other
				c.violations.append("Name mismatch: %s vs %s." % [name, other])
			"idno":
				var digits := idno.substr(2)
				var wrong := idno.substr(0, 2) + str((int(digits) + pick([9, 90, 1000, 1])) % 1000000).pad_zeros(6)
				docs[1].idno = wrong
				c.violations.append("Document number mismatch: %s vs %s." % [idno, wrong])
			"dob":
				c.stated_dob = dob + rng.randi_range(2, 9) * 31557600 * (1 if rng.randf() < 0.5 else -1)
				c.violations.append("Stated date of birth does not match the document.")
			"nopermit":
				docs.erase(permit)
				c.violations.append("Foreign visitor without an Entry Permit.")
			"forged":
				var target: Dictionary = pick(docs)
				target.genuine = false
				if rng.randf() < 0.5:
					target.authority = target.authority.replace("Ministry", "Minstry").replace("Interior", "Interor" if rng.randf() < 0.5 else "Interior")
				c.violations.append("%s carries a forged seal." % target.title)
			"workexpired":
				permit.expiry = today() - rng.randi_range(1, 40) * 86400
				c.violations.append("Work Authorization expired on %s." % date(permit.expiry))
			"plate":
				var wrong := plate.substr(0, plate.length() - 1) + str((int(plate.right(1)) + rng.randi_range(1, 8)) % 10)
				c.camera_plate = wrong
				c.violations.append("CCTV plate %s does not match registered plate %s." % [wrong, plate])
			"contraband":
				var item: String = pick(BANNED)
				c.bag.append(item)
				c.violations.append("Prohibited item in baggage: %s." % item)
			"banned":
				id_doc.nation = banned_nation()
				id_doc.authority = "Ministry of Interior — %s" % banned_nation()
				c.violations.append("Entry from %s is suspended today." % banned_nation())
	if day >= 5 and id_doc.nation == banned_nation() and c.violations.filter(func(s): return "suspended" in s).is_empty():
		c.violations.append("Entry from %s is suspended today." % banned_nation())
	# nervousness is only a hint: some honest people are nervous too
	if (not c.violations.is_empty() and rng.randf() < 0.55) or rng.randf() < 0.1:
		c.spec = spec.duplicate(true)
		c.spec.mood = "nervous"
	c.xray = []
	for k in c.bag.size():
		var cell := Vector2(0.22 + 0.28 * (k % 3), 0.33 if k < 3 else 0.7)
		c.xray.append({"type": c.bag[k], "pos": cell + Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05)), "rot": rng.randf_range(-0.8, 0.8)})
	c.docs = docs
	c.greeting = pick(["Good morning po, officer.", "Heto po ang documents ko.", "Hello po. Sana mabilis lang ito.", "Ang haba ng pila ngayon, ano po?", "Pasensya na po, may appointment kasi ako."])
	return c

func on_arrive() -> void:
	uv_on = false
	if photo_vp: photo_vp.queue_free()
	photo_vp = Documents.photo(self, case.photo_spec)
	cctv.text = "CCTV PLATE CAMERA\n%s" % case.camera_plate if case.camera_plate != "" else "CCTV PLATE CAMERA\nNO VEHICLE"
	subject.mode = "present"
	var tw := create_tween()
	tw.tween_interval(1.1)
	var s := subject
	tw.tween_callback(func():
		if is_instance_valid(s) and s.mode == "present": s.mode = "idle")
	_place_papers()

func _place_papers() -> void:
	if papers_3d: papers_3d.queue_free()
	papers_3d = Node3D.new()
	world.add_child(papers_3d)
	for k in case.docs.size():
		var d: Dictionary = case.docs[k]
		var n := Node3D.new()
		papers_3d.add_child(n)
		Scenery.box(n, Vector3(0.14, 0.012, 0.19), Vector3.ZERO, Mats.flat(d.color, 0.45))
		Scenery.box(n, Vector3(0.11, 0.002, 0.05), Vector3(0, 0.008, -0.045), Mats.flat(Color(0.86, 0.7, 0.3), 0.3, 0.8))
		n.position = Vector3(-0.3 + k * 0.17, 1.1, -0.2)
		var tw := n.create_tween()
		tw.tween_property(n, "position", Vector3(-0.38 + k * 0.18, 0.93, 0.34), 0.45).set_delay(0.1 * k).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(n, "rotation:y", randf_range(-0.25, 0.25), 0.45).set_delay(0.1 * k)
	Audio.play("paper")

func on_tap(at: Vector2) -> void:
	if papers_3d and papers_3d.get_child_count() > 0:
		if cam.unproject_position(papers_3d.get_child(0).global_position).distance_to(at) < 220:
			use_tool("docs")

func on_leave(_d: String) -> void:
	if papers_3d:
		papers_3d.queue_free()
		papers_3d = null
	cctv.text = "CCTV STANDBY"

func _show_docs() -> void:
	var v := open_panel("Documents" + ("  (UV light)" if uv_on else ""))
	for d in case.docs:
		var fields := [["Name", d.name], ["Number", d.idno]]
		var card := {"title": d.title, "authority": d.authority, "color": d.color, "genuine": d.genuine}
		if d.has("dob"):
			fields += [["Born", date(d.dob)], ["Nation", d.nation]]
			card.photo = photo_vp.get_texture()
			card.mrz = "P<%s<<%s<<<<<<<<" % [d.nation.substr(0, 3).to_upper(), d.name.to_upper().replace(" ", "<")]
		if d.has("plate"): fields.append(["Plate", d.plate])
		if d.has("purpose"): fields.append(["Purpose", d.purpose])
		fields.append(["Expires", date(d.expiry)])
		card.fields = fields
		v.add_child(Documents.card(card, uv_on))
	if case.docs.size() == 1 and case.category != "resident" and day >= 2:
		v.add_child(UI.label("Nothing else was handed over.", 20, UI.DIM))

func use_tool(t: String) -> void:
	match t:
		"docs":
			uv_on = false
			look_at_part("body")
			Audio.play("paper")
			_show_docs()
		"uv":
			uv_on = not uv_on
			Audio.play("beep")
			_show_docs()
			if Save.has("uv"):
				var bad: Array = case.docs.filter(func(d): return not d.genuine)
				var msg := UI.label("Lamp analysis: all seals react." if bad.is_empty() else "Lamp analysis: NO REACTION on %s." % bad[0].title, 24, UI.ACCENT, true)
				panel_body.add_child(msg)
				panel_body.move_child(msg, 0)
		"face":
			close_panel()
			look_at_part("face")
		"scan":
			Audio.play("scan")
			var v := open_panel("Baggage X-ray")
			v.add_child(Documents.xray(case.xray))
			v.add_child(UI.rich("[color=#f08a18]■[/color] organic   [color=#3f9a50]■[/color] mixed   [color=#3355cc]■[/color] metal"))
		"ask":
			_ask_menu()

func _ask_menu() -> void:
	var v := open_panel("Question the traveller")
	for q in [["name", "Ano po ang full name ninyo?"], ["dob", "Kailan po ang birthday ninyo?"], ["why", "Ano po ang purpose ng pagpasok ninyo?"], ["bag", "May dapat po ba kayong i-declare?"]]:
		v.add_child(UI.button(q[1], _answer.bind(q[0]), UI.NEUTRAL, Vector2(560, 68)))

func _answer(q: String) -> void:
	var line := ""
	var impostor: bool = case.get("impostor", false)
	match q:
		"name":
			line = case.name + " po." if not (impostor and case.spec.get("mood", "") == "nervous") else "Ano... nakasulat naman diyan. " + case.name + "."
		"dob":
			line = "Ipinanganak po ako noong " + date(case.get("stated_dob", case.dob)).capitalize() + "." if not impostor else "Ah... summer yata? Noong " + str(Time.get_datetime_dict_from_unix_time(case.dob).year - 3) + "?"
		"why":
			var tagalog: String = {"visiting family": "dadalaw po ako sa pamilya ko", "a trade fair": "a-attend po ako ng trade fair", "medical treatment": "magpapagamot po ako", "tourism": "mamamasyal lang po, bakasyon", "a university interview": "may interview po ako sa university"}.get(case.purpose, "may aasikasuhin lang po ako")
			line = {"resident": "Dito po ako nakatira. Pauwi na po ako.", "driver": "Pauwi na po, officer. Nagda-drive lang.", "worker": "Magsisimula na po ang shift ko sa work.", "visitor": "Ah, %s." % tagalog}[case.category]
		"bag":
			var risky: bool = case.bag.any(func(x): return x in BANNED)
			line = pick(["Wala naman po. Personal na gamit lang.", "Wala po, promise."]) if not risky else pick(["W-wala po. Kailangan pa ba talagang i-check?", "Wala nga po. Nagmamadali ako, eh."])
	say(line)

func judge(decision: String) -> Dictionary:
	var bad: bool = not case.violations.is_empty()
	var r := {"correct": (decision == "deny") == bad, "stopped": bad and decision == "deny",
		"stamp": "APPROVED" if decision == "approve" else "DENIED", "color": UI.GOOD if decision == "approve" else UI.BAD}
	if bad:
		r.message = "Violations:\n• " + "\n• ".join(PackedStringArray(case.violations))
		r.penalty = 100 if "Prohibited" in r.message else 80
		if not r.correct:
			r.note = "\n[color=#ff8a80]CITATION: you admitted a traveller who should have been refused.[/color]"
	else:
		r.message = "All papers, the face and the baggage were in order."
		r.penalty = 50
		if not r.correct:
			r.note = "\nYou turned away an honest traveller. A complaint has been filed."
	return r

func failure() -> String:
	return "%d citations. You have been suspended." % mistakes if mistakes >= lives() else ""

func status_text() -> String:
	return "Citations %d/%d" % [mistakes, lives()]

func shift_report() -> String:
	return "Citations this shift: [b]%d[/b]" % mistakes
