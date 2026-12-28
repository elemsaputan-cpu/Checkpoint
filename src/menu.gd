extends Node
## Main menu: animated 3D backdrop plus every profile, progression and settings page.

var main: Node
var start_page := "home"
var page := ""
var ui: CanvasLayer
var content: Control
var modal: Control
var world: Node3D
var cam: Camera3D
var _t := 0.0

func _ready() -> void:
	_backdrop()
	ui = CanvasLayer.new()
	add_child(ui)
	Audio.music("music_menu")
	Audio.ambience("")
	show_page(start_page)

func _backdrop() -> void:
	world = Node3D.new()
	add_child(world)
	Scenery.environment(world, "dusk")
	Scenery.ground(world, "asphalt", Vector2(60, 60), 0.35)
	Scenery.barrier_line(world, Vector3(-7, 0, -3.5), 6)
	Scenery.gate(world, Vector3(1.5, 0, -7), 5.0)
	Scenery.city(world, -22.0, 9, 3)
	Scenery.lamp(world, Vector3(-3.5, 0, -2), true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2031
	var specs := [Human.staff_spec(rng, "police"), Human.staff_spec(rng, "soldier"), Human.staff_spec(rng, "medic")]
	var places := [Vector3(1.55, 0, 0.3), Vector3(2.55, 0, -0.7), Vector3(3.45, 0, -0.1)]
	for i in 3:
		var h := Human.create(specs[i])
		h.position = places[i]
		h.rotation.y = -0.25 - i * 0.12
		world.add_child(h)
	cam = Camera3D.new()
	cam.fov = 42
	world.add_child(cam)
	cam.make_current()
	_move_camera()

func _move_camera() -> void:
	cam.look_at_from_position(Vector3(0.6 + sin(_t * 0.15) * 0.25, 1.55, 4.6), Vector3(0.9, 1.15, 0))

func _process(dt: float) -> void:
	_t += dt
	_move_camera()

func go_back() -> void:
	if modal:
		modal.queue_free(); modal = null
	elif page != "home":
		show_page("home")
	else:
		modal = UI.modal(ui, "Leave the game?", [UI.label("Your progress is saved.", 26)],
			[UI.button("Stay", go_back), UI.button("Quit", func(): Save.save(); get_tree().quit(), UI.BAD)], 700)

func show_page(p: String) -> void:
	page = p
	if content:
		content.queue_free()
	content = Control.new()
	content.theme = UI.theme()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(content)
	if p == "home":
		_home()
		return
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 70)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	content.add_child(margin)
	var v := UI.vbox(18)
	margin.add_child(v)
	var head := UI.hbox(24)
	head.add_child(UI.button("‹  Back", show_page.bind("home")))
	head.add_child(UI.label({"games": "SELECT ASSIGNMENT", "profile": "PROFILE & STATISTICS", "achievements": "ACHIEVEMENTS & CHALLENGES",
		"shop": "EQUIPMENT", "help": "INSTRUCTIONS", "settings": "SETTINGS"}[p], 40, UI.ACCENT))
	v.add_child(head)
	call("_page_" + p, v)

func _home() -> void:
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.03, 0.06, 0.92))
	grad.set_color(1, Color(0.02, 0.03, 0.06, 0.0))
	grad.set_offset(0, 0.3)
	grad.set_offset(1, 0.62)
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(shade)
	var left := UI.vbox(12)
	left.position = Vector2(60, 36)
	content.add_child(left)
	var logo := UI.hbox(18)
	var icon := TextureRect.new()
	icon.texture = load("res://icon.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(120, 120)
	logo.add_child(icon)
	var titles := UI.vbox(-8)
	titles.add_child(UI.label("CHECKPOINT", 74, Color.WHITE))
	titles.add_child(UI.label("T H E   C O L L E C T I O N", 28, UI.ACCENT))
	logo.add_child(titles)
	left.add_child(logo)
	left.add_child(Control.new())
	var last: String = Save.data.get("last", "checkpoint")
	left.add_child(UI.button("▶   PLAY  —  " + main.REGISTRY[last].title, _play.bind(last), UI.GOOD, Vector2(520, 88), 28))
	for e in [["Mini-Games", "games"], ["Profile & Statistics", "profile"], ["Achievements", "achievements"], ["Equipment", "shop"], ["Instructions", "help"], ["Settings & Sound", "settings"]]:
		left.add_child(UI.button(e[0], show_page.bind(e[1]), UI.NEUTRAL, Vector2(520, 66)))
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(420, 0)
	var v := UI.vbox(6)
	card.add_child(v)
	v.add_child(UI.label(Save.data.name, 32, UI.ACCENT))
	v.add_child(UI.label("Level %d   •   %d XP   •   %d credits" % [Save.level(), Save.data.xp, Save.data.credits], 22, UI.DIM))
	var bar := ProgressBar.new()
	bar.value = Save.level_progress() * 100
	bar.custom_minimum_size.y = 14
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", UI.box(UI.ACCENT, 6, Color.TRANSPARENT, 0, 0))
	bar.add_theme_stylebox_override("background", UI.box(Color(0, 0, 0, 0.5), 6, Color.TRANSPARENT, 0, 0))
	v.add_child(bar)
	content.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN

func _play(id: String) -> void:
	var resume: Dictionary = Save.data.games[id].resume
	if resume.is_empty():
		main.goto_game(id)
		return
	modal = UI.modal(ui, "Shift in progress", [UI.label("Day %d, %d case(s) already decided, score %d." % [resume.day, resume.index, resume.score], 26)],
		[UI.button("Cancel", go_back), UI.button("Restart shift", main.goto_game.bind(id), UI.WARN), UI.button("Resume", main.goto_game.bind(id, true), UI.GOOD)], 800)

func _page_games(v: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	for id in main.REGISTRY:
		var info: Dictionary = main.REGISTRY[id]
		var g: Dictionary = Save.data.games[id]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := UI.hbox(16)
		card.add_child(row)
		var pic := TextureRect.new()
		var path := "res://assets/textures/card_%s.jpg" % id
		if ResourceLoader.exists(path):
			pic.texture = load(path)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.custom_minimum_size = Vector2(330, 250)
		row.add_child(pic)
		var col := UI.vbox(6)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UI.label(info.title, 29, UI.ACCENT, true))
		col.add_child(UI.label(info.blurb, 20, UI.DIM, true))
		col.add_child(UI.label("Day %d   •   Best %d\nShifts %d   •   Accuracy %s" % [g.day, g.best, g.shifts, _acc(g.correct, g.total)], 21))
		col.add_child(UI.button("▶  Start" if g.resume.is_empty() else "▶  Continue", _play.bind(id), UI.GOOD, Vector2(200, 60)))
		row.add_child(col)
		grid.add_child(card)
	v.add_child(UI.scroll(grid))

func _acc(c: int, t: int) -> String:
	return "—" if t == 0 else "%d%%" % roundi(100.0 * c / t)

func _page_profile(v: VBoxContainer) -> void:
	var list := UI.vbox(12)
	var row := UI.hbox(16)
	row.add_child(UI.label("Nickname:", 28))
	var edit := LineEdit.new()
	edit.text = Save.data.name
	edit.max_length = 16
	edit.custom_minimum_size = Vector2(420, 60)
	var apply := func(t: String):
		Save.data.name = t.strip_edges() if t.strip_edges() != "" else "Officer"
		Save.save()
	edit.text_changed.connect(apply)
	row.add_child(edit)
	list.add_child(row)
	var d: Dictionary = Save.data
	var text := "[b]Level[/b] %d     [b]Experience[/b] %d     [b]Credits[/b] %d\n[b]Shifts played[/b] %d     [b]Decisions[/b] %d     [b]Accuracy[/b] %s     [b]Threats stopped[/b] %d\n\n" % [Save.level(), d.xp, d.credits, d.played, d.total, _acc(d.correct, d.total), d.caught]
	for id in main.REGISTRY:
		var g: Dictionary = d.games[id]
		text += "[color=#dbad4d][b]%s[/b][/color]\nCurrent day %d  •  Best score %d  •  Shifts %d  •  Correct %d of %d\n\n" % [main.REGISTRY[id].title, g.day, g.best, g.shifts, g.correct, g.total]
	list.add_child(UI.rich(text))
	v.add_child(UI.scroll(list))

func _page_achievements(v: VBoxContainer) -> void:
	var text := "[color=#dbad4d][b]TODAY'S CHALLENGES[/b][/color]\n"
	var ch: Array = Save.daily_challenges()
	for i in ch.size():
		var done: bool = Save.data.daily.claimed[i]
		text += "%s  %s  —  %d / %d   (reward %d)\n" % ["✔" if done else "○", ch[i].text, mini(int(Save.data.daily.progress[i]), ch[i].goal), ch[i].goal, ch[i].reward]
	text += "\n[color=#dbad4d][b]ACHIEVEMENTS  %d / %d[/b][/color]\n" % [Save.data.achievements.size(), Save.ACHIEVEMENTS.size()]
	for id in Save.ACHIEVEMENTS:
		var a: Array = Save.ACHIEVEMENTS[id]
		if Save.data.achievements.has(id):
			text += "[color=#7fd694]★ [b]%s[/b] — %s  (%s)[/color]\n" % [a[0], a[1], Save.data.achievements[id]]
		else:
			text += "[color=#8b95a5]☆ [b]%s[/b] — %s[/color]\n" % [a[0], a[1]]
	v.add_child(UI.scroll(UI.rich(text)))

func _page_shop(v: VBoxContainer) -> void:
	v.add_child(UI.label("Credits: %d    (earned from correct decisions, shift scores and challenges)" % Save.data.credits, 26, UI.DIM))
	var list := UI.vbox(10)
	for id in Save.UPGRADES:
		var u: Array = Save.UPGRADES[id]
		var card := PanelContainer.new()
		var row := UI.hbox(20)
		card.add_child(row)
		var col := UI.vbox(4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UI.label(u[0], 28, UI.ACCENT))
		col.add_child(UI.label(u[2], 21, UI.DIM, true))
		row.add_child(col)
		var b := UI.button("Owned ✔" if Save.has(id) else "Buy — %d" % u[1], func():
			if Save.buy(id):
				Audio.play("good")
				show_page("shop"), UI.GOOD, Vector2(220, 64))
		b.disabled = Save.has(id) or Save.data.credits < u[1]
		row.add_child(b)
		list.add_child(card)
	v.add_child(UI.scroll(list))

func _page_help(v: VBoxContainer) -> void:
	v.add_child(UI.scroll(UI.rich("""[color=#dbad4d][b]EVERY ASSIGNMENT[/b][/color]
Read the shift briefing, then handle arrivals one at a time. Use the tools along the bottom to gather evidence, then choose a decision on the right of the toolbar.
[b]Drag[/b] on the scene to look around a person or vehicle; [b]pinch[/b] (or mouse wheel) to zoom. [b]RULES[/b] reopens the regulations at any time. [b]II[/b] or the Android back button pauses.
Correct decisions earn points, XP and credits. Fast correct decisions earn a bonus. Reach the daily target to unlock the next day, which adds new rules and tricks. A shift left midway can be resumed.

[color=#dbad4d][b]CHECKPOINT OFFICER[/b][/color]
Compare every document with the others, the person's face, the calendar and today's regulations. Question them, use the UV lamp and baggage scanner. APPROVE only when nothing is wrong.

[color=#dbad4d][b]GATE OFFICER: OUTBREAK[/b][/color]
Check temperature, eyes, arms, records and belongings. ALLOW the healthy, DENY the clearly bitten or forgers, QUARANTINE the uncertain. Beds are limited and outbreaks cost lives.

[color=#dbad4d][b]BORDER PATROL[/b][/color]
Match papers to the vehicle. Weigh it, X-ray it, open the cargo, use the dog. CLEAR it, REFUSE it, or send it to SECONDARY when unsure (limited slots).

[color=#dbad4d][b]QUARANTINE OFFICER[/b][/color]
Three fictional diseases hide among common illnesses. Combine symptoms, travel history and tests. CLEAR, QUARANTINE (exposed, not yet sick) or ISOLATE (infectious now).""")))

func _page_settings(v: VBoxContainer) -> void:
	var list := UI.vbox(16)
	var s: Dictionary = Save.data.settings
	for e in [["Master volume", "master"], ["Music volume", "music"], ["Sound effects", "sfx"]]:
		var row := UI.hbox(20)
		var l := UI.label(e[0], 28)
		l.custom_minimum_size.x = 340
		row.add_child(l)
		var sl := HSlider.new()
		sl.max_value = 1.0; sl.step = 0.05; sl.value = s[e[1]]
		sl.custom_minimum_size = Vector2(600, 60)
		sl.value_changed.connect(func(x): s[e[1]] = x; Audio.apply(); Save.save())
		sl.drag_ended.connect(func(_c): Audio.play("beep"))
		row.add_child(sl)
		list.add_child(row)
	for e in [["Mute all sound", "mute"], ["Real-time shadows", "shadows"]]:
		var c := CheckButton.new()
		c.text = e[0]
		c.button_pressed = s[e[1]]
		c.add_theme_font_size_override("font_size", 28)
		c.toggled.connect(func(x): s[e[1]] = x; Audio.apply(); Save.save())
		list.add_child(c)
	var q := UI.hbox(12)
	var l := UI.label("3D resolution", 28)
	l.custom_minimum_size.x = 340
	q.add_child(l)
	for e in [["Performance", 0.65], ["Balanced", 0.8], ["Sharp", 1.0]]:
		q.add_child(UI.button(("● " if is_equal_approx(s.scale, e[1]) else "") + e[0], func():
			s.scale = e[1]; main.apply_graphics(); Save.save(); show_page("settings")))
	list.add_child(q)
	list.add_child(UI.button("Reset all progress…", _confirm_reset, UI.BAD, Vector2(340, 64)))
	list.add_child(UI.label("Human base meshes and morphs: MakeHuman / MPFB (CC0). All other art and audio is original. Engine: Godot (MIT).", 19, UI.DIM, true))
	list.add_child(UI.button("Open-source licences", func():
		modal = UI.modal(ui, "Open-source licences", [UI.label("Godot Engine\n\n" + Engine.get_license_text() + "\nHuman data: MakeHuman / MPFB, CC0 1.0.", 20, UI.TEXT, true)],
			[UI.button("Close", go_back, UI.GOOD)], 1100), UI.NEUTRAL, Vector2(340, 64)))
	v.add_child(UI.scroll(list))

func _confirm_reset() -> void:
	modal = UI.modal(ui, "Erase all progress?", [UI.label("Level, credits, achievements and upgrades will be deleted.", 26)],
		[UI.button("Cancel", go_back), UI.button("Erase", func(): Save.reset(); go_back(); show_page("home"), UI.BAD)], 800)
