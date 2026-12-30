extends "res://src/games/base_game.gd"
## Quarantine Officer: diagnose arrivals, manage isolation and quarantine wards.

const DISEASES := {
	"veyra": {"name": "Veyra Fever", "region": "Karsk Delta", "inc": [2, 6], "signs": "high fever (38.5 °C+), dry cough, aching muscles, crackles absent"},
	"ashen": {"name": "Ashen Pox", "region": "Ombre Highlands", "inc": [7, 12], "signs": "red spotted rash on arms or neck, mild fever 37.5–38.2 °C, tiredness"},
	"marsh": {"name": "Marsh Tremor", "region": "Sallow Basin", "inc": [3, 5], "signs": "hand tremor, night sweats, confusion, wet crackles in the lungs; temperature often normal"},
}
const SAFE := ["Vessen Coast", "Port Liris", "Teller Valley", "Nordhaven"]

var rolled := false
var tested := ""
var thermometer: Label3D
var board: Label3D
var ward: Array = []

func title() -> String: return "Quarantine Officer"

func active() -> Array:
	var keys := ["veyra", "ashen", "marsh"]
	if day == 1: return ["veyra"]
	if day == 2: return ["veyra", "ashen"]
	return keys

func rules(_d: int) -> String:
	var t := "[color=#dbad4d][b]Outbreak bulletin — %s[/b][/color]\n" % date(today())
	for k in active():
		var d: Dictionary = DISEASES[k]
		t += "[b]%s[/b] — active in the %s. Incubation %d–%d days.\nSigns: %s.\n" % [d.name, d.region, d.inc[0], d.inc[1], d.signs]
	t += "\n• [b]ISOLATE[/b]: has signs of a listed disease AND could have been exposed (region within the incubation period, or a positive test).\n"
	t += "• [b]QUARANTINE[/b]: no real signs, but was in an active region within that disease's [b]maximum[/b] incubation period.\n"
	t += "• [b]CLEAR[/b]: everyone else — colds, heat exhaustion and allergies are not outbreaks.\n• Rapid tests can miss an infection in its first days.\n\nWard beds: quarantine %d, isolation %d. Ten community cases and the city is lost." % [q_beds(), 3]
	return t

func facts() -> Array:
	var out: Array = []
	for k in active():
		var d: Dictionary = DISEASES[k]
		out.append("%s (%s, %d to %d days): %s" % [d.name, d.region, d.inc[0], d.inc[1], d.signs])
	return out

func case_count(d: int) -> int: return mini(4 + d, 10)

func q_beds() -> int: return 4 + (1 if Save.has("beds") else 0)

func build_world() -> void:
	spot = Vector3(0, 0, -0.55)
	dist_body = 2.9
	Scenery.environment(world, "indoor")
	Scenery.ground(world, "tiles", Vector2(16, 12), 0.9)
	var wall := Mats.pbr("plaster", Color(0.68, 0.74, 0.76), 0.5)
	var teal := Mats.flat(Color(0.12, 0.42, 0.45), 0.5)
	var steel := Mats.pbr("metal", Color(0.72, 0.75, 0.78), 1.2, 0.3, 0.75)
	var sheet := Mats.pbr("fabric", Color(0.88, 0.92, 0.95), 2.0)
	# back wall with three glazed ward rooms
	Scenery.box(world, Vector3(12, 0.9, 0.2), Vector3(0, 0.45, -3.6), wall)
	Scenery.box(world, Vector3(12, 1.0, 0.2), Vector3(0, 3.1, -3.6), wall)
	Scenery.box(world, Vector3(12, 0.12, 0.23), Vector3(0, 0.95, -3.6), teal)
	for i in 5:
		Scenery.box(world, Vector3(0.3, 2.7, 0.22), Vector3(-4.8 + i * 2.4, 1.6, -3.6), wall)
	Scenery.box(world, Vector3(12, 1.7, 0.02), Vector3(0, 1.75, -3.6), Mats.glass(Color(0.6, 0.85, 0.9, 0.12)))
	# ward back wall with windows looking out on the location
	var back := Mats.pbr("plaster", Color(0.6, 0.72, 0.75), 0.6)
	Scenery.box(world, Vector3(12, 1.15, 0.2), Vector3(0, 0.575, -6.0), back)
	Scenery.box(world, Vector3(12, 0.55, 0.2), Vector3(0, 3.125, -6.0), back)
	for i in 5:
		Scenery.box(world, Vector3(0.5, 1.7, 0.2), Vector3(-4.8 + i * 2.4, 2.0, -6.0), back)
	Places.backdrop(world, place, -9.0)
	for i in 4:
		var x := -3.6 + i * 2.4
		Scenery.box(world, Vector3(0.1, 3.4, 2.4), Vector3(x - 1.2, 1.7, -4.8), wall)
		Scenery.box(world, Vector3(0.9, 0.18, 2.0), Vector3(x, 0.62, -4.8), sheet)
		Scenery.box(world, Vector3(0.95, 0.35, 2.05), Vector3(x, 0.35, -4.8), steel)
		Scenery.box(world, Vector3(0.6, 0.14, 0.4), Vector3(x, 0.78, -5.5), sheet)
		Scenery.box(world, Vector3(0.95, 0.9, 0.06), Vector3(x, 0.8, -5.85), steel)
		var p := Human.create(Human.random_spec(RandomNumberGenerator.new(), {"male": i % 2 == 0, "condition": "pale"}))
		world.add_child(p)
		p.set_process(false)
		p.position = Vector3(x, 0.86, -3.95)
		p.rotation = Vector3(-PI / 2, 0, 0)
		p.visible = false
		ward.append(p)
		Scenery.text(world, ["ISOLATION 1", "ISOLATION 2", "QUARANTINE A", "QUARANTINE B"][i], Vector3(x, 2.42, -3.45), 0.13, Color(0.1, 0.3, 0.35))
		Scenery.box(world, Vector3(0.1, 0.1, 0.03), Vector3(x + 0.8, 2.42, -3.47), Mats.flat(Color(1, 0.3, 0.2) if i < 2 else Color(1, 0.75, 0.1), 0.3, 0.0, 1.8))
		Scenery.box(world, Vector3(0.9, 0.04, 0.3), Vector3(x, 3.35, -4.8), Mats.flat(Color(0.9, 0.97, 1.0), 0.3, 0.0, 1.6))
	Scenery.text(world, Places.sign_text("quarantine", place), Vector3(0, 2.82, -3.46), 0.16, Color(0.05, 0.3, 0.32))
	board = Scenery.text(world, "", Vector3(0, 3.2, -3.47), 0.17, Color(0.05, 0.15, 0.2))
	# side walls, cabinets, exam bed, IV stand and vitals monitor
	for x in [-5.0, 5.0]:
		Scenery.box(world, Vector3(0.2, 3.6, 8), Vector3(x, 1.8, -0.4), wall)
	for i in 3:
		var c := Vector3(-3.6 + i * 0.66, 0, -3.2)
		Scenery.box(world, Vector3(0.62, 1.5, 0.42), c + Vector3(0, 0.75, 0), Mats.flat(Color(0.82, 0.86, 0.88), 0.35, 0.2))
		Scenery.box(world, Vector3(0.02, 0.3, 0.03), c + Vector3(0.2, 0.9, 0.23), steel)
		Scenery.box(world, Vector3(0.16, 0.05, 0.005), c + Vector3(0, 1.25, 0.215), Mats.flat(Color(0.75, 0.08, 0.08)))
		Scenery.box(world, Vector3(0.05, 0.16, 0.005), c + Vector3(0, 1.25, 0.215), Mats.flat(Color(0.75, 0.08, 0.08)))
	Scenery.box(world, Vector3(1.9, 0.14, 0.72), Vector3(2.6, 0.7, -2.4), Mats.pbr("fabric", Color(0.15, 0.4, 0.45), 3.0))
	Scenery.box(world, Vector3(0.45, 0.12, 0.6), Vector3(3.35, 0.84, -2.4), sheet, Vector3(0, 0, 0.2))
	for x in [1.8, 3.4]:
		for z in [-2.65, -2.15]:
			Scenery.cyl(world, 0.03, 0.65, Vector3(x, 0.33, z), steel)
	Scenery.blob(world, Vector3(2.6, 0, -2.4), Vector2(2.4, 1.2))
	Scenery.cyl(world, 0.018, 1.8, Vector3(1.45, 0.9, -2.55), steel)
	Scenery.box(world, Vector3(0.3, 0.02, 0.02), Vector3(1.45, 1.8, -2.55), steel)
	Scenery.box(world, Vector3(0.13, 0.22, 0.05), Vector3(1.58, 1.66, -2.55), Mats.flat(Color(0.8, 0.95, 1.0, 0.55), 0.1))
	Scenery.cyl(world, 0.025, 1.2, Vector3(-1.75, 0.6, -1.5), steel)
	Scenery.box(world, Vector3(0.55, 0.38, 0.08), Vector3(-1.75, 1.35, -1.5), Mats.flat(Color(0.05, 0.05, 0.06), 0.3))
	Scenery.text(world, "♥ 72   SpO₂ 98\n⎯⎯╱╲⎯⎯╱╲⎯⎯", Vector3(-1.75, 1.35, -1.45), 0.06, Color(0.35, 1.0, 0.45))
	var r := RandomNumberGenerator.new()
	r.seed = day * 13
	for e in [[Vector3(-2.6, 0, -1.9), 0.7], [Vector3(2.0, 0, -1.6), -0.55]]:
		var h := Human.create(Human.staff_spec(r, "medic"))
		h.position = e[0]
		h.rotation.y = e[1]
		world.add_child(h)
		Scenery.blob(world, e[0], Vector2(0.8, 0.7))
	Scenery.desk(world, Vector3(0.15, 0, 0.3), 2.4)
	thermometer = Scenery.text(world, "", Vector3(0.45, 1.75, -0.45), 0.11, Color(0.05, 0.2, 0.5))
	thermometer.outline_size = 24
	thermometer.outline_modulate = Color.WHITE
	Scenery.omni(world, Vector3(0, 2.8, 1.0), Color(0.92, 0.96, 1.0), 0.6, 5.0)

func tools() -> Array:
	return [["records", "Records"], ["temp", "Temperature"], ["ask", "Symptoms"], ["skin", "Skin"], ["lungs", "Listen"], ["face", "Face"], ["test", "Rapid Test (%d)" % state.get("tests", 0)]]

func decisions() -> Array:
	return [["isolate", "ISOLATE", UI.BAD], ["quarantine", "QUARANTINE", UI.WARN], ["clear", "CLEAR", UI.GOOD]]

func shift_start() -> void:
	var saved: Dictionary = Save.data.games.quarantine.get("wards", {}) if persistent() else {}
	if saved.is_empty():
		saved = {"isolation": 0, "quarantine": 0, "community": 0}
	state.w = saved.duplicate(true)
	# overnight discharges
	state.w.isolation = int(maxf(0, state.w.isolation - 2))
	state.w.quarantine = int(maxf(0, state.w.quarantine - 3))
	state.w.community = int(maxf(0, state.w.community - 2))
	state.tests = supply_of(3 + (2 if Save.has("lab") else 0))

func status_text() -> String:
	if not state.has("w"): return ""
	_update_wards()
	return "Iso %d/3  Quar %d/%d  Community %d/10" % [state.w.isolation, state.w.quarantine, q_beds(), state.w.community]

func _update_wards() -> void:
	for i in ward.size():
		var n: int = state.w.isolation if i < 2 else state.w.quarantine
		ward[i].visible = n > (i % 2)
	board.text = "COMMUNITY CASES: %d" % state.w.community

func make_case(i: int) -> Dictionary:
	var spec := Human.random_spec(rng)
	spec.outfit.sleeve = 0.97
	var diseases := active()
	var dk: String = pick(diseases)
	var d: Dictionary = DISEASES[dk]
	var roll := rng.randf()
	if float(R.threat) > 1.0 and roll < 0.46: roll = roll if rng.randf() > float(R.threat) - 1.0 else rng.randf_range(0.46, 0.93)
	elif float(R.threat) < 1.0 and roll >= 0.66 and rng.randf() < 1.0 - float(R.threat): roll = 0.1
	var kind := "healthy" if roll < 0.24 else ("mimic" if roll < 0.46 else ("exposed" if roll < 0.66 else ("infected" if roll < 0.93 else "oldtravel")))
	var c := {"name": random_name(spec.male), "kind": kind, "disease": dk, "temp": rng.randf_range(36.3, 37.1), "lungs": "Clear breath sounds.", "symptoms": "Wala po. Okay naman ang pakiramdam ko.", "skin": "No rash or lesions.", "tremor": false, "travel": [], "test": false,
		"vaccine": pick(["Routine shots up to date", "No vaccination card", "Tetanus booster 2029"])}
	var marks: Array = []
	var days_ago := 0
	match kind:
		"healthy":
			pass
		"oldtravel":
			days_ago = d.inc[1] + rng.randi_range(3, 12)
		"exposed":
			days_ago = rng.randi_range(1, d.inc[1])
			c.test = days_ago > 2 and rng.randf() < 0.0
		"infected":
			days_ago = rng.randi_range(d.inc[0], d.inc[1])
			c.test = rng.randf() < (0.95 if days_ago > 2 else 0.55)
			match dk:
				"veyra":
					c.temp = rng.randf_range(38.6, 39.8); c.symptoms = pick(["May dry cough po ako, at masakit ang buong katawan.", "Medyo pagod lang... tapos itong ubo."]); spec.condition = "fever"; spec.mood = "ill"
				"ashen":
					c.temp = rng.randf_range(37.5, 38.2); c.symptoms = pick(["Lagi po akong pagod, at makati ang braso ko.", "Wala naman. Medyo pagod lang siguro."]); c.skin = "Clusters of raised red spots."
					marks.append({"kind": "rash", "where": "forearm"}); marks.append({"kind": "rash", "where": pick(["neck", "face", "neck"])})
				"marsh":
					c.temp = rng.randf_range(36.5, 37.3); c.symptoms = pick(["Nagigising akong basang-basa ng pawis, at nanginginig ang mga kamay ko.", "Sorry, ano po ulit? Lagi kong nakakalimutan ang sasabihin ko."]); c.lungs = "Wet crackles at both bases."; c.tremor = true; spec.mood = "ill"; spec.condition = "pale"
		"mimic":
			var m: String = pick(["cold", "heat", "allergy", "nerves"])
			c.mimic = m
			match m:
				"cold":
					c.temp = rng.randf_range(37.3, 37.8); c.symptoms = "Sipon po, ubo na may plema, at sore throat."; spec.mood = "ill"
				"heat":
					c.temp = rng.randf_range(37.9, 38.4); c.symptoms = "Masakit ang ulo ko. Ilang oras akong nakabilad sa araw, walang inom."; spec.condition = "fever"
				"allergy":
					marks.append({"kind": "scratch", "where": "forearm"}); c.skin = "Scratch marks from itching. No raised spots."; c.symptoms = "Allergy lang po. Makati ang mata, bahing nang bahing."
				"nerves":
					c.tremor = true; c.symptoms = "Nanginginig ang kamay ko kasi kinakabahan ako sa mga officer."; spec.mood = "nervous"
	spec.marks = marks
	var home: String = pick(SAFE)
	c.travel = [[pick(SAFE), date(today() - 40 * 86400)]]
	if kind in ["exposed", "infected", "oldtravel"]:
		c.travel.append([d.region, date(today() - days_ago * 86400)])
	if kind in ["mimic", "healthy"] or (kind in ["exposed", "oldtravel"] and rng.randf() < 0.3):
		c.travel.append([home, date(today() - (rng.randi_range(1, 3) if kind in ["mimic", "healthy"] else 0) * 86400)])
	c.days_ago = days_ago
	c.spec = spec
	c.greeting = pick(["Good morning po, dok.", "Matagal po ba ito?", "Gusto ko na lang pong makauwi.", "Dahil po ba ito sa outbreak?", "Heto po ang records ko."])
	return c

func on_arrive() -> void:
	rolled = false
	tested = ""
	thermometer.text = ""

func on_leave(_d: String) -> void:
	thermometer.text = ""

func depart(decision: String) -> void:
	super.depart("clear" if decision == "clear" else "deny")

func use_tool(t: String) -> void:
	match t:
		"records":
			Audio.play("paper")
			var v := open_panel("Records")
			var fields := [["Name", case.name], ["Vaccines", case.vaccine]]
			for tr in case.travel:
				var ago: int = int((today() - Time.get_unix_time_from_datetime_string(_iso(tr[1]))) / 86400.0 + 0.5)
				fields.append(["Departed " + tr[1], "%s  (%s)" % [tr[0], "today" if ago <= 0 else "%d day%s ago" % [ago, "" if ago == 1 else "s"]]])
			v.add_child(Documents.card({"title": "HEALTH DECLARATION", "authority": "Meridia Health Service", "color": Color(0.1, 0.36, 0.4), "fields": fields}))
			v.add_child(UI.label("Today is %s. Dates show when they left each region." % date(today()), 20, UI.DIM, true))
		"temp":
			look_at_part("body")
			Audio.play("beep")
			thermometer.text = "%.1f °C" % case.temp
			var note := ""
			if Save.has("thermo"):
				note = "\n[color=#ff8a80]Raised.[/color]" if case.temp >= 37.5 else "\n[color=#7fd694]Normal.[/color]"
			panel_text("Temperature", "[b]%.1f °C[/b]%s" % [case.temp, note])
		"ask":
			var v := open_panel("Symptom interview")
			for q in [["Ano po ang nararamdaman ninyo?", case.symptoms], ["Nanginginig ba ang mga kamay ninyo?", "Opo... medyo." if case.tremor else "Hindi naman po."], ["May nakasalamuha ba kayong may sakit?", "May umuubo po sa bus kanina." if case.kind in ["infected", "exposed", "mimic"] else "Wala naman po akong alam."]]:
				v.add_child(UI.button(q[0], say.bind(q[1]), UI.NEUTRAL, Vector2(560, 68)))
		"skin":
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
			look_at_part("arm")
			panel_text("Skin check", case.skin + "\n\n[i]Check the face and neck too.[/i]")
		"lungs":
			if case.lungs.begins_with("Wet") or "ubo" in case.symptoms or "cough" in case.symptoms: Audio.play("cough")
			panel_text("Stethoscope", case.lungs + ("\nA dry, hacking cough interrupts the examination." if case.disease == "veyra" and case.kind == "infected" else ""))
		"face":
			close_panel()
			look_at_part("face")
		"test":
			if tested == "":
				if state.tests <= 0:
					panel_text("Rapid test", "No kits left this shift.")
					return
				state.tests -= 1
				Audio.play("scan")
				tested = "[color=#ff8a80]POSITIVE — %s[/color]" % DISEASES[case.disease].name if case.test else "[color=#7fd694]NEGATIVE[/color]"
				_fill_bar(true)
			panel_text("Rapid test", tested)

## "05 MAR 2031" back to "2031-03-05T12:00:00".
static func _iso(text: String) -> String:
	var p := text.split(" ")
	var month := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"].find(p[1]) + 1
	return "%s-%02d-%sT12:00:00" % [p[2], month, p[0]]

func truth() -> String:
	match case.kind:
		"infected": return "isolate"
		"exposed": return "quarantine"
	return "clear"

func judge(decision: String) -> Dictionary:
	var w: Dictionary = state.w
	if (decision == "isolate" and w.isolation >= 3) or (decision == "quarantine" and w.quarantine >= q_beds()):
		panel_text("Ward full", "No bed is free in that ward. Choose another option.")
		return {}
	var t := truth()
	var d: Dictionary = DISEASES[case.disease]
	var why: String = {"isolate": "Infected with %s: signs present, left the %s %d days ago." % [d.name, d.region, case.days_ago],
		"quarantine": "Exposed: left the %s %d days ago, inside the %d-day incubation window." % [d.region, case.days_ago, d.inc[1]],
		"clear": "No outbreak disease." + (" Left the %s %d days ago — beyond incubation." % [d.region, case.days_ago] if case.kind == "oldtravel" else "")}[t]
	var r := {"correct": decision == t, "message": why, "stopped": t != "clear" and decision != "clear", "penalty": 60,
		"stamp": {"clear": "CLEARED", "quarantine": "QUARANTINE", "isolate": "ISOLATE"}[decision], "color": {"clear": UI.GOOD, "quarantine": UI.WARN, "isolate": UI.BAD}[decision]}
	if decision == "isolate": w.isolation += 1
	if decision == "quarantine": w.quarantine += 1
	if decision != t:
		if decision == "clear" and t == "isolate":
			w.community += 3; r.penalty = 110; r.note = "\n[color=#ff8a80]They are spreading it through the city: +3 community cases.[/color]"
			Audio.play("alarm")
		elif decision == "clear" and t == "quarantine":
			w.community += 1; r.penalty = 70; r.note = "\n[color=#ffb74d]They fell ill at home: +1 community case.[/color]"
		elif decision == "quarantine" and t == "isolate":
			w.community += 1; r.penalty = 40; r.note = "\nAn infectious patient in shared quarantine infected another: +1 case."
		else:
			r.penalty = 40; r.note = "\nA ward bed was wasted and a family kept waiting."
	return r

func fatal_mistakes() -> int:
	return lives() + 2

func failure() -> String:
	if state.has("w") and (state.w.community >= 10 or mistakes >= lives() + 2):
		if persistent():
			Save.data.games.quarantine.erase("wards")
		return "Ten community cases. The outbreak is out of control." if state.w.community >= 10 else "Too many wrong calls. You have been relieved of duty."
	return ""

func shift_report() -> String:
	if persistent():
		Save.data.games.quarantine["wards"] = state.w.duplicate(true)
	return "Isolation: %d   Quarantine: %d   Community cases: %d" % [state.w.isolation, state.w.quarantine, state.w.community]
