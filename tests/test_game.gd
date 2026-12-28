extends SceneTree
## Headless gameplay tests. godot --headless --path . -s tests/test_game.gd
var main: Node
var sv: Node
var fails := 0
var checks := 0

func _init() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("  FAIL: ", what)

func until(cond: Callable, limit := 3000) -> bool:
	for i in limit:
		if cond.call():
			return true
		await process_frame
	return false

func truth(id: String, g: Node) -> String:
	match id:
		"checkpoint": return "deny" if g.case.violations else "approve"
		"border": return "refuse" if g.case.violations else "clear"
		"zombie": return {"healthy": "allow", "odd": "allow", "bitten": "deny", "hidden": "deny", "early": "deny", "contaminated": "quarantine", "forged": "deny"}[g.case.kind]
	return g.truth()

func wrong(id: String, g: Node) -> String:
	var t := truth(id, g)
	for d in g.decisions():
		if id == "zombie" and g.case.kind in ["odd", "hidden", "early"] and d[0] == "quarantine": continue
		if d[0] != t: return d[0]
	return ""

func start(id: String, day: int, resume := false) -> Node:
	sv.data.games[id].day = day
	sv.data.games[id].tutorial = true
	var old: Node = main.screen
	main.goto_game(id, resume)
	await until(func(): return main.screen != old)
	var g: Node = main.screen
	g._begin()
	return g

func play_one(id: String, g: Node, correct: bool, use_tools := false) -> bool:
	if not await until(func(): return g.phase == "inspect"):
		check(false, id + " arrival never finished, phase " + g.phase)
		return false
	if use_tools:
		for t in g.tools():
			g.use_tool(t[0])
			await process_frame
			await process_frame
	var d := truth(id, g) if correct else wrong(id, g)
	var before: int = g.index
	g.decide(d)
	if g.index == before:       # ward or quarantine full: take another acceptable option
		g.decide("deny" if id == "zombie" else "clear")
	await until(func(): return g.overlay != null)
	g._leave(d)
	return true

func _run() -> void:
	sv = root.get_node("Save")
	DirAccess.remove_absolute("user://save.json")
	DirAccess.remove_absolute("user://save.json.bak")
	sv.load_data()
	Engine.time_scale = 12.0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame

	print("menu pages")
	for p in ["home", "games", "profile", "achievements", "shop", "help", "settings", "home"]:
		main.screen.show_page(p)
		await process_frame
		check(main.screen.page == p, "page " + p)
	main.screen.show_page("settings")
	main.screen.go_back()
	check(main.screen.page == "home", "back returns home")
	main.screen.go_back()
	check(main.screen.modal != null, "back on home asks before quitting")
	main.screen.go_back()

	print("real tap on the Mini-Games button")
	await process_frame
	await process_frame
	var target: Button = null
	for b in main.screen.content.find_children("*", "Button", true, false):
		if b.text == "Mini-Games": target = b
	var at: Vector2 = root.get_final_transform() * target.get_global_rect().get_center()
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		Input.parse_input_event(ev)
		await process_frame
	await process_frame
	check(main.screen.page == "games", "tapping Mini-Games opens the list (page=%s)" % main.screen.page)

	for id in ["checkpoint", "zombie", "border", "quarantine"]:
		for day in [1, 6]:
			print(id, " day ", day, ": full shift, all correct, every tool")
			var g: Node = await start(id, day)
			var n: int = g.total
			for i in n:
				if not await play_one(id, g, true, true): break
				if g.phase == "done": break
			await until(func(): return g.phase == "done" and g.overlay != null)
			check(g.correct == n, "%s day %d correct %d/%d" % [id, day, g.correct, n])
			check(g.score >= g.target(), "%s day %d score %d target %d" % [id, day, g.score, g.target()])
			check(sv.data.games[id].day == day + 1, "%s day advanced" % id)
			check(sv.data.games[id].resume.is_empty(), "%s resume cleared" % id)

		print(id, ": resume after leaving mid-shift")
		var g: Node = await start(id, 3)
		await play_one(id, g, true)
		await play_one(id, g, true)
		await until(func(): return g.phase == "inspect")
		var expected: String = g.case.name
		var score: int = g.score
		sv.save()
		sv.load_data()
		check(int(sv.data.games[id].resume.get("index", -1)) == 2, id + " resume persisted to disk")
		g = await start(id, 3, true)
		await until(func(): return g.phase == "inspect")
		check(g.index == 2 and g.score == score, "%s resumed at same point (%d, %d)" % [id, g.index, g.score])
		check(g.case.name == expected, "%s same traveller after resume" % id)

		print(id, ": pause, back button, interruption")
		g.pause()
		check(paused and g.pause_menu != null, id + " pauses")
		g.go_back()
		check(not paused, id + " back resumes")
		g.interrupt()
		check(paused, id + " pauses on app interruption")
		g.unpause()

		print(id, ": wrong decisions have consequences")
		sv.data.upgrades = {}
		g = await start(id, 4)
		var before_world: String = str(g.state)
		await play_one(id, g, false)
		check(g.mistakes == 1 and g.score < 0, "%s penalty applied (score %d)" % [id, g.score])
		var over := false
		for i in g.total - 1:
			if g.phase == "done": break
			if not await play_one(id, g, false): break
		await until(func(): return g.phase == "done" and g.overlay != null)
		check(g.phase == "done", id + " bad shift ends")
		check(sv.data.games[id].day == 4, id + " day not advanced after bad shift")
		if id in ["zombie", "quarantine"]:
			check(str(g.state) != before_world, id + " world state changed")
		sv.data.games[id].erase("settlement")
		sv.data.games[id].erase("wards")

	print("progression, shop, settings, persistence")
	check(sv.data.xp > 0 and sv.level() > 1, "xp and level")
	check(sv.data.achievements.has("first") and sv.data.achievements.has("perfect") and sv.data.achievements.has("tour"), "achievements")
	var credits: int = sv.data.credits
	check(sv.buy("uv") == (credits >= 300), "shop purchase")
	check(not sv.buy("uv"), "cannot buy twice")
	sv.data.settings.music = 0.25
	sv.data.settings.mute = true
	sv.data.name = "Tester"
	root.get_node("Audio").apply()
	check(AudioServer.is_bus_mute(0), "mute works")
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))), 0.25), "music volume works")
	var snapshot: int = sv.data.xp
	sv.save()
	sv.load_data()
	check(sv.data.name == "Tester" and sv.data.xp == snapshot and sv.data.settings.mute, "save/load round trip")
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string("{corrupt")
	f.close()
	sv.load_data()
	check(sv.data.xp > 0, "corrupt save falls back to backup")
	sv.data.settings.mute = true
	sv.reset()
	check(sv.data.xp == 0 and sv.data.settings.mute, "reset keeps settings")

	print("\n%d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)
