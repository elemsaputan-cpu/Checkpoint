extends Node
## Shared mini-game framework: briefing, arrivals, inspection HUD, decisions, scoring,
## saving/resume, pause, how-to-play guide and results. Subclasses override the "virtual" section.

const Promotion := preload("res://src/core/promotion.gd")
const Guide := preload("res://src/core/guide.gd")
const Voice := preload("res://src/core/voice.gd")

var main: Node
var id := ""
var resume_requested := false
var mode := "career"             # career, endless, challenge, daily
var difficulty := "normal"
var R := {}                      # effective rules for this run
var caught := 0
var _clock := 0.0                # seconds spent deciding in this run

var world: Node3D
var cam: Camera3D
var ui: CanvasLayer
var hud: Control
var overlay: Control           # modal dialog currently open
var pause_menu: Control
var day := 1
var index := 0
var total := 0
var score := 0
var correct := 0
var mistakes := 0
var state := {}                # per-shift data saved for resume
var case := {}
var subject: Human
var phase := "briefing"        # briefing, arriving, inspect, feedback, leaving, done
var elapsed := 0.0
var rng := RandomNumberGenerator.new()
var place := "intramuros"
var _advised := -1             # case index HQ has already answered

var spot := Vector3(0, 0, -0.55)
var focus_body := Vector3(0, 1.18, 0)
var dist_body := 2.7
var _focus := Vector3(0, 1.18, -0.55)
var _dist := 2.7
var _yaw := 0.0
var _pitch := 0.05
var base_pitch := 0.05
var _want_pitch := 0.05
var _want_focus := Vector3(0, 1.18, -0.55)
var _want_dist := 2.7
var _want_yaw := 0.0
var _touches := {}
var _moved := 0.0

var lbl_day: Label
var lbl_case: Label
var lbl_score: Label
var tool_row: HFlowContainer
var decision_row: HBoxContainer
var panel: PanelContainer
var panel_title: Label
var panel_body: VBoxContainer
var speech: PanelContainer
var speech_label: Label
var _speech_tween: Tween
var coach: PanelContainer      # the "your task" checklist
var coach_body: VBoxContainer
var used := {}                 # tools already used on the current case

const PANEL_W := 640.0

# ------------------------------------------------------------ virtual

func title() -> String: return ""
func music_name() -> String: return "music_" + id
func rules(_d: int) -> String: return ""
func handbook() -> String: return rules(day)
## Key facts the player needs today, shown in the checklist.
func facts() -> Array: return []
func case_count(d: int) -> int: return mini(5 + d, 10)
func ambience_name() -> String: return "amb_" + {"checkpoint": "office", "zombie": "zombie", "border": "border", "quarantine": "quarantine"}.get(id, "office")
func mood(normal: String) -> String:
	var sky: String = Save.data.equipped.sky
	return sky if sky != "" and normal != "indoor" else normal
func persistent() -> bool: return mode == "career"
## Shop perks never apply to challenges or the daily challenge.
func perks() -> bool: return mode in ["career", "endless"]
## The right call for the current case, without changing anything ("" if unknown).
func advice() -> String: return truth()
func truth() -> String: return ""
func build_world() -> void: pass
func make_case(_i: int) -> Dictionary: return {}
func tools() -> Array: return []
func use_tool(_t: String) -> void: pass
func decisions() -> Array: return []
func judge(_decision: String) -> Dictionary: return {}
func on_arrive() -> void: pass
## Shop perk: a plain verdict on the seal, placed at the top of the open panel.
func _loupe(genuine: bool, what: String) -> void:
	var l := UI.label("Loupe: the %s seal is genuine." % what if genuine else "Loupe: the %s is FORGED." % what, 24, UI.ACCENT, true)
	panel_body.add_child(l)
	panel_body.move_child(l, 0)
func on_leave(_decision: String) -> void: pass
func shift_start() -> void: pass
func shift_report() -> String: return ""
func failure() -> String: return ""      # non-empty = shift lost
func status_text() -> String: return ""
func on_tap(_screen_pos: Vector2) -> void: pass

# ------------------------------------------------------------ setup

func _configure() -> void:
	var g: Dictionary = Save.data.games[id]
	var resume: Dictionary = g.resume if resume_requested else {}
	if not resume.is_empty():
		mode = resume.get("mode", "career")
		difficulty = resume.get("difficulty", "normal")
	else:
		g.resume = {}
		difficulty = Save.difficulty()
	place = str(resume.get("place", Save.place(id)))
	if not Places.LIST.has(place):
		place = Save.place(id)
	if mode == "challenge" or mode == "daily":
		difficulty = "normal"
	R = Modes.DIFF[difficulty].duplicate()
	R.cases = 0
	day = g.day
	if mode == "challenge":
		R.merge(Modes.CHALLENGES[id], true)
		day = R.day
	elif mode == "daily":
		var d := Modes.daily(Save.today())
		R.merge(d.mod, true)
		R.cases = d.cases + int(d.mod.get("extra", 0))
		day = d.day
	elif mode == "endless":
		day = 1
	if perks() and Save.has("stopwatch") and int(R.time) > 0:
		R.time = int(R.time) + 20
	if not resume.is_empty():
		day = int(resume.day); index = int(resume.index); score = int(resume.score)
		correct = int(resume.correct); mistakes = int(resume.mistakes); caught = int(resume.get("caught", 0))
		_clock = float(resume.get("clock", 0.0))
		state = resume.state
	total = 9999 if mode == "endless" else (R.cases if R.cases > 0 else case_count(day))

func lives() -> int:
	return int(R.lives) + (1 if perks() and Save.has("trust") else 0)

## Probability of something being wrong, scaled by difficulty.
func threat(p: float) -> float:
	return clampf(p * float(R.threat), 0.0, 0.85)

## Uses of limited equipment after difficulty.
func supply_of(n: int) -> int:
	return maxi(1, n + int(R.res))

func save_resume() -> void:
	Save.data.games[id].resume = {"day": day, "index": index, "score": score, "correct": correct, "mistakes": mistakes, "caught": caught,
		"clock": _clock, "state": state, "mode": mode, "difficulty": difficulty, "place": place}

func _ready() -> void:
	Save.data["last"] = id
	_configure()
	world = Node3D.new()
	add_child(world)
	build_world()
	cam = Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	cam.make_current()
	_pitch = base_pitch
	_want_pitch = base_pitch
	_focus = spot + focus_body
	_want_focus = _focus
	_dist = dist_body
	_want_dist = dist_body
	_build_hud()
	_apply_camera(1.0)
	Audio.music(music_name())
	Audio.ambience(ambience_name())
	_briefing()

func _build_hud() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud = Control.new()
	hud.theme = UI.theme()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UI.box(UI.BG, 0, Color.TRANSPARENT, 0, 8))
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.add_child(top)
	var row := UI.hbox(18)
	top.add_child(row)
	row.add_child(UI.label("  " + title().to_upper(), 26, UI.ACCENT))
	lbl_day = UI.label("", 24); row.add_child(lbl_day)
	lbl_case = UI.label("", 24); row.add_child(lbl_case)
	lbl_score = UI.label("", 24); row.add_child(lbl_score)
	lbl_score.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lbl_score.clip_text = true
	row.add_child(UI.button("HELP", show_guide, UI.WARN, Vector2(110, 56), 22))
	row.add_child(UI.button("II", pause, UI.NEUTRAL, Vector2(80, 56)))

	var bottom := PanelContainer.new()
	bottom.add_theme_stylebox_override("panel", UI.box(UI.BG, 0, Color.TRANSPARENT, 0, 10))
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.add_child(bottom)
	var brow := UI.hbox(8)
	bottom.add_child(brow)
	tool_row = HFlowContainer.new()
	tool_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tool_row.add_theme_constant_override("h_separation", 6)
	tool_row.add_theme_constant_override("v_separation", 6)
	brow.add_child(tool_row)
	decision_row = UI.hbox(10)
	decision_row.size_flags_vertical = Control.SIZE_SHRINK_END
	brow.add_child(decision_row)
	bottom.resized.connect(func():
		panel.offset_bottom = -bottom.size.y - 8
		speech.offset_bottom = -bottom.size.y - 10)

	panel = PanelContainer.new()
	panel.anchor_left = 1.0; panel.anchor_right = 1.0; panel.anchor_bottom = 1.0
	panel.offset_left = -PANEL_W - 10; panel.offset_right = -10
	panel.offset_top = 82; panel.offset_bottom = -104
	panel.visible = false
	hud.add_child(panel)
	var pv := UI.vbox(8)
	panel.add_child(pv)
	var ph := UI.hbox(8)
	panel_title = UI.label("", 27, UI.ACCENT)
	panel_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(panel_title)
	ph.add_child(UI.button("✕", close_panel, UI.NEUTRAL, Vector2(60, 50)))
	pv.add_child(ph)
	panel_body = UI.vbox(10)
	pv.add_child(UI.scroll(panel_body))

	speech = PanelContainer.new()
	speech.add_theme_stylebox_override("panel", UI.box(Color(0.95, 0.95, 0.92, 0.96), 16))
	speech.anchor_top = 1.0; speech.anchor_bottom = 1.0
	speech.offset_left = 20; speech.offset_bottom = -106; speech.offset_right = 600
	speech.grow_vertical = Control.GROW_DIRECTION_BEGIN
	speech.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speech.visible = false
	speech_label = UI.label("", 24, Color(0.08, 0.1, 0.14), true)
	speech.add_child(speech_label)
	hud.add_child(speech)

	coach = PanelContainer.new()
	coach.add_theme_stylebox_override("panel", UI.box(Color(0.04, 0.06, 0.09, 0.86), 12, Color(0.86, 0.68, 0.3, 0.5), 1, 10))
	coach.position = Vector2(12, coach_top())
	coach.visible = false
	coach_body = UI.vbox(2)
	coach.add_child(coach_body)
	hud.add_child(coach)
	var tick := Timer.new()
	tick.wait_time = 0.15
	tick.autostart = true
	tick.timeout.connect(_update_coach)
	add_child(tick)
	_refresh_top()

func coach_top() -> float: return 86.0

func _update_coach() -> void:
	coach.visible = phase == "inspect" and overlay == null and pause_menu == null and not panel.visible

## Rebuilds the checklist: what to check, what has been checked and which button means what.
func _build_coach() -> void:
	for c in coach_body.get_children():
		coach_body.remove_child(c)
		c.queue_free()
	var open: bool = Save.data.settings.get("coach", true)
	var head := UI.button("YOUR TASK  ▲ hide" if open else "YOUR TASK  ▼ show", func():
		Save.data.settings.coach = not open
		Save.save()
		_build_coach(), UI.NEUTRAL, Vector2(170, 40), 18)
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	coach_body.add_child(head)
	coach.reset_size()
	if not open:
		return
	var width := 420.0
	for s in Guide.steps(id, day):
		var done: bool = s[0] != "" and used.has(s[0])
		var l := UI.label(("✓  " if done else "•  ") + s[2], 18, Color(0.5, 0.85, 0.55) if done else UI.TEXT, true)
		l.custom_minimum_size.x = width
		coach_body.add_child(l)
	for f in facts():
		var l := UI.label(f, 18, Color(1.0, 0.7, 0.35), true)
		l.custom_minimum_size.x = width
		coach_body.add_child(l)
	for d in Guide.info(id).decide:
		for b in decisions():
			if b[0] == d[0]:
				var l := UI.label("%s = %s" % [b[1], d[1]], 17, (b[2] as Color).lightened(0.55) if b[2] != UI.NEUTRAL else UI.DIM, true)
				l.custom_minimum_size.x = width
				coach_body.add_child(l)
	coach.reset_size.call_deferred()

func _mark_used(tool_id: String) -> void:
	used[tool_id] = true
	_build_coach()

## The full how-to-play text for this post, limited to what is unlocked today.
func guide_text() -> String:
	var g: Dictionary = Guide.info(id)
	var t := "[color=#dbad4d][b]YOUR GOAL[/b][/color]\n%s\n\n[color=#dbad4d][b]WHAT TO CHECK[/b][/color]\n" % g.goal
	var n := 1
	for s in Guide.steps(id, day):
		t += "%d.  %s\n" % [n, s[2]]
		n += 1
	t += "\n[color=#dbad4d][b]THEN DECIDE[/b][/color]\n"
	for d in g.decide:
		for b in decisions():
			if b[0] == d[0]:
				t += "[b]%s[/b]: %s\n" % [b[1], d[1]]
	t += "\n[color=#dbad4d][b]THE BUTTONS[/b][/color]\n"
	for b in g.buttons:
		if day >= b[1]:
			t += "[b]%s[/b]: %s\n" % [b[0], b[2]]
	t += "\n[color=#dbad4d][b]GOOD TO KNOW[/b][/color]\n"
	for tip in g.tips:
		t += "• %s\n" % tip
	t += "• More checks are added on later days.\n• Drag to look around, pinch to zoom. The green ✓ in YOUR TASK shows what you have already checked."
	return t + "\n\n[color=#dbad4d][b]TODAY'S RULES[/b][/color]\n" + handbook()

func show_guide() -> void:
	_dialog("How to play: %s" % title(), [UI.rich(guide_text())], [UI.button("Close", close_dialog, UI.GOOD, Vector2(260, 68))], 1100)

func _first_guide() -> void:
	_dialog("How to play: %s" % title(), [UI.rich(guide_text())], [UI.button("I understand, start", func():
		Save.data.games[id].tutorial = true
		Save.save()
		next_case(), UI.GOOD, Vector2(340, 68))], 1100)

func _refresh_top() -> void:
	lbl_day.text = "Day %d" % day
	lbl_case.text = ("Case %d" % (index + 1)) if mode == "endless" else "Case %d/%d" % [mini(index + 1, total), total]
	var extra := status_text()
	lbl_day.text = {"career": "Day %d" % day, "endless": "Endless %d" % day, "challenge": "Challenge", "daily": "Daily"}[mode]
	lbl_score.text = ("Score %d" % score if mode == "endless" or mode == "challenge" else "Score %d / %d" % [score, target()]) + ("   " + extra if extra != "" else "")

func target() -> int:
	return 0 if mode == "endless" or mode == "challenge" else total * int(R.target)

## Shows a spoken line and reads it aloud if a Filipino voice is available.
func say(text: String, seconds := 6.0, who := {}) -> void:
	speech_label.text = "“%s”" % text
	speech.visible = true
	speech.modulate.a = 1.0
	seconds = maxf(seconds, 2.0 + text.length() * 0.07)
	var speaker := who
	if speaker.is_empty():
		speaker = {"male": true, "age": 0.3, "seed": 7}     # radio and HQ
		if subject:
			speaker = {"male": subject.spec.male, "age": subject.spec.age, "seed": hash(str(case.get("name", "")))}
	var voiced := Voice.speak(text, speaker)
	if subject:
		subject.talking = clampf(text.length() * 0.02, 0.5, 1.4)
		if not voiced:
			Audio.play("voice_m" if subject.spec.male else "voice_f", randf_range(0.9, 1.12))
	if _speech_tween:
		_speech_tween.kill()
	_speech_tween = create_tween()
	_speech_tween.tween_interval(seconds)
	_speech_tween.tween_property(speech, "modulate:a", 0.0, 0.5)

func open_panel(heading: String) -> VBoxContainer:
	panel_title.text = heading
	for c in panel_body.get_children():
		panel_body.remove_child(c)
		c.queue_free()
	panel.visible = true
	coach.visible = false
	return panel_body

func close_panel() -> void:
	panel.visible = false

func panel_text(heading: String, text: String) -> void:
	open_panel(heading).add_child(UI.rich(text))

## Camera presets: "body", "face", "arm" or "custom".
func look_at_part(part: String, custom := Vector3.ZERO, dist := 2.0) -> void:
	_want_yaw = 0.0
	_want_pitch = base_pitch
	match part:
		"face":
			_want_focus = subject.position + Vector3(0, subject.face_point().y - 0.03, 0)
			_want_dist = 0.95
		"arm":
			var el := subject.skel.get_bone_global_pose(subject.skel.find_bone("lowerarm_l")).origin
			var hd := subject.skel.get_bone_global_pose(subject.skel.find_bone("hand_l")).origin
			_want_focus = subject.position + (el + hd) * 0.5 if subject.mode == "showarm" else subject.position + Vector3(0.12, subject.height * 0.66, 0.2)
			_want_dist = 0.95
		"custom":
			_want_focus = custom
			_want_dist = dist
		_:
			_want_focus = spot + focus_body
			_want_dist = dist_body

func _apply_camera(k: float) -> void:
	_focus = _focus.lerp(_want_focus, k)
	_dist = lerpf(_dist, _want_dist, k)
	_yaw = lerp_angle(_yaw, _want_yaw, k)
	_pitch = lerpf(_pitch, _want_pitch, k)
	var dir := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	cam.position = _focus + dir * _dist
	cam.look_at(_focus)
	var size := get_viewport().get_visible_rect().size
	var frac: float = (PANEL_W / size.x) if panel and panel.visible else 0.0
	var visible_w := 2.0 * _dist * tan(deg_to_rad(cam.fov) * 0.5) * size.x / size.y
	cam.h_offset = lerpf(cam.h_offset, visible_w * frac * 0.5, k)

func _process(dt: float) -> void:
	if phase == "inspect" and overlay == null and pause_menu == null:
		elapsed += dt
		_clock += dt
		if int(R.time) > 0 or R.has("deadline"):
			var left := []
			if int(R.time) > 0:
				left.append("⏱ %d" % maxi(0, ceili(float(R.time) - elapsed)))
			if R.has("deadline"):
				left.append("Deadline %d s" % maxi(0, ceili(float(R.deadline) - _clock)))
			lbl_case.text = "Case %d/%d   %s" % [mini(index + 1, total), total, "  ".join(PackedStringArray(left))]
			if int(R.time) > 0 and elapsed >= float(R.time):
				_timeout()
			elif R.has("deadline") and _clock >= float(R.deadline):
				_finish()
	_apply_camera(1.0 - exp(-dt * 6.0))

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_touches[ev.index] = ev.position
			if _touches.size() == 1: _moved = 0.0
		else:
			if _touches.size() == 1 and _moved < 14.0 and phase == "inspect":
				on_tap(ev.position)
			_touches.erase(ev.index)
	elif ev is InputEventScreenDrag:
		_moved += ev.relative.length()
		if _touches.size() >= 2:
			var other: Vector2 = Vector2.ZERO
			for k in _touches:
				if k != ev.index: other = _touches[k]
			var before: float = (_touches.get(ev.index, ev.position) as Vector2).distance_to(other)
			var after: float = ev.position.distance_to(other)
			if after > 10.0:
				_want_dist = clampf(_want_dist * before / after, 0.7, dist_body * 1.6)
		else:
			_want_yaw = clampf(_want_yaw - ev.relative.x * 0.005, -0.95, 0.95)
			_want_focus.y = clampf(_want_focus.y + ev.relative.y * 0.0015 * _want_dist, 0.3, spot.y + 2.4)
		_touches[ev.index] = ev.position
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP: _want_dist = maxf(_want_dist * 0.9, 0.7)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: _want_dist = minf(_want_dist * 1.1, dist_body * 1.6)

# ------------------------------------------------------------ dialogs

func _dialog(heading: String, body: Array, buttons: Array, width := 1040.0) -> void:
	close_dialog()
	overlay = UI.modal(ui, heading, body, buttons, width)

func close_dialog() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null

func _info(heading: String, text: String) -> void:
	_dialog(heading, [UI.rich(text)], [UI.button("Close", close_dialog, UI.GOOD)])

func _briefing() -> void:
	phase = "briefing"
	var head: String = {"career": "Day %d briefing" % day, "endless": "Endless mode", "challenge": "Challenge: %s" % Modes.CHALLENGES[id].name, "daily": "Daily challenge"}[mode]
	var intro := "Difficulty: [b]%s[/b]" % R.name if mode in ["career", "endless"] else "[color=#dbad4d][b]%s[/b][/color] %s" % [R.get("name", ""), R.get("desc", "")]
	if mode == "daily":
		intro = "[color=#dbad4d][b]%s[/b][/color]: %s" % [Modes.daily(Save.today()).mod.name, Modes.daily(Save.today()).mod.desc]
	if mode == "endless":
		intro += "     The shift never ends; it gets harder every four cases."
	else:
		intro += "     Cases: [b]%d[/b]" % total
	if target() > 0:
		intro += "     Target score: [b]%d[/b]" % target()
	intro += "\nMistakes that end the run: [b]%d[/b]" % lives()
	if int(R.time) > 0:
		intro += "     Time per case: [b]%d s[/b]" % R.time
	if index > 0:
		intro = "[color=#7fd694]Resuming: %d case(s) already decided.[/color]\n" % index + intro
	intro = "[color=#dbad4d][b]%s[/b][/color]\nOn duty: %s  •  %s\n" % [Places.sign_text(id, place), Ranks.game_title(id), Save.data.name] + intro
	intro += "\n\n[color=#dbad4d][b]YOUR GOAL[/b][/color]  " + str(Guide.info(id).goal)
	_dialog(head, [UI.rich(intro + "\n\n" + rules(day))], [
		UI.button("Main menu", func(): main.goto_menu(), UI.NEUTRAL),
		UI.button("How to play", func():
			_dialog("How to play: %s" % title(), [UI.rich(guide_text())], [UI.button("Back", _briefing, UI.GOOD, Vector2(260, 68))], 1100), UI.WARN, Vector2(220, 68)),
		UI.button("Begin shift", _begin, UI.GOOD, Vector2(260, 68))])

func _begin() -> void:
	close_dialog()
	if index == 0:
		shift_start()
	_refresh_top()
	if not Save.data.games[id].tutorial:
		_first_guide()
	else:
		next_case()

# ------------------------------------------------------------ flow

func next_case() -> void:
	close_dialog()
	close_panel()
	if index >= total or (R.has("deadline") and _clock >= float(R.deadline)):
		_finish()
		return
	phase = "arriving"
	_fill_bar(false)
	if mode == "endless":
		day = 1 + index / 4
	var salt := Save.today() if mode == "daily" else str(Save.data.games[id].shifts)
	rng.seed = hash("%s|%d|%d|%s|%s" % [id, day, index, salt, mode])
	case = make_case(index)
	if Places.info(place).ph and case.has("greeting") and rng.randf() < 0.3:
		case.greeting = pick(Places.PH_GREETINGS)
	if difficulty == "expert" and case.has("spec"):
		case.spec.erase("mood")
	_refresh_top()
	used = {}
	spawn_subject(case.spec)
	arrive()

func spawn_subject(spec: Dictionary) -> void:
	if subject:
		subject.queue_free()
	subject = Human.create(spec)
	world.add_child(subject)
	Scenery.blob(subject, Vector3.ZERO, Vector2(0.9, 0.7), 0.6)

## Default arrival: walk in from the left.
func arrive() -> void:
	look_at_part("body")
	subject.position = spot + Vector3(-3.9, 0, -0.5)
	subject.rotation.y = PI / 2 - 0.13
	subject.mode = "zwalk" if case.spec.get("condition", "") == "zombie" else "walk"
	var tw := subject.create_tween()
	tw.tween_property(subject, "position", spot, 2.5)
	tw.tween_callback(func(): subject.mode = "idle")
	tw.tween_property(subject, "rotation:y", 0.0, 0.45)
	tw.tween_callback(arrived)
	_footsteps(5)

func _footsteps(n: int) -> void:
	var tw := create_tween()
	for i in n:
		tw.tween_callback(Audio.play.bind("step", randf_range(0.85, 1.1)))
		tw.tween_interval(0.45)

func arrived() -> void:
	phase = "inspect"
	elapsed = 0.0
	used = {}
	_fill_bar(true)
	say(case.greeting)
	on_arrive()

func _fill_bar(enabled: bool) -> void:
	for row in [tool_row, decision_row]:
		for c in row.get_children():
			row.remove_child(c)
			c.queue_free()
	if not enabled:
		tool_row.add_child(UI.label("  Next arrival approaching…", 24, UI.DIM))
		return
	for t in tools():
		tool_row.add_child(UI.button(t[1], func():
			if phase == "inspect":
				use_tool(t[0])
				_mark_used(t[0]), UI.NEUTRAL, Vector2(96, 62), 21))
	_hq_button()
	for d in decisions():
		decision_row.add_child(UI.button(d[1], decide.bind(d[0]), d[2], Vector2(170, 68), 24))
	_build_coach()

func _hq_text() -> String:
	return "Call HQ (∞)" if Save.unlimited() else "Call HQ (%d)" % Save.item_count("hint")

func _hq_button(min_size := Vector2(96, 62), font := 21) -> void:
	if not perks() or not Save.has_item("hint"):
		return
	var b := UI.button(_hq_text(), func(): pass, UI.WARN, min_size, font)
	b.pressed.connect(func():
		if call_hq():
			b.text = _hq_text())
	tool_row.add_child(b)

## Spends one call (only once per case) and shows the recommended decision.
func call_hq() -> bool:
	if not perks() or phase != "inspect" or overlay != null:
		return false
	var best := advice()
	if best == "":
		say("HQ: Wala pa kaming maibibigay na info diyan.", 4.0, {"male": false, "age": 0.3, "seed": 99})
		return false
	var key := _advice_key()
	if _advised != key:
		if not Save.use_item("hint"):
			return false
		_advised = key
	for d in decisions():
		if d[0] == best:
			panel_text("HQ advises", "[center][font_size=44][color=#dbad4d][b]%s[/b][/color][/font_size][/center]" % d[1])
	return true

func _advice_key() -> int:
	return index

## Mistakes at which the run ends.
func fatal_mistakes() -> int:
	return lives()

## Uses a commendation slip when a mistake would otherwise end the run.
func spare_mistake() -> bool:
	if perks() and mistakes >= fatal_mistakes() and Save.use_item("pardon"):
		mistakes -= 1
		return true
	return false

func decide(decision: String) -> void:
	if phase != "inspect":
		return
	var res := judge(decision)
	if res.is_empty():
		return
	phase = "feedback"
	var points := 0
	var note: String = res.get("note", "")
	if res.correct:
		var bonus := clampi(int((75 if Save.has("coffee") else 60) - elapsed), 0, 50)
		points = 100 + bonus
		correct += 1
	else:
		points = -int(res.get("penalty", 60))
		mistakes += 1
		if Save.has("union") and mistakes == 1:
			points = 0
			note += "\n[i]Your union representative waived the score penalty.[/i]"
		if spare_mistake():
			note += "\n[color=#dbad4d]A commendation slip cancelled this mistake.[/color]"
	score += points
	index += 1
	var stopped: bool = res.correct and res.get("stopped", false)
	if stopped:
		caught += 1
	Save.record_decision(id, res.correct, points, stopped, R.reward)
	if index < total:
		save_resume()
	Save.save()
	_refresh_top()
	close_panel()
	speech.visible = false
	Voice.stop()
	Audio.play("stamp")
	_stamp(res.get("stamp", decision.to_upper()), res.get("color", UI.GOOD))
	_fill_bar(false)
	await get_tree().create_timer(0.9, false).timeout
	Audio.play("good" if res.correct else "bad")
	var head := "Correct decision" if res.correct else "Wrong decision"
	var color := "#7fd694" if res.correct else "#ff8a80"
	if not res.correct:
		var hints: Array = Guide.hints_for(id, str(res.message))
		if not hints.is_empty():
			note += "\n\n[color=#dbad4d][b]Next time:[/b][/color] " + " ".join(PackedStringArray(hints))
	_dialog(head, [UI.rich("[center][color=%s][b]%s%d points[/b][/color][/center]\n\n%s\n%s" % [color, "+" if points >= 0 else "", points, res.message, note])],
		[UI.button("Continue", _leave.bind(decision), UI.GOOD, Vector2(260, 68))], 900)

func _stamp(text: String, color: Color) -> void:
	var l := UI.label(text, 90, color.lightened(0.3))
	l.add_theme_constant_override("outline_size", 14)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hud.add_child(l)
	l.rotation = -0.14
	l.position = get_viewport().get_visible_rect().size * Vector2(0.28, 0.36)
	l.pivot_offset = Vector2(200, 60)
	l.scale = Vector2.ONE * 2.2
	var t := l.create_tween()
	t.tween_property(l, "scale", Vector2.ONE, 0.18)
	t.tween_interval(0.65)
	t.tween_callback(l.queue_free)

func _leave(decision: String) -> void:
	close_dialog()
	var fail := failure()
	if fail != "":
		_game_over(fail)
		return
	phase = "leaving"
	look_at_part("body")
	on_leave(decision)
	depart(decision)

func depart(decision: String) -> void:
	var good := decision in ["approve", "allow", "clear", "admit", "board", "accept"]
	walk_route(subject, [Vector3(4.1 if good else -4.1, 0, spot.z - 0.35)], 2.3).tween_callback(next_case)
	_footsteps(4)

## Walks a person through floor points, always facing the way they are going.
## Returns the tween so the caller can add what happens on arrival.
func walk_route(h: Human, points: Array, speed := 2.0, delay := 0.0) -> Tween:
	var tw := h.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_callback(func(): h.mode = "walk")
	var from := h.position
	var yaw := h.rotation.y
	for p: Vector3 in points:
		var d := p - from
		var length := Vector2(d.x, d.z).length()
		if length < 0.05:
			continue
		var heading := yaw + wrapf(atan2(d.x, d.z) - yaw, -PI, PI)
		tw.tween_property(h, "position", p, length / speed)
		tw.parallel().tween_property(h, "rotation:y", heading, minf(0.22, length / speed))
		from = p
		yaw = heading
	return tw

func _run_result(passed: bool, failed: bool) -> Array:
	return Save.record_run(id, {"mode": mode, "difficulty": difficulty, "score": score, "correct": correct, "handled": index, "mistakes": mistakes, "passed": passed, "failed": failed})

func _finish() -> void:
	phase = "done"
	close_panel()
	var passed := score >= target()
	var late: bool = R.has("deadline") and index < total
	if mode == "challenge":
		passed = not late and caught >= int(R.get("catch", 0))
	elif mode == "daily":
		passed = passed and not late
	var text := "Correct decisions: [b]%d of %d[/b]\nMistakes: [b]%d[/b]\nFinal score: [b]%d[/b]" % [correct, index, mistakes, score]
	if target() > 0:
		text += "   (target %d)" % target()
	if late:
		text += "\n[color=#ff8a80]The deadline passed.[/color]"
	text += shift_report()
	text += "\n\n[color=#dbad4d]%s[/color]" % "\n".join(PackedStringArray(_run_result(passed, false)))
	match mode:
		"career": text += "\n\n" + ("[color=#7fd694]Target reached. Day %d is unlocked.[/color]" % (day + 1) if passed else "[color=#ffb74d]Below target. Repeat day %d to advance.[/color]" % day)
		"challenge", "daily": text += "\n\n" + ("[color=#7fd694][b]SUCCESS[/b][/color]" if passed else "[color=#ff8a80][b]NOT COMPLETED[/b][/color]")
	Audio.play("levelup" if passed else "bad")
	var again: String = "Next shift" if passed and mode == "career" else "Play again"
	_dialog("End of shift report", [UI.rich(text)], [
		UI.button("Main menu", func(): main.goto_menu()),
		UI.button(again, func(): main.goto_game(id, false, mode), UI.GOOD, Vector2(260, 68))])
	Promotion.show_pending(self)

func _game_over(reason: String) -> void:
	phase = "done"
	close_panel()
	var lines := _run_result(false, true)
	Audio.play("alarm")
	_dialog("GAME OVER", [UI.rich("[center]%s\n\nScore: %d   •   Correct: %d of %d\n[color=#dbad4d]%s[/color][/center]" % [reason, score, correct, index, "\n".join(PackedStringArray(lines))])], [
		UI.button("Main menu", func(): main.goto_menu()),
		UI.button("Retry", func(): main.goto_game(id, false, mode), UI.WARN, Vector2(260, 68))], 900)
	Promotion.show_pending(self)

## The clock ran out on the current case.
func _timeout() -> void:
	phase = "feedback"
	mistakes += 1
	score -= 50
	index += 1
	Save.record_decision(id, false, -50, false)
	if index < total:
		save_resume()
	Save.save()
	_refresh_top()
	close_panel()
	_fill_bar(false)
	Audio.play("bad")
	_dialog("Too slow", [UI.rich("[center]The queue will not wait. This case counts as a mistake (-50).[/center]")],
		[UI.button("Continue", _leave.bind("timeout"), UI.GOOD, Vector2(260, 68))], 900)

# ------------------------------------------------------------ pause / back

func _exit_tree() -> void:
	Voice.stop()

func pause() -> void:
	if pause_menu:
		return
	Voice.stop()
	get_tree().paused = true
	var buttons := [
		UI.button("Quit to menu", func(): Save.save(); main.goto_menu(), UI.BAD),
		UI.button("Sound: " + ("off" if Save.data.settings.mute else "on"), _toggle_mute),
		UI.button("Resume", unpause, UI.GOOD)]
	if mode == "endless" and index > 0:
		buttons.insert(2, UI.button("End run & record", func(): unpause(); close_dialog(); _finish(), UI.WARN, Vector2(240, 64)))
	pause_menu = UI.modal(ui, "Paused", [UI.label("Progress is saved after every decision.", 24, UI.DIM)], buttons, 900)
	pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS

func _toggle_mute() -> void:
	Save.data.settings.mute = not Save.data.settings.mute
	Audio.apply()
	Save.save()
	unpause()
	pause()

func unpause() -> void:
	if pause_menu:
		pause_menu.queue_free()
		pause_menu = null
	get_tree().paused = false

func go_back() -> void:
	if pause_menu:
		unpause()
	elif overlay and phase in ["inspect", "arriving"]:
		close_dialog()
	elif panel.visible:
		close_panel()
		look_at_part("body")
	else:
		pause()

func interrupt() -> void:
	_touches.clear()
	if phase in ["inspect", "arriving"]:
		pause()

# ------------------------------------------------------------ shared helpers

const FIRST_M := ["Marek", "Tomas", "Ivan", "Rafael", "Daniel", "Omar", "Kenji", "Luis", "Anton", "Viktor", "Samuel", "Andre", "Nikolai", "Joaquin", "Emeka", "Hassan", "Piotr", "Mateo", "Arjun", "Felix"]
const FIRST_F := ["Elena", "Mira", "Sofia", "Amara", "Yuki", "Nadia", "Clara", "Irina", "Leila", "Rosa", "Hana", "Vera", "Ines", "Priya", "Marta", "Lucia", "Zofia", "Dalia", "Freya", "Noor"]
const LAST := ["Kovac", "Santos", "Orlov", "Haddad", "Tanaka", "Novak", "Reyes", "Petrov", "Okafor", "Lindqvist", "Moreau", "Dragan", "Ibarra", "Kaminski", "Sharma", "Bellini", "Varga", "Mensah", "Castillo", "Halvorsen"]

func pick(a: Array):
	return a[rng.randi() % a.size()]

const PH_M := ["Juan", "Jose", "Mark", "Paolo", "Ramon", "Andres", "Carlo", "Miguel", "Emilio", "Renato", "Jomar", "Danilo"]
const PH_F := ["Maria", "Liza", "Joy", "Rowena", "Angelica", "Cristina", "Teresa", "Luzviminda", "Maricel", "Divina", "Analyn", "Carmela"]
const PH_LAST := ["Santos", "Reyes", "Cruz", "Bautista", "Ocampo", "Garcia", "Mendoza", "Aquino", "Villanueva", "Ramos", "Castillo", "Dimaculangan", "Macapagal", "Salonga"]

## Mostly Filipino names at Philippine posts.
func _local() -> bool:
	return Places.info(place).ph and rng.randf() < 0.7

func first_name(male: bool) -> String:
	if _local():
		return pick(PH_M if male else PH_F)
	return pick(FIRST_M if male else FIRST_F)

func last_name() -> String:
	return pick(PH_LAST if _local() else LAST)

func random_name(male: bool) -> String:
	return "%s %s" % [first_name(male), last_name()]

## Fictional calendar: shift day N is N days after 10 March 2031.
func today() -> int:
	return int(Time.get_unix_time_from_datetime_string("2031-03-10T12:00:00")) + (day - 1) * 86400

static func date(t: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(t)
	return "%02d %s %d" % [d.day, ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"][d.month - 1], d.year]
