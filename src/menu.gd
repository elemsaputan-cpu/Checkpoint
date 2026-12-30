extends Node
## Main menu: animated 3D backdrop plus every profile, progression and settings page.

var main: Node
var start_page := "home"
var page := ""
var ui: CanvasLayer
var content: Control
var modal: Control
var shop_tab := "Equipment"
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
	Places.backdrop(world, "intramuros", -8.0)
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
	head.add_child(UI.label({"games": "SELECT ASSIGNMENT", "challenges": "CHALLENGES", "profile": "PROFILE, RECORDS & HISTORY", "achievements": "ACHIEVEMENTS & MISSIONS",
		"shop": "SHOP", "ranks": "RANKS & PROMOTIONS", "help": "INSTRUCTIONS", "settings": "SETTINGS"}[p], 40, UI.ACCENT))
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
	var left := UI.vbox(7)
	left.position = Vector2(60, 16)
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
	var last: String = Save.data.get("last", "checkpoint")
	left.add_child(UI.button("▶   PLAY  —  " + main.REGISTRY[last].title, _play.bind(last), UI.GOOD, Vector2(520, 74), 28))
	for e in [["Mini-Games", "games"], ["Challenges", "challenges"], ["My Rank", "ranks"], ["Profile & Statistics", "profile"], ["Achievements", "achievements"], ["Shop", "shop"], ["Instructions", "help"], ["Settings & Sound", "settings"]]:
		left.add_child(UI.button(e[0], show_page.bind(e[1]), UI.NEUTRAL, Vector2(520, 52)))
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(420, 0)
	var v := UI.vbox(6)
	card.add_child(v)
	var who := UI.hbox(14)
	who.add_child(Ranks.badge(Ranks.index_of(Save.data.xp), 96))
	var names := UI.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rank_label := UI.label(Ranks.title(), 28, UI.ACCENT, true)
	rank_label.custom_minimum_size.x = 290
	names.add_child(rank_label)
	names.add_child(UI.label(Save.data.name, 26))
	names.add_child(UI.label(Ranks.next_text(), 18, UI.DIM))
	who.add_child(names)
	v.add_child(who)
	v.add_child(UI.label("Level %d   •   %d XP   •   %s credits" % [Save.level(), Save.data.xp, Save.credits_text()], 22, UI.DIM))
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

func _play(id: String, mode := "career") -> void:
	var resume: Dictionary = Save.data.games[id].resume
	if resume.is_empty():
		main.goto_game(id, false, mode)
		return
	var kind: String = resume.get("mode", "career")
	modal = UI.modal(ui, "Shift in progress", [UI.label("%s shift: %d case(s) already decided, score %d." % [kind.capitalize(), resume.index, resume.score], 26)],
		[UI.button("Cancel", go_back), UI.button("Discard & start", main.goto_game.bind(id, false, mode), UI.WARN, Vector2(240, 64)), UI.button("Resume", main.goto_game.bind(id, true, kind), UI.GOOD)], 900)

func _difficulty_row() -> Control:
	var row := UI.hbox(10)
	row.add_child(UI.label("Difficulty:", 26))
	for id in Modes.DIFF:
		var open: bool = Save.difficulty_open(id)
		var b := UI.button(("● " if Save.difficulty() == id else "") + Modes.DIFF[id].name + ("" if open else " 🔒"), func():
			Save.data.settings.difficulty = id
			Save.save()
			show_page(page), UI.GOOD if Save.difficulty() == id else UI.NEUTRAL, Vector2(170, 56), 22)
		b.disabled = not open
		row.add_child(b)
	row.add_child(UI.label(Modes.DIFF[Save.difficulty()].note + ("" if Save.difficulty_open("expert") else "  Hard: level 3. Expert: level 6."), 19, UI.DIM, true))
	return row

func _page_games(v: VBoxContainer) -> void:
	v.add_child(_difficulty_row())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	for id in main.REGISTRY:
		var info: Dictionary = main.REGISTRY[id]
		var g: Dictionary = Save.data.games[id]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := UI.hbox(14)
		card.add_child(row)
		var pic := TextureRect.new()
		var path := "res://assets/textures/card_%s.jpg" % id
		if ResourceLoader.exists(path):
			pic.texture = load(path)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.custom_minimum_size = Vector2(300, 280)
		row.add_child(pic)
		var col := UI.vbox(5)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UI.label(info.title, 28, UI.ACCENT, true))
		col.add_child(UI.label(info.blurb, 19, UI.DIM, true))
		col.add_child(UI.label("Your title: %s" % Ranks.game_title(id), 20, UI.ACCENT, true))
		col.add_child(UI.label("Day %d  •  Game level %d  •  %s\nBest %d  •  Endless best %d  •  Accuracy %s\nUnlocked ✔   Challenge: %s" % [g.day, Save.game_level(id), Modes.DIFF[Save.difficulty()].name, g.best, g.endless_best, _acc(g.correct, g.total),
			"won ★" if g.won else ("open" if Save.challenge_open(id) else "reach day 2")], 19, UI.TEXT, true))
		var buttons := UI.hbox(8)
		buttons.add_child(UI.button("▶ Play" if g.resume.is_empty() else "▶ Continue", _play.bind(id), UI.GOOD, Vector2(150, 56), 22))
		buttons.add_child(UI.button("Endless", _play.bind(id, "endless"), UI.NEUTRAL, Vector2(120, 56), 22))
		var c := UI.button("Challenge", _play.bind(id, "challenge"), UI.NEUTRAL, Vector2(130, 56), 22)
		c.disabled = not Save.challenge_open(id)
		buttons.add_child(c)
		col.add_child(buttons)
		col.add_child(UI.button("Place: %s  ▸" % Places.info(Save.place(id)).name, _pick_place.bind(id), UI.NEUTRAL, Vector2(420, 50), 21))
		row.add_child(col)
		grid.add_child(card)
	v.add_child(UI.scroll(grid))

func _pick_place(game: String) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for id in Places.LIST:
		var p: Dictionary = Places.LIST[id]
		var owned: bool = Save.owns_place(id)
		var b := UI.button(("● " if Save.place(game) == id else "") + p.name + ("" if owned else "  —  %d" % p.price), func():
			if Save.owns_place(id):
				Save.set_place(game, id)
				go_back()
				show_page("games")
			else:
				go_back()
				shop_tab = "Places"
				show_page("shop"), UI.GOOD if Save.place(game) == id else UI.NEUTRAL, Vector2(340, 58), 21)
		grid.add_child(b)
	modal = UI.modal(ui, "Where will you serve?", [UI.label("%s. Places with a price are unlocked in the shop." % main.REGISTRY[game].title, 22, UI.DIM, true), grid],
		[UI.button("Close", go_back, UI.GOOD)], 1150)

func _page_challenges(v: VBoxContainer) -> void:
	var list := UI.vbox(10)
	var d := Modes.daily(Save.today())
	var entries := [["TODAY'S DAILY CHALLENGE — %s" % main.REGISTRY[d.game].title, "%s: %s  Reward 250 credits, once per day." % [d.mod.name, d.mod.desc],
		"Play again ✔" if Save.data.daily_won == Save.today() else "Play", d.game, "daily", true]]
	for id in Modes.CHALLENGES:
		var c: Dictionary = Modes.CHALLENGES[id]
		entries.append(["%s — %s%s" % [c.name, main.REGISTRY[id].title, "  ★" if Save.data.games[id].won else ""], c.desc + ("  Reward 300 credits." if not Save.data.games[id].won else "  Replay: 60 credits."),
			"Play" if Save.challenge_open(id) else "Reach day 2", id, "challenge", Save.challenge_open(id)])
	for e in entries:
		var card := PanelContainer.new()
		var row := UI.hbox(20)
		card.add_child(row)
		var col := UI.vbox(4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UI.label(e[0], 26, UI.ACCENT, true))
		col.add_child(UI.label(e[1], 21, UI.DIM, true))
		row.add_child(col)
		var b := UI.button(e[2], _play.bind(e[3], e[4]), UI.GOOD, Vector2(220, 64))
		b.disabled = not e[5]
		row.add_child(b)
		list.add_child(card)
	v.add_child(UI.scroll(list))

func _acc(c: int, t: int) -> String:
	return "—" if t == 0 else "%d%%" % roundi(100.0 * c / t)

## Nickname entry. Text is only committed on Enter, OK or leaving the box, never while typing.
func _name_row() -> Control:
	var row := UI.hbox(16)
	row.add_child(UI.label("Nickname:", 28))
	var edit := LineEdit.new()
	edit.text = Save.data.name
	edit.max_length = 40
	edit.custom_minimum_size = Vector2(420, 60)
	var apply := func(_t := ""):
		if not is_instance_valid(edit) or edit.text == Save.data.name:
			return
		var result: String = Save.submit_name(edit.text)
		edit.text = Save.data.name
		if result != "name":
			main._toast("Developer credits " + result.to_upper())
			show_page.call_deferred(page)
	edit.text_submitted.connect(apply)
	edit.focus_exited.connect(apply)
	row.add_child(edit)
	row.add_child(UI.button("OK", apply, UI.GOOD, Vector2(100, 60)))
	return row

func _page_profile(v: VBoxContainer) -> void:
	var list := UI.vbox(12)
	list.add_child(_name_row())
	var d: Dictionary = Save.data
	var at := Ranks.index_of(d.xp)
	var card := UI.hbox(18)
	card.add_child(Ranks.badge(at, 140))
	var who := UI.vbox(4)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(UI.label(Ranks.title(), 36, UI.ACCENT, true))
	who.add_child(UI.label("Rank %d  •  %s" % [at, Ranks.division_of(at)], 22, UI.DIM, true))
	card.add_child(who)
	list.add_child(card)
	var text := "[b]Level[/b] %d     [b]Experience[/b] %d     [b]Credits[/b] %s\n[b]Shifts played[/b] %d     [b]Decisions[/b] %d     [b]Accuracy[/b] %s     [b]Threats stopped[/b] %d\n" % [Save.level(), d.xp, Save.credits_text(), d.played, d.total, _acc(d.correct, d.total), d.caught]
	var won: int = Save.GAMES.filter(func(n): return d.games[n].won).size()
	text += "[b]Records:[/b] longest correct streak %d  •  flawless runs %d  •  challenges won %d of 8  •  daily challenges won %d\n\n" % [d.best_streak, d.perfect, won, d.daily_wins]
	for id in main.REGISTRY:
		var g: Dictionary = d.games[id]
		text += "[color=#dbad4d][b]%s[/b][/color]  (level %d, %s)\nDay %d  •  Best %d  •  Endless %d in %d cases  •  Shifts %d  •  Correct %d of %d\n" % [main.REGISTRY[id].title, Save.game_level(id), Ranks.game_title(id), g.day, g.best, g.endless_best, g.endless_cases, g.shifts, g.correct, g.total]
	text += "\n[color=#dbad4d][b]GAME HISTORY[/b][/color]\n"
	if d.history.is_empty():
		text += "No finished shifts yet."
	for h in d.history:
		text += "%s  •  %s  •  %s, %s  •  %d pts  •  %d/%d  %s\n" % [h[0], main.REGISTRY[h[1]].title, str(h[2]).capitalize(), Modes.DIFF[h[3]].name, h[4], h[5], h[6], "✔" if h[7] else ""]
	list.add_child(UI.rich(text))
	v.add_child(UI.scroll(list))

func _page_ranks(v: VBoxContainer) -> void:
	var list := UI.vbox(12)
	var now := Ranks.index_of(Save.data.xp)
	var top := UI.hbox(24)
	top.add_child(Ranks.badge(now, 170))
	var col := UI.vbox(6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(UI.label("%s  •  %s" % [Ranks.title(), Save.data.name], 40, UI.ACCENT))
	col.add_child(UI.label("Rank %d of %d  •  %s" % [now, Ranks.Config.count() - 1, Ranks.division_of(now)], 24, UI.TEXT, true))
	col.add_child(UI.label("%d XP  •  %s" % [Save.data.xp, Ranks.next_text()], 24, UI.DIM))
	var bar := ProgressBar.new()
	bar.value = Ranks.progress() * 100
	bar.custom_minimum_size.y = 18
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", UI.box(UI.ACCENT, 6, Color.TRANSPARENT, 0, 0))
	bar.add_theme_stylebox_override("background", UI.box(Color(0, 0, 0, 0.5), 6, Color.TRANSPARENT, 0, 0))
	col.add_child(bar)
	col.add_child(UI.label("Every promotion pays a credit bonus.", 20, UI.DIM))
	top.add_child(col)
	list.add_child(top)
	list.add_child(UI.label("ASSIGNMENT TITLES", 28, UI.ACCENT))
	for id in main.REGISTRY:
		var g: Dictionary = Save.data.games[id]
		var at := Ranks.game_index(g.xp)
		var more: String = "top title" if at >= Ranks.GAME_STEPS.size() - 1 else "%d XP to %s" % [Ranks.GAME_STEPS[at + 1] - g.xp, Ranks.GAME_TITLES[id][at + 1]]
		list.add_child(UI.label("%s:  %s   (%s)" % [main.REGISTRY[id].title, Ranks.game_title(id), more], 23, UI.TEXT, true))
	list.add_child(UI.label("CAREER LADDER", 28, UI.ACCENT))
	var division := 0
	for i in Ranks.Config.count():
		var r: Dictionary = Ranks.Config.rank(i)
		if r.division_id != division:
			division = r.division_id
			list.add_child(UI.label(r.division, 22, UI.DIM))
		var row := UI.hbox(16)
		row.add_child(Ranks.badge(i, 84))
		var l := UI.label("%s%d. %s   —   %d XP" % ["▶ " if i == now else "", i, r.title, r.xp], 25, UI.ACCENT if i == now else (UI.TEXT if i < now else UI.DIM))
		row.add_child(l)
		list.add_child(row)
	v.add_child(UI.scroll(list))

func _page_achievements(v: VBoxContainer) -> void:
	var text := "[color=#dbad4d][b]TODAY'S MISSIONS[/b][/color]\n"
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

func _shop_card(list: Control, name_: String, desc: String, label: String, enabled: bool, action: Callable) -> void:
	var card := PanelContainer.new()
	var row := UI.hbox(20)
	card.add_child(row)
	var col := UI.vbox(4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(UI.label(name_, 28, UI.ACCENT))
	col.add_child(UI.label(desc, 21, UI.DIM, true))
	row.add_child(col)
	var b := UI.button(label, func():
		if action.call():
			Audio.play("good")
			show_page("shop"), UI.GOOD, Vector2(220, 64))
	b.disabled = not enabled
	row.add_child(b)
	list.add_child(card)

func _page_shop(v: VBoxContainer) -> void:
	v.add_child(UI.label("Credits: %s    (earned from correct decisions, shift scores, promotions, challenges and missions)" % Save.credits_text(), 24, UI.DIM, true))
	var tabs := UI.hbox(8)
	for t in ["Equipment", "Supplies", "Places", "Desk", "Outfits & Skies"]:
		tabs.add_child(UI.button(t, func():
			shop_tab = t
			show_page("shop"), UI.GOOD if shop_tab == t else UI.NEUTRAL, Vector2(200, 58), 23))
	v.add_child(tabs)
	var list := UI.vbox(10)
	match shop_tab:
		"Equipment":
			for id in Save.UPGRADES:
				var u: Array = Save.UPGRADES[id]
				_shop_card(list, u[0], u[2], "Owned ✔" if Save.has(id) else "Buy — %d" % u[1], not Save.has(id) and Save.can_pay(u[1]), Save.buy.bind(id))
		"Supplies":
			list.add_child(UI.label("Used up as you play, in Career and Endless only.   You have:  Call HQ %s  •  Commendation Slips %s" % ["∞" if Save.unlimited() else str(Save.item_count("hint")), "∞" if Save.unlimited() else str(Save.item_count("pardon"))], 22, UI.TEXT, true))
			for id in Save.SUPPLIES:
				var s: Array = Save.SUPPLIES[id]
				_shop_card(list, s[0], s[3], "Buy — %d" % s[1], Save.can_pay(s[1]), Save.buy_supply.bind(id))
		"Places":
			list.add_child(UI.label("Choose where each assignment takes place from its card under Mini-Games.", 22, UI.TEXT, true))
			for id in Places.LIST:
				var p: Dictionary = Places.LIST[id]
				var owned: bool = Save.owns_place(id)
				_shop_card(list, p.name + ("   (Philippines)" if p.ph else ""), p.desc, ("Included ✔" if p.price == 0 else "Owned ✔") if owned else "Buy — %d" % p.price, not owned and Save.can_pay(p.price), Save.buy_place.bind(id))
		"Desk":
			list.add_child(UI.label("Decorations appear on every post that has a desk.", 22, UI.TEXT, true))
			for id in Places.DESK_ITEMS:
				var d: Array = Places.DESK_ITEMS[id]
				var owned: bool = Save.data.desk.has(id)
				_shop_card(list, d[0], d[2], ("Shown ✔" if Save.data.desk[id] else "Hidden — show") if owned else "Buy — %d" % d[1], owned or Save.can_pay(d[1]), Save.desk_item.bind(id))
		_:
			for id in Modes.COSMETICS:
				var c: Dictionary = Modes.COSMETICS[id]
				var owned: bool = Save.data.cosmetics.has(id)
				var on: bool = Save.data.equipped[c.slot] == c.value
				_shop_card(list, c.name, c.desc, ("In use ✔" if on else "Use") if owned else "Buy — %d" % c.price, owned or Save.can_pay(c.price), Save.cosmetic.bind(id))
	v.add_child(UI.scroll(list))

func _page_help(v: VBoxContainer) -> void:
	var guide: GDScript = load("res://src/core/guide.gd")
	var text := """[color=#dbad4d][b]EVERY ASSIGNMENT[/b][/color]
1. Read the briefing and press Begin shift.
2. Follow [b]YOUR TASK[/b] on the left: it lists what to check, ticks off what you have checked, and says which decision to press.
3. Use the tools along the bottom, then choose a decision on the right.
[b]HELP[/b] in a shift explains every button. After a wrong call, "Next time" tells you where to look. [b]Drag[/b] to look around, [b]pinch[/b] to zoom, [b]II[/b] or the Android back button pauses.
Correct decisions earn points, XP and credits. Reach the daily target to unlock the next day, which adds new checks. A shift left midway can be resumed.
"""
	for id in main.REGISTRY:
		var g: Dictionary = guide.info(id)
		text += "\n[color=#dbad4d][b]%s[/b][/color]\n%s\n" % [str(main.REGISTRY[id].title).to_upper(), g.goal]
		var n := 1
		for s in g.steps:
			text += "%d.  %s%s\n" % [n, s[2], "" if s[1] == 1 else "  (from day %d)" % s[1]]
			n += 1
		for d in g.decide:
			text += "[b]%s[/b]: %s\n" % [str(d[0]).to_upper() if d[0] != "alert" else "ALARM", d[1]]
	text += """
[color=#dbad4d][b]RANKS, PLACES AND THE SHOP[/b][/color]
Experience raises your career rank (see My Rank) and your title in each assignment; each promotion pays credits. Each card under Mini-Games has a Place button. The Shop sells equipment, one-use supplies (Call HQ and Commendation Slips), places, desk decorations, uniforms and skies.

[color=#dbad4d][b]MODES AND DIFFICULTY[/b][/color]
Career days, Endless runs, one Challenge per assignment and an offline Daily challenge. Choose Easy, Normal, Hard or Expert on the assignment screen; challenges and the daily use fixed rules."""
	v.add_child(UI.scroll(UI.rich(text)))

## Dialogue voices: uses the phone's Filipino text-to-speech voices.
func _voice_section(list: VBoxContainer) -> void:
	var voice: GDScript = load("res://src/core/voice.gd")
	var s: Dictionary = Save.data.settings
	var c := CheckButton.new()
	c.text = "Spoken dialogue (Filipino voices)"
	c.button_pressed = s.voices
	c.add_theme_font_size_override("font_size", 28)
	c.toggled.connect(func(x): s.voices = x; Save.save(); voice.stop())
	list.add_child(c)
	var found: Array = voice.voices(true)
	var status := "%d Filipino voice(s) found on this phone. Each character gets a different pitch and speed." % found.size()
	if found.is_empty():
		status = "No Filipino voice found, so lines appear as text only. To add one: phone Settings, search for \"Text-to-speech\", choose Speech Recognition and Synthesis from Google, open its settings, Install voice data, then Filipino. Restart the game afterwards."
	list.add_child(UI.label(status, 20, UI.DIM, true))
	for k in found.size():
		var id: String = found[k]
		var role: String = s.voice_roles.get(id, "auto")
		var row := UI.hbox(12)
		var name_ := UI.label("Voice %d" % (k + 1), 24)
		name_.custom_minimum_size.x = 180
		row.add_child(name_)
		row.add_child(UI.button("▶  Test", func():
			DisplayServer.tts_speak("Magandang araw po. Heto po ang papeles ko.", id, 90, 1.0, 1.0, 0, true), UI.GOOD, Vector2(150, 56), 22))
		row.add_child(UI.button("Used by: " + voice.ROLE_NAMES[role], func():
			s.voice_roles[id] = voice.ROLES[(voice.ROLES.find(role) + 1) % voice.ROLES.size()]
			Save.save()
			show_page("settings"), UI.NEUTRAL, Vector2(330, 56), 22))
		list.add_child(row)
	if not found.is_empty():
		list.add_child(UI.label("Optional: press Test, then mark each voice as Men or Women so characters sound right.", 19, UI.DIM, true))

func _page_settings(v: VBoxContainer) -> void:
	var list := UI.vbox(16)
	var s: Dictionary = Save.data.settings
	list.add_child(_name_row())
	list.add_child(_difficulty_row())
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
	_voice_section(list)
	var co := CheckButton.new()
	co.text = "Show the YOUR TASK checklist during shifts"
	co.button_pressed = s.coach
	co.add_theme_font_size_override("font_size", 28)
	co.toggled.connect(func(x): s.coach = x; Save.save())
	list.add_child(co)
	var q := UI.hbox(12)
	var l := UI.label("Graphics", 28)
	l.custom_minimum_size.x = 340
	q.add_child(l)
	for e in [["Battery saver", "saver"], ["Balanced", "balanced"], ["Sharp", "sharp"]]:
		q.add_child(UI.button(("● " if s.graphics == e[1] else "") + e[0], func():
			s.graphics = e[1]; main.apply_graphics(); Save.save(); show_page("settings")))
	list.add_child(q)
	list.add_child(UI.label("Battery saver runs cooler at 30 frames per second. Balanced is recommended. Sharp uses the full screen resolution and runs warmer.", 19, UI.DIM, true))
	list.add_child(UI.label(main.perf.report(), 21, UI.TEXT, true))
	list.add_child(UI.button("Reset all progress…", _confirm_reset, UI.BAD, Vector2(340, 64)))
	list.add_child(UI.label("Human base meshes and morphs: MakeHuman / MPFB (CC0). All other art and audio is original. Engine: Godot (MIT).", 19, UI.DIM, true))
	list.add_child(UI.button("Open-source licences", func():
		modal = UI.modal(ui, "Open-source licences", [UI.label("Godot Engine\n\n" + Engine.get_license_text() + "\nHuman data: MakeHuman / MPFB, CC0 1.0.", 20, UI.TEXT, true)],
			[UI.button("Close", go_back, UI.GOOD)], 1100), UI.NEUTRAL, Vector2(340, 64)))
	v.add_child(UI.scroll(list))

func _confirm_reset() -> void:
	modal = UI.modal(ui, "Erase all progress?", [UI.label("Level, credits, achievements and upgrades will be deleted.", 26)],
		[UI.button("Cancel", go_back), UI.button("Erase", func(): Save.reset(); go_back(); show_page("home"), UI.BAD)], 800)
